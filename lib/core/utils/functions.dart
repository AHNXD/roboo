import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'colors.dart';
import 'constats.dart';

// Some phones can clone an app ("dual apps"); in the copy the plugin is not
// registered. Lessons then play unprotected instead of failing to open.
Future<void> enableScreenshot() async {
  try {
    await noScreenshot.screenshotOn();
  } on MissingPluginException {
    // See above.
  }
}

Future<void> disableScreenshot() async {
  try {
    await noScreenshot.screenshotOff();
  } on MissingPluginException {
    // See above.
  }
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
