import 'dart:convert';
import 'package:emtrack/models/tyre_model.dart';
import 'package:emtrack/models/tyre_responsive_model.dart';
import 'package:emtrack/models/view_tyre_response.dart';
import 'package:emtrack/services/api_constants.dart';
import 'package:emtrack/services/api_service.dart';
import 'package:emtrack/services/global_logout_handler.dart';
import 'package:emtrack/services/offline_hive_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;

class     TyreService {
  // 🔹 GET BY ID URL
  static String get _getByIdUrl =>
      "${ApiConstants.baseUrl + ApiConstants.getTyresByAccount}/";

  /// Fetch tyre by Account
  Future<List<TyreModel>> getTyresByAccount(int accountId) async {
    try {
      print("🔥 TyreService.getTyreById called with ID: $accountId");

      // ✅ Read cookie
      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) {
        print("⚠️ Cookie not found or empty");
        throw Exception("Session expired. Please login again.");
      }
      print("📦 Using cookie: $cookie");

      // ✅ Prepare URL
      final url = Uri.parse("$_getByIdUrl$accountId");
      print("🌐 Request URL: $url");

      // ✅ Send GET request
      final response = await http.get(
        url,
        headers: {"Accept": "application/json", "Cookie": cookie},
      );

      print("STATUS => ${response.statusCode}");
      print("BODY => ${response.body}");

      // ✅ Success
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);

        // 🔹 Parse response into model
        final tyreResponse = TyreResponseModel.fromJson(decoded);
        print("Decoded TyreResponseModel: $tyreResponse");

        // 🔹 Check API-level error
        if (tyreResponse.didError) {
          print("❌ API Error: ${tyreResponse.errorMessage}");
          throw Exception(tyreResponse.errorMessage ?? "API returned an error");
        }

        print(
          "✅ Tyres fetched successfully, count: ${tyreResponse.model.length}",
        );
        return tyreResponse.model;
      }

      // ✅ Unauthorized
      if (response.statusCode == 401 || response.statusCode == 403) {
        print("⚠️ Unauthorized access");
        print("🔐 SESSION EXPIRED");
        Get.find<GlobalLogoutHandler>().forceLogout();
        return [];
      }

      // ✅ Other errors
      print("❌ Failed to fetch tyre: ${response.statusCode}");
      throw Exception(
        "Failed to fetch tyre: ${response.statusCode} => ${response.body}",
      );
    } catch (e, stacktrace) {
      // ✅ Catch all exceptions and print stacktrace for debugging
      print("🔥 Exception in TyreService.getTyreById:");
      print(e);
      print(stacktrace);
      rethrow; // Propagate exception to caller
    }
  }

  Future<List<TyreModel>> getTyresById(int tireId) async {
    try {
      print("🔥 TyreService.getTyreById called with ID: $tireId");

      final response = await ApiService.getApi(
        endpoint: '${ApiConstants.getTyreById}$tireId',
      );

      if (response == null) {
        throw Exception("Empty API response");
      }

      final tyreResponse = TyreResponseModel.fromJson(response);

      if (tyreResponse.didError) {
        print("❌ API Error: ${tyreResponse.errorMessage}");
        throw Exception(tyreResponse.errorMessage ?? "API returned an error");
      }

      print("✅ Tyres fetched successfully: ${tyreResponse.model.length}");

      return tyreResponse.model;
    } catch (e, stacktrace) {
      print("🔥 Exception in TyreService.getTyreById:");
      print(e);
      print(stacktrace);
      rethrow;
    }
  }

  Future<ViewModel> cloneTyresById(int tireId) async {
    try {
      // ── Try online first ────────────────────────────────
      final response = await ApiService.getApi(
        endpoint: '${ApiConstants.getTyreById}$tireId',
      );

      if (response != null) {
        // ✅ Online success — cache karo
        try {
          await OfflineHiveService.saveTireDetailCache(
            tireId,
            jsonEncode({'didError': false, 'model': response['model'] ?? response}),
          );
        } catch (_) {}

        final tyreResponse = ViewTyreResponse.fromJson(response);
        if (tyreResponse.didError) {
          throw Exception(tyreResponse.errorMessage);
        }
        return tyreResponse.viewModel;
      }
    } catch (e) {
      print('⚠️ cloneTyresById online failed: $e — trying cache');
    }

    // ── OFFLINE: tire detail cache se load ─────────────────
    final cached = OfflineHiveService.getTireDetailCache(tireId);
    if (cached != null) {
      try {
        print('📦 Clone: Loading from detail cache (tireId=$tireId)');
        final decoded = jsonDecode(cached);
        final modelJson = decoded['model'] as Map<String, dynamic>;
        return ViewModel.fromJson(modelJson);
      } catch (e) {
        print('❌ Clone cache parse error: $e');
      }
    }

    // ── Fallback: TyreBox se basic data ───────────────────
    final hiveTyre = OfflineHiveService.getTyreById(tireId);
    if (hiveTyre != null) {
      print('📦 Clone: Basic data from TyreBox (tireId=$tireId)');
      return ViewModel(
        tireId:         hiveTyre.tireId,
        tireSerialNo:   hiveTyre.serialNumber,
        manufacturerId: hiveTyre.manufacturerId,
        sizeId:         hiveTyre.tireSizeId,
        typeId:         hiveTyre.tireTypeId,
        dispositionId:  hiveTyre.dispositionId,
        vehicleId:      hiveTyre.vehicleId,
        wheelPosition:  hiveTyre.wheelPosition,
        outsideTread:   hiveTyre.outsideTread,
        insideTread:    hiveTyre.insideTread,
        currentPressure:   hiveTyre.currentPressure,
        currentTreadDepth: hiveTyre.currentTreadDepth,
        currentHours:   hiveTyre.currentHours,
        currentMiles:   hiveTyre.currentMiles,
        // ✅ FIX: All extra fields added
        originalTread:  hiveTyre.originalTread,
        removeAt:       hiveTyre.removeAt,
        purchasedTread: hiveTyre.purchasedTread,
        tireStatusId:   hiveTyre.tireStatusId,
        mileageType:    hiveTyre.mileageType,
        starRatingId:   hiveTyre.starRatingId,
        purchaseCost:   hiveTyre.purchaseCost,
        casingValue:    hiveTyre.casingValue,
        fillCost:       hiveTyre.fillCost,
        repairCost:     hiveTyre.repairCost,
        retreadCost:    hiveTyre.retreadCost,
        warrantyAdjustment: hiveTyre.warrantyAdjustment,
        costAdjustment: hiveTyre.costAdjustment,
        soldAmount:     hiveTyre.soldAmount,
        netCost:        hiveTyre.netCost,
        loadRatingId:   hiveTyre.loadRatingId,
        speedRatingId:  hiveTyre.speedRatingId,
        compoundId:     hiveTyre.compoundId,
        indCodeId:      hiveTyre.indCodeId,
        fillTypeId:     hiveTyre.fillTypeId,
        lotNo:          hiveTyre.lotNo,
        poNo:           hiveTyre.poNo,
        evaluationNo:   hiveTyre.evaluationNo,
        registeredDate: hiveTyre.registeredDate != null ? DateTime.tryParse(hiveTyre.registeredDate!) : null,
      );
    }

    throw Exception('No offline data for tireId=$tireId. Please open this tyre while online first.');
  }
}
