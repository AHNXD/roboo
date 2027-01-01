import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:roboo/features/app/orders/data/models/order_model.dart';
import 'package:roboo/features/app/orders/presentation/view/widgets/order_history_card_widget.dart';

import '../../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('the order list shows each order\'s status', (tester) async {
    // The bug: the list never read `status`, so a student could not tell a
    // shipped order from one still waiting.
    var opened = 0;
    await pumpLocalized(
      tester,
      Column(
        children: [
          for (final status in [OrderStatus.shipped, OrderStatus.cancelled])
            OrderHistoryCard(
              order: OrderModel(
                id: status.index,
                totalPrice: '12000',
                status: status,
                items: const [],
              ),
              onTap: () => opened++,
            ),
        ],
      ),
    );

    expect(find.text('On the way'), findsOneWidget);
    expect(find.text('Cancelled'), findsOneWidget);

    await tester.tap(find.text('On the way'));
    expect(opened, 1);
  });

  testWidgets('an order without a known status shows no badge', (tester) async {
    await pumpLocalized(
      tester,
      OrderHistoryCard(
        order: const OrderModel(id: 3, totalPrice: '1', items: []),
        onTap: () {},
      ),
    );
    for (final status in OrderStatus.values) {
      expect(find.text(status.name), findsNothing);
    }
    expect(find.text('Received'), findsNothing);
  });
}
