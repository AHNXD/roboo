import 'package:flutter/widgets.dart';

import 'app_localizations.dart';

/// `48 MB`, or `4.8 MB` below ten.
String formatMegabytes(BuildContext context, int bytes) {
  final size = bytes / (1024 * 1024);
  final number = size >= 10 ? size.round().toString() : size.toStringAsFixed(1);
  return '$number ${'megabytes'.tr(context)}';
}
