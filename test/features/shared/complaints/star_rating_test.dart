import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/features/shared/complaints/presentation/view/widgets/star_rating_widget.dart';

import '../../../helpers/localized_app.dart';

void main() {
  late int rating;

  Widget subject({bool enabled = true}) => Center(
    child: StatefulBuilder(
      builder: (context, setState) => StarRating(
        rating: rating,
        onChanged: enabled ? (value) => setState(() => rating = value) : null,
      ),
    ),
  );

  setUp(() => rating = 4);

  Offset star(WidgetTester tester, int value) =>
      tester.getCenter(find.byKey(ValueKey('star_$value')));

  for (final language in ['en', 'ar']) {
    testWidgets('tapping a star picks it ($language)', (tester) async {
      await pumpLocalized(tester, subject(), locale: Locale(language));
      for (final value in [1, 3, 5, 2]) {
        await tester.tapAt(star(tester, value));
        await tester.pumpAndSettle();
        expect(rating, value);
      }
    });

    testWidgets('sliding across the stars follows the finger ($language)', (
      tester,
    ) async {
      await pumpLocalized(tester, subject(), locale: Locale(language));
      final gesture = await tester.startGesture(star(tester, 1));
      await gesture.moveTo(star(tester, 3));
      await gesture.moveTo(star(tester, 5));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(rating, 5);
    });
  }

  testWidgets('the word under the stars follows the rating', (tester) async {
    await pumpLocalized(tester, subject());
    expect(find.text('Good'), findsOneWidget);
    await tester.tapAt(star(tester, 5));
    await tester.pumpAndSettle();
    expect(find.text('Excellent!'), findsOneWidget);
    expect(find.text('Good'), findsNothing);
  });

  testWidgets('ignores touches while disabled', (tester) async {
    await pumpLocalized(tester, subject(enabled: false));
    await tester.tapAt(star(tester, 1));
    await tester.pumpAndSettle();
    expect(rating, 4);
  });

  testWidgets('fits a narrow phone', (tester) async {
    tester.view.physicalSize = const Size(300, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpLocalized(tester, subject());
    expect(tester.takeException(), isNull);
  });
}
