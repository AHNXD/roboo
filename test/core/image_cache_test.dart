import 'dart:convert';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/utils/image_cache.dart';
import 'package:roboo/core/widgets/cached_image.dart';

const _thumbnail = 'https://vz-1.b-cdn.net/video/thumbnail_d47e22b9.jpg';
const _first = '$_thumbnail?token=HS256-one&expires=1798799120';
const _second = '$_thumbnail?token=HS256-two&expires=1798806320';

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

class _Response implements FileServiceResponse {
  @override
  Stream<List<int>> get content => Stream.value(_png);
  @override
  int get contentLength => _png.length;
  @override
  int get statusCode => 200;
  @override
  DateTime get validTill => DateTime.now().add(const Duration(days: 7));
  @override
  String? get eTag => null;
  @override
  String get fileExtension => '.png';
}

class _Server extends FileService {
  final asked = <String>[];

  @override
  Future<FileServiceResponse> get(
    String url, {
    Map<String, String>? headers,
  }) async {
    asked.add(url);
    return _Response();
  }
}

void main() {
  group('imageCacheKey', () {
    test('a link that is only signed again is the same picture', () {
      expect(imageCacheKey(_first), _thumbnail);
      expect(imageCacheKey(_second), _thumbnail);
    });

    test('a Laravel temporary link loses its signature', () {
      expect(
        imageCacheKey('https://a.com/media/7?expires=1&signature=abc'),
        'https://a.com/media/7',
      );
    });

    test('what chooses the picture stays', () {
      expect(
        imageCacheKey('https://a.com/image?id=7&token=x&w=200'),
        'https://a.com/image?id=7&w=200',
      );
      expect(imageCacheKey('https://a.com/a.png'), 'https://a.com/a.png');
      expect(imageCacheKey(''), '');
    });
  });

  testWidgets('a picture is downloaded once, though its link was renewed and '
      'Android emptied the cache folder', (tester) async {
    final folder = Directory.systemTemp.createTempSync();
    addTearDown(() => folder.deleteSync(recursive: true));
    final cache = Directory('${folder.path}/cache')..createSync();
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => call.method == 'getApplicationSupportDirectory'
          ? '${folder.path}/files'
          : cache.path,
    );
    final server = _Server();

    Future<void> open(String url) async {
      // A new manager and an empty memory: the app was closed in between.
      imageCache.clear();
      imageCache.clearLiveImages();
      CachedNetworkImageProvider.defaultCacheManager = CacheManager(
        Config(
          'test',
          repo: JsonCacheInfoRepository.withFile(
            File('${folder.path}/index.json'),
          ),
          fileSystem: KeptPictures(),
          fileService: server,
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: CachedImage(url: url, width: 65, height: 65),
        ),
      );
      bool shown() => tester
          .widgetList<RawImage>(find.byType(RawImage))
          .any((image) => image.image != null);
      for (var i = 0; i < 200 && !shown(); i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 10));
      }
      expect(shown(), isTrue, reason: 'the picture is on screen');
      // The index is written a little after the picture.
      await tester.pump(const Duration(seconds: 15));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
    }

    await open(_first);
    cache.deleteSync(recursive: true);
    await open(_second);
    expect(server.asked, [_first]);
  });

  test('every picture from the internet goes through CachedImage', () {
    final strays = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            !file.path.endsWith('core/widgets/cached_image.dart') &&
            RegExp(
              r'CachedNetworkImage\(|Image\.network\(|NetworkImage\(',
            ).hasMatch(file.readAsStringSync()))
          file.path,
    ];
    expect(strays, isEmpty);
  });
}
