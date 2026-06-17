import 'dart:convert';
import 'package:emtrack/models/statical_model.dart';
import 'package:emtrack/services/api_constants.dart';
import 'package:emtrack/services/api_service.dart';
import 'package:emtrack/services/global_logout_handler.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import '../models/home_model.dart';
import 'package:emtrack/utils/app_logger.dart';

class HomeService {
  static Future<List<Map<String, dynamic>>?> fetchVehicleRawList(
      String parentAccountId,
      ) async {
    try {
      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) return null;

      final uri = Uri.parse(
        "${ApiConstants.baseUrl}/api/Vehicle/GetVehicleByUser/$parentAccountId/0?timeStamp=0",
      );

      final resp = await http.get(
        uri,
        headers: {"Accept": "application/json", "Cookie": cookie},
      );


      if (resp.statusCode == 200) {
        final json = jsonDecode(resp.body);
        if (json['didError'] == true) return null;
        final List list = json['model'] ?? [];
        return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      }
      return null;
    } catch (e) {
      AppLogger.d("fetchVehicleRawList error: $e");
      return null;
    }
  }

  static Future<List<Map<String, dynamic>>?> fetchTyreRawList(
      String parentAccountId,
      ) async {
    try {
      final cookie = await SecureStorage.getCookie();
      if (cookie == null) return null;

      final uri = Uri.parse(
        "${ApiConstants.baseUrl}/api/Tire/GetTiresByAccount/$parentAccountId",
      );

      final resp = await http.get(
        uri,
        headers: {"Content-Type": "application/json", "Cookie": cookie},
      );

      if (resp.statusCode == 401 || resp.statusCode == 403) {
        await SecureStorage.clearCookie();
        Get.find<GlobalLogoutHandler>().forceLogout();
        return null;
      }

      if (resp.statusCode == 200) {
        final json = jsonDecode(resp.body);
        final List list = json['model'] ?? [];
        return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      }
      return null;
    } catch (e) {
      AppLogger.d("fetchTyreRawList error: $e");
      return null;
    }
  }


  static Future<HomeModel?> fetchHomeData() async {
    try {
      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) {
        throw Exception("Session expired. Please login again.");
      }

      final uri = Uri.parse("${ApiConstants.baseUrl}/api/Home");
      final resp = await http.get(
        uri,
        headers: {
          "Content-Type": "application/json",
          "Accept": "application/json",
          "Cookie": cookie,
        },
      );

      AppLogger.d("DASHBOARD STATUS => ${resp.statusCode}");
      AppLogger.d("DASHBOARD BODY => ${resp.body}");

      if (resp.statusCode == 401 || resp.statusCode == 403) {
        await SecureStorage.clearCookie();
        AppLogger.d("🔐 SESSION EXPIRED");
        Get.find<GlobalLogoutHandler>().forceLogout();
        return null;
      }

      if (resp.statusCode == 200) {
        final decoded = jsonDecode(resp.body);

        if (decoded is String) {
          AppLogger.d(
            "⚠️ Home API returned plain GUID — building HomeModel from local storage",
          );
          return await _buildHomeModelFromLocal();
        }

        if (decoded is Map<String, dynamic>) {
          final payload = decoded['data'] ?? decoded;
          if (payload is Map<String, dynamic>) {
            return HomeModel.fromJson(payload);
          }
        }

        return null;
      }

      return null;
    } catch (e) {
      AppLogger.d('HomeService.fetchHomeData error: $e');
      return null;
    }
  }

  static Future<HomeModel?> _buildHomeModelFromLocal() async {
    try {
      final accountName = await SecureStorage.getParentAccountName() ?? '';
      final locationName = await SecureStorage.getLocationName() ?? '';
      final userName = await SecureStorage.getUserProfileName() ?? '';
      final userRole = await SecureStorage.getUserProfileRole() ?? '';

      AppLogger.d(
        "🏠 Building HomeModel from local => $accountName | $locationName | $userName",
      );

      return HomeModel(
        username: userName,
        parentAccount: accountName,
        location: locationName,
        role: userRole,
        lastInspection: '--',
        unsyncedInspections: 0,
        syncedInspections: 0,
        totalTyres: 0,
        vehicles: 0,
        appVersion: '1.0',
        imageUrl: '',
      );
    } catch (e) {
      AppLogger.d("_buildHomeModelFromLocal error: $e");
      return null;
    }
  }

  static Future<bool> syncInspections() async {
    try {
      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) {
        throw Exception("Session expired. Please login again.");
      }

      final uri = Uri.parse("${ApiConstants.baseUrl}/inspections/sync");
      final resp = await http.post(
        uri,
        headers: {
          "Content-Type": "application/json",
          "Accept": "application/json",
          "Cookie": cookie,
        },
      );

      if (resp.statusCode == 200) return true;

      if (resp.statusCode == 401 || resp.statusCode == 403) {
        await SecureStorage.clearCookie();
        Get.find<GlobalLogoutHandler>().forceLogout();
        return false;
      }

      return false;
    } catch (e) {
      AppLogger.d('HomeService.syncInspections error: $e');
      return false;
    }
  }

  static Future<int> fetchTyreCountByAccount(String parentAccountId) async {
    try {
      final cookie = await SecureStorage.getCookie();
      if (cookie == null) return 0;

      final uri = Uri.parse(
        "${ApiConstants.baseUrl}/api/Tire/GetTiresByAccount/$parentAccountId",
      );

      final resp = await http.get(
        uri,
        headers: {"Content-Type": "application/json", "Cookie": cookie},
      );

      if (resp.statusCode == 401 || resp.statusCode == 403) {
        await SecureStorage.clearCookie();
        Get.find<GlobalLogoutHandler>().forceLogout();
        return 0;
      }

      if (resp.statusCode == 200) {
        final json = jsonDecode(resp.body);
        final List list = json['model'] ?? [];
        return list.length;
      }

      return 0;
    } catch (e) {
      AppLogger.d("Tyre API exception $e");
      return 0;
    }
  }

  static Future<int> fetchVehicleCountByAccount(String parentAccountId) async {
    try {
      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) return 0;

      final uri = Uri.parse(
        "${ApiConstants.baseUrl}/api/Vehicle/GetVehicleByUser/$parentAccountId/0?timeStamp=0",
      );

      AppLogger.d("🌐 URL => $uri");

      final resp = await http.get(
        uri,
        headers: {"Accept": "application/json", "Cookie": cookie},
      );

      AppLogger.d("📡 STATUS => ${resp.statusCode}");
      AppLogger.d("📦 BODY => ${resp.body}");

      if (resp.statusCode == 200) {
        final json = jsonDecode(resp.body);
        if (json['didError'] == true) {
          AppLogger.d("Backend Error => ${json['errorMessage']}");
          return 0;
        }
        final List list = json['model'] ?? [];
        return list.length;
      }

      return 0;
    } catch (e) {
      AppLogger.d("🔥 Vehicle API exception => $e");
      return 0;
    }
  }

  static Future<DashboardModel?> fetchReportDashboardHomeData() async {
    final parentAccountId = await SecureStorage.getParentAccountId();
    final getLocationId = await SecureStorage.getLocationId();

    try {
      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) {
        throw Exception("Session expired. Please login again.");
      }

      int? locationIdInt;
      if (getLocationId != null && getLocationId.isNotEmpty) {
        final match = RegExp(r'^(\d+)').firstMatch(getLocationId);
        if (match != null) {
          locationIdInt = int.tryParse(match.group(1)!);
        }
      }

      // AppLogger.d("🔍 Dashboard API Request:");
      // AppLogger.d("   Account IDs: $parentAccountId");
      // AppLogger.d("   Raw Location IDs: $getLocationId");
      // AppLogger.d("   Parsed Location ID: $locationIdInt");

      final Map<String, dynamic> requestBody = {
        "accountIds": parentAccountId ?? "0",
        "locationIds": (locationIdInt != null && locationIdInt > 0)
            ? locationIdInt.toString()
            : "0",
      };

      AppLogger.d("📤 Request Body: $requestBody");

      final resp = await ApiService.postApi(
        endpoint: "/api/Report/GetReportDashboardData",
        body: requestBody,
      );

      AppLogger.d("📊 Dashboard API Response:");
      AppLogger.d("   Response: $resp");

      if (resp != null && resp['model'] != null) {
        final dashboard = DashboardModel.fromJson(resp["model"]);
        // AppLogger.d("✅ Dashboard Data:");
        // AppLogger.d("   Total Tires: ${dashboard.totalTiresCount}");
        // AppLogger.d("   Total Vehicles: ${dashboard.vehicleCount}");
        return dashboard;
      } else {
        AppLogger.d("❌ No model data in response");
        return null;
      }
    } catch (e) {
      // VAPT Fix #4 (Info): printStackTrace removed — no internal stack exposure in logs
      AppLogger.e('Dashboard API Exception', e);
      return null;
    }
  }

  // ✅ NEW METHOD — Account change pe direct IDs pass karo
  // SecureStorage pe depend nahi — race condition avoid
  static Future<DashboardModel?> fetchReportDashboardHomeDataWithIds({
    required String accountId,
    required String locationId,
  }) async {
    try {
      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) return null;

      final Map<String, dynamic> requestBody = {
        "accountIds": accountId,
        "locationIds": locationId,
      };

      AppLogger.d("📤 New Account Dashboard Request: $requestBody");

      final resp = await ApiService.postApi(
        endpoint: "/api/Report/GetReportDashboardData",
        body: requestBody,
      );

      AppLogger.d("📊 New Account Dashboard Response: $resp");

      if (resp != null && resp['model'] != null) {
        return DashboardModel.fromJson(resp["model"]);
      }
      return null;
    } catch (e) {
      AppLogger.d('❌ fetchReportDashboardHomeDataWithIds error: $e');
      return null;
    }
  }
}