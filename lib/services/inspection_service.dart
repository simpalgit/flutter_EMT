import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/inspection_hive_models.dart';
import '../utils/secure_storage.dart';
import '../utils/sync_service.dart';

class InspectionService {
  static const String _baseUrl = 'https://emtrackotrapi-staging.azurewebsites.net';

  // ─── Hive se unsynced + synced list lao ──────────────────────────────────
  Future<List<InspectionHiveModel>> getUnsyncedInspections() async {
    return SyncHiveService.getUnsyncedList();
  }

  Future<List<InspectionHiveModel>> getSyncedInspections() async {
    return SyncHiveService.getSyncedList();
  }

  // ─── Naya inspection Hive me save karo ───────────────────────────────────
  /// Inspect/Install/Remove complete hone ke baad call karo
  /// [data] mein vehicleId, vehicleNumber, accountName, locationName etc. hona chahiye
  Future<String> saveInspectionOffline(Map<String, dynamic> data) async {
    return SyncHiveService.saveUnsyncedInspection(data);
  }

  // ─── Single inspection ko API pe sync karo ───────────────────────────────
  /// Returns true if sync successful
  Future<bool> syncInspection(InspectionHiveModel inspection) async {
    try {
      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) {
        throw Exception('Authentication missing — please login again');
      }

      // Payload banao (old app ke callInspectTireAPI se match karo)
      final payload = {
        'vehicleId':         inspection.vehicleId,
        'vehicleNumber':     inspection.vehicleNumber,
        'parentAccountId':   inspection.parentAccountId,
        'locationId':        inspection.locationId,
        'inspectionDate':    inspection.inspectionDate,
        'approverName':      inspection.approverName,
        'requestorName':     inspection.requestorName,
        'comments':          inspection.comments,
        'status':            inspection.status,
        'action':            inspection.action,
        'approverEmail':     inspection.approverEmail ?? '',
      };

      // Action ke hisab se endpoint choose karo
      final endpoint = _getEndpointForAction(inspection.action);
      final url = Uri.parse('$_baseUrl$endpoint');

      final response = await http.put(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Accept':       'application/json',
          'Cookie':       cookie,
        },
        body: jsonEncode(payload),
      ).timeout(const Duration(seconds: 15));

      print('📡 Sync [${inspection.vehicleNumber}] → ${response.statusCode}');

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map && decoded['didError'] == true) {
          print('❌ API error: ${decoded['errorMessage']}');
          return false;
        }
        // Hive me mark as synced
        await SyncHiveService.markAsSynced(inspection.id);
        return true;
      }

      if (response.statusCode == 401 || response.statusCode == 403) {
        throw Exception('Session expired — please login again');
      }

      print('⚠️ Sync failed: ${response.statusCode}');
      return false;
    } catch (e) {
      print('❌ syncInspection error: $e');
      return false;
    }
  }

  // ─── Saare unsynced inspections ek saath sync karo (Sync All) ────────────
  /// Returns: (successCount, failCount)
  Future<Map<String, int>> syncAll() async {
    final list = SyncHiveService.getUnsyncedList();
    int success = 0, failed = 0;

    for (final inspection in list) {
      final ok = await syncInspection(inspection);
      if (ok) success++; else failed++;
      // Ek ke baad ek — server pe load na de
      await Future.delayed(const Duration(milliseconds: 300));
    }

    print('✅ SyncAll done — success: $success, failed: $failed');
    return {'success': success, 'failed': failed};
  }

  // ─── Inspection delete karo (unsynced tab se) ────────────────────────────
  Future<void> deleteInspection(String id) async {
    await SyncHiveService.deleteInspection(id);
  }

  // ─── Action ke hisab se API endpoint ─────────────────────────────────────
  String _getEndpointForAction(String action) {
    switch (action) {
      case 'Install': return '/api/Inspection/InstallTire';
      case 'Remove':  return '/api/Inspection/RemoveTire';
      case 'Inspect':
      default:        return '/api/Inspection/InspectTire';
    }
  }
}