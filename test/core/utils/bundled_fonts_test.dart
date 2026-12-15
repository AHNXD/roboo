import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// google_fonts silently downloads a weight that is not bundled, which shows as
// text changing shape on a slow connection. A new weight needs its file here.
void main() {
  const fileFor = {
    'normal': 'Regular',
    'w400': 'Regular',
    'w500': 'Medium',
    'w600': 'SemiBold',
    'w700': 'Bold',
    'bold': 'Bold',
  };

  test('every font weight asked of GoogleFonts is bundled', () {
    final call = RegExp(r'GoogleFonts\.(cairo|orbitron)\(([^;]*?)\)[,;)]');
    final weight = RegExp(r'FontWeight\.(\w+)');
    final needed = {'Cairo-Regular', 'Cairo-Medium'}; // cairoTextTheme

    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      for (final match in call.allMatches(file.readAsStringSync())) {
        final family = match[1] == 'cairo' ? 'Cairo' : 'Orbitron';
        for (final w in weight.allMatches(match[2]!)) {
          expect(fileFor, contains(w[1]), reason: '${file.path}: ${w[1]}');
          needed.add('$family-${fileFor[w[1]]}');
        }
      }
    }

    for (final name in needed) {
      expect(
        File('assets/google_fonts/$name.ttf').existsSync(),
        isTrue,
        reason: name,
      );
    }
  });
}
