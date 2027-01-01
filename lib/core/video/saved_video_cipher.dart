import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/api.dart';
import 'package:pointycastle/block/aes.dart';
import 'package:pointycastle/digests/sha256.dart';

/// The first [length] bytes of a saved lesson. The rest is the MP4, encrypted
/// with AES-256-CTR, byte for byte the same length.
///
/// ```
/// 0   4  magic "RBV1"
/// 4   4  which device key the file needs
/// 8   8  size of the MP4, big-endian
/// 16 16  nonce, random for every new file
/// ```
///
/// The size makes a file say by itself whether it is whole: an interrupted
/// download is the same file, only shorter.
class SavedVideoHeader {
  static const length = 32;
  static const _magic = [0x52, 0x42, 0x56, 0x31];

  final Uint8List keyId;
  final int videoSize;
  final Uint8List nonce;

  const SavedVideoHeader({
    required this.keyId,
    required this.videoSize,
    required this.nonce,
  });

  factory SavedVideoHeader.create(Uint8List deviceKey, int videoSize) {
    final random = Random.secure();
    return SavedVideoHeader(
      keyId: keyIdOf(deviceKey),
      videoSize: videoSize,
      nonce: Uint8List.fromList(List.generate(16, (_) => random.nextInt(256))),
    );
  }

  static Uint8List keyIdOf(Uint8List deviceKey) =>
      _sha256([...'id|'.codeUnits, ...deviceKey]).sublist(0, 4);

  /// Null when [file] does not exist, is too short or is not a saved lesson.
  static SavedVideoHeader? read(File file) {
    final RandomAccessFile raf;
    try {
      raf = file.openSync();
    } on FileSystemException {
      return null;
    }
    try {
      final bytes = raf.readSync(length);
      if (bytes.length < length) return null;
      for (var i = 0; i < _magic.length; i++) {
        if (bytes[i] != _magic[i]) return null;
      }
      return SavedVideoHeader(
        keyId: bytes.sublist(4, 8),
        videoSize: ByteData.sublistView(bytes).getUint64(8),
        nonce: bytes.sublist(16, length),
      );
    } on FileSystemException {
      return null;
    } finally {
      raf.closeSync();
    }
  }

  Uint8List toBytes() {
    final bytes = Uint8List(length)
      ..setAll(0, _magic)
      ..setAll(4, keyId)
      ..setAll(16, nonce);
    ByteData.sublistView(bytes).setUint64(8, videoSize);
    return bytes;
  }

  bool opensWith(Uint8List deviceKey) {
    final id = keyIdOf(deviceKey);
    for (var i = 0; i < id.length; i++) {
      if (id[i] != keyId[i]) return false;
    }
    return true;
  }

  /// Every file has its own key, so one that leaks opens nothing else.
  SavedVideoCipher cipher(Uint8List deviceKey) =>
      SavedVideoCipher(_sha256([...deviceKey, ...nonce]), nonce);

  static Uint8List _sha256(List<int> data) =>
      SHA256Digest().process(Uint8List.fromList(data));
}

/// AES-CTR. Any byte can be read without the ones before it, which is what
/// makes seeking and resuming possible. Encrypting and decrypting are the same
/// operation.
class SavedVideoCipher {
  static const _block = 16;

  final BlockCipher _aes;
  final Uint8List _nonce;
  final _counter = Uint8List(_block);
  final _keystream = Uint8List(_block);

  SavedVideoCipher(Uint8List key, this._nonce)
    : _aes = AESEngine()..init(true, KeyParameter(key));

  /// Transforms [data] in place. [offset] is where it starts in the video.
  void apply(Uint8List data, {required int offset}) {
    _setCounter(offset ~/ _block);
    var used = offset % _block;
    var i = 0;
    while (i < data.length) {
      _aes.processBlock(_counter, 0, _keystream, 0);
      while (used < _block && i < data.length) {
        data[i++] ^= _keystream[used++];
      }
      used = 0;
      _increment();
    }
  }

  /// The nonce is a 128-bit big-endian number; each block adds one to it.
  void _setCounter(int block) {
    var carry = block;
    for (var i = _block - 1; i >= 0; i--) {
      carry += _nonce[i];
      _counter[i] = carry & 0xff;
      carry >>= 8;
    }
  }

  void _increment() {
    for (var i = _block - 1; i >= 0; i--) {
      // Read back: `++` gives 256 here, not the 0 that is stored.
      _counter[i]++;
      if (_counter[i] != 0) return;
    }
  }
}
