import 'package:flutter/material.dart';

import 'colors.dart';
import 'constats.dart';

Future<void> enableScreenshot() async {
  await noScreenshot.screenshotOn();
}

Future<void> disableScreenshot() async {
  await noScreenshot.screenshotOff();
}

/// Floating snackbar used for short feedback messages.
void messages(BuildContext context, String error, Color c, {int msgTime = 2}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 32),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      backgroundColor: c,
      content: Text(error),
      duration: Duration(seconds: msgTime),
    ),
  );
}

/// Red snackbar for a failed action. [message] is already translated.
void showErrorMessage(BuildContext context, String message) =>
    messages(context, message, AppColors.error);

/// Green snackbar for a completed action. [message] is already translated.
void showSuccessMessage(BuildContext context, String message) =>
    messages(context, message, AppColors.success);
