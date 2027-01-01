import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/Api_services/api_services.dart';
import 'package:roboo/core/errors/failuer.dart';
import 'package:roboo/core/session/session_store.dart';
import 'package:roboo/core/utils/cache_helper.dart';
import 'package:roboo/features/app/course/data/models/lesson_model.dart';
import 'package:roboo/features/app/saved-lessons/data/repos/lesson_downloads_repo_impl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/fake_http.dart';
import '../../../helpers/fake_session.dart';

/// The contract in `docs/api/offline-lessons-backend.md`.
void main() {
  const path = 'lessons/172/download?quality=720p';

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await CacheHelper.init();
  });

  Future<Object> ask(FakeReply reply) async {
    final dio = Dio()..httpClientAdapter = FakeHttpAdapter({path: reply});
    final repo = LessonDownloadsRepoImpl(
      ApiServices(dio, SessionStore(FakeTokenVault()), logRequests: false),
    );
    final result = await repo.getLink(lessonId: 172, quality: '720p');
    return result.fold((failure) => failure, (link) => link);
  }

  test('reads the link and the date the copy may be played until', () async {
    final link =
        await ask(
              const FakeReply(200, {
                'success': true,
                'data': {
                  'url': 'https://cdn.example.com/play_720p.mp4?token=x',
                  'offline_until': '2027-02-01T00:00:00Z',
                },
              }),
            )
            as dynamic;
    expect(link.url, 'https://cdn.example.com/play_720p.mp4?token=x');
    expect(link.offlineUntil, DateTime.utc(2027, 2));
  });

  test('a link that is missing or not HTTPS is an error', () async {
    for (final url in [null, '', 'http://cdn.example.com/v.mp4']) {
      final result = await ask(
        FakeReply(200, {
          'success': true,
          'data': {'url': url},
        }),
      );
      expect(result, isA<ServerFailure>(), reason: '$url');
    }
  });

  test('"not allowed" and "gone" are told apart', () async {
    expect(
      await ask(
        const FakeReply(403, {
          'success': false,
          'message': 'lesson.download_not_allowed',
        }),
      ),
      isA<DownloadNotAllowedFailure>(),
    );
    expect(
      await ask(const FakeReply(404, {'success': false})),
      isA<NotFoundFailure>(),
    );
  });

  test('a lesson lists its qualities from the lowest, or none', () {
    final lesson = LessonModel.fromJson({
      'id': 172,
      'download_options': [
        {'quality': '1080p', 'size_bytes': 9000},
        {'quality': '240p', 'size_bytes': '1000'},
        {'quality': ''},
        'nonsense',
        {'quality': '720p'},
      ],
    });
    expect(
      [for (final o in lesson.downloadOptions) (o.quality, o.sizeBytes)],
      [('240p', 1000), ('720p', null), ('1080p', 9000)],
    );
    // Today's API sends nothing, and the lesson page then offers nothing.
    expect(LessonModel.fromJson({'id': 1}).downloadOptions, isEmpty);
  });

  test('the debug log never shows the link', () async {
    final printed = StringBuffer();
    await runZoned(
      () async {
        final dio = Dio()
          ..httpClientAdapter = FakeHttpAdapter({
            path: const FakeReply(200, {
              'success': true,
              'data': {'url': 'https://cdn.example.com/v.mp4?token=secret'},
            }),
            'faqs': const FakeReply(200, {'data': 'ordinary answer'}),
          });
        final api = ApiServices(
          dio,
          SessionStore(FakeTokenVault()),
          logRequests: true,
        );
        await LessonDownloadsRepoImpl(
          api,
        ).getLink(lessonId: 172, quality: '720p');
        await api.get(endPoint: 'faqs');
      },
      zoneSpecification: ZoneSpecification(
        print: (_, _, _, line) => printed.writeln(line),
      ),
    );
    expect('$printed', contains('ordinary answer'));
    expect('$printed', contains('lessons/172/download'));
    expect('$printed', isNot(contains('cdn.example.com')));
    expect('$printed', isNot(contains('secret')));
  });
}
