import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roboo/features/app/cart/presentation/view-model/cart_cubit/cart_cubit.dart';
import 'package:roboo/features/app/cart/presentation/view/widgets/cart_action_feedback.dart';
import 'package:roboo/features/app/favorites/presentation/view-model/favorites_cubit/favorites_cubit.dart';
import 'package:roboo/features/app/favorites/presentation/view/widgets/favorite_toggle_feedback.dart';

/// Shows cart and favorite snackbars for a store screen.
///
/// The cubits are app-wide, so the store and a product pushed over it both
/// listen; only the visible route reports, or the message appears twice.
class StoreActionFeedback extends StatelessWidget {
  const StoreActionFeedback({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    bool isVisibleRoute(Object? _, Object? _) =>
        ModalRoute.of(context)?.isCurrent ?? true;

    return MultiBlocListener(
      listeners: [
        BlocListener<CartCubit, CartState>(
          listenWhen: isVisibleRoute,
          listener: showCartActionFeedback,
        ),
        BlocListener<FavoritesCubit, FavoritesState>(
          listenWhen: isVisibleRoute,
          listener: showFavoriteToggleFeedback,
        ),
      ],
      child: child,
    );
  }
}
