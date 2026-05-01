import 'dart:convert';
import 'package:emtrack/services/global_logout_handler.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import '../models/all_vehicle_account_model.dart';
import '../utils/secure_storage.dart';
import 'api_constants.dart';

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

      print("🔥 DEBUG PARENT ID => $parentAccountId");

      // ================= COOKIE =================
      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) {
        throw Exception("Session expired. Please login again.");
      }

      // ================= URL (working endpoint) =================
      final url = Uri.parse(
        "${ApiConstants.baseUrl}/api/Vehicle/GetVehicleByUser/$parentAccountId/$pageNumber?timeStamp=$timeStamp",
      );

      print("🌐 FINAL URL => $url");

      // ================= API CALL =================
      final response = await http.get(
        url,
        headers: {"Accept": "application/json", "Cookie": cookie},
      );

      print("📡 STATUS CODE => ${response.statusCode}");
      print("📦 RESPONSE BODY => ${response.body}");

      // ================= SESSION EXPIRED =================
      if (response.statusCode == 401 || response.statusCode == 403) {
        print("🔐 SESSION EXPIRED");
        Get.find<GlobalLogoutHandler>().forceLogout();
        return [];
      }

      // ================= SUCCESS =================
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);

        if (decoded == null) {
          print("⚠️ Empty response from server");
          return [];
        }

        if (decoded['didError'] == true) {
          print("⚠️ Server error: ${decoded['errorMessage']}");
          return [];
        }

        if (decoded['model'] == null) {
          return [];
        }

        final List list = decoded['model'];
        final vehicles = list
            .map((e) => AccountVehicleModel.fromJson(e as Map<String, dynamic>))
            .toList();

        print("✅ VEHICLES COUNT => ${vehicles.length}");
        return vehicles;
      }

      // ================= OTHER ERRORS =================
      print("❌ Unexpected status: ${response.statusCode}");
      throw Exception("Failed to load vehicles (${response.statusCode})");
    } catch (e, s) {
      print("🔥 AllVehicleService Error => $e");
      print("STACK TRACE => $s");
      rethrow;
    }
  }
}