import 'package:hive/hive.dart';

class HivePref {
  static final box = Hive.box('preferencesBox');

  static void set(String key, dynamic value) {
    box.put(key, value);
  }

  static T? get<T>(String key) {
    return box.get(key);
  }
}