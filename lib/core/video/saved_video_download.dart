import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'saved_video_cipher.dart';

enum TransferOutcome {
  complete,

  /// [VideoTransfer.stop] was called. What was received stays.
  stopped,

  /// No connection, or it broke. Worth trying for as long as it takes.
  offline,

  /// The server refused the link or failed. A new link may work.
  refused,

  storageFull,

  /// The link does not lead to an MP4 of a known size.
  notAVideo,
}

/// One running download.
abstract interface class VideoTransfer {
  Future<TransferOutcome> get outcome;
  void stop();
}

/// Starts downloads. An interface so the cubit's tests need no network.
abstract interface class VideoDownloader {
  /// Downloads [url] into [path], encrypted with [deviceKey]. Carries on where
  /// an interrupted download of the same video stopped.
  Future<VideoTransfer> start({
    required String url,
    required String path,
    required Uint8List deviceKey,
    required void Function(int received, int total) onProgress,
  });
}

/// Receives and encrypts in its own isolate: AES in Dart would make the app
/// stutter for the whole download.
class IsolateVideoDownloader implements VideoDownloader {
  const IsolateVideoDownloader({this.stallLimit = const Duration(seconds: 30)});

  /// A connection that sends nothing for this long counts as broken.
  final Duration stallLimit;

  @override
  Future<VideoTransfer> start({
    required String url,
    required String path,
    required Uint8List deviceKey,
    required void Function(int received, int total) onProgress,
  }) async {
    final transfer = _IsolateTransfer(onProgress);
    await Isolate.spawn(
      _runJob,
      _Job(url, path, deviceKey, stallLimit, transfer._port.sendPort),
      onExit: transfer._port.sendPort,
      onError: transfer._port.sendPort,
      debugName: 'lesson download',
    );
    return transfer;
  }
}

class _IsolateTransfer implements VideoTransfer {
  _IsolateTransfer(this._onProgress) {
    _port.listen(_onMessage);
  }

  final void Function(int received, int total) _onProgress;
  final _port = ReceivePort();
  final _outcome = Completer<TransferOutcome>();
  SendPort? _commands;
  bool _stopRequested = false;

  @override
  Future<TransferOutcome> get outcome => _outcome.future;

  @override
  void stop() {
    _stopRequested = true;
    _commands?.send(null);
  }

  void _onMessage(Object? message) {
    switch (message) {
      case final SendPort commands:
        _commands = commands;
        if (_stopRequested) commands.send(null);
      case (final int received, final int total):
        if (!_stopRequested) _onProgress(received, total);
      case final TransferOutcome outcome:
        _finish(outcome);
      // The isolate ended (null) or threw (a list) without an outcome.
      default:
        _finish(TransferOutcome.refused);
    }
  }

  void _finish(TransferOutcome outcome) {
    _port.close();
    if (_outcome.isCompleted) return;
    _outcome.complete(_stopRequested ? TransferOutcome.stopped : outcome);
  }
}

class _Job {
  final String url;
  final String path;
  final Uint8List deviceKey;
  final Duration stallLimit;
  final SendPort events;

  const _Job(this.url, this.path, this.deviceKey, this.stallLimit, this.events);
}

Future<void> _runJob(_Job job) async {
  final client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 15)
    // The bytes are wanted as they are on the server.
    ..autoUncompress = false;
  final commands = ReceivePort();
  commands.listen((_) => client.close(force: true));
  job.events.send(commands.sendPort);

  TransferOutcome outcome;
  try {
    outcome = await _download(job, client);
  } on FileSystemException catch (error) {
    // 28: no space left. 69: over quota (iOS).
    final code = error.osError?.errorCode;
    outcome = code == 28 || code == 69
        ? TransferOutcome.storageFull
        : TransferOutcome.refused;
  } on FormatException {
    outcome = TransferOutcome.refused;
  } on TlsException {
    outcome = TransferOutcome.refused;
  } catch (_) {
    // Socket, HTTP and timeout errors, and a client closed by `stop`.
    outcome = TransferOutcome.offline;
  }
  client.close(force: true);
  commands.close();
  job.events.send(outcome);
}

Future<TransferOutcome> _download(_Job job, HttpClient client) async {
  final file = File(job.path);
  var header = SavedVideoHeader.read(file);
  var held = 0;
  if (header != null && header.opensWith(job.deviceKey)) {
    held = file.lengthSync() - SavedVideoHeader.length;
    if (held == header.videoSize) return _check(file, job.deviceKey);
  }
  if (header == null || held <= 0 || held > header.videoSize) {
    header = null;
    held = 0;
  }

  final request = await client.getUrl(Uri.parse(job.url));
  request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
  if (held > 0) request.headers.set(HttpHeaders.rangeHeader, 'bytes=$held-');
  final response = await request.close().timeout(job.stallLimit);

  final status = response.statusCode;
  if (status == HttpStatus.partialContent && header != null) {
    // A part of another file must never be joined to this one.
    final range = _contentRange(response.headers);
    if (range == null || range.$1 != held || range.$2 != header.videoSize) {
      return _startOver(job, client, file);
    }
  } else if (status == HttpStatus.requestedRangeNotSatisfiable && held > 0) {
    return _startOver(job, client, file);
  } else if (status == HttpStatus.ok) {
    // Also the answer of a server that ignores ranges: from the beginning.
    held = 0;
    if (response.contentLength <= 0) return TransferOutcome.notAVideo;
    header = SavedVideoHeader.create(job.deviceKey, response.contentLength);
  } else {
    return TransferOutcome.refused;
  }

  await _receive(job, response, file, header, held);
  return _check(file, job.deviceKey);
}

Future<TransferOutcome> _startOver(_Job job, HttpClient client, File file) {
  file.deleteSync();
  return _download(job, client);
}

Future<void> _receive(
  _Job job,
  HttpClientResponse response,
  File file,
  SavedVideoHeader header,
  int held,
) async {
  final total = header.videoSize;
  final cipher = header.cipher(job.deviceKey);
  var received = held;
  var percent = -1;

  final raf = file.openSync(
    mode: held > 0 ? FileMode.writeOnlyAppend : FileMode.writeOnly,
  );
  try {
    if (held == 0) raf.writeFromSync(header.toBytes());
    await for (final chunk in response.timeout(job.stallLimit)) {
      final data = Uint8List.fromList(chunk);
      cipher.apply(data, offset: received);
      raf.writeFromSync(data);
      received += data.length;

      // Whole percents only: every step redraws the screen.
      final now = received * 100 ~/ total;
      if (now != percent) {
        percent = now;
        job.events.send((received, total));
      }
    }
  } finally {
    raf.closeSync();
  }
  if (received < total) throw const HttpException('cut short');
}

/// Catches a server that answers 200 with an error page.
TransferOutcome _check(File file, Uint8List deviceKey) {
  final header = SavedVideoHeader.read(file)!;
  final raf = file.openSync();
  final Uint8List start;
  try {
    raf.setPositionSync(SavedVideoHeader.length);
    start = raf.readSync(8);
  } finally {
    raf.closeSync();
  }
  header.cipher(deviceKey).apply(start, offset: 0);
  // Every MP4 opens with a box named "ftyp".
  if (start.length == 8 && String.fromCharCodes(start, 4) == 'ftyp') {
    return TransferOutcome.complete;
  }
  file.deleteSync();
  return TransferOutcome.notAVideo;
}

/// (first byte, size of the whole file) of `bytes 100-199/5000`.
(int, int)? _contentRange(HttpHeaders headers) {
  final match = RegExp(
    r'^bytes (\d+)-\d+/(\d+)$',
  ).firstMatch(headers.value(HttpHeaders.contentRangeHeader) ?? '');
  if (match == null) return null;
  return (int.parse(match[1]!), int.parse(match[2]!));
}
