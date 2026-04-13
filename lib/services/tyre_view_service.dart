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

  /// Fetch tyre details by ID
  /// ✅ FIX: Hive (list data) has PARTIAL fields — tireStatusId, poNo,
  /// warrantyAdjustment, soldAmount, netCost, middleTread etc. are MISSING.
  /// So View screen MUST always call GetById API for complete data.
  /// Hive is only used as offline fallback.
  Future<TyreViewModel> fetchTyreDetailsById(int tireId) async {
    final online = await OfflineManager.isOnline();

    // ── 1. Online: always fetch FULL detail from API ──────────────────────
    if (online) {
      try {
        print('📦 TyreViewService: tireId=$tireId fetching full detail from API');
        return await _fetchTyreFromApi(tireId);
      } catch (e) {
        print('⚠️ TyreViewService: API failed, trying Hive fallback: $e');
      }
    }

    // ── 2. Offline fallback — Hive (partial data, better than nothing) ───
    final hiveRaw = HiveServiceLookup.getTireById(tireId);
    if (hiveRaw != null) {
      print('📦 TyreViewService: tireId=$tireId from Hive (offline fallback — some fields may be missing)');
      return TyreViewModel.fromJson(hiveRaw);
    }

    throw Exception("Offline — tyre data not cached yet. Please sync first.");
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
      // Save full detail back to Hive — replaces partial list data
      await HiveService.saveOfflineTyre(Map<String, dynamic>.from(model));
      print('✅ TyreViewService: tireId=$tireId full detail saved to Hive');
      return TyreViewModel.fromJson(model);
    } else if (response.statusCode == 401 || response.statusCode == 403) {
      Get.find<GlobalLogoutHandler>().forceLogout();
      throw Exception("Session expired");
    } else {
      throw Exception("Failed to load tyre. Status: ${response.statusCode}");
    }
  }

  /// Fetch master data — Hive cache first, API in background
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