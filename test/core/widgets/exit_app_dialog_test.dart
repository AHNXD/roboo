import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/widgets/exit_app_dialog.dart';

import '../../helpers/localized_app.dart';

void main() {
  Future<bool?> open(WidgetTester tester, String buttonText) async {
    bool? result;
    await pumpLocalized(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () async => result = await showExitAppDialog(context),
          child: const Text('open'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(buttonText));
    await tester.pumpAndSettle();
    return result;
  }

  testWidgets('"Exit" resolves to true', (tester) async {
    expect(await open(tester, 'Exit'), isTrue);
  });

  testWidgets('"Stay" resolves to false', (tester) async {
    expect(await open(tester, 'Stay'), isFalse);
  });
}
