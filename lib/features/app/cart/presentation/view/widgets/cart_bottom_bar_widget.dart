import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:roboo/core/utils/app_localizations.dart';
import 'package:roboo/core/utils/colors.dart';
import 'package:roboo/core/widgets/bottom_bar_price.dart';
import 'package:roboo/core/widgets/primary_button.dart';

class CartBottomBar extends StatelessWidget {
  final String totalPrice;

  /// Pieces in the cart, counting quantities.
  final int itemCount;
  final bool isLoading;
  final VoidCallback onConfirm;

  const CartBottomBar({
    super.key,
    required this.totalPrice,
    required this.itemCount,
    required this.onConfirm,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryTwoColors.withValues(alpha: 0.14),
            offset: const Offset(0, -4),
            blurRadius: 20,
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "order_total".tr(context),
                      style: GoogleFonts.cairo(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textColor,
                      ),
                    ),
                    Text(
                      '${"order_pieces".tr(context)}: $itemCount',
                      style: GoogleFonts.cairo(
                        fontSize: 12,
                        color: AppColors.textColor,
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                BottomBarPrice(price: totalPrice, fontSize: 24),
              ],
            ),
            const SizedBox(height: 14),
            PrimaryButton(
              text: isLoading
                  ? "wait".tr(context)
                  : "confirm_order".tr(context),
              iconData: FontAwesomeIcons.cartShopping.data,
              mainColor: AppColors.shadowGreen,
              backgroundColor: AppColors.green,
              onTap: onConfirm,
            ),
          ],
        ),
      ),
    );
  }
}
