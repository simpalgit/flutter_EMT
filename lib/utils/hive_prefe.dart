import 'package:hive/hive.dart';
import 'package:emtrack/utils/app_logger.dart';

class HivePref {
  static final box = Hive.box('preferencesBox');

  static void set(String key, dynamic value) {
    box.put(key, value);
  }

  static T? get<T>(String key) {
    return box.get(key);
  }

  // ✅ NEW: offline vehicles box key
  static const String offlineVehicleKey = "offline_vehicles";

  // ✅ SAVE OFFLINE VEHICLE
  static Future<void> saveOfflineVehicle(Map<String, dynamic> data) async {
    final box = await Hive.openBox(offlineVehicleKey);

    final List list =
    box.get(offlineVehicleKey, defaultValue: []) as List;

    list.add({
      "data": data,
      "createdAt": DateTime.now().toIso8601String(),
    });

    await box.put(offlineVehicleKey, list);

    AppLogger.d("💾 Vehicle saved OFFLINE. Total: ${list.length}");
  }

  // ✅ GET OFFLINE VEHICLES
  static Future<List> getOfflineVehicles() async {
    final box = await Hive.openBox(offlineVehicleKey);
    return box.get(offlineVehicleKey, defaultValue: []) as List;
  }

  // ✅ CLEAR (after sync)
  static Future<void> clearOfflineVehicles() async {
    final box = await Hive.openBox(offlineVehicleKey);
    await box.put(offlineVehicleKey, []);
  }
}