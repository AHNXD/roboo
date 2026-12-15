import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/widgets/code_entry_dialog.dart';

import '../../helpers/localized_app.dart';

void main() {
  Future<void> openDialog(
    WidgetTester tester, {
    required ValueChanged<String> onConfirm,
    CodeEntrySecondaryAction? secondary,
  }) async {
    await pumpLocalized(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => CodeEntryDialog.show(
            context,
            title: 'Title',
            note: 'Note',
            onConfirm: onConfirm,
            secondaryAction: secondary,
          ),
          child: const Text('open'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('an empty code is rejected and the dialog stays open', (
    tester,
  ) async {
    final confirmed = <String>[];
    await openDialog(tester, onConfirm: confirmed.add);

    await tester.tap(find.text('Confirm'));
    await tester.pump();

    expect(confirmed, isEmpty);
    expect(find.text('Title'), findsOneWidget);
  });

  testWidgets('a code is trimmed, confirmed, and the dialog closes', (
    tester,
  ) async {
    final confirmed = <String>[];
    await openDialog(tester, onConfirm: confirmed.add);

    await tester.enterText(find.byType(TextField), '  ABC123 ');
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();

    expect(confirmed, ['ABC123']);
    expect(find.text('Title'), findsNothing);
  });

  testWidgets('without a secondary action there is a single button', (
    tester,
  ) async {
    await openDialog(tester, onConfirm: (_) {});
    expect(find.text('Where to buy code'), findsNothing);
    expect(find.text('Confirm'), findsOneWidget);
  });

  testWidgets('the secondary action runs after the dialog closes', (
    tester,
  ) async {
    var pressed = 0;
    await openDialog(
      tester,
      onConfirm: (_) {},
      secondary: CodeEntrySecondaryAction(
        label: 'Elsewhere',
        icon: Icons.place,
        onPressed: (_) => pressed++,
      ),
    );

    await tester.tap(find.text('Elsewhere'));
    await tester.pumpAndSettle();

    expect(pressed, 1);
    expect(find.text('Title'), findsNothing);
  });
}
