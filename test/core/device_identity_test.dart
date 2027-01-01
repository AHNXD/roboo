import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/device/device_identity.dart';
import 'package:roboo/core/utils/cache_helper.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Source implements DeviceIdSource {
  _Source(this.id, {this.fail = false});

  final String? id;
  final bool fail;
  int reads = 0;

  @override
  Future<String?> read() async {
    reads++;
    if (fail) throw StateError('channel missing');
    return id;
  }
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await CacheHelper.init();
  });

  test('uses the platform id and reads it only once', () async {
    final source = _Source('abc123');
    final identity = DeviceIdentity(source: source);

    expect(identity.current, isNull);
    expect(await identity.load(), 'abc123');
    expect(await identity.load(), 'abc123');
    expect(identity.current, 'abc123');
    expect(source.reads, 1);
  });

  test('without a platform id, keeps one random id for the install', () async {
    final first = await DeviceIdentity(source: _Source(null)).load();
    final second = await DeviceIdentity(source: _Source('  ')).load();
    final third = await DeviceIdentity(
      source: _Source(null, fail: true),
    ).load();

    expect(first, isNotEmpty);
    expect(second, first);
    expect(third, first);
    expect(CacheHelper.getData(key: DeviceIdentity.fallbackKey), first);
  });

  test('newUuid is a version 4 UUID', () {
    final id = DeviceIdentity.newUuid(Random(1));
    expect(
      id,
      matches(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        ),
      ),
    );
    expect(DeviceIdentity.newUuid(), isNot(DeviceIdentity.newUuid()));
  });
}
