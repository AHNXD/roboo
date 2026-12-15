import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/utils/birth_date.dart';

/// Types [keys] one at a time at the end of the field; `<` is a backspace.
String _type(String keys) {
  const formatter = BirthDateInputFormatter();
  var value = TextEditingValue.empty;
  for (final key in keys.split('')) {
    final text = key == '<'
        ? value.text.substring(0, value.text.length - 1)
        : value.text + key;
    value = formatter.formatEditUpdate(
      value,
      TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      ),
    );
  }
  return value.text;
}

void main() {
  final now = DateTime(2026, 12, 15, 10);

  group('BirthDateInputFormatter', () {
    test('adds the slashes while only digits are typed', () {
      expect(_type('15'), '15');
      expect(_type('150'), '15/0');
      expect(_type('15032010'), '15/03/2010');
    });

    test('accepts typed slashes and pads single digits', () {
      expect(_type('5/3/2010'), '05/03/2010');
      expect(_type('15/03/2010'), '15/03/2010');
    });

    test('accepts Arabic and Persian digits', () {
      expect(_type('١٥٠٣٢٠١٠'), '15/03/2010');
      expect(_type('۱۵۰۳۲۰۱۰'), '15/03/2010');
    });

    test('ignores letters and anything past the year', () {
      expect(_type('a15x0320109'), '15/03/2010');
    });

    test('backspace clears the whole field without getting stuck', () {
      expect(_type('1503<<<<<'), '');
      expect(_type('150<'), '15/');
    });

    test('a digit in the middle can be replaced', () {
      const formatter = BirthDateInputFormatter();
      const full = TextEditingValue(
        text: '15/03/2010',
        selection: TextSelection.collapsed(offset: 2),
      );
      final deleted = formatter.formatEditUpdate(
        full,
        const TextEditingValue(
          text: '1/03/2010',
          selection: TextSelection.collapsed(offset: 1),
        ),
      );
      expect(deleted.text, '1/03/2010');
      expect(deleted.selection.baseOffset, 1);
      final replaced = formatter.formatEditUpdate(
        deleted,
        const TextEditingValue(
          text: '16/03/2010',
          selection: TextSelection.collapsed(offset: 2),
        ),
      );
      expect(replaced.text, '16/03/2010');
    });
  });

  group('BirthDate.parse', () {
    test('reads a complete day/month/year', () {
      expect(BirthDate.parse('15/03/2010', now: now), DateTime(2010, 3, 15));
      expect(BirthDate.parse('29/02/2012', now: now), DateTime(2012, 2, 29));
    });

    test('rejects incomplete, impossible and out-of-range dates', () {
      for (final text in [
        '',
        '15/03',
        '15/03/20',
        '31/02/2010',
        '29/02/2011',
        '15/13/2010',
        '00/03/2010',
        '31/12/1899',
        '15/12/2026', // today: the API wants a date before today
        '16/12/2026',
      ]) {
        expect(BirthDate.parse(text, now: now), isNull, reason: text);
      }
      expect(BirthDate.parse('14/12/2026', now: now), DateTime(2026, 12, 14));
    });
  });

  test('converts between the API format and the displayed one', () {
    expect(BirthDate.toApi('05/03/2010'), '2010-03-05');
    expect(BirthDate.toApi('05/03'), '');
    expect(BirthDate.fromApi('2010-03-05'), '05/03/2010');
    expect(BirthDate.fromApi('2010-03-05T00:00:00.000000Z'), '05/03/2010');
    expect(BirthDate.fromApi(null), '');
    expect(BirthDate.fromApi('nonsense'), '');
  });
}
