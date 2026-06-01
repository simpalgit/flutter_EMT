import 'dart:convert';
import 'package:emtrack/services/api_constants.dart';
import 'package:emtrack/services/global_logout_handler.dart';
import 'package:emtrack/services/offline_hive_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:emtrack/utils/app_logger.dart';

class MasterDataService {
  // ─── Cache validity: 24 ghante ─────────────────────────────
  static const _cacheDurationHours = 24;

  /// Main entry point:
  /// 1. Pehle Hive cache check karo (24 ghante se fresh hai?)
  /// 2. Cache valid hai → seedha return karo (instant, no network)
  /// 3. Cache stale/empty → API se fetch karo aur save karo
  Future<Map<String, dynamic>> fetchMasterData({bool forceRefresh = false}) async {
    if (!forceRefresh && _isCacheValid()) {
      AppLogger.d('✅ MasterData: Hive cache se load (instant)');
      return _buildMapFromHive();
    }

    // Cache stale/missing — try online
    try {
      AppLogger.d('📡 MasterData: API se fetch kar rahe hain...');
      final data = await fetchMasterDataFromApi();

      // Hive mein save karo future ke liye
      await OfflineHiveService.saveMasterData(data);
      AppLogger.d('💾 MasterData: Hive mein save ho gaya');

      return data;
    } catch (e) {
      // Offline ya network error — stale cache se bhi kaam chalao
      AppLogger.d('⚠️ MasterData API failed: $e — stale Hive cache try kar rahe hain...');
      // ✅ Pehle JSON cache try karo — ye most reliable hai
      // (DownloadController full raw JSON save karta hai — always correct format)
      final cachedJson = OfflineHiveService.getMasterDataJson();
      if (cachedJson != null) {
        try {
          AppLogger.d('📦 MasterData: JSON cache se load (most reliable offline fallback)');
          final jsonMap = jsonDecode(cachedJson);
          final model = jsonMap['model'];
          if (model is Map<String, dynamic> && model.isNotEmpty) {
            return model;
          }
        } catch (jsonErr) {
          AppLogger.d('⚠️ JSON cache parse error: $jsonErr');
        }
      }
      // Structured Hive cache (second fallback)
      if (OfflineHiveService.hasMasterData()) {
        final fromHive = _buildMapFromHive();
        // Only use if has actual data
        if ((fromHive['tireManufacturers'] as List).isNotEmpty ||
            (fromHive['vehicleManufacturers'] as List).isNotEmpty) {
          AppLogger.d('📦 MasterData: Structured Hive cache use kar rahe hain');
          return fromHive;
        }
      }
      rethrow;
    }
  }

  // Cache version — jab bhi model fields badhao, ye increment karo
  // Purana cache automatically invalidate ho jayega
  static const _cacheVersion = 'v3'; // v1=11fields, v2=17fields, v3=21fields

  /// Check karo ki Hive data hai, version match karta hai, 24h se fresh hai,
  /// AUR actual data empty nahi hai (corrupt/partial save guard)
  bool _isCacheValid() {
    if (!OfflineHiveService.hasMasterData()) return false;

    final cached = OfflineHiveService.getMasterData();
    if (cached == null) return false;

    // Version check
    if (!cached.savedAt.startsWith(_cacheVersion + '|')) return false;

    // ✅ DATA VALIDITY CHECK: key fields empty nahi hone chahiye
    // Agar DownloadController ne galat data save kiya (Bug: decoded vs decoded['model'])
    // to ye false return karega aur JSON fallback use hoga
    final hasVehicleData = cached.vehicleManufacturers.isNotEmpty ||
        cached.vehicleTypes.isNotEmpty;
    final hasTyreData    = cached.tireManufacturers.isNotEmpty ||
        cached.tireSizes.isNotEmpty;
    if (!hasVehicleData && !hasTyreData) {
      AppLogger.d('⚠️ MasterData cache is empty/corrupt — will use JSON fallback');
      return false;
    }

    try {
      final savedAt = DateTime.parse(cached.savedAt.split('|').last);
      final age = DateTime.now().difference(savedAt);
      return age.inHours < _cacheDurationHours;
    } catch (_) {
      return false;
    }
  }

  /// Hive cache se Map<String, dynamic> banao
  /// (API response jaisa format — controllers ko koi change nahi chahiye)
  Map<String, dynamic> _buildMapFromHive() {
    return {
      'axleConfigs':        OfflineHiveService.getAxleConfigs(),
      'starRating':         OfflineHiveService.getStarRatings(),
      'plyRating':          OfflineHiveService.getPlyRatings(),
      'casingCondition':    OfflineHiveService.getCasingConditions(),
      'tireDispositions':   OfflineHiveService.getTireDispositions(),
      'tireManufacturers':  OfflineHiveService.getTireManufacturers(),
      'tireRemovalReasons': OfflineHiveService.getTireRemovalReasons(),
      'tireSizes':          OfflineHiveService.getTireSizes(),
      'tireTypes':          OfflineHiveService.getTireTypes(),
      'wearConditions':     OfflineHiveService.getWearConditions(),
      // ─── Naye fields (create/edit tire ke liye) ───────────
      'tireStatus':         OfflineHiveService.getTireStatus(),
      'tireIndCodes':       OfflineHiveService.getTireIndCodes(),
      'tireCompounds':      OfflineHiveService.getTireCompounds(),
      'tireLoadRatings':    OfflineHiveService.getTireLoadRatings(),
      'tireSpeedRatings':   OfflineHiveService.getTireSpeedRatings(),
      'tireFillTypes':      OfflineHiveService.getTireFillTypes(),
      // ─── Vehicle fields (create/edit vehicle ke liye) ──────
      'vehicleManufacturers': OfflineHiveService.getVehicleManufacturers(),
      'vehicleTypes':         OfflineHiveService.getVehicleTypes(),
      'vehicleModels':        OfflineHiveService.getVehicleModels(),
      'vehicleIcons':         OfflineHiveService.getVehicleIcons(),
    };
  }

  /// Sirf API se fetch karo (network call)
  Future<Map<String, dynamic>> fetchMasterDataFromApi() async {
    final url = Uri.parse(
      '${ApiConstants.baseUrl}/api/MasterData/GetMasterDataMobile',
    );
    final cookie = await SecureStorage.getCookie();

    final response = await http.get(url, headers: {
      'Content-Type': 'application/json',
      if (cookie != null) 'Cookie': cookie,
    });

    AppLogger.d('📡 MasterData STATUS: ${response.statusCode}');

    if (response.statusCode == 200) {
      final json = jsonDecode(response.body);
      if (json['didError'] == true) {
        throw Exception(json['errorMessage'] ?? 'Unknown server error');
      }
      return json['model'] as Map<String, dynamic>;
    }

    if (response.statusCode == 401 || response.statusCode == 403) {
      Get.find<GlobalLogoutHandler>().forceLogout();
      throw Exception('Session expired');
    }

    throw Exception('Master data failed (${response.statusCode})}');
  }

  // ─── Force refresh: sync screen se call karo ───────────────
  Future<Map<String, dynamic>> refreshMasterData() async {
    return fetchMasterData(forceRefresh: true);
  }

  // ─── Language List ──────────────────────────────────────────
  Future<List<String>> fetchLanguageList() async {
    try {
      return List<String>.from(ApiConstants.languages);
    } catch (e) {
      return ['English'];
    }
  }

  // ─── Measurement Systems ────────────────────────────────────
  Future<List<String>> fetchMeasurementSystems() async {
    try {
      return List<String>.from(ApiConstants.measurements);
    } catch (e) {
      return ['Metric', 'Imperial'];
    }
  }

  // ─── Pressure Units ─────────────────────────────────────────
  Future<List<String>> fetchPressureUnits() async {
    try {
      return List<String>.from(ApiConstants.pressureUnits);
    } catch (e) {
      return ['PSI', 'KPA', 'BAR'];
    }
  }
}