// LocalStorageService stub — local storage removed. Use API directly.
class LocalStorageService {
  static Future<void> saveMasterData(Map<String, dynamic> _) async {}
  static Future<Map<String, dynamic>?> getMasterData() async => null;
  static Future<void> saveVehicles(List<Map<String, dynamic>> _) async {}
  static Future<List<Map<String, dynamic>>> getVehicles() async => [];
  static Future<void> saveAccounts(List<Map<String, dynamic>> _) async {}
  static Future<List<Map<String, dynamic>>> getAccounts() async => [];
  static Future<void> saveLocations(List<Map<String, dynamic>> _) async {}
  static Future<List<Map<String, dynamic>>> getLocations() async => [];
  static Future<void> saveTyres(List<Map<String, dynamic>> _) async {}
  static Future<List<Map<String, dynamic>>> getTyres() async => [];
  static Future<String?> getLastSyncedAt() async => null;
  static Future<void> clearAll() async {}
}
