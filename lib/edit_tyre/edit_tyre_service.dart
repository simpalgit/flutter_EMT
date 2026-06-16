import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:emtrack/edit_tyre/edit_tyre_model.dart';
import 'package:emtrack/services/api_constants.dart';
import 'package:emtrack/services/offline_hive_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:emtrack/utils/app_logger.dart';

class EditTyreService {
  static Future<bool> _isOnline() async {
    final results = await Connectivity().checkConnectivity();
    return results.any((r) => r != ConnectivityResult.none);
  }

  // ═══════════════════════════════════════════════════════
  //  UPDATE TYRE — Online + Offline Queue
  // ═══════════════════════════════════════════════════════
// =====================================================
// edit_tyre_service.dart mein sirf yeh method replace karo
// Future<void> → Future<bool> kiya hai
// =====================================================

  static Future<bool> updateTyre(EditTyreModel model) async {
    final Map<String, dynamic> payload = model.toJson();

    // ✅ FIX Bug2: removeAt aur tread fields kabhi null nahi jani chahiye API ko
    // Web portal pe 0 dikhta tha kyunki null jaata tha aur API usse ignore karta tha
    final treadKeys = ['removeAt', 'originalTread', 'purchasedTread',
      'outsideTread', 'middleTread', 'insideTread',
      'averageTreadDepth', 'currentTreadDepth'];
    for (final key in treadKeys) {
      if (payload[key] == null) payload[key] = 0.0;
    }

    if (payload['vehicleId'] == null || payload['vehicleId'] == 0) {
      payload.remove('vehicleId');
    }
    final vNum = payload['vehicleNumber'] as String?;
    if (vNum == null || vNum.isEmpty) {
      payload.remove('vehicleNumber');
    }

    final online = await _isOnline();

    if (online) {
      try {
        final cookie = await SecureStorage.getCookie();
        if (cookie == null || cookie.isEmpty) {
          throw Exception("Session expired. Please login again.");
        }

        final url = "${ApiConstants.baseUrl}/api/Tire";
        AppLogger.d("🟢 UPDATE API => $url");
        final body = jsonEncode(payload);
        AppLogger.d("🟡 REQUEST BODY => $body");

        final response = await http.put(
          Uri.parse(url),
          headers: {
            "Content-Type": "application/json",
            "Accept": "application/json",
            "Cookie": cookie,
          },
          body: body,
        ).timeout(const Duration(seconds: 20));

        AppLogger.d("🔵 STATUS => ${response.statusCode}");
        AppLogger.d("🔵 BODY => ${response.body}");

        if (response.statusCode == 200 || response.statusCode == 201) {
          if (model.tireId != null) {
            await OfflineHiveService.saveTireDetailCache(
              model.tireId!,
              jsonEncode({'didError': false, 'model': payload}),
            );
            await OfflineHiveService.updateTyreInBox(model.tireId!, payload);
            // ✅ FIX: Inspection cache patch — VehicleInspect screen pe updated serialNo/fields dikhe
            await OfflineHiveService.patchTireInAllInspectionCaches(
                model.tireId!, payload);
          }
          return true; // ✅ Online success
        }

        if (response.statusCode == 401) {
          await SecureStorage.clearCookie();
          throw Exception("Session expired. Please login again.");
        }

        throw Exception("Failed to update tyre (${response.statusCode})");
      } catch (e) {
        AppLogger.d("🔴 UPDATE ONLINE ERROR => $e — saving offline queue");
        // fall through to offline save
      }
    }

    // ── OFFLINE: pending queue mein save karo ─────────────
    // ✅ FIX (clone/serial sync bug): agar yeh tyre abhi tak server pe
    // create hi nahi hua (negative/temp tireId — uska 'createTyre' pending
    // op abhi sync hone ka wait kar raha hai), to nayi 'updateTyre' op
    // queue mat karo — usse stale-payload race ban jaata tha (dekho
    // OfflineHiveService.mergeIntoPendingCreateTyre ka comment). Edit ko
    // seedha pending create ke payload mein hi merge kar do.
    bool mergedIntoCreate = false;
    if (model.tireId != null && model.tireId! < 0) {
      mergedIntoCreate = await OfflineHiveService.mergeIntoPendingCreateTyre(
        model.tireId!,
        payload,
      );
    }

    if (!mergedIntoCreate) {
      await OfflineHiveService.addPendingOperation(
        opType: 'updateTyre',
        payload: payload,
        endpoint: '/api/Tire',
        httpMethod: 'PUT',
      );
    }
    if (model.tireId != null) {
      await OfflineHiveService.saveTireDetailCache(
        model.tireId!,
        jsonEncode({'didError': false, 'model': payload}),
      );
      await OfflineHiveService.updateTyreInBox(model.tireId!, payload);
      // ✅ FIX: Offline save ke baad bhi inspection cache patch — offline mode mein bhi updated data dikhe
      await OfflineHiveService.patchTireInAllInspectionCaches(
          model.tireId!, payload);
    }
    AppLogger.d('📦 Tyre update saved offline: tireId=${model.tireId} (mergedIntoCreate=$mergedIntoCreate)');
    return false; // ✅ Offline save
  }
  // ═══════════════════════════════════════════════════════
  //  GET TYRE BY ID — Online + Offline Cache
  // ═══════════════════════════════════════════════════════
  static Future<EditTyreModel> getTyreById(int tireId) async {
    if (tireId < 0) {
      AppLogger.d('📦 EditTyre: Offline-created tyre (tempId=$tireId) — Hive se load');
      final hiveTyre = OfflineHiveService.getTyreById(tireId);
      if (hiveTyre != null) {
        return EditTyreModel(
          tireId:             hiveTyre.tireId,
          tireSerialNo:       hiveTyre.serialNumber,
          manufacturerId:     hiveTyre.manufacturerId,
          sizeId:             hiveTyre.tireSizeId,
          typeId:             hiveTyre.tireTypeId,
          dispositionId:      hiveTyre.dispositionId,
          vehicleId:          hiveTyre.vehicleId,
          wheelPosition:      hiveTyre.wheelPosition,
          outsideTread:       hiveTyre.outsideTread?.toDouble(),
          insideTread:        hiveTyre.insideTread?.toDouble(),
          currentPressure:    hiveTyre.currentPressure?.toDouble(),
          currentTreadDepth:  hiveTyre.currentTreadDepth?.toDouble(),
          currentHours:       hiveTyre.currentHours?.toDouble(),
          currentMiles:       hiveTyre.currentMiles?.toDouble(),
          originalTread:      hiveTyre.originalTread?.toDouble(),
          removeAt:           hiveTyre.removeAt?.toDouble(),
          purchasedTread:     hiveTyre.purchasedTread?.toDouble(),
          brandNo:            hiveTyre.brandNo,
          plyId:              hiveTyre.plyId,
          middleTread:        hiveTyre.middleTread?.toDouble(),
          purchaseCost:       hiveTyre.purchaseCost?.toDouble(),
          casingValue:        hiveTyre.casingValue?.toDouble(),
          fillCost:           hiveTyre.fillCost?.toDouble(),
          repairCost:         hiveTyre.repairCost?.toDouble(),
          retreadCost:        hiveTyre.retreadCost?.toDouble(),
          warrantyAdjustment: hiveTyre.warrantyAdjustment?.toDouble(),
          costAdjustment:     hiveTyre.costAdjustment?.toDouble(),
          soldAmount:         hiveTyre.soldAmount?.toDouble(),
          netCost:            hiveTyre.netCost?.toDouble(),
          loadRatingId:       hiveTyre.loadRatingId,
          speedRatingId:      hiveTyre.speedRatingId,
          compoundId:         hiveTyre.compoundId,
          indCodeId:          hiveTyre.indCodeId,
          fillTypeId:         hiveTyre.fillTypeId,
          lotNo:              hiveTyre.lotNo,
          poNo:               hiveTyre.poNo,
          evaluationNo:       hiveTyre.evaluationNo,
          registeredDate:     hiveTyre.registeredDate,
          tireStatusId:       hiveTyre.tireStatusId,    // ✅ FIX: ADD KARO
          tireStatusName:     hiveTyre.tireStatusName,  // ✅ FIX: ADD KARO
          starRatingId:       hiveTyre.starRatingId,    // ✅ FIX: Star rating prefill offline ke liye
          mileageType:        hiveTyre.mileageType,     // ✅ FIX: Tracking Method offline edit me sahi aaye (Distance/Both/Hours)
        );
      }
      throw Exception('Offline tyre data not found for tempId=$tireId');
    }

    final online = await _isOnline();

    if (online) {
      try {
        final cookie = await SecureStorage.getCookie();
        final url = "${ApiConstants.baseUrl}/api/Tire/GetById/$tireId";
        AppLogger.d("🟢 GET Tyre URL => $url");

        final response = await http.get(
          Uri.parse(url),
          headers: {"Accept": "application/json", "Cookie": cookie!},
        ).timeout(const Duration(seconds: 20));

        AppLogger.d("🟡 RESPONSE STATUS => ${response.statusCode}");

        if (response.statusCode == 200) {
          await OfflineHiveService.saveTireDetailCache(tireId, response.body);
          final decoded = jsonDecode(response.body);
          final modelJson = decoded['model'];
          return EditTyreModel.fromJson(modelJson);
        }
      } catch (e) {
        AppLogger.d("⚠️ EditTyreService.getTyreById online failed: $e — trying cache");
      }
    }

    // ── OFFLINE: tire detail cache se load ────────────────
    final cached = OfflineHiveService.getTireDetailCache(tireId);
    if (cached != null) {
      AppLogger.d('📦 EditTyre: Loading from detail cache (tireId=$tireId)');
      try {
        final decoded = jsonDecode(cached);
        final modelJson = decoded['model'] as Map<String, dynamic>;
        return EditTyreModel.fromJson(modelJson);
      } catch (e) {
        AppLogger.d('❌ EditTyre cache parse error: $e');
      }
    }

    // ── Fallback: TyreBox se basic data ───────────────────
    final hiveTyre = OfflineHiveService.getTyreById(tireId);
    if (hiveTyre != null) {
      AppLogger.d('📦 EditTyre: Basic data from TyreBox (tireId=$tireId)');
      return EditTyreModel(
        tireId:             hiveTyre.tireId,
        tireSerialNo:       hiveTyre.serialNumber,
        manufacturerId:     hiveTyre.manufacturerId,
        sizeId:             hiveTyre.tireSizeId,
        typeId:             hiveTyre.tireTypeId,
        dispositionId:      hiveTyre.dispositionId,
        vehicleId:          hiveTyre.vehicleId,
        wheelPosition:      hiveTyre.wheelPosition,
        outsideTread:       hiveTyre.outsideTread,
        insideTread:        hiveTyre.insideTread,
        currentPressure:    hiveTyre.currentPressure,
        currentTreadDepth:  hiveTyre.currentTreadDepth,
        currentHours:       hiveTyre.currentHours,
        currentMiles:       hiveTyre.currentMiles,
        originalTread:      hiveTyre.originalTread,
        removeAt:           hiveTyre.removeAt,
        purchasedTread:     hiveTyre.purchasedTread,
        brandNo:            hiveTyre.brandNo,
        plyId:              hiveTyre.plyId,
        middleTread:        hiveTyre.middleTread,
        purchaseCost:       hiveTyre.purchaseCost,
        casingValue:        hiveTyre.casingValue,
        fillCost:           hiveTyre.fillCost,
        repairCost:         hiveTyre.repairCost,
        retreadCost:        hiveTyre.retreadCost,
        warrantyAdjustment: hiveTyre.warrantyAdjustment,
        costAdjustment:     hiveTyre.costAdjustment,
        soldAmount:         hiveTyre.soldAmount,
        netCost:            hiveTyre.netCost,
        loadRatingId:       hiveTyre.loadRatingId,
        speedRatingId:      hiveTyre.speedRatingId,
        compoundId:         hiveTyre.compoundId,
        indCodeId:          hiveTyre.indCodeId,
        fillTypeId:         hiveTyre.fillTypeId,
        lotNo:              hiveTyre.lotNo,
        poNo:               hiveTyre.poNo,
        evaluationNo:       hiveTyre.evaluationNo,
        registeredDate:     hiveTyre.registeredDate,
        tireStatusId:       hiveTyre.tireStatusId,    // ✅ FIX: ADD KARO
        tireStatusName:     hiveTyre.tireStatusName,  // ✅ FIX: ADD KARO
      );
    }

    throw Exception('No offline data for tireId=$tireId. Please open this tyre while online first.');
  }}