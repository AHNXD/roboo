import '../utils/cache_helper.dart';

/// Where the bearer token is persisted. [SessionStore] is the only caller.
abstract interface class TokenVault {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> delete();
}

/// Keeps the token in SharedPreferences.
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
