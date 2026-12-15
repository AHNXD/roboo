import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/utils/colors.dart';
import 'package:roboo/core/widgets/skewed_icon_widget.dart';

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    home: Scaffold(body: Center(child: child)),
  ),
);

BoxDecoration _decoration(WidgetTester tester) =>
    tester.widget<Container>(find.byType(Container)).decoration!
        as BoxDecoration;

void main() {
  testWidgets('defaults: play icon, size 32, secondary brand colour', (
    tester,
  ) async {
    await _pump(tester, const SkewedIcon());

    final icon = tester.widget<Icon>(find.byType(Icon));
    expect(icon.icon, Icons.play_arrow_rounded);
    expect(icon.size, 32);
    expect(_decoration(tester).color, AppColors.primaryTwoColors);
  });

  testWidgets('quiz configuration: custom icon, colour and size', (
    tester,
  ) async {
    await _pump(
      tester,
      const SkewedIcon(
        icon: Icons.description_outlined,
        color: AppColors.primaryColors,
        iconSize: 30,
      ),
    );

    final icon = tester.widget<Icon>(find.byType(Icon));
    expect(icon.icon, Icons.description_outlined);
    expect(icon.size, 30);
    expect(_decoration(tester).color, AppColors.primaryColors);
  });
}
