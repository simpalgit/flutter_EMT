import 'dart:convert';
import 'dart:io';
import 'package:emtrack/services/api_constants.dart';
import 'package:emtrack/services/global_logout_handler.dart';
import 'package:emtrack/utils/hive_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import '../models/vehicle_model.dart';

class VehicleService {
  /// Real internet check — WiFi connected hone se kaam nahi chalta
  Future<bool> _isOnline() async {
    try {
      final response = await http.get(
        Uri.parse('${ApiConstants.baseUrl}/health'),
      ).timeout(const Duration(seconds: 5));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<int?> createVehicle(VehicleModel vehicle) async {
    final online = await _isOnline();
    if (!online) {
      return await _saveVehicleLocally(vehicle);
    }

    try {
      return await _createVehicleOnServer(vehicle);
    } catch (e) {
      return await _saveVehicleLocally(vehicle);
    }
  }


  Future<int?> _saveVehicleLocally(VehicleModel vehicle) async {
    try {
      final localId = -(DateTime.now().millisecondsSinceEpoch);

      final vehicleMap = vehicle.toJson();
      vehicleMap['vehicleId'] = localId;
      vehicleMap['is_synced'] = false;
      vehicleMap['local_id']  = localId;
      vehicleMap['server_id'] = null;

      // 1. Hive mein save karo
      final box = HiveService.vehicleBox;
      await box.put(localId.toString(), jsonEncode(vehicleMap));
      HiveService.incrementVehicleCount();

      await HiveService.addPendingOperation(
        opType:   'CREATE_VEHICLE',
        payload:  vehicle.toJson(),
        endpoint: '/api/Vehicle/Create',
      );

      print('✅ Offline Vehicle saved locally: localId=$localId');
      return localId;
    } catch (e) {
      print('❌ Offline vehicle save error: $e');
      return null;
    }
  }

  /// Online: Server pe create karo
  Future<int?> _createVehicleOnServer(VehicleModel vehicle) async {
    final url = Uri.parse('${ApiConstants.baseUrl}/api/Vehicle/Create');

    final cookie = await SecureStorage.getCookie();
    if (cookie == null || cookie.isEmpty) {
      throw Exception('Unauthorized: No cookie found.');
    }

    final body = jsonEncode(vehicle.toJson());
    print('📤 REQUEST BODY: $body');

    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json', 'Cookie': cookie},
        body: body,
      );

      if (response.statusCode == 401 || response.statusCode == 403) {
        print('🔐 SESSION EXPIRED');
        Get.find<GlobalLogoutHandler>().forceLogout();
        return null;
      }

      print('📡 RESPONSE STATUS: ${response.statusCode}');
      print('📥 RESPONSE BODY: ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final jsonResp = jsonDecode(response.body);

        if (jsonResp['didError'] == false) {
          final serverId = jsonResp['insertedId'] as int;

          // Hive cache update karo server ID ke saath
          final vehicleMap        = vehicle.toJson();
          vehicleMap['vehicleId'] = serverId;
          vehicleMap['is_synced'] = true;
          vehicleMap['server_id'] = serverId;

          final box = HiveService.vehicleBox;
          await box.put(serverId.toString(), jsonEncode(vehicleMap));
          HiveService.incrementVehicleCount();

          return serverId;
        }

        throw Exception(jsonResp['errorMessage'] ?? 'Unknown error');
      }

      throw Exception('Server error ${response.statusCode}');
    } catch (e) {
      print('🚨 VEHICLE CREATE EXCEPTION: $e');
      return null;
    }
  }
}