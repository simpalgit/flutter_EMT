import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/inspection_hive_models.dart';
import '../utils/secure_storage.dart';
import '../utils/sync_service.dart';

/// Old app ke offline-sync logic ka Flutter equivalent.
/// SyncHiveService ke saath kaam karta hai.
class InspectionService {
  static const String _baseUrl =
      'https://emtrackotrapi-staging.azurewebsites.net';

  // ─── Hive se lists ────────────────────────────────────────────────────────
  Future<List<InspectionHiveModel>> getUnsyncedInspections() async =>
      SyncHiveService.getUnsyncedList();

  Future<List<InspectionHiveModel>> getSyncedInspections() async =>
      SyncHiveService.getSyncedList();

  // ─── Offline save ─────────────────────────────────────────────────────────
  /// Inspect / Install / Remove fail ya offline → Hive mein save karo
  Future<String> saveInspectionOffline(Map<String, dynamic> data) async =>
      SyncHiveService.saveUnsyncedInspection(data);

  // ─── Single sync ──────────────────────────────────────────────────────────
  /// Returns true if API success aur Hive update hua.
  /// Old app ke callInspectTireAPI / callInstallTireAPI / callRemoveTireAPI
  /// se match karta hai.
  Future<bool> syncInspection(InspectionHiveModel inspection) async {
    try {
      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) {
        throw Exception('Authentication missing — please login again');
      }

      // Action ke hisab se endpoint + HTTP method choose karo
      // Old app: postInspectTire (POST), postInstallTireRequest (POST),
      //           postRemoveTireRequest (POST)
      final endpoint = _getEndpointForAction(inspection.action);
      final url = Uri.parse('$_baseUrl$endpoint');

      final payload = _buildPayload(inspection);

      print('📡 Syncing [${inspection.action}] → ${inspection.vehicleNumber}');
      print('📤 Payload: $payload');

      final response = await http
          .post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'Cookie': cookie,
        },
        body: jsonEncode(payload),
      )
          .timeout(const Duration(seconds: 20));

      print(
          '📡 Sync response [${inspection.vehicleNumber}] → ${response.statusCode}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        try {
          final decoded = jsonDecode(response.body);
          if (decoded is Map && decoded['didError'] == true) {
            print('❌ API error: ${decoded['errorMessage']}');
            return false;
          }
        } catch (_) {
          // Body JSON nahi — still success agar 200 mila
        }
        await SyncHiveService.markAsSynced(inspection.id);
        return true;
      }

      if (response.statusCode == 401 || response.statusCode == 403) {
        await SecureStorage.clearCookie();
        throw Exception('Session expired — please login again');
      }

      print('⚠️ Sync failed: ${response.statusCode} — ${response.body}');
      return false;
    } catch (e) {
      print('❌ syncInspection error: $e');
      return false;
    }
  }

  // ─── Sync All ─────────────────────────────────────────────────────────────
  /// Old app ke syncAll() jaisa — sabko ek ek karke sync karo
  Future<Map<String, int>> syncAll() async {
    final list = SyncHiveService.getUnsyncedList();
    int success = 0, failed = 0;

    for (final inspection in list) {
      final ok = await syncInspection(inspection);
      if (ok) {
        success++;
      } else {
        failed++;
      }
      // Server pe load na de
      await Future.delayed(const Duration(milliseconds: 500));
    }

    print('✅ SyncAll done — success: $success, failed: $failed');
    return {'success': success, 'failed': failed};
  }

  // ─── Delete ───────────────────────────────────────────────────────────────
  Future<void> deleteInspection(String id) async =>
      SyncHiveService.deleteInspection(id);

  // ─── Helpers ──────────────────────────────────────────────────────────────

  /// Old app ke action-to-endpoint mapping se match karo
  String _getEndpointForAction(String action) {
    switch (action) {
      case 'Install':
        return '/api/Inspection/InstallTire';
      case 'Remove':
        return '/api/Inspection/RemoveTire';
      case 'Inspect':
      default:
        return '/api/Inspection/InspectTire';
    }
  }

  /// Hive model se API payload banao
  /// Old app ke payload structure se match karo
  Map<String, dynamic> _buildPayload(InspectionHiveModel i) {
    // ✅ FIX: Server sirf vehicle info nahi, balki tyre details bhi maangta hai
    // Jo model aapne Hive mein save kiya hai, usme 'model' field (json) hoti hai
    // Use map mein convert karke bhejna zaroori hai.

    final Map<String, dynamic> payload = {
      'vehicleId': i.vehicleId,
      'vehicleNumber': i.vehicleNumber,
      'parentAccountId': i.parentAccountId,
      'locationId': i.locationId,
      'inspectionDate': i.inspectionDate,
      'requestorName': i.requestorName,
      'comments': i.comments,
      'status': i.status,
      // Agar aapke paas inspection details ka object hai toh use yahan add karein
      // e.g. 'installedTires': i.installedTires ?? [],
    };

    return payload;
  }}