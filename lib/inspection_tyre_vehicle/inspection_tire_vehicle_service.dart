import 'package:emtrack/utils/hive_service.dart';
import 'package:emtrack/utils/offline_manager.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:emtrack/services/api_constants.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;

class InspectionTireVehicleService {
  /// Fetch vehicle numbers — Hive first, API in background
  Future<List<String>> fetchVehicles() async {
    final parentAccountIdStr = await SecureStorage.getParentAccountId();
    final int? pId = int.tryParse(parentAccountIdStr ?? '');

    // ─── Local data (instant) ────────────────────────────────────────────
    final local = HiveService.getVehicles(parentAccountId: pId);
    if (local.isNotEmpty) {
      return local
          .map((v) => (v['vehicleNumber'] ?? '').toString())
          .where((s) => s.isNotEmpty)
          .toList();
    }

    // ─── Fallback: nothing in Hive, try API ──────────────────────────────
    final online = await OfflineManager.isOnline();
    if (!online) return [];

    try {
      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) return [];
      final url = Uri.parse(
        '${ApiConstants.baseUrl}${ApiConstants.getVehicleByUser(pId ?? 0)}',
      );
      final resp = await http.get(url, headers: {
        'Content-Type': 'application/json',
        'Cookie': cookie,
      }).timeout(const Duration(seconds: 10));
      if (resp.statusCode == 200) {
        final json = jsonDecode(resp.body);
        final list = json['model'] as List? ?? [];
        return list
            .map((v) => (v['vehicleNumber'] ?? '').toString())
            .where((s) => s.isNotEmpty)
            .toList();
      }
    } catch (e) {
      print('⚠️ fetchVehicles API error: $e');
    }
    return [];
  }

  /// Fetch tyre serial numbers — Hive first, API in background
  Future<List<String>> fetchTyres() async {
    final parentAccountIdStr = await SecureStorage.getParentAccountId();
    final int? pId = int.tryParse(parentAccountIdStr ?? '');

    final local = HiveService.getAllTires(parentAccountId: pId);
    if (local.isNotEmpty) {
      return local
          .map((t) => (t['tireSerialNo'] ?? '').toString())
          .where((s) => s.isNotEmpty)
          .toList();
    }

    final online = await OfflineManager.isOnline();
    if (!online) return [];

    try {
      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) return [];
      final url = Uri.parse(
        '${ApiConstants.baseUrl}${ApiConstants.getTyresByAccount}?parentAccountId=$pId',
      );
      final resp = await http.get(url, headers: {
        'Content-Type': 'application/json',
        'Cookie': cookie,
      }).timeout(const Duration(seconds: 10));
      if (resp.statusCode == 200) {
        final json = jsonDecode(resp.body);
        final list = json['model'] as List? ?? [];
        return list
            .map((t) => (t['tireSerialNo'] ?? '').toString())
            .where((s) => s.isNotEmpty)
            .toList();
      }
    } catch (e) {
      print('⚠️ fetchTyres API error: $e');
    }
    return [];
  }
}
