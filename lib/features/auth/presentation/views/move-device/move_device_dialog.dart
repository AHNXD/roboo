import 'package:flutter/material.dart';

import '../../../../../core/utils/app_localizations.dart';
import '../../../../../core/utils/colors.dart';
import 'move_device_screen.dart';

/// `auth.device_mismatch` on a sign-in screen: says the account is bound to
/// another phone and offers "move the account to this phone".
Future<void> showMoveDeviceDialog(
  BuildContext context, {
  String email = '',
  String password = '',
}) async {
  final move = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text('auth.device_mismatch'.tr(dialogContext)),
      content: Text('move_device_offer'.tr(dialogContext)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: Text('cancel'.tr(dialogContext)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(
            'move_device_title'.tr(dialogContext),
            style: TextStyle(
              color: AppColors.primaryColors,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    ),
  );

  if (move != true || !context.mounted) return;
  await Navigator.pushNamed(
    context,
    MoveDeviceScreen.routeName,
    arguments: MoveDeviceArgs(email: email, password: password),
  );
}
