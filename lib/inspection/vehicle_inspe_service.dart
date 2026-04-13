import 'dart:convert';
import 'package:emtrack/inspection/vehicle_inspe_model.dart';
import 'package:emtrack/services/api_constants.dart';
import 'package:emtrack/utils/hive_service.dart';
import 'package:emtrack/utils/offline_manager.dart';
import 'package:hive/hive.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;

class VehicleInspeService {
  static const _inspectionBox = 'inspections_cache';

  Future<bool> submitInspection({
    required Map<String, dynamic> vehicleData,
  }) async {
    final online = await OfflineManager.isOnline();
    if (!online) {
      // Queue offline
      await HiveService.addPendingOperation(
        opType: 'update_inspection',
        payload: vehicleData,
        endpoint: '/api/Inspection/UpdateInspection/',
      );
      print('📦 Inspection queued offline');
      return true; // treat as success — will sync later
    }
    return await _submitOnline(vehicleData);
  }

  Future<bool> _submitOnline(Map<String, dynamic> vehicleData) async {
    try {
      final headers = await SecureStorage.authHeaders();
      final url = Uri.parse(
        "https://emtrackotrapi-staging.azurewebsites.net/api/Inspection/UpdateInspection/",
      );
      final response = await http.put(
        url,
        headers: headers,
        body: jsonEncode(vehicleData),
      );
      print("🟡 STATUS => ${response.statusCode}");
      if (response.statusCode == 200) return true;
      if (response.statusCode == 401) return false;
      return false;
    } catch (e) {
      print("❌ submitInspection exception: $e — queuing offline");
      await HiveService.addPendingOperation(
        opType: 'update_inspection',
        payload: vehicleData,
        endpoint: '/api/Inspection/UpdateInspection/',
      );
      return true;
    }
  }

  Future<bool> updateHours(String vehicleId, String hours) async {
    final online = await OfflineManager.isOnline();
    if (!online) {
      await HiveService.addPendingOperation(
        opType: 'update_hours',
        payload: {'vehicleId': vehicleId, 'hours': hours},
        endpoint: '/api/Vehicle/UpdateHours',
      );
      return true;
    }
    await Future.delayed(const Duration(seconds: 1));
    return true;
  }

  /// GET Inspection — API first, Hive cache fallback
  Future<VehicleInspectionResponse?> getInspectionRecord(String vehicleId) async {
    final online = await OfflineManager.isOnline();
    if (online) {
      final result = await _fetchInspectionFromApi(vehicleId);
      if (result != null) {
        // Cache the result in Hive for offline
        await _cacheInspection(vehicleId, result);
      }
      return result;
    }
    // Offline — return cached
    return await _getCachedInspection(vehicleId);
  }

  Future<VehicleInspectionResponse?> _fetchInspectionFromApi(String vehicleId) async {
    try {
      final headers = await SecureStorage.authHeaders();
      final url = Uri.parse(
        "${ApiConstants.baseUrl}/api/Inspection/GetInspectionRecordForVehicle/$vehicleId",
      );
      final response = await http.get(url, headers: headers)
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final jsonData = jsonDecode(response.body);
        if (jsonData["didError"] == true) return null;
        return VehicleInspectionResponse.fromJson(jsonData);
      }
      return null;
    } catch (e) {
      print("❌ getInspectionRecord API error: $e");
      return null;
    }
  }

  Future<void> _cacheInspection(
      String vehicleId, VehicleInspectionResponse resp) async {
    try {
      final box = Hive.box<String>('inspections_cache');
      await box.put(vehicleId, jsonEncode(resp.toJson()));
    } catch (_) {}
  }

  Future<VehicleInspectionResponse?> _getCachedInspection(String vehicleId) async {
    try {
      final box = Hive.box<String>('inspections_cache');
      final raw = box.get(vehicleId);
      if (raw == null) return null;
      return VehicleInspectionResponse.fromJson(jsonDecode(raw));
    } catch (_) {
      return null;
    }
  }
}
