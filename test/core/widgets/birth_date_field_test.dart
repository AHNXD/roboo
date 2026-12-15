import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/widgets/birth_date_field.dart';

import '../../helpers/localized_app.dart';

void main() {
  late TextEditingController controller;
  late GlobalKey<FormState> formKey;

  setUp(() {
    controller = TextEditingController();
    formKey = GlobalKey<FormState>();
  });
  tearDown(() => controller.dispose());

  Widget field({bool enabled = true}) => Form(
    key: formKey,
    child: BirthDateField(controller: controller, enabled: enabled),
  );

  testWidgets('can be typed directly in Arabic with digits only', (
    tester,
  ) async {
    await pumpLocalized(tester, field(), locale: const Locale('ar'));

    await tester.enterText(find.byType(TextFormField), '15032010');
    expect(controller.text, '15/03/2010');
    expect(formKey.currentState!.validate(), isTrue);
  });

  testWidgets('shows an error for empty and impossible dates', (tester) async {
    await pumpLocalized(tester, field());

    expect(formKey.currentState!.validate(), isFalse);
    await tester.pump();
    expect(find.text('This field is required'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), '31022010');
    expect(formKey.currentState!.validate(), isFalse);
    await tester.pump();
    expect(
      find.text('Enter a valid birth date, e.g. 15/03/2010'),
      findsOneWidget,
    );
  });

  testWidgets('the calendar icon opens the picker on the typed date', (
    tester,
  ) async {
    await pumpLocalized(tester, field());
    await tester.enterText(find.byType(TextFormField), '15032010');

    await tester.tap(find.byIcon(Icons.calendar_today_outlined));
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);

    await tester.tap(find.text('20'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(controller.text, '20/03/2010');
  });

  testWidgets('does nothing while disabled', (tester) async {
    await pumpLocalized(tester, field(enabled: false));
    await tester.tap(find.byIcon(Icons.calendar_today_outlined));
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsNothing);
  });
}
