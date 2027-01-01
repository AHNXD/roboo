import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../features/auth/data/models/login_response_model.dart';
import '../session/session_store.dart';
import '../utils/cache_helper.dart';

/// Where a signed-out start goes before the welcome (onboarding) screen.
enum FirstRunStep { chooseLanguage, intro, done }

/// What the splash screen needs to know about this start of the app.
class AppStart {
  AppStart._();

  static const MethodChannel _channel = MethodChannel('roboo/device');

  /// Set once the student has picked the app's language on the first start.
  static const String languageChosenKey = 'first_run_language_chosen';

  /// Set once the introduction pages were shown (finished or skipped).
  static const String introSeenKey = 'first_run_intro_seen';

  /// True when Android killed the app in the background and the user is now
  /// returning to it. The splash animation is skipped then: the user did not
  /// start the app, they came back to it.
  ///
  /// Android only (`MainActivity.kt`); false everywhere else and on any error.
  static Future<bool> wasRestored() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      return await _channel.invokeMethod<bool>('wasRestored') ?? false;
    } catch (_) {
      return false;
    }
  }

  static bool get languageChosen => _flag(languageChosenKey);

  static bool get introSeen => _flag(introSeenKey);

  static Future<void> markLanguageChosen() =>
      CacheHelper.setBool(key: languageChosenKey, value: true);

  static Future<void> markIntroSeen() =>
      CacheHelper.setBool(key: introSeenKey, value: true);

  /// The language comes first, then the introduction pages, each only once.
  static FirstRunStep get nextStep {
    if (!languageChosen) return FirstRunStep.chooseLanguage;
    if (!introSeen) return FirstRunStep.intro;
    return FirstRunStep.done;
  }

  static bool _flag(String key) => CacheHelper.getData(key: key) == true;

  /// The signed-in user as last saved, or null. Used when the app is restored,
  /// to open the right screen without waiting for `auth/me`.
  static LoginUserModel? cachedUser() {
    final cached = CacheHelper.getData(key: SessionStore.userKey)?.toString();
    if (cached == null || cached.isEmpty) return null;
    try {
      final json = jsonDecode(cached);
      return json is Map<String, dynamic>
          ? LoginUserModel.fromJson(json)
          : null;
    } catch (_) {
      return null;
    }
  }
}
