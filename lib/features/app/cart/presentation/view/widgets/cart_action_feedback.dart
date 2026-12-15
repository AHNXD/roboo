import 'package:flutter/widgets.dart';
import 'package:roboo/core/utils/app_localizations.dart';
import 'package:roboo/core/utils/functions.dart';
import 'package:roboo/features/app/cart/presentation/view-model/cart_cubit/cart_cubit.dart';

/// Snackbar for "added to cart" or a failed cart action; other states are ignored.
void showCartActionFeedback(BuildContext context, CartState state) {
  if (state is CartItemAdded) {
    showSuccessMessage(context, 'cart_item_added'.tr(context));
  } else if (state is CartActionError) {
    showErrorMessage(context, state.errorMsg.tr(context));
  }
}
