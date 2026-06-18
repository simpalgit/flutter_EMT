import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:emtrack/services/api_constants.dart';
import 'package:emtrack/services/global_logout_handler.dart';
import 'package:emtrack/services/offline_hive_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import '../models/vehicle_model.dart';
import 'package:emtrack/utils/app_logger.dart';


class VehicleService {

  Future<int?> createVehicle(VehicleModel vehicle) async {
    // ── 1. Check connectivity ────────────────────────────────
    final results = await Connectivity().checkConnectivity();
    final isOnline = results.any((r) => r != ConnectivityResult.none);

    if (isOnline) {
      try {
        final vehicleId = await _callCreateApi(vehicle);
        return vehicleId; // positive id from server
      } catch (e) {
        // Network call failed even though online (timeout, server error, etc.)
        // Fallback to offline
        return await _saveOffline(vehicle);
      }
    } else {
      // No internet — save offline directly
      return await _saveOffline(vehicle);
    }
  }

  // ── Online API call ───────────────────────────────────────
  Future<int?> _callCreateApi(VehicleModel vehicle) async {
    final url = Uri.parse('${ApiConstants.baseUrl}/api/Vehicle/Create');
    final cookie = await SecureStorage.getCookie();
    if (cookie == null || cookie.isEmpty) {
      throw Exception('Unauthorized: No cookie found.');
    }
    final body = jsonEncode(vehicle.toJson());

    final response = await http
        .post(
      url,
      headers: {'Content-Type': 'application/json', 'Cookie': cookie},
      body: body,
    )
        .timeout(const Duration(seconds: 20));

    if (response.statusCode == 401 || response.statusCode == 403) {
      Get.find<GlobalLogoutHandler>().forceLogout();
      return null;
    }


    if (response.statusCode == 200 || response.statusCode == 201) {
      final jsonResp = jsonDecode(response.body);
      if (jsonResp['didError'] == false) {
        return jsonResp['insertedId'] as int;
      }
      throw Exception(jsonResp['errorMessage'] ?? 'Unknown error');
    }

    throw Exception('Server error ${response.statusCode}');
  }

  // ── Offline save ──────────────────────────────────────────
  Future<int> _saveOffline(VehicleModel vehicle) async {
    final payload = vehicle.toJson();

    // ✅ FIX: Extra fields ensure karo jo VehicleHiveModel ko chahiye
    payload['tireSizeName'] = vehicle.tireSize ?? '';
    payload['tireSize']     = vehicle.tireSize ?? '';
    payload['trackingMethod'] = vehicle.trackingMethod ?? vehicle.mileageType ?? 1;
    payload['typeName']     = vehicle.typeName ?? '';
    payload['manufacturerName'] = vehicle.manufacturer ?? '';

    // 1. Hive vehicleBox mein save karo (tempId negative timestamp)
    final tempIdStr = await OfflineHiveService.saveOfflineVehicle(payload);
    final tempId = int.parse(tempIdStr); // negative number

    // 2. Pending operations queue mein daalo (sync ke liye)
    await OfflineHiveService.addPendingOperation(
      opType: 'createVehicle',
      payload: payload,
      endpoint: '/api/Vehicle/Create',
      httpMethod: 'POST',
    );

    return tempId; // negative → caller knows it's offline
  }
}