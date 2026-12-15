import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/session/session_store.dart';
import 'package:roboo/core/session/token_vault.dart';
import 'package:roboo/core/utils/cache_helper.dart';
import 'package:roboo/core/utils/constats.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_session.dart';

class _BrokenVault implements TokenVault {
  @override
  Future<String?> read() => throw StateError('keystore unavailable');
  @override
  Future<void> write(String token) => throw StateError('keystore unavailable');
  @override
  Future<void> delete() => throw StateError('keystore unavailable');
}

class _DeleteFailsVault extends FakeTokenVault {
  _DeleteFailsVault(super.stored);

  @override
  Future<void> delete() => throw StateError('keystore unavailable');
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await CacheHelper.init();
  });

  group('MigratingTokenVault', () {
    test(
      'moves a token saved by an older version into secure storage',
      () async {
        final secure = FakeTokenVault();
        final legacy = FakeTokenVault('old-token');
        final vault = MigratingTokenVault(secure: secure, legacy: legacy);

        expect(await vault.read(), 'old-token');
        expect(secure.stored, 'old-token');
        expect(legacy.stored, isNull);
      },
    );

    test(
      'a fresh install drops a keychain token left by a previous install',
      () async {
        final secure = FakeTokenVault('from-before-uninstall');
        final vault = MigratingTokenVault(
          secure: secure,
          legacy: FakeTokenVault(),
        );

        expect(await vault.read(), isNull);
        expect(secure.stored, isNull);
      },
    );

    test(
      'the first-run step happens once; later reads use secure storage',
      () async {
        final secure = FakeTokenVault();
        final vault = MigratingTokenVault(
          secure: secure,
          legacy: FakeTokenVault(),
        );
        await vault.read();

        await vault.write('fresh');
        expect(await vault.read(), 'fresh');
      },
    );

    test('if moving the token fails, the old copy is kept', () async {
      final secure = FakeTokenVault()..failWrites = true;
      final legacy = FakeTokenVault('old-token');
      final vault = MigratingTokenVault(secure: secure, legacy: legacy);

      await expectLater(vault.read(), throwsStateError);
      expect(legacy.stored, 'old-token');
    });
  });

  group('SessionStore with broken storage', () {
    test('load starts signed out instead of crashing', () async {
      final store = SessionStore(_BrokenVault());
      await store.load();
      expect(store.hasSession, isFalse);
      expect(isGuest, isTrue);
    });

    test('clear ends the session even when erasing storage fails', () async {
      final store = SessionStore(_DeleteFailsVault('t'));
      await store.load();
      expect(store.hasSession, isTrue);

      await store.clear(); // must not throw
      expect(store.hasSession, isFalse);
      expect(isGuest, isTrue);
    });
  });
}
