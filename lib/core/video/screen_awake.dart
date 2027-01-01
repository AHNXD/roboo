import 'dart:io';

import 'package:flutter/services.dart';

/// Keeps the screen on while a video plays. Android only: ExoPlayer drawing on
/// a texture does not do it, while AVPlayer on iOS does.
abstract final class ScreenAwake {
  /// Counterpart: `MainActivity.kt`.
  static const _channel = MethodChannel('roboo/screen');
  static bool _on = false;

  static Future<void> set(bool on) async {
    if (!Platform.isAndroid || on == _on) return;
    _on = on;
    try {
      await _channel.invokeMethod<void>('keepOn', on);
    } on PlatformException {
      // Not fatal: the screen follows the system timeout.
    } on MissingPluginException {
      // Tests, and hosts without the channel.
    }
  }
}
