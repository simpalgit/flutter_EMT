// ============================================================
//  offline_manager.dart  (UPDATED — real implementation)
//
//  Pehle ye stub tha (sab hardcoded return karta tha).
//  Ab real offline operations karta hai via OfflineHiveService.
// ============================================================

import 'package:connectivity_plus/connectivity_plus.dart';

import '../services/offline_hive_service.dart';
import 'package:emtrack/utils/app_logger.dart';

class OfflineManager {
  /// True = internet available hai
  static Future<bool> isOnline() async {
    final results = await Connectivity().checkConnectivity();
    return results.any((r) => r != ConnectivityResult.none);
  }

  /// Unique temp ID generate karo (negative = offline created)
  static int generateTempId() => -DateTime.now().millisecondsSinceEpoch;

  /// Offline vehicle save karo (pending sync ke liye)
  static Future<int> saveOfflineVehicle(Map<String, dynamic> data) async {
    final tempKey = await OfflineHiveService.saveOfflineVehicle(data);

    // Pending operations queue mein bhi daalo
    await OfflineHiveService.addPendingOperation(
      opType: 'createVehicle',
      payload: data,
      endpoint: '/api/Vehicle/Create',
      httpMethod: 'POST',
    );

    AppLogger.d('📦 OfflineManager: Vehicle queued for sync');
    return int.tryParse(tempKey) ?? generateTempId();
  }

  /// Offline tyre save karo (pending sync ke liye)
  static Future<int> saveOfflineTyre(Map<String, dynamic> data) async {
    final tempKey = await OfflineHiveService.saveOfflineTyre(data);

    await OfflineHiveService.addPendingOperation(
      opType: 'createTyre',
      payload: data,
      endpoint: '/api/Tire',
      httpMethod: 'POST',
    );

    AppLogger.d('📦 OfflineManager: Tyre queued for sync');
    return int.tryParse(tempKey) ?? generateTempId();
  }

  /// Total pending operations count (badge ke liye)
  static int pendingCount() => OfflineHiveService.pendingOperationsCount();
}