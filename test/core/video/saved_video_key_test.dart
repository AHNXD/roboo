import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/video/saved_video_key.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('one key per phone, even when asked twice at once', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final store = SavedVideoKey();
    final keys = await Future.wait([store.load(), store.load()]);
    expect(keys.first, hasLength(32));
    expect(keys.last, keys.first);
    expect(await SavedVideoKey().load(), keys.first, reason: 'after a restart');
  });

  test('a damaged key is replaced', () async {
    FlutterSecureStorage.setMockInitialValues({'saved_video_key': 'short'});
    expect(await SavedVideoKey().load(), hasLength(32));
  });
}
