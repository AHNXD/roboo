import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/session/session_store.dart';
import 'package:roboo/core/utils/cache_helper.dart';
import 'package:roboo/core/utils/constats.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_session.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await CacheHelper.init();
  });

  test('load restores a stored token and marks the user signed in', () async {
    final store = SessionStore(FakeTokenVault('t1'));
    await store.load();

    expect(store.token, 't1');
    expect(store.hasSession, isTrue);
    expect(isGuest, isFalse);
  });

  test('load with nothing stored is a guest session', () async {
    final store = SessionStore(FakeTokenVault(''));
    await store.load();

    expect(store.hasSession, isFalse);
    expect(isGuest, isTrue);
  });

  test('save persists token and user; clear removes both', () async {
    final vault = FakeTokenVault();
    final store = SessionStore(vault);

    await store.save(token: 't2', userJson: {'id': 7});
    expect(vault.stored, 't2');
    expect(CacheHelper.getData(key: SessionStore.userKey), '{"id":7}');
    expect(isGuest, isFalse);

    await store.clear();
    expect(vault.stored, isNull);
    expect(store.token, isNull);
    expect(CacheHelper.getData(key: SessionStore.userKey), isNull);
    expect(isGuest, isTrue);
  });

  test(
    'clear still drops the cached user when the token store fails',
    () async {
      final vault = FakeTokenVault();
      final store = SessionStore(vault);
      await store.save(token: 't3', userJson: {'id': 9});

      vault.failDeletes = true;
      await store.clear();

      expect(store.token, isNull);
      expect(isGuest, isTrue);
      expect(CacheHelper.getData(key: SessionStore.userKey), isNull);
    },
  );
}
