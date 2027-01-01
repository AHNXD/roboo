import 'package:shared_preferences/shared_preferences.dart';

class CacheHelper {
  static SharedPreferences? sharedPreferences;

  static Future<void> init() async {
    sharedPreferences = await SharedPreferences.getInstance();
  }

  static Future<void> setString({
    required String key,
    required String value,
  }) async {
    await sharedPreferences?.setString(key, value);
  }

  static Future<void> setBool({
    required String key,
    required bool value,
  }) async {
    await sharedPreferences?.setBool(key, value);
  }

  static Future<void> setInt({required String key, required int value}) async {
    await sharedPreferences?.setInt(key, value);
  }

  static Object? getData({required String key}) {
    return sharedPreferences?.get(key);
  }

  static Future<void> clearData() async {
    await sharedPreferences?.clear();
  }

  static Future<void> removeData({required String key}) async {
    await sharedPreferences?.remove(key);
  }
}
