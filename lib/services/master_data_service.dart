import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:emtrack/services/api_constants.dart';
import 'package:emtrack/services/global_logout_handler.dart';
import 'package:emtrack/utils/hive_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;

class MasterDataService {
  // ── Fetch from Hive first (instant), API in background ──────────────────
  Future<Map<String, dynamic>> fetchMasterData() async {
    final localData = HiveService.getMasterData();
    if (localData != null && localData.isNotEmpty) {
      print('📦 MasterData from Hive cache');
      // Background refresh
      _refreshInBackground();
      return localData;
    }

    final conn = await Connectivity().checkConnectivity();
    if (conn.first == ConnectivityResult.none) {
      throw Exception('No internet and no cached master data.');
    }

    return await fetchMasterDataFromApi();
  }

  // ── Force fetch from API (used by DownloadController) ───────────────────
  Future<Map<String, dynamic>> fetchMasterDataFromApi() async {
    final url = Uri.parse(
      '${ApiConstants.baseUrl}/api/MasterData/GetMasterDataMobile',
    );
    final cookie = await SecureStorage.getCookie();

    final response = await http.get(url, headers: {
      'Content-Type': 'application/json',
      if (cookie != null) 'Cookie': cookie,
    });

    print('📡 MasterData STATUS: ${response.statusCode}');

    if (response.statusCode == 200) {
      final json = jsonDecode(response.body);
      if (json['didError'] == true) {
        throw Exception(json['errorMessage'] ?? 'Unknown server error');
      }
      final data = json['model'] as Map<String, dynamic>;
      await HiveService.saveMasterData(data);
      print('✅ MasterData saved to Hive');
      return data;
    }

    if (response.statusCode == 401 || response.statusCode == 403) {
      Get.find<GlobalLogoutHandler>().forceLogout();
      throw Exception('Session expired');
    }

    throw Exception('Master data failed (${response.statusCode})');
  }

  void _refreshInBackground() async {
    try {
      final conn = await Connectivity().checkConnectivity();
      if (conn.first == ConnectivityResult.none) return;
      await fetchMasterDataFromApi();
      print('✅ MasterData refreshed in background');
    } catch (e) {
      print('⚠️ Background master refresh failed: $e');
    }
  }
}
