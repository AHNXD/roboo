import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/utils/colors.dart';
import 'package:roboo/core/widgets/load_more_indicator.dart';

void main() {
  testWidgets('shows a brand-coloured spinner with the default padding', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: LoadMoreIndicator())),
    );

    final spinner = tester.widget<CircularProgressIndicator>(
      find.byType(CircularProgressIndicator),
    );
    expect(spinner.color, AppColors.primaryColors);
    final padding = tester.widget<Padding>(
      find.ancestor(of: find.byType(Center), matching: find.byType(Padding)),
    );
    expect(padding.padding, const EdgeInsets.symmetric(vertical: 16));
  });

  testWidgets('accepts a custom padding', (tester) async {
    const custom = EdgeInsets.only(bottom: 24);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: LoadMoreIndicator(padding: custom)),
      ),
    );

    final padding = tester.widget<Padding>(
      find.ancestor(of: find.byType(Center), matching: find.byType(Padding)),
    );
    expect(padding.padding, custom);
  });
}
