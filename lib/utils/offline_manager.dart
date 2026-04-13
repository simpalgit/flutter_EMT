import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:emtrack/utils/hive_service.dart';

/// OfflineManager — single place for:
///   1. Checking connectivity
///   2. Queuing offline vehicle / tyre creates
///   3. Generating temp IDs for offline records
class OfflineManager {
  // ─── Connectivity ────────────────────────────────────────────────────────
  static Future<bool> isOnline() async {
    try {
      final result = await Connectivity().checkConnectivity();
      return result.first != ConnectivityResult.none;
    } catch (_) {
      return false;
    }
  }

  // ─── Temp ID generator ───────────────────────────────────────────────────
  /// Returns a negative int as temp local ID (e.g. -1701234567890)
  static int generateTempId() =>
      -(DateTime.now().millisecondsSinceEpoch % 1000000000);

  // ─── OFFLINE VEHICLE ─────────────────────────────────────────────────────

  /// Save vehicle offline → stored in pending_operations box
  static Future<int> saveOfflineVehicle(Map<String, dynamic> vehicleJson) async {
    final tempId = generateTempId();
    final enriched = Map<String, dynamic>.from(vehicleJson);
    enriched['vehicleId'] = tempId;
    enriched['_offlineStatus'] = 'pending_create';
    enriched['_tempId'] = tempId;
    enriched['_createdAt'] = DateTime.now().toIso8601String();

    // 1. Hive vehicles box mein bhi rakho — list instantly update ho
    await HiveService.saveOfflineVehicle(enriched);

    // 2. Pending operations queue mein bhi
    await HiveService.addPendingOperation(
      opType: 'create_vehicle',
      payload: enriched,
      endpoint: '/api/Vehicle/Create',
    );

    print('📦 Offline Vehicle saved. TempID=$tempId');
    return tempId;
  }

  // ─── OFFLINE TYRE ────────────────────────────────────────────────────────

  /// Save tyre offline → stored in pending_operations box
  static Future<int> saveOfflineTyre(Map<String, dynamic> tyreJson) async {
    final tempId = generateTempId();
    final enriched = Map<String, dynamic>.from(tyreJson);
    enriched['tireId'] = tempId;
    enriched['_offlineStatus'] = 'pending_create';
    enriched['_tempId'] = tempId;
    enriched['_createdAt'] = DateTime.now().toIso8601String();

    // 1. Hive tires box
    await HiveService.saveOfflineTyre(enriched);

    // 2. Pending operations
    await HiveService.addPendingOperation(
      opType: 'create_tyre',
      payload: enriched,
      endpoint: '/api/Tire',
    );

    print('📦 Offline Tyre saved. TempID=$tempId');
    return tempId;
  }

  // ─── SYNC PENDING ────────────────────────────────────────────────────────

  /// Returns count of items pending sync
  static int pendingCount() => HiveService.getTotalPendingCount();
}
