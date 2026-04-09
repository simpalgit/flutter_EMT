/// ════════════════════════════════════════════════════════════════════════════
/// 🔄  LocalStorageService — backward-compat shim over HiveService
///     (shared_preferences completely replaced — all callers still work)
/// ════════════════════════════════════════════════════════════════════════════

import 'package:emtrack/utils/hive_service.dart';

class LocalStorageService {
  //  Master Data
  static Future<void> saveMasterData(Map<String, dynamic> data) =>
      HiveService.saveMasterData(data);

  static Future<Map<String, dynamic>?> getMasterData() async =>
      HiveService.getMasterData();

  //  Vehicles
  static Future<void> saveVehicles(List<Map<String, dynamic>> vehicles) =>
      HiveService.saveVehicles(vehicles);

  static Future<List<Map<String, dynamic>>> getVehicles() async =>
      HiveService.getVehicles();

  //  Accounts
  static Future<void> saveAccounts(List<Map<String, dynamic>> accounts) =>
      HiveService.saveAccounts(accounts);

  static Future<List<Map<String, dynamic>>> getAccounts() async =>
      HiveService.getAccounts();

  //  Locations
  static Future<void> saveLocations(List<Map<String, dynamic>> locations) =>
      HiveService.saveLocations(locations);

  static Future<List<Map<String, dynamic>>> getLocations() async =>
      HiveService.getLocations();

  //  Tyres
  static Future<void> saveTyres(List<Map<String, dynamic>> tyres) =>
      HiveService.saveTires(tyres);

  static Future<List<Map<String, dynamic>>> getTyres() async =>
      HiveService.getAllTires();

  //  Last Synced At
  static Future<String?> getLastSyncedAt() async =>
      HiveService.getLastSyncedAt();

  //  Clear
  static Future<void> clearAll() => HiveService.clearDataOnly();
}
