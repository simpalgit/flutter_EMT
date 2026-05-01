// OfflineManager stub — offline mode removed. All operations go directly to API.
class OfflineManager {
  static Future<bool> isOnline() async => true;
  static int generateTempId() => DateTime.now().millisecondsSinceEpoch;
  static Future<int> saveOfflineVehicle(Map<String, dynamic> _) async => 0;
  static Future<int> saveOfflineTyre(Map<String, dynamic> _) async => 0;
  static int pendingCount() => 0;
}
