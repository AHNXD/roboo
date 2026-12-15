import 'package:flutter/widgets.dart';

import 'app_localizations.dart';

/// A price as the student reads it: `1,500 ل.س` in Arabic, `1,500 S.P` in
/// English. The API sends a bare amount (`"1500.00"`) with no currency.
///
/// Empty when there is no price; text that is not a number is shown as it is.
String formatPrice(BuildContext context, Object? value) {
  final raw = value?.toString().trim() ?? '';
  final amount = double.tryParse(raw);
  if (amount == null) return raw;

  final parts = amount.toStringAsFixed(2).split('.');
  final whole = parts[0].replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+$)'),
    (match) => '${match[1]},',
  );
  final decimals = parts[1] == '00' ? '' : '.${parts[1]}';

  // A non-breaking space, so the currency never wraps onto its own line.
  return '$whole$decimals\u00A0${'currency'.tr(context)}';
}
