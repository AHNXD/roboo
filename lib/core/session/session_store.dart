import 'dart:convert';
import 'dart:developer';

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

  /// A storage failure here (a broken keystore after a device restore, for
  /// example) means "signed out", never a crash before the first frame.
  Future<void> load() async {
    try {
      final stored = await _vault.read();
      _token = (stored == null || stored.isEmpty) ? null : stored;
    } catch (error) {
      log('Session storage unreadable; starting signed out: $error');
      _token = null;
    }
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

  /// The in-memory session ends first and unconditionally; a storage failure
  /// is logged, not thrown, because callers (the 401 interceptor) must always
  /// be able to finish signing the user out.
  Future<void> clear() async {
    _token = null;
    isGuest = true;
    // Two separate attempts: a keystore failure must not leave the cached
    // user profile behind.
    try {
      await _vault.delete();
    } catch (error) {
      log('Could not erase the stored token: $error');
    }
    try {
      await CacheHelper.removeData(key: userKey);
    } catch (error) {
      log('Could not erase the cached user: $error');
    }
  }
}
