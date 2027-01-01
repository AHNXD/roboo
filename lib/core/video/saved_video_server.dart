import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'saved_video_cipher.dart';

/// Hands one saved lesson to the player, decrypted piece by piece, over
/// `http://127.0.0.1`. The plain video never touches the disk.
///
/// Each open player has its own server in its own isolate (AES in Dart would
/// freeze the app after every seek), so closing one never affects another. The
/// address holds a random token and is reachable from this phone only.
class SavedVideoServer {
  SavedVideoServer._(this.url, this._commands);

  final String url;
  final SendPort _commands;

  static Future<SavedVideoServer> open(File file, Uint8List deviceKey) async {
    final ready = ReceivePort();
    try {
      await Isolate.spawn(
        _serve,
        (file.path, deviceKey, ready.sendPort),
        onError: ready.sendPort,
        debugName: 'saved lesson',
      );
      final answer = await ready.first.timeout(const Duration(seconds: 10));
      if (answer case (final String url, final SendPort commands)) {
        return SavedVideoServer._(url, commands);
      }
      throw StateError('Saved lesson server did not start: $answer');
    } finally {
      ready.close();
    }
  }

  void close() => _commands.send(null);
}

Future<void> _serve((String, Uint8List, SendPort) setup) async {
  final (path, deviceKey, ready) = setup;
  final file = File(path);
  final header = SavedVideoHeader.read(file);
  if (header == null || !header.opensWith(deviceKey)) {
    throw StateError('not a lesson saved with this key');
  }

  final random = Random.secure();
  final token = [
    for (var i = 0; i < 16; i++)
      random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);

  final commands = ReceivePort();
  commands.listen((_) async {
    commands.close();
    await server.close(force: true);
    Isolate.exit();
  });
  ready.send(('http://127.0.0.1:${server.port}/$token.mp4', commands.sendPort));

  server.listen((request) async {
    try {
      if (request.uri.path != '/$token.mp4') {
        request.response.statusCode = HttpStatus.notFound;
      } else {
        await _answer(
          request,
          request.response,
          file,
          header,
          header.cipher(deviceKey),
        );
      }
      await request.response.close();
    } catch (_) {
      // The player drops a connection whenever the student seeks.
      unawaited(request.response.close().catchError((_) {}));
    }
  });
}

Future<void> _answer(
  HttpRequest request,
  HttpResponse response,
  File file,
  SavedVideoHeader header,
  SavedVideoCipher cipher,
) async {
  final size = header.videoSize;
  response.headers
    ..set(HttpHeaders.acceptRangesHeader, 'bytes')
    ..contentType = ContentType('video', 'mp4');

  final wanted = request.headers.value(HttpHeaders.rangeHeader);
  final range = wanted == null ? null : parseByteRange(wanted, size);
  if (wanted != null && range == null) {
    response.statusCode = HttpStatus.requestedRangeNotSatisfiable;
    response.headers.set(HttpHeaders.contentRangeHeader, 'bytes */$size');
    return;
  }
  final (start, end) = range ?? (0, size - 1);
  if (range != null) {
    response.statusCode = HttpStatus.partialContent;
    response.headers.set(
      HttpHeaders.contentRangeHeader,
      'bytes $start-$end/$size',
    );
  }
  response.contentLength = end - start + 1;
  if (request.method == 'HEAD') return;

  final raf = await file.open();
  try {
    await raf.setPosition(SavedVideoHeader.length + start);
    var offset = start;
    while (offset <= end) {
      final piece = await raf.read(min(64 * 1024, end - offset + 1));
      if (piece.isEmpty) throw const FileSystemException('cut short');
      cipher.apply(piece, offset: offset);
      response.add(piece);
      // Waits for the player to take it, or the whole lesson would pile up in
      // memory.
      await response.flush();
      offset += piece.length;
    }
  } finally {
    await raf.close();
  }
}

/// First and last byte of `bytes=0-499`, `bytes=500-` or `bytes=-500`; null
/// when nothing of it lies inside a file of [size] bytes.
(int, int)? parseByteRange(String value, int size) {
  final match = RegExp(r'^bytes=(\d*)-(\d*)$').firstMatch(value.trim());
  if (match == null) return null;
  final first = int.tryParse(match[1]!);
  final last = int.tryParse(match[2]!);
  if (first == null) {
    if (last == null || last == 0) return null;
    return (max(0, size - last), size - 1);
  }
  final end = min(last ?? size - 1, size - 1);
  return first > end ? null : (first, end);
}
