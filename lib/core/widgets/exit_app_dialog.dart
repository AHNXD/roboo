import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../utils/app_localizations.dart';
import '../utils/colors.dart';
import '../utils/styles.dart';

/// Asks whether to leave the app. Resolves to `true` only when the user
/// chooses to exit; dismissing or staying gives `false`.
Future<bool> showExitAppDialog(BuildContext context) => showConfirmDialog(
  context,
  title: 'exit_app_title'.tr(context),
  message: 'exit_app_message'.tr(context),
  confirmLabel: 'exit_app'.tr(context),
  cancelLabel: 'stay'.tr(context),
  icon: Icons.exit_to_app_rounded,
);

/// A yes/no question in the app's dialog style. Resolves to `true` only when
/// the user confirms; cancelling (the dialog cannot be dismissed by tapping
/// outside) gives `false`.
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  required String cancelLabel,
  IconData icon = Icons.help_outline_rounded,
}) async {
  // A button's textStyle replaces the theme's instead of merging with it, so the
  // font has to be named here or the buttons fall back to the phone's own.
  final buttonTextStyle = GoogleFonts.cairo(
    fontSize: 15,
    fontWeight: FontWeight.w700,
  );

  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      return AlertDialog(
        backgroundColor: AppColors.backgroundColor,
        elevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        contentPadding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
        titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
        actionsPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        title: Row(
          children: [
            Container(
              height: 36,
              width: 36,
              decoration: BoxDecoration(
                color: AppColors.primaryColors.withValues(alpha: 0.16),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: AppColors.primaryTwoColors, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                style: GoogleFonts.cairo(
                  fontSize: 18,
                  color: AppColors.primaryTwoColors,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          message,
          style: Styles.textStyle15.copyWith(color: AppColors.lightTextColor),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.baseShimmerColor,
              textStyle: buttonTextStyle,
            ),
            child: Text(cancelLabel),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryColors,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              textStyle: buttonTextStyle,
            ),
            child: Text(confirmLabel),
          ),
        ],
      );
    },
  );

  return result ?? false;
}
