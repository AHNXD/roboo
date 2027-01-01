import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/app_start/app_start.dart';
import 'package:roboo/core/session/session_store.dart';
import 'package:roboo/core/utils/cache_helper.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('first run', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await CacheHelper.init();
    });

    test('a fresh install asks for the language first', () {
      expect(AppStart.nextStep, FirstRunStep.chooseLanguage);
    });

    test('then shows the introduction, then never again', () async {
      await AppStart.markLanguageChosen();
      expect(AppStart.nextStep, FirstRunStep.intro);

      await AppStart.markIntroSeen();
      expect(AppStart.nextStep, FirstRunStep.done);
    });

    test('the cached user is read back, and junk reads as none', () async {
      expect(AppStart.cachedUser(), isNull);

      await CacheHelper.setString(
        key: SessionStore.userKey,
        value: '{"id": 5, "name": "Sam"}',
      );
      expect(AppStart.cachedUser()?.id, 5);

      await CacheHelper.setString(key: SessionStore.userKey, value: 'oops');
      expect(AppStart.cachedUser(), isNull);
    });

    test(
      'wasRestored is false off Android and when the channel fails',
      () async {
        expect(await AppStart.wasRestored(), isFalse);
      },
    );
  });

  test('push notification defaults sit under <application>, where Firebase '
      'reads them', () {
    // The bug: they were inside <activity>, so pushes that arrived with the app
    // in the background ignored them and showed a grey square in the status bar.
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync().replaceAll(RegExp(r'<!--[\s\S]*?-->'), '');
    final activity = RegExp(
      r'<activity\b[\s\S]*?</activity>',
    ).firstMatch(manifest)!.group(0)!;

    for (final name in [
      'com.google.firebase.messaging.default_notification_icon',
      'com.google.firebase.messaging.default_notification_color',
      'com.google.firebase.messaging.default_notification_channel_id',
    ]) {
      expect(manifest, contains(name));
      expect(activity, isNot(contains(name)), reason: name);
    }
    expect(manifest, contains('@drawable/ic_notification'));
    expect(
      File(
        'android/app/src/main/res/drawable-xxxhdpi/ic_notification.png',
      ).existsSync(),
      isTrue,
    );
  });
}
