import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/utils/file_downloader.dart';

void main() {
  group('FileDownloader.fileNameFor', () {
    test('keeps a decoded, readable name including Arabic', () {
      expect(
        FileDownloader.fileNameFor(
          'https://h/storage/%D9%85%D9%84%D9%81 1.pdf',
        ),
        'ملف 1.pdf',
      );
    });

    test('cannot point outside the attachments folder', () {
      for (final url in [
        'https://h/a/%2e%2e',
        'https://h/a/%2E',
        'https://h/a/..%2F..%2Fsecret',
        'https://h/',
      ]) {
        final name = FileDownloader.fileNameFor(url);
        expect(name, isNot(anyOf('.', '..')), reason: url);
        expect(name.contains('/'), isFalse, reason: url);
      }
    });
  });
}
