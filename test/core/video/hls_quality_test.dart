import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/video/hls_quality.dart';

import '../../helpers/fake_http.dart';

void main() {
  final master = Uri.parse(
    'https://api.example.com/api/stream/abc/playlist.m3u8?token=t&expires=1',
  );

  // The shape the live API sends: every quality signed on its own.
  const live =
      '#EXTM3U\n#EXT-X-VERSION:3\n\n'
      '#EXT-X-STREAM-INF:BANDWIDTH=640328,AVERAGE-BANDWIDTH=635697,CODECS="avc1.64001e,mp4a.40.2",RESOLUTION=642x360,CLOSED-CAPTIONS=NONE\n'
      'https://api.example.com/api/stream/abc/360p/video.m3u8?token=a&expires=1\n'
      '#EXT-X-STREAM-INF:BANDWIDTH=1694256,AVERAGE-BANDWIDTH=1665422,CODECS="avc1.640020,mp4a.40.2",RESOLUTION=1282x720,CLOSED-CAPTIONS=NONE\n'
      'https://api.example.com/api/stream/abc/720p/video.m3u8?token=b&expires=1\n'
      '#EXT-X-STREAM-INF:BANDWIDTH=351184,AVERAGE-BANDWIDTH=348907,CODECS="avc1.640015,mp4a.40.2",RESOLUTION=428x240,CLOSED-CAPTIONS=NONE\n'
      'https://api.example.com/api/stream/abc/240p/video.m3u8?token=c&expires=1\n';

  group('parseHlsMaster', () {
    test('reads each quality of a live playlist with its own signed link', () {
      final options = qualityOptions(parseHlsMaster(live, master));
      expect(options.map((v) => v.height), [240, 360, 720]);
      expect(options[1].bandwidth, 640328);
      expect(
        options[1].uri.toString(),
        'https://api.example.com/api/stream/abc/360p/video.m3u8?token=a&expires=1',
      );
    });

    test('resolves a relative line against the master', () {
      const body =
          '#EXTM3U\n#EXT-X-STREAM-INF:BANDWIDTH=1,RESOLUTION=640x360\n'
          '360p/video.m3u8\n';
      expect(
        parseHlsMaster(body, master).single.uri.toString(),
        'https://api.example.com/api/stream/abc/360p/video.m3u8',
      );
    });

    test('skips a variant without a resolution or with separate sound', () {
      const body =
          '#EXTM3U\n#EXT-X-STREAM-INF:BANDWIDTH=5\nlow.m3u8\n'
          '#EXT-X-STREAM-INF:BANDWIDTH=9,RESOLUTION=640x360,AUDIO="aud"\n'
          'silent.m3u8\n'
          '#EXT-X-STREAM-INF:BANDWIDTH=9,RESOLUTION=854x480\n480.m3u8\n';
      expect(parseHlsMaster(body, master).map((v) => v.height), [480]);
    });

    test('a media playlist lists nothing, and Windows line ends work', () {
      const media = '#EXTM3U\n#EXTINF:6.0,\nseg0.ts\n';
      expect(parseHlsMaster(media, master), isEmpty);
      expect(
        parseHlsMaster(live.replaceAll('\n', '\r\n'), master),
        hasLength(3),
      );
    });
  });

  test('one entry per height, the better bandwidth winning', () {
    final options = qualityOptions([
      HlsVariant(uri: Uri.parse('a'), height: 720, bandwidth: 20),
      HlsVariant(uri: Uri.parse('b'), height: 720, bandwidth: 28),
      HlsVariant(uri: Uri.parse('c'), height: 480, bandwidth: 14),
    ]);
    expect(options.map((v) => v.uri.toString()), ['c', 'b']);
  });

  test('pickQuality takes the best at or under the wanted height', () {
    final options = qualityOptions(parseHlsMaster(live, master));
    expect(pickQuality(options, 360)?.height, 360);
    expect(pickQuality(options, 600)?.height, 360);
    expect(pickQuality(options, 1080)?.height, 720);
    expect(pickQuality(options, 144)?.height, 240);
    expect(pickQuality(const [], 360), isNull);
  });

  test('isHlsUrl looks at the path, not the query', () {
    expect(isHlsUrl(master.toString()), isTrue);
    expect(isHlsUrl('https://x.com/storage/clip.mp4?from=a.m3u8'), isFalse);
    expect(isHlsUrl(''), isFalse);
  });

  test('speedLabel', () {
    expect([1.0, 1.5, 0.75, 2.0].map(speedLabel), [
      '1x',
      '1.5x',
      '0.75x',
      '2x',
    ]);
  });

  group('readHlsQualities', () {
    Dio dioAnswering(int status, Object body) => Dio()
      ..httpClientAdapter = FakeHttpAdapter({
        master.toString(): FakeReply(status, body),
      });

    test('reads the menu, lowest first', () async {
      final options = await readHlsQualities(
        master.toString(),
        dio: dioAnswering(200, live),
      );
      expect(options.map((v) => v.height), [240, 360, 720]);
    });

    test('an expired link is an empty menu, not an exception', () async {
      final options = await readHlsQualities(
        master.toString(),
        dio: dioAnswering(403, 'Forbidden'),
      );
      expect(options, isEmpty);
    });
  });
}
