import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:roboo/core/utils/app_localizations.dart';
import 'package:roboo/core/utils/colors.dart';

import '../../../data/models/order_model.dart';

/// Colour and icon of each status, taken from the app's own palette so the
/// orders read like the rest of the app (the topic colours, the error red).
extension OrderStatusLook on OrderStatus {
  Color get color => switch (this) {
    OrderStatus.pending => AppColors.roboticCategoryShadowColor,
    OrderStatus.confirmed => AppColors.primaryTwoColors,
    OrderStatus.shipped => AppColors.aiCategoryShadowColor,
    OrderStatus.delivered => AppColors.programmingCategoryShadowColor,
    OrderStatus.cancelled => AppColors.red,
  };

  IconData get icon => switch (this) {
    OrderStatus.pending => Icons.hourglass_top_rounded,
    OrderStatus.confirmed => Icons.thumb_up_alt_outlined,
    OrderStatus.shipped => Icons.local_shipping_outlined,
    OrderStatus.delivered => Icons.inventory_2_outlined,
    OrderStatus.cancelled => Icons.close_rounded,
  };
}

/// The status as a tinted pill, like the homework status chip.
class OrderStatusBadge extends StatelessWidget {
  final OrderStatus status;
  final bool large;

  const OrderStatusBadge({super.key, required this.status, this.large = false});

  @override
  Widget build(BuildContext context) {
    final color = status.color;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: large ? 12 : 10,
        vertical: large ? 5 : 3,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(status.icon, size: large ? 16 : 13, color: color),
          const SizedBox(width: 4),
          Text(
            status.labelKey.tr(context),
            style: GoogleFonts.cairo(
              fontSize: large ? 13 : 11,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
