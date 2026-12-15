import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/utils/colors.dart';
import 'package:roboo/core/widgets/primary_button_loading.dart';

void main() {
  testWidgets('matches the filled PrimaryButton shape and shows a spinner', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: PrimaryButtonLoading())),
    );

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(tester.getSize(find.byType(PrimaryButtonLoading)).height, 40);

    final box = tester.widget<Container>(find.byType(Container).first);
    final decoration = box.decoration! as BoxDecoration;
    expect(decoration.color, AppColors.primaryColors);
    expect(decoration.borderRadius, BorderRadius.circular(16));
    expect(decoration.boxShadow!.single.color, AppColors.primaryTwoColors);
  });

  testWidgets('is not tappable', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: PrimaryButtonLoading())),
    );

    expect(find.byType(InkWell), findsNothing);
    expect(find.byType(GestureDetector), findsNothing);
  });
}
