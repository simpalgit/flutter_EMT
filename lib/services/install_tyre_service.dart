import 'dart:convert';
import 'package:emtrack/services/api_constants.dart';
import 'package:emtrack/services/offline_hive_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:http/http.dart' as http;

class InstallTyreService {

  // ═══════════════════════════════════════════════════════════
  //  Submit — try API, fail → Hive pending queue
  // ═══════════════════════════════════════════════════════════
  Future<bool> submitInspection(Map<String, dynamic> data) async {
    // inspectionDate DateTime → String
    if (data['inspectionDate'] is DateTime) {
      data['inspectionDate'] =
          (data['inspectionDate'] as DateTime).toIso8601String();
    }

    // ── 1. Network try ────────────────────────────────────────
    bool apiSuccess = false;
    String? apiError;

    try {
      apiSuccess = await _callApi(data);
    } catch (e) {
      apiError = e.toString();
      print('⚠️ InstallTyre API failed: $e');
    }

    if (apiSuccess) return true;

    // ── 2. Offline queue mein save karo ──────────────────────
    await OfflineHiveService.addPendingOperation(
      opType:     'installTyre',
      payload:    data,
      endpoint:   '/api/Inspection/InstallTire',
      httpMethod: 'PUT',
    );
    print('📦 InstallTyre saved offline (will sync later)');

    // Caller ko pata chale ki offline save hua — true return karo
    // Controller isse "offline success" manega
    throw _OfflineSavedException('Saved offline: ${apiError ?? 'no network'}');
  }

  // ─── Raw API call ─────────────────────────────────────────
  Future<bool> _callApi(Map<String, dynamic> data) async {
    final cookie = await SecureStorage.getCookie();
    if (cookie == null || cookie.isEmpty) {
      throw Exception('Session expired.');
    }

    final url = Uri.parse(
        '${ApiConstants.baseUrl}/api/Inspection/InstallTire');
    final headers = {
      'Content-Type': 'application/json',
      'Accept':       'application/json',
      'Cookie':       cookie,
    };

    print('📤 InstallTyre PAYLOAD => ${jsonEncode(data)}');

    final response =
    await http.put(url, headers: headers, body: jsonEncode(data));

    print('📡 InstallTyre STATUS: ${response.statusCode}');
    print('📥 InstallTyre BODY: ${response.body}');

    if (response.statusCode == 200) {
      final decoded = jsonDecode(response.body);
      if (decoded['didError'] == false) return true;
      throw Exception(decoded['errorMessage'] ?? 'Backend error');
    }

    if (response.statusCode == 401 || response.statusCode == 403) {
      await SecureStorage.clearCookie();
      throw Exception('Session expired.');
    }

    throw Exception('Failed with status ${response.statusCode}');
  }
}

// Internal exception — offline save hua, caller ko alag handle karna hai
class _OfflineSavedException implements Exception {
  final String message;
  _OfflineSavedException(this.message);
  @override
  String toString() => message;
}
