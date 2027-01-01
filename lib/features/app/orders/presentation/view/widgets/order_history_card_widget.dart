import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:roboo/core/utils/app_localizations.dart';
import 'package:roboo/core/utils/assets_data.dart';
import 'package:roboo/core/utils/colors.dart';
import 'package:roboo/core/utils/price.dart';
import 'package:roboo/core/widgets/custom_image_widget.dart';
import 'package:roboo/core/widgets/skewed_icon_widget.dart';

import '../../../data/models/order_model.dart';
import 'order_status_badge.dart';

class OrderHistoryCard extends StatelessWidget {
  final OrderModel order;
  final VoidCallback onTap;

  const OrderHistoryCard({super.key, required this.order, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final status = order.status;
    final orderDate = order.displayDate;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
        decoration: BoxDecoration(
          color: AppColors.cardBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.cardBorder),
        ),
        child: Row(
          children: [
            SkewedIcon(
              icon: status?.icon ?? Icons.receipt_long_outlined,
              color: status?.color ?? AppColors.primaryColors,
              iconSize: 28,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${'order_label'.tr(context)} #${order.id ?? ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.cairo(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        formatPrice(context, order.totalPrice),
                        style: GoogleFonts.cairo(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primaryTwoColors,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Wrap(
                    spacing: 12,
                    children: [
                      if (orderDate.isNotEmpty)
                        _Meta(icon: Icons.event_outlined, text: orderDate),
                      _Meta(
                        icon: Icons.shopping_bag_outlined,
                        text:
                            '${'order_pieces'.tr(context)}: ${order.pieceCount}',
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      if (status != null) OrderStatusBadge(status: status),
                      const Spacer(),
                      _Thumbnails(order: order),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  final IconData icon;
  final String text;

  const _Meta({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: AppColors.textColor),
        const SizedBox(width: 4),
        Text(
          text,
          style: GoogleFonts.cairo(fontSize: 12, color: AppColors.textColor),
        ),
      ],
    );
  }
}

/// Up to three product pictures, overlapping, with "+n" for the rest.
class _Thumbnails extends StatelessWidget {
  final OrderModel order;

  const _Thumbnails({required this.order});

  static const double _size = 30;
  static const double _step = 20;

  @override
  Widget build(BuildContext context) {
    final items = order.items;
    if (items.isEmpty) return const SizedBox.shrink();

    final shown = items.take(3).toList();
    final extra = items.length - shown.length;
    final count = shown.length + (extra > 0 ? 1 : 0);

    return SizedBox(
      width: _size + _step * (count - 1),
      height: _size,
      child: Stack(
        children: [
          for (var i = 0; i < shown.length; i++)
            PositionedDirectional(
              start: _step * i,
              child: _frame(
                CustomImageWidget(
                  imageUrl: shown[i].product?.thumbnailUrl ?? '',
                  placeholderAsset: AssetsData.legoKit,
                  width: _size,
                  height: _size,
                  fit: BoxFit.cover,
                ),
              ),
            ),
          if (extra > 0)
            PositionedDirectional(
              start: _step * shown.length,
              child: _frame(
                Container(
                  color: AppColors.primaryColors,
                  alignment: Alignment.center,
                  child: Text(
                    '+$extra',
                    style: GoogleFonts.cairo(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  static Widget _frame(Widget child) => Container(
    width: _size,
    height: _size,
    padding: const EdgeInsets.all(1.5),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(9),
    ),
    child: ClipRRect(borderRadius: BorderRadius.circular(8), child: child),
  );
}
