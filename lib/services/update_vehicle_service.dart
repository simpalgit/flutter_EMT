import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:emtrack/services/api_constants.dart';
import 'package:emtrack/services/global_logout_handler.dart';
import 'package:emtrack/services/offline_hive_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;
import '../models/offline_hive_models.dart';
import '../models/vehicle_model.dart';
import 'package:emtrack/utils/app_logger.dart';

class UpdateVehicleService {
  Future<VehicleModel?> getVehicleById(int vehicleId) async {
    if (vehicleId < 0) {
      return _buildVehicleFromHive(vehicleId);
    }

    final isOnline = await _isOnline();

    if (isOnline) {
      final url = Uri.parse(
        '${ApiConstants.baseUrl}/api/Vehicle/GetDetailsById/$vehicleId',
      );

      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) {
        throw Exception('Unauthorized: No cookie found.');
      }

      try {
        final response = await http.get(
          url,
          headers: {'Content-Type': 'application/json', 'Cookie': cookie},
        );

        if (response.statusCode == 401 || response.statusCode == 403) {
          AppLogger.d("🔐 SESSION EXPIRED");
          Get.find<GlobalLogoutHandler>().forceLogout();
          return null;
        }

        if (response.statusCode == 200) {
          final jsonResp = jsonDecode(response.body);

          if (jsonResp['didError'] == false) {
            await OfflineHiveService.saveVehicleDetailCache(
              vehicleId,
              response.body,
            );
            AppLogger.d('💾 Vehicle detail cached: vehicleId=$vehicleId');
            return VehicleModel.fromJson(jsonResp['model']);
          }

          throw Exception(jsonResp['errorMessage'] ?? 'Unknown error');
        }

        throw Exception('Server error ${response.statusCode}');
      } catch (e) {
        AppLogger.d('🚨 GET VEHICLE ONLINE ERROR: $e — trying cache...');
        // Fall through to offline cache
      }
    }

    // ── OFFLINE: Hive cache se load karo ─────────────────────
    final cached = OfflineHiveService.getVehicleDetailCache(vehicleId);
    if (cached != null) {
      AppLogger.d('📦 VehicleDetail: Loading from Hive cache (vehicleId=$vehicleId)');
      try {
        final jsonResp = jsonDecode(cached);
        final vehicle = VehicleModel.fromJson(jsonResp['model']);

        return vehicle;
      } catch (e) {
        AppLogger.d('❌ Vehicle detail cache parse error: $e');
        return null;
      }
    }

    // ── No cache ──────────────────────────────────────────────
    AppLogger.d('❌ No vehicle detail cache for vehicleId=$vehicleId');

    return null;
  }

  static Future<bool> _isOnline() async {
    final results = await Connectivity().checkConnectivity();
    return results.any((r) => r != ConnectivityResult.none);
  }

  /// update VEHICLE — Online + Offline Queue Support
  Future<bool> updateVehicle(VehicleModel vehicle) async {
    if (vehicle.vehicleId == null) {
      throw Exception("vehicleId is required for update");
    }

    final isOnline = await _isOnline();
    final payload = vehicle.toJson();
    final body = jsonEncode(payload);
    AppLogger.d("📤 REQUEST BODY: $body");

    if (isOnline) {
      final url = Uri.parse('${ApiConstants.baseUrl}/api/Vehicle/Update');
      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) {
        throw Exception('Unauthorized: No cookie found.');
      }

      try {
        final response = await http.put(
          url,
          headers: {'Content-Type': 'application/json', 'Cookie': cookie},
          body: body,
        );

        AppLogger.d("📡 RESPONSE STATUS: ${response.statusCode}");
        AppLogger.d("📥 RESPONSE BODY: ${response.body}");

        if (response.statusCode == 401 || response.statusCode == 403) {
          AppLogger.d("🔐 SESSION EXPIRED");
          Get.find<GlobalLogoutHandler>().forceLogout();
          return false;
        }

        if (response.statusCode == 200) {
          final jsonResp = jsonDecode(response.body);

          if (jsonResp['didError'] == false) {
            if (vehicle.vehicleId != null) {
              // ✅ FIX: Cache DELETE mat karo — sirf vehicle fields patch karo
              // delete ho jayega aur reset ho jayega

              // ✅ Step 1: Vehicle detail cache update karo (fresh API data se)
              await OfflineHiveService.saveVehicleDetailCache(
                vehicle.vehicleId!,
                jsonEncode({'didError': false, 'model': vehicle.toJson()}),
              );
              AppLogger.d('💾 Vehicle detail cache updated: vehicleId=${vehicle.vehicleId}');

              // ✅ Step 2: Inspection cache mein sirf vehicle fields patch karo
              // Tire hours/miles NAHI badlenge — woh safe rahenge
              await patchInspectionCacheWithVehicleFields(vehicle);
              AppLogger.d('✅ Inspection cache vehicle fields patched: vehicleId=${vehicle.vehicleId}');
            }
            return true;
          }
          throw Exception(jsonResp['errorMessage'] ?? 'Update failed');
        }

        throw Exception('Server error ${response.statusCode}');
      } catch (e) {
        AppLogger.d("🚨 VEHICLE UPDATE EXCEPTION: $e — saving offline");
      }
    }

    // ── OFFLINE: pending queue mein save karo ─────────────────
    await OfflineHiveService.addPendingOperation(
      opType:     'updateVehicle',
      payload:    payload,
      endpoint:   '/api/Vehicle/Update',
      httpMethod: 'PUT',
    );

    // ✅ Local Hive cache update karo taaki offline view correct rahe
    if (vehicle.vehicleId != null) {
      // ✅ FIX: Existing cache se installedTires preserve karo
      // saveVehicleDetailCache overwrite karta hai — pehle old cache se tires nikaalo
      final existingCache = OfflineHiveService.getVehicleDetailCache(vehicle.vehicleId!);
      List<dynamic> existingTires = [];
      if (existingCache != null) {
        try {
          final existingJson = jsonDecode(existingCache);
          final existingModel = existingJson['model'] as Map<String, dynamic>?;
          existingTires = (existingModel?['installedTires'] as List<dynamic>?) ?? [];
        } catch (_) {}
      }

      // payload mein installedTires inject karo before caching
      final payloadWithTires = Map<String, dynamic>.from(payload);
      if (existingTires.isNotEmpty) {
        payloadWithTires['installedTires'] = existingTires;
      }

      await OfflineHiveService.saveVehicleDetailCache(
        vehicle.vehicleId!,
        jsonEncode({'didError': false, 'model': payloadWithTires}),
      );
      await _updateHiveVehicle(vehicle);
    }
    AppLogger.d('📦 Vehicle update saved offline: vehicleId=${vehicle.vehicleId}');
    return true;
  }
  // ── Helper: Hive se offline vehicle banao (VehicleModel ke roop mein) ──
  VehicleModel? _buildVehicleFromHive(int vehicleId) {
    final h = OfflineHiveService.getVehicleById(vehicleId);
    if (h == null) {
      AppLogger.d('❌ Offline vehicle not found in Hive: vehicleId=$vehicleId');
      return null;
    }
    AppLogger.d('📦 Offline vehicle loaded from Hive: vehicleId=$vehicleId');
    return VehicleModel(
      vehicleId:          h.vehicleId,
      vehicleNumber:      h.vehicleNumber,
      parentAccountId:    h.parentAccountId,
      locationId:         h.locationId,
      manufacturerId:     h.manufacturerId ?? 0,
      manufacturer:       h.manufacturerName ?? '',
      typeId:             0,
      typeName:           h.typeName ?? '',
      modelId:            h.modelId ?? 0,
      modelName:          h.modelName ?? '',
      tireSizeId:         h.tireSizeId ?? 0,
      tireSize:           h.tireSizeName ?? '',
      axleConfig:         h.axleConfig ?? '22',
      axleConfigId:       h.axleConfigId ?? 0,
      mileageType:        h.trackingMethod ?? 1,
      trackingMethod:     h.trackingMethod ?? 1,
      removalTread:       h.removalTread ?? h.removalTreadDouble ?? 0,
      currentHours:       h.currentHours ?? 0,
      currentMiles:       h.currentMiles ?? 0,
      severityComments:   h.severityComments ?? '',
      recommendedPressure: h.recommendedPressure ?? '0,0',
      registeredDate:     DateTime.now(),
      hoursDate:          DateTime.now(),
      vehjsonFootprint:   '{}',
      areaOfOperation:    '',
      modifications:      '',
      imagesLocation:     '',
      installedTireCount: 0,
      installedTires:     [],
      averageLoadingReqId: 0,
      averageLoadingReq:  '',
      speedId:            0,
      speed:              '',
      cutting:            '',
      cuttingId:          0,
      createdBy:          null,
      createdDate:        DateTime.now(),
      updatedBy:          null,
      updatedDate:        DateTime.now(),
      lastUpdatedDate:    DateTime.now(),
    );
  }

  // ── Helper: Hive vehicleBox mein updated data save karo ──
  Future<void> _updateHiveVehicle(VehicleModel vehicle) async {
    try {
      final vId = vehicle.vehicleId;
      if (vId == null) return;

      final box = Hive.box<VehicleHiveModel>('vehicleBox');

      // ✅ FIX: Existing tireCount preserve karo (installed tires count nahi khoye)
      final existing = OfflineHiveService.getVehicleById(vId);
      final existingTireCount = existing?.tireCount ?? 0;

      final payload = {
        'vehicleId':          vId,
        'vehicleNumber':      vehicle.vehicleNumber,
        'parentAccountId':    vehicle.parentAccountId,
        'locationId':         vehicle.locationId,
        'manufacturerId':     vehicle.manufacturerId,
        'manufacturerName':   vehicle.manufacturer,
        'modelId':            vehicle.modelId,
        'modelName':          vehicle.modelName,
        'typeName':           vehicle.typeName,
        'tireSizeId':         vehicle.tireSizeId,
        'tireSizeName':       vehicle.tireSize,
        'tireSize':           vehicle.tireSize,
        'axleConfig':         vehicle.axleConfig,
        'axleConfigId':       vehicle.axleConfigId,
        'trackingMethod':     vehicle.trackingMethod,
        'mileageType':        vehicle.mileageType,
        'removalTread':       vehicle.removalTread,
        'currentHours':       vehicle.currentHours,
        'currentMiles':       vehicle.currentMiles,
        'severityComments':   vehicle.severityComments,
        'recommendedPressure': vehicle.recommendedPressure,
        'tireCount':          existingTireCount, // ✅ preserve existing count
        'isPendingSync':      true,
      };
      final h = VehicleHiveModel.fromMap(payload.map((k, v) => MapEntry(k, v)));

      // ✅ FIX: Existing entry ka actual Hive key dhundho aur wahi update karo
      // Pehle box.put(vId.toString()) se string-key banta tha jo integer-key entries
      // ke saath conflict karta tha — list mein purana data dikhta tha
      dynamic existingKey;
      for (final entry in box.toMap().entries) {
        final val = entry.value as VehicleHiveModel?;
        if (val?.vehicleId == vId) {
          existingKey = entry.key;
          break;
        }
      }

      if (existingKey != null) {
        // Existing entry same key se update karo
        await box.put(existingKey, h);
        AppLogger.d('✅ Hive vehicleBox updated (key=$existingKey): vehicleId=$vId, tireCount=$existingTireCount');
      } else {
        // ✅ FIX: Duplicate prevention — string key se nayi entry mat banao.
        // saveVehicles() addAll() integer keys use karta hai; agar yahan
        // box.put(vId.toString(), h) kiya toh list mein duplicate entry aa jaati hai.
        // Agar vehicle Hive mein nahi mila toh sirf log karo — naya entry skip karo.
        // (Offline-created vehicles ke liye tempId negative hoga aur woh already
        // saveOfflineVehicle() se string-key pe stored hain — woh existingKey se milenge.)
        AppLogger.d('⚠️ Hive vehicleBox: vehicleId=$vId not found — skipping new entry to prevent duplicate');
      }

      // ✅ FIX: Inspection cache mein bhi vehicle fields update karo
      await patchInspectionCacheWithVehicleFields(vehicle);
    } catch (e) {
      AppLogger.d('⚠️ _updateHiveVehicle error: $e');
    }
  }

  // ✅ FIX: Inspection cache mein vehicle-level fields patch karo
  // Ye solve karta hai: vehicle inspection pe install tire ka data update ke baad
  // Edit Vehicle screen mein vehicleNumber/axleConfig etc outdated dikhtey the
  Future<void> patchInspectionCacheWithVehicleFields(VehicleModel vehicle) async {
    try {
      final vId = vehicle.vehicleId;
      if (vId == null) return;

      final cached = OfflineHiveService.getInspectionCache(vId.toString());
      if (cached == null) {
        AppLogger.d('ℹ️ No inspection cache to patch for vehicleId=$vId');
        return;
      }

      final jsonData = jsonDecode(cached) as Map<String, dynamic>;
      final model = jsonData['model'] as Map<String, dynamic>?;
      if (model == null) return;

      model['vehicleNumber']       = vehicle.vehicleNumber ?? model['vehicleNumber'];
      model['vehicleId']           = vehicle.vehicleId ?? model['vehicleId']; // ✅ FIX: vehicleId bhi patch karo
      model['axleConfig']          = vehicle.axleConfig ?? model['axleConfig'];
      model['vehicleType']         = vehicle.typeName ?? model['vehicleType'];
      model['vehicleModel']        = vehicle.modelName ?? model['vehicleModel'];
      model['vehicleManufacturer'] = vehicle.manufacturer ?? model['vehicleManufacturer'];
      model['tireSize']            = vehicle.tireSize ?? model['tireSize'];
      model['tireSizeId']          = vehicle.tireSizeId ?? model['tireSizeId'];
      model['lastRecordedHours']   = vehicle.currentHours ?? model['lastRecordedHours'];
      model['lastRecordedMiles']   = vehicle.currentMiles ?? model['lastRecordedMiles'];
      model['vehicleMileageType']  = _mileageTypeStr(vehicle.mileageType) ?? model['vehicleMileageType'];

      // ✅ FIX: comments bhi patch karo
      model['comments'] = vehicle.severityComments ?? model['comments'];

      jsonData['model'] = model;
      await OfflineHiveService.saveInspectionCache(vId.toString(), jsonEncode(jsonData));
      AppLogger.d('✅ InspectionCache vehicle fields patched: vehicleId=$vId');
    } catch (e) {
      AppLogger.d('⚠️ _patchInspectionCacheWithVehicleFields error: $e');
    }
  }
  String? _mileageTypeStr(dynamic mt) {
    if (mt == null) return null;
    final v = mt.toString();
    switch (v) {
      case '1': return 'Hours';
      case '2': return 'Distance';
      case '3': return 'Both';
      default:  return v; // already string
    }
  }
}