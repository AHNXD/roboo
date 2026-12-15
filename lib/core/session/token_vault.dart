import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../utils/cache_helper.dart';

/// Where the bearer token is persisted. [SessionStore] is the only caller.
abstract interface class TokenVault {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> delete();
}

/// The token in the platform keystore (Android) / keychain (iOS).
class SecureTokenVault implements TokenVault {
  const SecureTokenVault([this._storage = const FlutterSecureStorage()]);

  final FlutterSecureStorage _storage;

  static const String key = 'session_token';

  @override
  Future<String?> read() => _storage.read(key: key);

  @override
  Future<void> write(String token) => _storage.write(key: key, value: token);

  @override
  Future<void> delete() => _storage.delete(key: key);
}

/// Where app versions before the takeover kept the token, in plain
/// SharedPreferences. Only read once, by [MigratingTokenVault].
class PrefsTokenVault implements TokenVault {
  const PrefsTokenVault();

  static const String key = 'token';

  @override
  Future<String?> read() async => CacheHelper.getData(key: key)?.toString();

  @override
  Future<void> write(String token) =>
      CacheHelper.setString(key: key, value: token);

  @override
  Future<void> delete() => CacheHelper.removeData(key: key);
}

/// [secure] storage, plus a one-time first-run step:
///
/// - a token left in [legacy] by an older app version is moved into [secure]
///   (written first, then removed, so a failure never loses the session);
/// - otherwise [secure] is emptied, because iOS keeps keychain items across an
///   uninstall and a fresh install must not inherit the previous session.
///
/// The step is recorded in SharedPreferences, which an uninstall does clear.
class MigratingTokenVault implements TokenVault {
  MigratingTokenVault({required TokenVault secure, required TokenVault legacy})
    : _secure = secure,
      _legacy = legacy;

  final TokenVault _secure;
  final TokenVault _legacy;

  static const String readyKey = 'secure_token_vault_ready';

  @override
  Future<String?> read() async {
    if (CacheHelper.getData(key: readyKey) != true) {
      final legacyToken = await _legacy.read();
      if (legacyToken != null && legacyToken.isNotEmpty) {
        await _secure.write(legacyToken);
      } else {
        await _secure.delete();
      }
      await _legacy.delete();
      await CacheHelper.setBool(key: readyKey, value: true);
    }
    return _secure.read();
  }

  @override
  Future<void> write(String token) => _secure.write(token);

  @override
  Future<void> delete() => _secure.delete();
}
