import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:roboo/core/locale/locale_cubit.dart';
import 'package:roboo/core/utils/cache_helper.dart';
import 'package:roboo/features/shared/first-run/presentation/view/choose_language_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  for (final (name, size) in [
    ('a small phone', const Size(360, 640)),
    ('a tall phone', const Size(412, 915)),
  ]) {
    testWidgets('"Continue" is on screen without scrolling on $name', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      await tester.runAsync(CacheHelper.init);
      tester.view.physicalSize = size * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      final cubit = LocaleCubit();
      addTearDown(cubit.close);
      await pumpLocalized(
        tester,
        BlocProvider.value(value: cubit, child: const ChooseLanguageScreen()),
      );

      // The bug: the button sat below the bottom edge, even on a Pixel 9 Pro.
      final button = tester.getRect(find.text('Continue'));
      expect(button.bottom, lessThanOrEqualTo(size.height));
      expect(tester.getRect(find.text('English')).bottom, lessThan(button.top));
    });
  }
}
