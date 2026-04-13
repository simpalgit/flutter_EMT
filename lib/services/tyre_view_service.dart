import 'dart:convert';
import 'package:emtrack/models/masterDataMobileModel/master_model.dart';
import 'package:emtrack/services/global_logout_handler.dart';
import 'package:emtrack/utils/hive_service.dart';
import 'package:emtrack/utils/offline_manager.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:emtrack/models/tyre_view_model.dart';
import '../utils/secure_storage.dart';

class TyreViewService {
  final String tyreBaseUrl =
      "https://emtrackotrapi-staging.azurewebsites.net/api/Tire";
  final String masterBaseUrl =
      "https://emtrackotrapi-staging.azurewebsites.net/api/MasterData";

  /// Fetch tyre details by ID — Hive first, API fallback
  Future<TyreViewModel> fetchTyreDetailsById(int tireId) async {
    // ── 1. Try Hive first (works offline too) ────────────────────────────
    final hiveRaw = HiveServiceLookup.getTireById(tireId);
    if (hiveRaw != null) {
      print('📦 TyreViewService: tireId=$tireId from Hive');
      // Background refresh only if online
      _refreshTyreInBackground(tireId);
      return TyreViewModel.fromJson(hiveRaw);
    }

    // ── 2. Offline with no cache ─────────────────────────────────────────
    final online = await OfflineManager.isOnline();
    if (!online) {
      throw Exception("Offline — tyre data not cached yet. Please sync first.");
    }

    return await _fetchTyreFromApi(tireId);
  }

  Future<TyreViewModel> _fetchTyreFromApi(int tireId) async {
    final url = Uri.parse('$tyreBaseUrl/GetById/$tireId');
    final cookie = await SecureStorage.getCookie();
    if (cookie == null || cookie.isEmpty) {
      throw Exception("Auth cookie not found. Please login again.");
    }
    final response = await http.get(url, headers: {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'Cookie': cookie,
    });
    if (response.statusCode == 200) {
      final jsonMap = json.decode(response.body);
      final model = jsonMap['model'] as Map<String, dynamic>;
      // Cache in Hive for offline
      await HiveService.saveOfflineTyre(Map<String, dynamic>.from(model));
      return TyreViewModel.fromJson(model);
    } else if (response.statusCode == 401 || response.statusCode == 403) {
      Get.find<GlobalLogoutHandler>().forceLogout();
      throw Exception("Session expired");
    } else {
      throw Exception("Failed to load tyre. Status: ${response.statusCode}");
    }
  }

  void _refreshTyreInBackground(int tireId) async {
    try {
      final online = await OfflineManager.isOnline();
      if (!online) return;
      await _fetchTyreFromApi(tireId);
      print('✅ TyreViewService: tireId=$tireId refreshed in background');
    } catch (_) {}
  }

  /// Fetch master data — Hive cache first, API fallback
  Future<MasterModel> fetchMasterData() async {
    final cached = HiveService.getMasterData();
    if (cached != null && cached.isNotEmpty) {
      print('📦 TyreViewService: MasterData from Hive cache');
      _refreshMasterInBackground();
      return MasterModel.fromJson(cached);
    }
    return await _fetchMasterFromApi();
  }

  Future<MasterModel> _fetchMasterFromApi() async {
    final online = await OfflineManager.isOnline();
    if (!online) {
      throw Exception("Offline — master data not cached. Please sync first.");
    }
    final url = Uri.parse('$masterBaseUrl/GetMasterDataMobile');
    final cookie = await SecureStorage.getCookie();
    if (cookie == null || cookie.isEmpty) {
      throw Exception("Auth cookie not found. Please login again.");
    }
    final response = await http.get(url, headers: {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'Cookie': cookie,
    });
    if (response.statusCode == 200) {
      final jsonMap = json.decode(response.body);
      final data = jsonMap['model'] as Map<String, dynamic>;
      await HiveService.saveMasterData(data);
      return MasterModel.fromJson(data);
    } else if (response.statusCode == 401 || response.statusCode == 403) {
      Get.find<GlobalLogoutHandler>().forceLogout();
      throw Exception("Session expired");
    } else {
      throw Exception("Failed to load master data. Status: ${response.statusCode}");
    }
  }

  void _refreshMasterInBackground() async {
    try {
      await _fetchMasterFromApi();
      print('✅ TyreViewService: MasterData refreshed in background');
    } catch (e) {
      print('⚠️ TyreViewService: Background master refresh failed: $e');
    }
  }
}
