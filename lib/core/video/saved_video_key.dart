import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The key this phone encrypts saved lessons with. It is made here, kept in the
/// platform keystore and never sent anywhere, so a copied file plays nowhere.
class SavedVideoKey {
  SavedVideoKey([
    this._storage = const FlutterSecureStorage(
      iOptions: IOSOptions(
        accessibility: KeychainAccessibility.first_unlock_this_device,
      ),
    ),
  ]);

  static const _name = 'saved_video_key';

  final FlutterSecureStorage _storage;
  Future<Uint8List>? _key;

  /// One shared future: two callers at once must not make two keys.
  ///
  /// A storage that fails to answer throws and is asked again next time. Only
  /// one that answers "nothing there" gets a new key; files under a lost key
  /// name another one in their header and are downloaded again.
  Future<Uint8List> load() => _key ??= _load().onError((error, stack) {
    _key = null;
    Error.throwWithStackTrace(error!, stack);
  });

  Future<Uint8List> _load() async {
    final stored = await _storage.read(key: _name);
    if (stored != null) {
      try {
        final key = base64Decode(stored);
        if (key.length == 32) return key;
      } on FormatException {
        // Damaged: replaced below.
      }
    }
    final random = Random.secure();
    final key = Uint8List.fromList(
      List.generate(32, (_) => random.nextInt(256)),
    );
    await _storage.write(key: _name, value: base64Encode(key));
    return key;
  }
}
