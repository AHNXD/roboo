import 'package:flutter/services.dart';

/// Converts between the birth date the student sees and types (`15/03/2010`)
/// and the one the API speaks (`2010-03-15`).
abstract final class BirthDate {
  static final DateTime first = DateTime(1900);

  /// Yesterday: the API only accepts a birth date before today.
  static DateTime latest({DateTime? now}) {
    final today = now ?? DateTime.now();
    return DateTime(today.year, today.month, today.day - 1);
  }

  /// Null unless [text] is a complete, real date within range.
  static DateTime? parse(String text, {DateTime? now}) {
    final match = RegExp(
      r'^(\d{1,2})/(\d{1,2})/(\d{4})$',
    ).firstMatch(text.trim());
    if (match == null) return null;

    final day = int.parse(match[1]!);
    final month = int.parse(match[2]!);
    final date = DateTime(int.parse(match[3]!), month, day);
    // DateTime rolls 31/02 over into March instead of rejecting it.
    if (date.day != day || date.month != month) return null;
    if (date.isBefore(first) || date.isAfter(latest(now: now))) return null;
    return date;
  }

  static String format(DateTime date) =>
      '${_pad(date.day)}/${_pad(date.month)}/${_pad(date.year, 4)}';

  /// Empty when [text] is not a valid date.
  static String toApi(String text) {
    final date = parse(text);
    if (date == null) return '';
    return '${_pad(date.year, 4)}-${_pad(date.month)}-${_pad(date.day)}';
  }

  /// Empty when [value] is missing or unreadable.
  static String fromApi(String? value) {
    final date = DateTime.tryParse(value ?? '');
    return date == null ? '' : format(date);
  }

  static String _pad(int value, [int width = 2]) =>
      value.toString().padLeft(width, '0');
}

/// Inserts the slashes of `dd/mm/yyyy` while the student types, because the
/// numeric keyboard on many phones has no slash key. Slashes typed by hand and
/// Arabic or Persian digits work too.
class BirthDateInputFormatter extends TextInputFormatter {
  const BirthDateInputFormatter();

  static const _lengths = [2, 2, 4];
  static final _partial = RegExp(r'^\d{0,2}(/\d{0,2}(/\d{0,4})?)?$');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = _toAsciiDigits(newValue.text);

    // Correcting a digit in the middle: leave the rest of the date where it
    // is, and refuse only what would break the dd/mm/yyyy shape.
    if (newValue.selection.isValid && newValue.selection.end < text.length) {
      if (_partial.hasMatch(text)) return newValue.copyWith(text: text);
      return oldValue.copyWith(
        selection: TextSelection.collapsed(
          offset: newValue.selection.end.clamp(0, oldValue.text.length),
        ),
      );
    }

    final formatted = _format(text);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }

  static String _format(String text) {
    final parts = [''];
    for (final char in text.split('')) {
      if (char == '/') {
        if (parts.last.isEmpty || parts.length == _lengths.length) continue;
        parts.last = parts.last.padLeft(2, '0');
        parts.add('');
      } else if (_isDigit(char)) {
        if (parts.last.length == _lengths[parts.length - 1]) {
          if (parts.length == _lengths.length) break;
          parts.add('');
        }
        parts.last += char;
      }
    }
    return parts.join('/');
  }

  static bool _isDigit(String char) {
    final code = char.codeUnitAt(0);
    return code >= 0x30 && code <= 0x39;
  }

  static String _toAsciiDigits(String text) => String.fromCharCodes(
    text.codeUnits.map(
      (code) => switch (code) {
        >= 0x0660 && <= 0x0669 => code - 0x0660 + 0x30, // Arabic
        >= 0x06F0 && <= 0x06F9 => code - 0x06F0 + 0x30, // Persian
        _ => code,
      },
    ),
  );
}
