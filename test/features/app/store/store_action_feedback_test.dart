import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/utils/colors.dart';
import 'package:roboo/features/app/cart/data/models/cart_model.dart';
import 'package:roboo/features/app/cart/presentation/view-model/cart_cubit/cart_cubit.dart';
import 'package:roboo/features/app/cart/presentation/view/widgets/cart_action_feedback.dart';
import 'package:roboo/features/app/favorites/presentation/view-model/favorites_cubit/favorites_cubit.dart';
import 'package:roboo/features/app/favorites/presentation/view/widgets/favorite_toggle_feedback.dart';

import '../../../helpers/localized_app.dart';

Future<SnackBar?> _trigger(
  WidgetTester tester,
  void Function(BuildContext context) show,
) async {
  await pumpLocalized(
    tester,
    Builder(
      builder: (context) =>
          TextButton(onPressed: () => show(context), child: const Text('go')),
    ),
  );
  await tester.tap(find.text('go'));
  await tester.pump();
  final bars = find.byType(SnackBar);
  return bars.evaluate().isEmpty ? null : tester.widget<SnackBar>(bars);
}

void main() {
  testWidgets('favorite added is a success', (tester) async {
    final bar = await _trigger(
      tester,
      (c) => showFavoriteToggleFeedback(
        c,
        const FavoriteToggleSuccess(
          productId: 1,
          isNowFavorite: true,
          products: [],
          favoriteIds: {1},
        ),
      ),
    );
    expect(find.text('Added to favorites'), findsOneWidget);
    expect(bar!.backgroundColor, AppColors.success);
  });

  testWidgets('favorite toggle failure is an error', (tester) async {
    final bar = await _trigger(
      tester,
      (c) => showFavoriteToggleFeedback(
        c,
        const FavoriteToggleError(
          errorMsg: 'error_tryAgain',
          products: [],
          favoriteIds: {},
        ),
      ),
    );
    expect(bar!.backgroundColor, AppColors.error);
  });

  testWidgets('cart item added is a success', (tester) async {
    final bar = await _trigger(
      tester,
      (c) => showCartActionFeedback(
        c,
        const CartItemAdded(cart: CartModel.empty(), productId: 3),
      ),
    );
    expect(find.text('Added to cart'), findsOneWidget);
    expect(bar!.backgroundColor, AppColors.success);
  });

  testWidgets('other cart states show nothing', (tester) async {
    final bar = await _trigger(
      tester,
      (c) => showCartActionFeedback(c, const CartInitial()),
    );
    expect(bar, isNull);
  });
}
