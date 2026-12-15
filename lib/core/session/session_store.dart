import 'dart:convert';

import '../utils/cache_helper.dart';
import '../utils/constats.dart';
import 'token_vault.dart';

/// The single owner of the signed-in session: the bearer token, the cached
/// user JSON, and the global [isGuest] flag. Every sign-in path saves through
/// [save] and every sign-out path (logout, delete account, a rejected token)
/// goes through [clear], so the three can never disagree.
///
/// The token is read once at startup by [load] and then served from memory,
/// because request headers are built synchronously per call.
class SessionStore {
  SessionStore(this._vault);

  final TokenVault _vault;
  String? _token;

  static const String userKey = 'user';

  String? get token => _token;

  bool get hasSession => _token != null && _token!.isNotEmpty;

  Future<void> load() async {
    final stored = await _vault.read();
    _token = (stored == null || stored.isEmpty) ? null : stored;
    isGuest = !hasSession;
  }

  Future<void> save({
    required String token,
    required Map<String, dynamic> userJson,
  }) async {
    await _vault.write(token);
    _token = token;
    await CacheHelper.setString(key: userKey, value: jsonEncode(userJson));
    isGuest = false;
  }

  Future<void> clear() async {
    _token = null;
    isGuest = true;
    await _vault.delete();
    await CacheHelper.removeData(key: userKey);
  }
}
