import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/Api_services/urls.dart';
import 'package:roboo/core/notification_services/fcm_token_sync.dart';
import 'package:roboo/core/session/session_store.dart';
import 'package:roboo/core/utils/cache_helper.dart';
import 'package:roboo/core/utils/services_locater.dart';
import 'package:roboo/features/app/cart/presentation/view-model/cart_cubit/cart_cubit.dart';
import 'package:roboo/features/app/notifications/presentation/view-model/notifications_badge_cubit/notifications_badge_cubit.dart';
import 'package:roboo/features/app/profile/data/repos/profile_repo.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_http.dart';
import '../helpers/fake_session.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeHttpAdapter adapter;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await CacheHelper.init();
    await getit.reset();
    setupLocatorServices();
    adapter = FakeHttpAdapter({
      Urls.authProfile: const FakeReply(200, {
        'success': true,
        'data': {
          'user': {'id': 1},
        },
      }),
    });
    getit<Dio>().httpClientAdapter = adapter;
  });
  tearDown(getit.reset);

  test('signing in or out drops the previous user\'s cart and badge', () async {
    final store = SessionStore(
      FakeTokenVault(),
      onUserChanged: resetUserScopedState,
    );
    await store.save(token: 'a', userJson: {'id': 1});

    final cart = getit<CartCubit>();
    final badge = getit<NotificationsBadgeCubit>()..setCount(5);
    await CacheHelper.setString(key: FcmTokenSync.syncedKey, value: 'push');

    // A new token for the same user keeps everything.
    await store.save(token: 'a2', userJson: {'id': 1});
    expect(getit<CartCubit>(), same(cart));

    await store.clear();
    expect(cart.isClosed, isTrue);
    expect(getit<CartCubit>(), isNot(same(cart)));
    expect(badge.isClosed, isTrue);
    expect(getit<NotificationsBadgeCubit>().state, 0);
    expect(CacheHelper.getData(key: FcmTokenSync.syncedKey), isNull);
  });

  test('a push token that changes mid-session reaches the server once', () async {
    // The bug: this looked for the session token in SharedPreferences, which is
    // empty since the token moved to secure storage, so nothing was ever sent.
    final store = SessionStore(FakeTokenVault());
    final sync = FcmTokenSync(getit<ProfileRepo>(), store);

    await sync.onTokenRefreshed('push-1');
    expect(adapter.requests, isEmpty, reason: 'signed out');

    await store.save(token: 'a', userJson: {'id': 1});
    await sync.syncIfNeeded();
    await sync.syncIfNeeded();
    expect(adapter.requests.single.data, {'fcm_token': 'push-1'});
  });
}
