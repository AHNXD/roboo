import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/Api_services/api_services.dart';
import 'package:roboo/core/Api_services/urls.dart';
import 'package:roboo/core/session/session_store.dart';
import 'package:roboo/features/shared/topics/data/repos/topics_repo_impl.dart';

import '../../../helpers/fake_http.dart';
import '../../../helpers/fake_session.dart';

const _ok = FakeReply(200, {
  'success': true,
  'data': [
    {'id': 1, 'name': 'Robotics', 'slug': 'robotics', 'color': '#DCB14C'},
  ],
});

void main() {
  late FakeHttpAdapter adapter;

  TopicsRepoImpl repo({Duration cacheFor = const Duration(minutes: 10)}) {
    adapter = FakeHttpAdapter({Urls.topics: _ok});
    final dio = Dio()..httpClientAdapter = adapter;
    return TopicsRepoImpl(
      ApiServices(dio, SessionStore(FakeTokenVault()), logRequests: false),
      cacheFor: cacheFor,
    );
  }

  test('callers at the same time and later ones share one request', () async {
    final topics = repo();
    await Future.wait([topics.getTopics(), topics.getTopics()]);
    final result = await topics.getTopics();

    expect(adapter.requests, hasLength(1));
    expect(result.getOrElse(() => const []).single.slug, 'robotics');
  });

  test('a refresh and an expired copy both ask the server again', () async {
    final topics = repo();
    await topics.getTopics();
    await topics.getTopics(refresh: true);
    expect(adapter.requests, hasLength(2));

    final expired = repo(cacheFor: Duration.zero);
    await expired.getTopics();
    await expired.getTopics();
    expect(adapter.requests, hasLength(2));
  });

  test('a failure is not remembered', () async {
    final topics = repo();
    adapter.routes[Urls.topics] = const FakeReply(500, {'success': false});
    expect((await topics.getTopics()).isLeft(), isTrue);

    adapter.routes[Urls.topics] = _ok;
    expect((await topics.getTopics()).isRight(), isTrue);
  });
}
