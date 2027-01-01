import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:roboo/features/shared/first-run/presentation/view/intro_screen.dart';

import '../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  for (final (locale, first, last, next, start) in [
    ('en', 'Welcome to Roboo', 'Your school', 'Next', "Let's start"),
    ('ar', 'أهلاً بك في Roboo', 'مدرستك', 'التالي', 'لنبدأ'),
  ]) {
    testWidgets('pages through the introduction ($locale)', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.6;
      addTearDown(tester.view.reset);

      await pumpLocalized(tester, const IntroScreen(), locale: Locale(locale));
      expect(find.text(first), findsOneWidget);

      for (var i = 1; i < IntroScreen.pages.length; i++) {
        await tester.tap(find.text(next));
        await tester.pumpAndSettle();
      }
      expect(find.text(last), findsOneWidget);
      expect(find.text(start), findsOneWidget);
    });
  }
}
