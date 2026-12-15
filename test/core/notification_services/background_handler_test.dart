import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Tree-shaking only happens in AOT release builds, so a unit test cannot
// observe it; this guards the annotation FlutterFire requires instead.
void main() {
  test('the FCM background handler is marked as a VM entry point', () {
    final source = File(
      'lib/core/notification_services/notification.dart',
    ).readAsStringSync();
    expect(
      source,
      matches(
        RegExp(
          r"@pragma\('vm:entry-point'\)\s*Future<void> handleBackgroundMessage\(",
        ),
      ),
    );
  });
}
