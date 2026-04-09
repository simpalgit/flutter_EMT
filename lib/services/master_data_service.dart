import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:emtrack/services/api_constants.dart';
import 'package:emtrack/services/global_logout_handler.dart';
import 'package:emtrack/utils/local_storage_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;

class MasterDataService {
  // ════════════════════════════════════════════════════════════════════════════
  // 📦 FETCH MASTER DATA — Local pehle, API background mein
  // ════════════════════════════════════════════════════════════════════════════

  Future<Map<String, dynamic>> fetchMasterData() async {
    // ── STEP 1: Local SharedPrefs se pehle lo (instant) ──────────────────
    final localData = await LocalStorageService.getMasterData();
    if (localData != null && localData.isNotEmpty) {
      print("📦 MasterData from local cache");

      // Background mein refresh karo — await nahi karte
      _refreshInBackground();

      return localData;
    }

    // ── STEP 2: Local mein nahi hai — internet check karo ─────────────────
    final conn = await Connectivity().checkConnectivity();
    if (conn == ConnectivityResult.none) {
      print("📴 Offline + No local master data");
      throw Exception("No internet and no cached master data. Please connect once.");
    }

    // ── STEP 3: API se lo aur save karo ───────────────────────────────────
    return await _fetchFromApi();
  }

  // ── Background mein API se refresh karo ─────────────────────────────────
  void _refreshInBackground() async {
    try {
      final conn = await Connectivity().checkConnectivity();
      if (conn == ConnectivityResult.none) return;

      final fresh = await _fetchFromApi();
      await LocalStorageService.saveMasterData(fresh);
      print("✅ MasterData refreshed in background");
    } catch (e) {
      print("⚠️ Background master refresh failed: $e");
    }
  }

  // ── API se fetch karo ─────────────────────────────────────────────────────
  Future<Map<String, dynamic>> _fetchFromApi() async {
    final url = Uri.parse(
      '${ApiConstants.baseUrl}/api/MasterData/GetMasterDataMobile',
    );

    final cookie = await SecureStorage.getCookie();

    final response = await http.get(
      url,
      headers: {
        'Content-Type': 'application/json',
        if (cookie != null) 'Cookie': cookie,
      },
    );

    print('📡 MasterData STATUS: ${response.statusCode}');

    if (response.statusCode == 200) {
      final json = jsonDecode(response.body);

      if (json['didError'] == true) {
        throw Exception(json['errorMessage'] ?? 'Unknown server error');
      }

      final data = json['model'] as Map<String, dynamic>;

      // Save karo future ke liye
      await LocalStorageService.saveMasterData(data);
      print("✅ MasterData saved to local");

      return data;
    }

    if (response.statusCode == 401 || response.statusCode == 403) {
      print("🔐 SESSION EXPIRED");
      Get.find<GlobalLogoutHandler>().forceLogout();
      throw Exception("Session expired");
    }

    throw Exception('Master data failed (${response.statusCode})');
  }
}