import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:roboo/core/widgets/exit_app_dialog.dart';
import 'package:roboo/features/app/quizes/presentation/view/widgets/quize_list_item_widget.dart';

import '../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<bool?> ask(WidgetTester tester, String tapLabel) async {
    bool? answer;
    await pumpLocalized(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () async {
            answer = await showConfirmDialog(
              context,
              title: 'Finish the quiz?',
              message: 'Your answers will be handed in.',
              confirmLabel: 'Finish',
              cancelLabel: 'Review answers',
            );
          },
          child: const Text('go'),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.text('Finish the quiz?'), findsOneWidget);
    await tester.tap(find.text(tapLabel));
    await tester.pumpAndSettle();
    return answer;
  }

  testWidgets('confirming resolves to true', (tester) async {
    expect(await ask(tester, 'Finish'), isTrue);
    expect(find.text('Finish the quiz?'), findsNothing);
  });

  testWidgets('cancelling resolves to false', (tester) async {
    expect(await ask(tester, 'Review answers'), isFalse);
  });

  testWidgets('a quiz row opens from a tap anywhere on it, not only on its '
      'text', (tester) async {
    var taps = 0;
    await pumpLocalized(
      tester,
      Center(
        child: SizedBox(
          width: 400,
          child: QuizListItem(title: 'Q', points: 3, onTap: () => taps++),
        ),
      ),
    );

    // The middle of the row is empty space between the title and the points.
    await tester.tap(find.byType(QuizListItem));
    expect(taps, 1);
  });
}
