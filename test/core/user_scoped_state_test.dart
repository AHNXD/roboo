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
import 'package:roboo/features/app/quizes/data/local/quiz_attempt_store.dart';
import 'package:roboo/features/app/roboo-ai/presentation/view-model/assistant_cubit/assistant_cubit.dart';
import 'package:roboo/features/app/saved-lessons/presentation/view-model/saved_lessons_cubit/saved_lessons_cubit.dart';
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
    final saved = getit<SavedLessonsCubit>();
    final assistant = getit<AssistantCubit>();
    final badge = getit<NotificationsBadgeCubit>()..setCount(5);
    await CacheHelper.setString(key: FcmTokenSync.syncedKey, value: 'push');
    await getit<QuizAttemptStore>().save(
      7,
      QuizAttempt(startedAt: DateTime(2027)),
    );

    // A new token for the same user keeps everything.
    await store.save(token: 'a2', userJson: {'id': 1});
    expect(getit<CartCubit>(), same(cart));

    await store.clear();
    expect(cart.isClosed, isTrue);
    expect(getit<CartCubit>(), isNot(same(cart)));
    expect(badge.isClosed, isTrue);
    // Its downloads stop with it.
    expect(saved.isClosed, isTrue);
    expect(assistant.isClosed, isTrue, reason: 'a private conversation');
    expect(getit<NotificationsBadgeCubit>().state, 0);
    expect(CacheHelper.getData(key: FcmTokenSync.syncedKey), isNull);
    // A quiz started by the previous user is not carried over.
    await pumpEventQueue();
    expect(getit<QuizAttemptStore>().load(7), isNull);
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
