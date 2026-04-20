// LocalDatabaseService stub — local storage removed. Use API directly.
class LocalDatabaseService {
  static Future<void> saveTires(List<Map<String, dynamic>> _) async {}
  static Future<void> saveVehicles(List<Map<String, dynamic>> _) async {}
  static Future<void> updateTireDisposition({
    required int tireId,
    required int dispositionId,
    required String dispositionName,
    String? wheelPosition,
    int? vehicleId,
  }) async {}
  static Future<void> addPendingInstall(Map<String, dynamic> _) async {}
  static Future<List<Map<String, dynamic>>> getPendingInstalls() async => [];
  static Future<void> markInstallSynced(dynamic _) async {}
  static Future<int> getPendingInstallsCount() async => 0;
  static Future<void> addPendingOperation({
    required String opType,
    required Map<String, dynamic> payload,
    required String endpoint,
  }) async {}
  static Future<List<Map<String, dynamic>>> getPendingOperations() async => [];
  static Future<void> markOperationSynced(dynamic _) async {}
  static Future<void> incrementRetryCount(dynamic _) async {}
  static Future<int> getPendingOperationsCount() async => 0;
  static Future<int> getTotalPendingCount() async => 0;
  static Future<List<Map<String, dynamic>>> getAllTires({int? parentAccountId, int? locationId}) async => [];
  static Future<List<Map<String, dynamic>>> getVehicles({int? parentAccountId, int? locationId}) async => [];
  static Future<List<Map<String, dynamic>>> getInventoryTires({int? parentAccountId, int? locationId}) async => [];
  static Future<List<Map<String, dynamic>>> searchInventoryTires({required String query, int? parentAccountId, int? locationId}) async => [];
  static Future<void> clearAll() async {}
  static Future<void> close() async {}
}
