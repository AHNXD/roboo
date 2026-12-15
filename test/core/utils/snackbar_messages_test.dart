import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/utils/colors.dart';
import 'package:roboo/core/utils/functions.dart';

Future<SnackBar> _show(
  WidgetTester tester,
  void Function(BuildContext context) show,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => show(context),
            child: const Text('go'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('go'));
  await tester.pump();
  return tester.widget<SnackBar>(find.byType(SnackBar));
}

void main() {
  testWidgets('showErrorMessage uses the error tone', (tester) async {
    final bar = await _show(tester, (c) => showErrorMessage(c, 'failed'));
    expect(bar.backgroundColor, AppColors.error);
    expect(find.text('failed'), findsOneWidget);
  });

  testWidgets('showSuccessMessage uses the success tone', (tester) async {
    final bar = await _show(tester, (c) => showSuccessMessage(c, 'saved'));
    expect(bar.backgroundColor, AppColors.success);
    expect(bar.behavior, SnackBarBehavior.floating);
    expect(find.text('saved'), findsOneWidget);
  });
}
