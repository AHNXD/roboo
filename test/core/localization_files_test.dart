import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/errors/error_handler.dart';

Set<String> _keys(String path) {
  final json =
      jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
  return json.keys.toSet();
}

void main() {
  final en = _keys('assets/lang/en.json');
  final ar = _keys('assets/lang/ar.json');

  test('English and Arabic define exactly the same keys', () {
    expect(en.difference(ar), isEmpty, reason: 'missing in ar.json');
    expect(ar.difference(en), isEmpty, reason: 'missing in en.json');
  });

  test('every ErrorHandler message key is translated', () {
    const keys = [
      ErrorHandler.connectionTimeout,
      ErrorHandler.sendTimeout,
      ErrorHandler.receiveTimeout,
      ErrorHandler.cancel,
      ErrorHandler.noInternet,
      ErrorHandler.unknownError,
      ErrorHandler.badCertificate,
      ErrorHandler.connectionError,
      ErrorHandler.serverError,
      ErrorHandler.notFound,
      ErrorHandler.payloadTooLarge,
      ErrorHandler.internalServerError,
      ErrorHandler.validationError,
      ErrorHandler.errorTryAgain,
      'login_invalid_credentials',
    ];
    for (final key in keys) {
      expect(en, contains(key), reason: key);
    }
  });
}
