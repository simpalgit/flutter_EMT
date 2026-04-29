import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:http/http.dart' as http;
import '../utils/sync_service.dart';
import 'master_data_service.dart';
import 'offline_hive_service.dart';

// ============================================================
//  ManualSyncService
//
//  User jab "Sync" button press kare tab hi sync hoga.
//  Koi auto-listener nahi hai.
//
//  Usage:
//    1. main.dart mein ek baar setup karo:
//         ManualSyncService.setup(baseUrl: '...', getCookie: () async => '...');
//
//    2. Sync button press hone par call karo:
//         await ManualSyncService.syncNow();
//
//    3. Pending count badge ke liye:
//         ManualSyncService.pendingCount()
// ============================================================

class ManualSyncService {
  static String? _baseUrl;
  static Future<String?> Function()? _getCookie;
  static bool _isSyncing = false;

  // ─── Setup (main.dart mein ek baar) ──────────────────────
  static void setup({
    required String baseUrl,
    required Future<String?> Function() getCookie,
  }) {
    _baseUrl = baseUrl;
    _getCookie = getCookie;
    print('✅ ManualSyncService: Ready (manual sync only)');
  }

  // ─── Main entry point — Sync button se call karo ─────────
  /// Returns: SyncResult with success/fail counts
  static Future<SyncResult> syncNow() async {
    if (_isSyncing) {
      return SyncResult(alreadyRunning: true);
    }
    _isSyncing = true;

    final result = SyncResult();

    try {
      final online = await isOnline();
      if (!online) {
        result.errorMessage = 'Internet nahi hai. Connect karke retry karo.';
        return result;
      }

      // 1. Generic pending operations (vehicle, tyre, install, remove, hours)
      await _pushPendingOperations(result);

      // 2. Unsynced inspections (SyncHiveService)
      await _pushPendingInspections(result);

      // 3. Master data refresh (cache invalidate karo taaki fresh data mile)
      try {
        await MasterDataService().refreshMasterData();
        print('✅ ManualSyncService: MasterData refreshed');
      } catch (e) {
        print('⚠️ ManualSyncService: MasterData refresh failed — $e');
        // Non-fatal: purana cache chalega
      }

      print('✅ ManualSyncService: Sync complete — '
          '${result.successCount} synced, ${result.failCount} failed');
    } catch (e) {
      result.errorMessage = e.toString();
      print('⚠️ ManualSyncService.syncNow error: $e');
    } finally {
      _isSyncing = false;
    }

    return result;
  }

  // ─── Push generic pending operations ──────────────────────
  static Future<void> _pushPendingOperations(SyncResult result) async {
    final ops = OfflineHiveService.getPendingOperations();
    if (ops.isEmpty) {
      print('📋 No pending operations');
      return;
    }

    print('📋 Pushing ${ops.length} pending operations...');
    final cookie = await _getCookie?.call() ?? '';

    for (final op in ops) {
      try {
        final success = await _callApi(
          endpoint: op.endpoint,
          method: op.httpMethod,
          payload: Map<String, dynamic>.from(op.payload),
          cookie: cookie,
        );

        if (success) {
          await OfflineHiveService.markOperationSynced(op.id);
          result.successCount++;
          print('✅ Synced [${op.opType}] — ${op.id}');
        } else {
          await OfflineHiveService.incrementRetryCount(op.id,
              error: 'API returned failure');
          result.failCount++;
          result.failedOps.add(op.opType);
          print('⚠️ Failed [${op.opType}]');
        }
      } catch (e) {
        await OfflineHiveService.incrementRetryCount(op.id, error: e.toString());
        result.failCount++;
        result.failedOps.add(op.opType);
        print('❌ Error syncing [${op.opType}]: $e');
      }
    }
  }

  // ─── Push pending inspections (SyncHiveService) ───────────
  static Future<void> _pushPendingInspections(SyncResult result) async {
    final unsynced = SyncHiveService.getUnsyncedList();
    if (unsynced.isEmpty) {
      print('📋 No pending inspections');
      return;
    }

    print('📋 Pushing ${unsynced.length} pending inspections...');
    final cookie = await _getCookie?.call() ?? '';

    for (final ins in unsynced) {
      try {
        final success = await _callApi(
          endpoint: '/api/Inspection/InspectTireMobile',
          method: 'POST',
          payload: ins.toMap(),
          cookie: cookie,
        );

        if (success) {
          await SyncHiveService.markAsSynced(ins.id);
          result.successCount++;
          print('✅ Inspection synced: ${ins.vehicleNumber}');
        } else {
          result.failCount++;
          result.failedOps.add('inspection:${ins.vehicleNumber}');
          print('⚠️ Inspection sync failed: ${ins.vehicleNumber}');
        }
      } catch (e) {
        result.failCount++;
        print('❌ Inspection sync error: $e');
      }
    }
  }

  // ─── HTTP call helper ──────────────────────────────────────
  static Future<bool> _callApi({
    required String endpoint,
    required String method,
    required Map<String, dynamic> payload,
    required String cookie,
  }) async {
    if (_baseUrl == null) return false;

    final uri = Uri.parse('$_baseUrl$endpoint');
    final headers = {
      'Content-Type': 'application/json',
      if (cookie.isNotEmpty) 'Cookie': cookie,
    };
    final body = jsonEncode(payload);

    final response = method.toUpperCase() == 'PUT'
        ? await http.put(uri, headers: headers, body: body)
        .timeout(const Duration(seconds: 30))
        : await http.post(uri, headers: headers, body: body)
        .timeout(const Duration(seconds: 30));

    print('📡 [$method] $endpoint → ${response.statusCode}');
    return response.statusCode >= 200 && response.statusCode < 300;
  }

  // ─── Internet check ───────────────────────────────────────
  static Future<bool> isOnline() async {
    final results = await Connectivity().checkConnectivity();
    return results.any((r) => r != ConnectivityResult.none);
  }

  // ─── Pending count (badge ke liye) ───────────────────────
  static int pendingCount() => OfflineHiveService.pendingOperationsCount() +
      SyncHiveService.unsyncedCount();

  static bool get isSyncing => _isSyncing;
}

// ─── Result class ─────────────────────────────────────────────
class SyncResult {
  int successCount = 0;
  int failCount    = 0;
  List<String> failedOps = [];
  String? errorMessage;
  bool alreadyRunning;

  SyncResult({this.alreadyRunning = false});

  bool get isSuccess => errorMessage == null && !alreadyRunning && failCount == 0;
  bool get hasPartialSuccess => successCount > 0 && failCount > 0;
  int  get totalProcessed => successCount + failCount;

  String get message {
    if (alreadyRunning)  return 'Synced';
    if (errorMessage != null) return errorMessage!;
    if (totalProcessed == 0)  return 'Haven not pending data';
    if (isSuccess)            return '$successCount items successfully synced ✅';
    if (hasPartialSuccess)    return '$successCount synced, $failCount failed ⚠️';
    return '$failCount items sync nahi hue ❌';
  }
}