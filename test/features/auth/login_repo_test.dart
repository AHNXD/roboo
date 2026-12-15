import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/Api_services/api_services.dart';
import 'package:roboo/core/Api_services/urls.dart';
import 'package:roboo/core/errors/failuer.dart';
import 'package:roboo/core/session/session_store.dart';
import 'package:roboo/core/utils/cache_helper.dart';
import 'package:roboo/features/auth/data/repos/login_repo/login_repo_ipml.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_http.dart';
import '../../helpers/fake_session.dart';

const _okLogin = FakeReply(200, {
  'success': true,
  'message': 'auth.logged_in',
  'data': {
    'token': 'new-token',
    'user': {'id': 1, 'email': 'a@b.c', 'email_verified_at': '2026-01-01'},
  },
});

void main() {
  late FakeTokenVault vault;
  late SessionStore session;

  LoginRepoIpml repoFor(FakeReply reply) {
    final dio = Dio()
      ..httpClientAdapter = FakeHttpAdapter({Urls.authLogin: reply});
    return LoginRepoIpml(
      ApiServices(dio, session, logRequests: false),
      session,
    );
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await CacheHelper.init();
    vault = FakeTokenVault();
    session = SessionStore(vault);
    await session.load();
  });

  test(
    'wrong password returns the server message and stores nothing',
    () async {
      final repo = repoFor(
        const FakeReply(401, {'success': false, 'message': 'auth.failed'}),
      );

      final result = await repo.login(email: 'a@b.c', password: 'wrong');

      final failure = result.fold((f) => f, (_) => null);
      expect(failure, isA<UnauthorizedFailure>());
      expect(failure!.message, 'auth.failed');
      expect(vault.stored, isNull);
    },
  );

  test('a successful login saves the session', () async {
    final result = await repoFor(_okLogin).login(email: 'a@b.c', password: 'p');

    expect(result.isRight(), isTrue);
    expect(vault.stored, 'new-token');
    expect(session.token, 'new-token');
  });

  test('a failure while saving the session is returned, not thrown', () async {
    vault.failWrites = true;

    final result = await repoFor(_okLogin).login(email: 'a@b.c', password: 'p');

    expect(result.isLeft(), isTrue);
    expect(session.hasSession, isFalse);
  });

  test('ApiServices sends the bearer token from the session', () async {
    await session.save(token: 'abc', userJson: const {});
    final adapter = FakeHttpAdapter({Urls.cart: const FakeReply(200, {})});
    final dio = Dio()..httpClientAdapter = adapter;

    await ApiServices(
      dio,
      session,
      logRequests: false,
    ).get(endPoint: Urls.cart);

    expect(adapter.requests.single.headers['Authorization'], 'Bearer abc');
  });

  test('no request logger is installed when logging is off', () {
    final dio = Dio();
    ApiServices(dio, session, logRequests: false);
    expect(
      dio.interceptors.where(
        (i) => i.runtimeType.toString() == 'PrettyDioLogger',
      ),
      isEmpty,
    );
  });

  test('default API base URL is unchanged production HTTPS', () {
    expect(Urls.baseUrl, 'https://api.robooq.com/api/');
  });
}
