import 'package:flutter/material.dart';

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
