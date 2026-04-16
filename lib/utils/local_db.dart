  /// ════════════════════════════════════════════════════════════════════════════
  /// 🔄  LocalDatabaseService — backward-compat shim over HiveService
  ///     (sqflite completely replaced — all callers still work unchanged)
  /// ════════════════════════════════════════════════════════════════════════════

  import 'package:emtrack/utils/hive_service.dart';

  class LocalDatabaseService {
    // TIRES
    static Future<void> saveTires(List<Map<String, dynamic>> tires) =>
        HiveService.saveTires(tires);

    static Future<List<Map<String, dynamic>>> getAllTires({
      int? parentAccountId,
      int? locationId,
    }) async =>
        HiveService.getAllTires(
            parentAccountId: parentAccountId, locationId: locationId);

    static Future<List<Map<String, dynamic>>> getInventoryTires({
      int? parentAccountId,
      int? locationId,
    }) async =>
        HiveService.getInventoryTires(
            parentAccountId: parentAccountId, locationId: locationId);

    static Future<List<Map<String, dynamic>>> searchInventoryTires({
      required String query,
      int? parentAccountId,
      int? locationId,
    }) async =>
        HiveService.searchInventoryTires(
            query: query,
            parentAccountId: parentAccountId,
            locationId: locationId);

    static Future<void> updateTireDisposition({
      required int tireId,
      required int dispositionId,
      required String dispositionName,
      String? wheelPosition,
      int? vehicleId,
    }) =>
        HiveService.updateTireDisposition(
            tireId: tireId,
            dispositionId: dispositionId,
            dispositionName: dispositionName,
            wheelPosition: wheelPosition);

    //  VEHICLES
    static Future<void> saveVehicles(List<Map<String, dynamic>> vehicles) =>
        HiveService.saveVehicles(vehicles);

    static Future<List<Map<String, dynamic>>> getVehicles({
      int? parentAccountId,
      int? locationId,
    }) async =>
        HiveService.getVehicles(
            parentAccountId: parentAccountId, locationId: locationId);

    static Future<List<Map<String, dynamic>>> searchVehicles({
      required String query,
      int? parentAccountId,
      int? locationId,
    }) async =>
        HiveService.searchVehicles(
            query: query,
            parentAccountId: parentAccountId,
            locationId: locationId);

    //  PENDING INSTALLS
    static Future<void> addPendingInstall(Map<String, dynamic> payload) =>
        HiveService.addPendingInstall(payload);

    static Future<List<Map<String, dynamic>>> getPendingInstalls() async =>
        HiveService.getPendingInstalls();

    static Future<void> markInstallSynced(int id) =>
        HiveService.markInstallSynced(id);

    static Future<int> getPendingInstallsCount() async =>
        HiveService.getPendingInstallsCount();

    //  PENDING OPERATIONS
    static Future<void> addPendingOperation({
      required String opType,
      required Map<String, dynamic> payload,
      required String endpoint,
    }) =>
        HiveService.addPendingOperation(
            opType: opType, payload: payload, endpoint: endpoint);

    static Future<List<Map<String, dynamic>>> getPendingOperations() async =>
        HiveService.getPendingOperations();

    static Future<void> markOperationSynced(int id) =>
        HiveService.markOperationSynced(id);

    static Future<void> incrementRetryCount(int id) =>
        HiveService.incrementRetryCount(id);

    static Future<int> getPendingOperationsCount() async =>
        HiveService.getPendingOperationsCount();

    //  TOTAL PENDING
    static Future<int> getTotalPendingCount() async =>
        HiveService.getTotalPendingCount();

    //  CLEAR
    static Future<void> clearAll() => HiveService.clearDataOnly();

    static Future<void> close() async {}  //close manually
  }
