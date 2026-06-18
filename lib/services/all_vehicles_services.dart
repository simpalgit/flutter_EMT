import 'dart:convert';
import 'package:emtrack/services/global_logout_handler.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import '../models/all_vehicle_account_model.dart';
import '../utils/secure_storage.dart';
import 'api_constants.dart';
import 'package:emtrack/utils/app_logger.dart';

class AllVehicleService {
  Future<List<AccountVehicleModel>> getVehiclesByAccount({
    required int parentAccountId,
    int pageNumber = 0,
    int timeStamp = 0,
  }) async {
    try {
      // ================= PARENT ID CHECK =================
      if (parentAccountId == 0) {
        throw Exception("Invalid parentAccountId");
      }


      // ================= COOKIE =================
      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) {
        throw Exception("Session expired. Please login again.");
      }

      // ================= URL (working endpoint) =================
      final url = Uri.parse(
        "${ApiConstants.baseUrl}/api/Vehicle/GetVehicleByUser/$parentAccountId/$pageNumber?timeStamp=$timeStamp",
      );


      // ================= API CALL =================
      final response = await http.get(
        url,
        headers: {"Accept": "application/json", "Cookie": cookie},
      );


      // ================= SESSION EXPIRED =================
      if (response.statusCode == 401 || response.statusCode == 403) {
        Get.find<GlobalLogoutHandler>().forceLogout();
        return [];
      }

      // ================= SUCCESS =================
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);

        if (decoded == null) {
          return [];
        }

        if (decoded['didError'] == true) {
          return [];
        }

        if (decoded['model'] == null) {
          return [];
        }

        final List list = decoded['model'];
        final vehicles = list
            .map((e) => AccountVehicleModel.fromJson(e as Map<String, dynamic>))
            .toList();

        return vehicles;
      }

      // ================= OTHER ERRORS =================
      throw Exception("Failed to load vehicles (${response.statusCode})");
    } catch (e, s) {
      rethrow;
    }
  }
}