import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../utils/cache_helper.dart';

/// Where the install id comes from. Swapped for a fake in tests.
abstract interface class DeviceIdSource {
  /// The id, or null when this source cannot provide one.
  Future<String?> read();
}

/// The id sent as `X-Device-Id` on every request.
///
/// The API binds an account to the first phone that signs in with an id, so
/// the id must stay the same across a reinstall, or the student would be
/// locked out of their own account after reinstalling:
///
/// - Android: `ANDROID_ID`, read through the `roboo/device` channel in
///   `MainActivity.kt`.
/// - iOS: a UUID created once and kept in the Keychain, which iOS keeps after
///   an uninstall.
///
/// If neither is available a random id is kept in SharedPreferences, so the
/// app still sends a stable id for as long as it stays installed.
class DeviceIdentity {
  DeviceIdentity({DeviceIdSource? source})
    : _source = source ?? PlatformDeviceIdSource();

  final DeviceIdSource _source;

  static const String fallbackKey = 'install_device_id';

  String? _current;

  /// Null until [load] has finished.
  String? get current => _current;

  /// Reads the id once; later calls return the cached value.
  Future<String> load() async {
    final cached = _current;
    if (cached != null) return cached;

    String? id;
    try {
      id = await _source.read();
    } catch (_) {
      id = null;
    }
    if (id == null || id.trim().isEmpty) {
      id = await _fallbackId();
    }
    return _current = id.trim();
  }

  static Future<String> _fallbackId() async {
    final stored = CacheHelper.getData(key: fallbackKey)?.toString();
    if (stored != null && stored.isNotEmpty) return stored;

    final id = newUuid();
    await CacheHelper.setString(key: fallbackKey, value: id);
    return id;
  }

  /// A random (version 4) UUID.
  static String newUuid([Random? random]) {
    final rng = random ?? Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }
}

/// The real source: ANDROID_ID on Android, a Keychain UUID on iOS.
class PlatformDeviceIdSource implements DeviceIdSource {
  PlatformDeviceIdSource({
    MethodChannel channel = const MethodChannel('roboo/device'),
    FlutterSecureStorage storage = const FlutterSecureStorage(),
  }) : _channel = channel,
       _storage = storage;

  final MethodChannel _channel;
  final FlutterSecureStorage _storage;

  /// Deliberately not the session token's key: `MigratingTokenVault` wipes the
  /// token on a fresh install, and this value must outlive one.
  static const String keychainKey = 'roboo_install_device_id';

  // Readable after the first unlock, so a request made from the background
  // still carries the id; never synced to another device by iCloud.
  static const IOSOptions _iosOptions = IOSOptions(
    accessibility: KeychainAccessibility.first_unlock_this_device,
  );

  @override
  Future<String?> read() async {
    if (kIsWeb) return null;
    if (Platform.isAndroid) {
      return _channel.invokeMethod<String>('androidId');
    }
    if (Platform.isIOS) {
      final stored = await _storage.read(
        key: keychainKey,
        iOptions: _iosOptions,
      );
      if (stored != null && stored.isNotEmpty) return stored;

      final id = DeviceIdentity.newUuid();
      await _storage.write(key: keychainKey, value: id, iOptions: _iosOptions);
      return id;
    }
    return null;
  }
}
