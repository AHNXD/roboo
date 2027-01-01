import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/video/saved_video_cipher.dart';
import 'package:roboo/core/video/saved_video_download.dart';
import 'package:roboo/core/video/saved_video_server.dart';

/// The real isolates, sockets and files: a small web server stands in for the
/// video host.
void main() {
  final deviceKey = Uint8List.fromList(List.generate(32, (i) => i));
  final video = Uint8List.fromList([
    0, 0, 0, 24, ...'ftypisom'.codeUnits, //
    ...List.generate(300000, (i) => Random(i).nextInt(256)),
  ]);

  late Directory folder;
  late File file;
  late HttpServer host;
  late String address;
  late List<String?> ranges;

  /// What the host serves, and how.
  late Uint8List served;
  late int status;
  late bool honoursRange;
  late bool sendsLength;
  int? breakAfter;

  /// Sends the first half, then waits: a slow line.
  late bool slow;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync();
    file = File('${folder.path}/7.rbv');
    served = video;
    status = 200;
    honoursRange = true;
    sendsLength = true;
    breakAfter = null;
    slow = false;
    ranges = [];
    host = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    address = 'http://127.0.0.1:${host.port}/v.mp4';
    host.listen((request) async {
      final wanted = request.headers.value('range');
      ranges.add(wanted);
      final response = request.response..statusCode = status;
      var body = served;
      final range = wanted == null || !honoursRange
          ? null
          : parseByteRange(wanted, served.length);
      if (wanted != null && honoursRange && range == null) {
        response.statusCode = 416;
        await response.close();
        return;
      }
      if (range != null) {
        response.statusCode = 206;
        response.headers.set(
          'content-range',
          'bytes ${range.$1}-${range.$2}/${served.length}',
        );
        body = served.sublist(range.$1, range.$2 + 1);
      }
      if (sendsLength) response.contentLength = body.length;
      final cut = breakAfter;
      if (cut != null && cut < body.length) {
        response.add(body.sublist(0, cut));
        // Less than announced: the connection is dropped.
        await response.close().then((_) {}, onError: (_) {});
        return;
      }
      if (slow) {
        response.add(body.sublist(0, body.length ~/ 2));
        await response.flush();
        await Future<void>.delayed(const Duration(seconds: 1));
        body = body.sublist(body.length ~/ 2);
      }
      response.add(body);
      await response.close();
    }, onError: (_) {});
  });

  tearDown(() async {
    await host.close(force: true);
    folder.deleteSync(recursive: true);
  });

  Future<TransferOutcome> download({
    Uint8List? key,
    void Function(int, int)? onProgress,
  }) async {
    final transfer =
        await const IsolateVideoDownloader(
          stallLimit: Duration(seconds: 2),
        ).start(
          url: address,
          path: file.path,
          deviceKey: key ?? deviceKey,
          onProgress: onProgress ?? (_, _) {},
        );
    return transfer.outcome;
  }

  Future<Uint8List> play({String? range, int expect = 200}) async {
    final server = await SavedVideoServer.open(file, deviceKey);
    addTearDown(server.close);
    final client = HttpClient();
    final request = await client.getUrl(Uri.parse(server.url));
    if (range != null) request.headers.set('range', range);
    final response = await request.close();
    final bytes = BytesBuilder();
    await response.forEach(bytes.add);
    client.close();
    if (response.statusCode != expect) {
      fail('answered ${response.statusCode}, not $expect');
    }
    return bytes.takeBytes();
  }

  test('a saved lesson is unreadable on disk and plays whole', () async {
    final progress = <int>[];
    expect(
      await download(onProgress: (received, _) => progress.add(received)),
      TransferOutcome.complete,
    );
    expect(progress.last, video.length);
    expect(progress.length, lessThanOrEqualTo(101));

    final onDisk = file.readAsBytesSync();
    expect(onDisk.length, SavedVideoHeader.length + video.length);
    expect(String.fromCharCodes(onDisk), isNot(contains('ftyp')));

    expect(await play(), video);
  });

  test('the player can jump anywhere', () async {
    await download();
    expect(
      await play(range: 'bytes=70001-200002', expect: 206),
      video.sublist(70001, 200003),
    );
    expect(
      await play(range: 'bytes=-10', expect: 206),
      video.sublist(video.length - 10),
    );
    expect(await play(range: 'bytes=99999999-', expect: 416), isEmpty);
  });

  test('only the exact address is answered', () async {
    await download();
    final server = await SavedVideoServer.open(file, deviceKey);
    final client = HttpClient();
    addTearDown(() => client.close(force: true));
    final url = Uri.parse(server.url);
    final wrong = await (await client.getUrl(
      url.replace(path: '/7.mp4'),
    )).close();
    expect(wrong.statusCode, 404);
    await wrong.drain<void>();

    server.close();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(
      HttpClient().getUrl(url).then((r) => r.close()),
      throwsA(isA<SocketException>()),
    );
  });

  test('a broken download carries on where it stopped', () async {
    breakAfter = 100000;
    expect(await download(), TransferOutcome.offline);
    final held = file.lengthSync() - SavedVideoHeader.length;
    expect(held, greaterThan(0));
    final firstPart = file.readAsBytesSync();

    breakAfter = null;
    expect(await download(), TransferOutcome.complete);
    expect(ranges, [null, 'bytes=$held-']);
    expect(file.readAsBytesSync().sublist(0, firstPart.length), firstPart);
    expect(await play(), video);
  });

  test('a finished file is not asked for again', () async {
    await download();
    expect(await download(), TransferOutcome.complete);
    expect(ranges, hasLength(1));
  });

  test('a server without range support starts the file again', () async {
    breakAfter = 100000;
    await download();
    breakAfter = null;
    honoursRange = false;
    expect(await download(), TransferOutcome.complete);
    expect(await play(), video);
  });

  test('two different videos are never joined', () async {
    breakAfter = 100000;
    await download();
    breakAfter = null;
    served = Uint8List.fromList([...video, 1, 2, 3]);
    expect(await download(), TransferOutcome.complete);
    expect(await play(), served);
  });

  test('a file under a lost key is downloaded again', () async {
    await download(key: Uint8List(32));
    await expectLater(SavedVideoServer.open(file, deviceKey), throwsStateError);
    expect(await download(), TransferOutcome.complete);
    expect(await play(), video);
  });

  test('an error page is not saved as a lesson', () async {
    served = Uint8List.fromList('<html>Sorry</html>'.codeUnits);
    expect(await download(), TransferOutcome.notAVideo);
    expect(file.existsSync(), isFalse);
  });

  test('a host that gives no size is turned down', () async {
    sendsLength = false;
    expect(await download(), TransferOutcome.notAVideo);
  });

  test('an expired link is told apart from a lost connection', () async {
    status = 403;
    expect(await download(), TransferOutcome.refused);
    await host.close(force: true);
    expect(await download(), TransferOutcome.offline);
  });

  test('stopping keeps what was received', () async {
    slow = true;
    late final VideoTransfer transfer;
    transfer = await const IsolateVideoDownloader().start(
      url: address,
      path: file.path,
      deviceKey: deviceKey,
      onProgress: (_, _) => transfer.stop(),
    );
    expect(await transfer.outcome, TransferOutcome.stopped);
    final held = file.lengthSync() - SavedVideoHeader.length;
    expect(held, inExclusiveRange(0, served.length));
  });
}
