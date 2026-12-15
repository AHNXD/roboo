import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/utils/price.dart';
import 'package:roboo/core/widgets/bottom_bar_price.dart';

import '../../helpers/localized_app.dart';

void main() {
  for (final (language, currency) in [('ar', 'ل.س'), ('en', 'S.P')]) {
    testWidgets('prices carry the Syrian pound in $language', (tester) async {
      late BuildContext context;
      await pumpLocalized(
        tester,
        Builder(
          builder: (c) {
            context = c;
            return const SizedBox();
          },
        ),
        locale: Locale(language),
      );

      String price(Object? value) =>
          formatPrice(context, value).replaceAll('\u00A0', ' ');

      expect(price('85.00'), '85 $currency');
      expect(price('6.50'), '6.50 $currency');
      expect(price('1250000.00'), '1,250,000 $currency');
      expect(price(1500.0), '1,500 $currency');
      expect(price(0), '0 $currency');
      expect(price(''), '');
      expect(price(null), '');
    });
  }

  testWidgets('a long price leaves room for the button beside it', (
    tester,
  ) async {
    await pumpLocalized(
      tester,
      const Row(
        children: [
          Expanded(child: SizedBox(key: Key('button'), height: 40)),
          BottomBarPrice(price: '1,250,000,000 S.P'),
        ],
      ),
    );
    expect(tester.takeException(), isNull);
    final screen = tester.getSize(find.byType(Scaffold)).width;
    expect(
      tester.getSize(find.byKey(const Key('button'))).width,
      greaterThanOrEqualTo(screen * 0.6 - 1),
    );
  });
}
