import 'dart:convert';
import 'package:emtrack/services/global_logout_handler.dart';
import 'package:emtrack/services/offline_hive_service.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import '../models/all_vehicle_account_model.dart';
import '../utils/secure_storage.dart';
import 'api_constants.dart';

class AllVehicleService {

  /// Hive-first: seedha Hive se load karo, background mein API refresh
  Future<List<AccountVehicleModel>> getVehiclesByAccount({
    required int parentAccountId,
    int pageNumber = 0,
    int timeStamp = 0,
    bool forceRefresh = false,
  }) async {
    if (parentAccountId == 0) throw Exception("Invalid parentAccountId");

    // ── 1. Hive se instant load ──────────────────────────────
    final hiveVehicles = OfflineHiveService.getVehicles(parentAccountId: parentAccountId);

    if (!forceRefresh && hiveVehicles.isNotEmpty) {
      print('✅ AllVehicles: Hive se load (${hiveVehicles.length} vehicles, instant)');
      // Background mein refresh — UI block nahi hoga
      _refreshFromApi(parentAccountId: parentAccountId, pageNumber: pageNumber).catchError((_) {});
      return hiveVehicles.map((v) => AccountVehicleModel(
        vehicleId: v.vehicleId,
        vehicleNumber: v.vehicleNumber,
        manufacturerName: v.manufacturerName,
        modelName: v.modelName,
        typeName: v.typeName,
        axleConfig: v.axleConfig,
        currentHours: v.currentHours,
        currentMiles: v.currentMiles,
        tireCount: v.tireCount,
        locationId: v.locationId,
      )).toList();
    }

    // ── 2. Hive empty ya force refresh — API se fetch karo ──
    print('📡 AllVehicles: API se fetch (Hive empty ya force refresh)');
    return await _refreshFromApi(parentAccountId: parentAccountId, pageNumber: pageNumber, timeStamp: timeStamp);
  }

  Future<List<AccountVehicleModel>> _refreshFromApi({
    required int parentAccountId,
    int pageNumber = 0,
    int timeStamp = 0,
  }) async {
    try {
      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) throw Exception("Session expired.");

      print("🔥 DEBUG PARENT ID => $parentAccountId");

      final url = Uri.parse(
        "${ApiConstants.baseUrl}/api/Vehicle/GetVehicleByUser/$parentAccountId/$pageNumber?timeStamp=$timeStamp",
      );
      print("🌐 FINAL URL => $url");

      final response = await http.get(url, headers: {"Accept": "application/json", "Cookie": cookie});

      print("📡 STATUS CODE => ${response.statusCode}");

      if (response.statusCode == 401 || response.statusCode == 403) {
        Get.find<GlobalLogoutHandler>().forceLogout();
        return [];
      }

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded == null || decoded['didError'] == true || decoded['model'] == null) return [];

        final List list = decoded['model'];
        final vehicles = list.map((e) => AccountVehicleModel.fromJson(e as Map<String, dynamic>)).toList();

        print("✅ API vehicles: ${vehicles.length}");

        // Hive mein save karo future ke liye
        await OfflineHiveService.saveVehicles(
          vehicles.map((v) => {
            'vehicleId': v.vehicleId ?? 0,
            'vehicleNumber': v.vehicleNumber ?? '',
            'parentAccountId': parentAccountId,
            'locationId': v.locationId ?? 0,
            'manufacturerName': v.manufacturerName,
            'manufacturerId': null,
            'typeName': v.typeName,
            'modelName': v.modelName,
            'modelId': null,
            'axleConfig': v.axleConfig,
            'axleConfigId': null,
            'tireSizeId': null,
            'recommendedPressure': null,
            'removalTread': null,
            'currentHours': v.currentHours,
            'currentMiles': v.currentMiles,
            'mileageType': null,
            'tireCount': v.tireCount ?? 0,
          }).toList(),
        );
        print('💾 AllVehicles: Hive mein save ho gaya');

        return vehicles;
      }

      throw Exception("Failed to load vehicles (${response.statusCode})");
    } catch (e, s) {
      print("🔥 AllVehicleService Error => $e");
      print("STACK TRACE => $s");
      rethrow;
    }
  }
}
