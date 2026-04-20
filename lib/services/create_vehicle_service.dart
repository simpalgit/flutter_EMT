import 'dart:convert';
import 'package:emtrack/services/api_constants.dart';
import 'package:emtrack/services/global_logout_handler.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import '../models/vehicle_model.dart';

class VehicleService {
  Future<int?> createVehicle(VehicleModel vehicle) async {
    return await _callCreateApi(vehicle);
  }

  Future<int?> _callCreateApi(VehicleModel vehicle) async {
    final url = Uri.parse('${ApiConstants.baseUrl}/api/Vehicle/Create');
    final cookie = await SecureStorage.getCookie();
    if (cookie == null || cookie.isEmpty) {
      throw Exception('Unauthorized: No cookie found.');
    }
    final body = jsonEncode(vehicle.toJson());
    print("📤 CREATE VEHICLE REQUEST: $body");

    final response = await http.post(
      url,
      headers: {'Content-Type': 'application/json', 'Cookie': cookie},
      body: body,
    );

    if (response.statusCode == 401 || response.statusCode == 403) {
      Get.find<GlobalLogoutHandler>().forceLogout();
      return null;
    }

    print("📡 STATUS: ${response.statusCode}");

    if (response.statusCode == 200 || response.statusCode == 201) {
      final jsonResp = jsonDecode(response.body);
      if (jsonResp['didError'] == false) {
        return jsonResp['insertedId'] as int;
      }
      throw Exception(jsonResp['errorMessage'] ?? 'Unknown error');
    }

    throw Exception('Server error ${response.statusCode}');
  }
}
