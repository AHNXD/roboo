import 'package:flutter/widgets.dart';
import 'package:roboo/core/utils/app_localizations.dart';
import 'package:roboo/core/utils/functions.dart';
import 'package:roboo/features/app/favorites/presentation/view-model/favorites_cubit/favorites_cubit.dart';

/// Snackbar for the outcome of a product favorite toggle; other states are ignored.
void showFavoriteToggleFeedback(BuildContext context, FavoritesState state) {
  if (state is FavoriteToggleSuccess) {
    showSuccessMessage(
      context,
      state.isNowFavorite
          ? 'favorite_added'.tr(context)
          : 'favorite_removed'.tr(context),
    );
  } else if (state is FavoriteToggleError) {
    showErrorMessage(context, state.errorMsg.tr(context));
  }
}
