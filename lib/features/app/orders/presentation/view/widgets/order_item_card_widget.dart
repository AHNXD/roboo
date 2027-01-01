import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:roboo/core/utils/price.dart';
import 'package:roboo/core/utils/app_localizations.dart';
import 'package:roboo/core/utils/assets_data.dart';
import 'package:roboo/core/utils/colors.dart';
import 'package:roboo/core/widgets/custom_image_widget.dart';

import '../../../data/models/order_model.dart';

class OrderItemCard extends StatelessWidget {
  final OrderItemModel item;
  final String languageCode;

  const OrderItemCard({
    super.key,
    required this.item,
    required this.languageCode,
  });

  @override
  Widget build(BuildContext context) {
    final product = item.product;
    final productName = product?.nameFor(languageCode);

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.borderColor),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: CustomImageWidget(
              imageUrl: product?.thumbnailUrl ?? '',
              placeholderAsset: AssetsData.legoKit,
              width: 64,
              height: 64,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  productName?.isNotEmpty == true
                      ? productName!
                      : "order_product_unavailable".tr(context),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.cairo(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  // "2 × 1,500 ل.س": quantity and the price of one piece.
                  '${item.quantity} × ${formatPrice(context, item.unitPrice)}',
                  style: GoogleFonts.cairo(
                    fontSize: 12,
                    color: AppColors.textColor,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            formatPrice(context, item.lineTotal ?? item.unitPrice),
            style: GoogleFonts.cairo(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: AppColors.primaryTwoColors,
            ),
          ),
        ],
      ),
    );
  }
}
