import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/Api_services/api_services.dart';
import 'package:roboo/core/Api_services/urls.dart';
import 'package:roboo/core/errors/failuer.dart';
import 'package:roboo/core/session/session_store.dart';
import 'package:roboo/core/utils/cache_helper.dart';
import 'package:roboo/features/auth/data/repos/device_change_repo/device_change_repo_impl.dart';
import 'package:roboo/features/auth/data/repos/reset_password_repo/reset_password_repo_iplm.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_http.dart';
import '../../helpers/fake_session.dart';

void main() {
  late FakeTokenVault vault;
  late SessionStore session;
  late FakeHttpAdapter adapter;

  ApiServices apiWith(Map<String, FakeReply> routes) {
    adapter = FakeHttpAdapter(routes);
    return ApiServices(
      Dio()..httpClientAdapter = adapter,
      session,
      logRequests: false,
    );
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await CacheHelper.init();
    vault = FakeTokenVault();
    session = SessionStore(vault);
    await session.load();
  });

  group('DeviceChangeRepo', () {
    test('requestCode returns the challenge', () async {
      final repo = DeviceChangeRepoImpl(
        apiWith({
          Urls.authDeviceChangeRequest: const FakeReply(200, {
            'success': true,
            'message': 'auth.code_sent_successfully',
            'data': {'challenge': 'ch-1'},
          }),
        }),
        session,
      );

      final result = await repo.requestCode(email: 'a@b.c', password: 'pw');

      expect(result.getOrElse(() => ''), 'ch-1');
      expect(adapter.requests.single.data, {
        'email': 'a@b.c',
        'password': 'pw',
      });
    });

    test(
      'a wrong password is an UnauthorizedFailure, not a sign-out',
      () async {
        final repo = DeviceChangeRepoImpl(
          apiWith({
            Urls.authDeviceChangeRequest: const FakeReply(401, {
              'success': false,
              'message': 'auth.invalid_credentials',
            }),
          }),
          session,
        );

        final result = await repo.requestCode(email: 'a@b.c', password: 'x');

        final failure = result.fold((f) => f, (_) => null);
        expect(failure, isA<UnauthorizedFailure>());
        expect(failure!.message, 'auth.invalid_credentials');
      },
    );

    test('the 30-day limit keeps the server key', () async {
      final repo = DeviceChangeRepoImpl(
        apiWith({
          Urls.authDeviceChangeRequest: const FakeReply(403, {
            'success': false,
            'message': 'auth.device_change_limit',
          }),
        }),
        session,
      );

      final result = await repo.requestCode(email: 'a@b.c', password: 'pw');

      expect(
        result.fold((f) => f.message, (_) => null),
        'auth.device_change_limit',
      );
    });

    test('confirm signs in on this phone', () async {
      final repo = DeviceChangeRepoImpl(
        apiWith({
          Urls.authDeviceChange: const FakeReply(200, {
            'success': true,
            'message': 'auth.login_success',
            'data': {
              'token': 'moved-token',
              'user': {'id': 7, 'email': 'a@b.c'},
            },
          }),
        }),
        session,
      );

      final result = await repo.confirm(challenge: 'ch-1', code: '123456');

      expect(result.isRight(), isTrue);
      expect(vault.stored, 'moved-token');
      expect(adapter.requests.single.data, {
        'challenge': 'ch-1',
        'code': '123456',
      });
    });
  });

  group('reset password on a phone the account is not bound to', () {
    test('is a DeviceMismatchFailure and stores no session', () async {
      final repo = ResetPasswordRepoImpl(
        apiWith({
          Urls.authResetPassword: const FakeReply(200, {
            'success': true,
            'message': 'auth.password_reset_successfully',
            'data': {'device_blocked': 'auth.device_mismatch'},
          }),
        }),
        session,
      );

      final result = await repo.resetPassword(
        email: 'a@b.c',
        code: '123456',
        password: 'newpass12',
        passwordConfirmation: 'newpass12',
      );

      final failure = result.fold((f) => f, (_) => null);
      expect(failure, isA<DeviceMismatchFailure>());
      expect(failure!.message, ResetPasswordRepoImpl.passwordChangedKey);
      expect(vault.stored, isNull);
    });
  });
}
