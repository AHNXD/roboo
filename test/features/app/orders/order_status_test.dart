import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/features/app/orders/data/models/order_model.dart';

void main() {
  test('every status the API sends is read, in any case', () {
    for (final (raw, status) in [
      ('pending', OrderStatus.pending),
      ('confirmed', OrderStatus.confirmed),
      ('shipped', OrderStatus.shipped),
      ('delivered', OrderStatus.delivered),
      ('cancelled', OrderStatus.cancelled),
      (' Shipped ', OrderStatus.shipped),
    ]) {
      expect(OrderStatus.tryParse(raw), status, reason: raw);
    }
  });

  test(
    'an unknown or missing status shows no badge rather than a wrong one',
    () {
      expect(OrderStatus.tryParse('refunded'), isNull);
      expect(OrderStatus.tryParse(null), isNull);
      expect(OrderModel.fromJson(const {'id': 1, 'items': []}).status, isNull);
    },
  );

  test('the list and details read status and count pieces', () {
    // The order history shape from the 28 Dec 2026 handoff.
    final order = OrderModel.fromJson(const {
      'id': 17,
      'total_price': '35955.00',
      'status': 'pending',
      'items': [
        {'id': 3, 'quantity': 2, 'unit_price': '1000.00'},
        {'id': 4, 'quantity': 1, 'unit_price': '33955.00'},
      ],
    });

    expect(order.status, OrderStatus.pending);
    expect(order.pieceCount, 3);
  });

  test('steps run pending to delivered; cancelled is off the path', () {
    expect(OrderStatus.pending.step, 0);
    expect(OrderStatus.delivered.step, 3);
    expect(OrderStatus.cancelled.step, isNull);
    expect(OrderStatus.shipped.labelKey, 'order_status_shipped');
  });
}
