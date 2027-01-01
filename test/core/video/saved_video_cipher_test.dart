import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/video/saved_video_cipher.dart';

Uint8List _hex(String text) => Uint8List.fromList([
  for (var i = 0; i < text.length; i += 2)
    int.parse(text.substring(i, i + 2), radix: 16),
]);

void main() {
  // NIST SP 800-38A, F.5.5 (CTR-AES256). If this breaks, every lesson already
  // saved on a phone stops playing.
  final key = _hex(
    '603deb1015ca71be2b73aef0857d77811f352c073b6108d72d9810a30914dff4',
  );
  final nonce = _hex('f0f1f2f3f4f5f6f7f8f9fafbfcfdfeff');
  final plain = _hex(
    '6bc1bee22e409f96e93d7e117393172aae2d8a571e03ac9c9eb76fac45af8e51'
    '30c81c46a35ce411e5fbc1191a0a52eff69f2445df4f9b17ad2b417be66c3710',
  );
  final encrypted = _hex(
    '601ec313775789a5b7a7f504bbf3d228f443e3ca4d62b59aca84e990cacaf5c5'
    '2b0930daa23de94ce87017ba2d84988ddfc9c58db67aada613c2dd08457941a6',
  );

  test('matches the published AES-256-CTR vectors', () {
    final data = Uint8List.fromList(plain);
    SavedVideoCipher(key, nonce).apply(data, offset: 0);
    expect(data, encrypted);
  });

  test('any piece can be read by itself, as seeking needs', () {
    final cipher = SavedVideoCipher(key, nonce);
    for (final (from, to) in [(0, 5), (3, 16), (15, 33), (16, 64), (50, 51)]) {
      final piece = encrypted.sublist(from, to);
      cipher.apply(piece, offset: from);
      expect(piece, plain.sublist(from, to), reason: '$from-$to');
    }
  });

  test('the counter carries past the end of the nonce', () {
    final full = Uint8List(16)..fillRange(0, 16, 0xff);
    final whole = Uint8List(64);
    SavedVideoCipher(key, full).apply(whole, offset: 0);
    final tail = Uint8List(16);
    SavedVideoCipher(key, full).apply(tail, offset: 48);
    expect(tail, whole.sublist(48));
  });

  test('a header survives the trip to disk and knows its device key', () {
    final folder = Directory.systemTemp.createTempSync();
    addTearDown(() => folder.deleteSync(recursive: true));
    final file = File('${folder.path}/1.rbv');
    final header = SavedVideoHeader.create(key, 5000000000);
    file.writeAsBytesSync(header.toBytes());

    final read = SavedVideoHeader.read(file)!;
    expect(read.videoSize, 5000000000);
    expect(read.nonce, header.nonce);
    expect(read.opensWith(key), isTrue);
    expect(read.opensWith(Uint8List(32)), isFalse);

    file.writeAsStringSync('a plain file that is longer than the header');
    expect(SavedVideoHeader.read(file), isNull);
    expect(SavedVideoHeader.read(File('${folder.path}/none')), isNull);
  });
}
