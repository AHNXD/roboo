import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/Api_services/auth_interceptor.dart';
import 'package:roboo/core/Api_services/urls.dart';

import '../helpers/fake_http.dart';

void main() {
  late FakeHttpAdapter adapter;
  late Dio dio;
  late int bounces;
  late int clears;
  late String? token;

  setUp(() {
    bounces = 0;
    clears = 0;
    token = 't1';
    adapter = FakeHttpAdapter({
      Urls.authLogin: const FakeReply(401, {
        'success': false,
        'message': 'auth.failed',
      }),
      Urls.authMe: const FakeReply(401, {'success': false, 'message': 'x'}),
      Urls.cart: const FakeReply(401, {'success': false, 'message': 'x'}),
      Urls.orders: const FakeReply(403, {'success': false, 'message': 'no'}),
    });
    dio = Dio(BaseOptions(baseUrl: Urls.baseUrl))
      ..httpClientAdapter = adapter
      ..interceptors.add(
        AuthInterceptor(
          onUnauthorized: () => bounces++,
          clearSession: () async {
            token = null;
            clears++;
          },
          currentToken: () => token,
        ),
      );
  });

  test('a wrong password on login is an error, not a session bounce', () async {
    final call = dio.post(
      Urls.authLogin,
      data: {'email': 'a', 'password': 'b'},
    );

    await expectLater(
      call,
      throwsA(
        isA<DioException>().having(
          (e) => e.response?.data['message'],
          'message',
          'auth.failed',
        ),
      ),
    );
    expect(bounces, 0);
    expect(clears, 0);
  });

  test('the startup token check handles its own 401', () async {
    await expectLater(dio.get(Urls.authMe), throwsA(isA<DioException>()));
    expect(bounces, 0);
  });

  test(
    'a 401 on a protected request clears the session and bounces once',
    () async {
      final response = await dio.get(Urls.cart);

      expect(response.statusCode, 401);
      expect(response.data['success'], false);
      expect(clears, 1);
      expect(bounces, 1);
    },
  );

  Options bearer(String value) =>
      Options(headers: {'Authorization': 'Bearer $value'});

  test('several requests rejected together bounce to login once', () async {
    await Future.wait([
      for (var i = 0; i < 4; i++) dio.get(Urls.cart, options: bearer('t1')),
    ]);

    expect(clears, 1);
    expect(bounces, 1);
  });

  test('a late 401 for an old token leaves the new session alone', () async {
    token = 't2';
    await dio.get(Urls.cart, options: bearer('t1'));

    expect(token, 't2');
    expect(bounces, 0);
  });

  test('a 403 never ends the session', () async {
    await expectLater(dio.get(Urls.orders), throwsA(isA<DioException>()));
    expect(bounces, 0);
    expect(clears, 0);
  });

  test('credential endpoint matching ignores the base path and query', () {
    expect(AuthInterceptor.isCredentialEndpoint('auth/login'), isTrue);
    expect(AuthInterceptor.isCredentialEndpoint('/api/auth/login'), isTrue);
    expect(AuthInterceptor.isCredentialEndpoint('auth/login?x=1'), isTrue);
    expect(AuthInterceptor.isCredentialEndpoint('auth/logout'), isFalse);
    expect(AuthInterceptor.isCredentialEndpoint('cart'), isFalse);
  });
}
