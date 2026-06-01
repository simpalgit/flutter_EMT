import 'dart:convert';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:emtrack/inspection/vehicle_inspe_model.dart';
import 'package:emtrack/services/api_constants.dart';
import 'package:emtrack/services/offline_hive_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:emtrack/utils/app_logger.dart';

// ============================================================
//  VehicleInspeService — Online + Offline Support
//
//  submit()           → per-tire: UpdateInspection  (online/offline)
//  removeTiresForRotation() → RemoveTire   (online/offline)
//  installTireAtPosition()  → InstallTire  (online/offline)
//
//  Offline fallback:
//    → OfflineHiveService.addPendingOperation(opType: 'vehicleInspect' / 'rotateTire')
//    → returns false  (caller checks isOnline flag)
// ============================================================

class VehicleInspeService {

  // ═══════════════════════════════════════════════════════════
  //  Submit Vehicle Inspection (one call per tire)
  //  Returns: true = online success, false = saved offline
  // ═══════════════════════════════════════════════════════════
  Future<bool> submitInspection({required Map<String, dynamic> vehicleData}) async {
    final isOnline = await _isOnline();

    if (isOnline) {
      try {
        final ok = await _callUpdateInspection(vehicleData);
        if (ok) return true;
      } catch (e) {
        AppLogger.d('⚠️ VehicleInspect online failed: $e — saving offline');
      }
    }

    // ── Offline save ─────────────────────────────────────────
    await OfflineHiveService.addPendingOperation(
      opType:     'vehicleInspect',
      payload:    vehicleData,
      endpoint:   '/api/Inspection/UpdateInspection/',
      httpMethod: 'PUT',
    );

    // ✅ InspectionCache mein tire data update karo (diagram + view offline sahi dikhe)
    final vehicleId = vehicleData['vehicleId'];
    if (vehicleId != null) {
      await OfflineHiveService.updateTireInInspectionCache(
        vehicleId.toString(),
        vehicleData,
      );
    }

    AppLogger.d('📦 VehicleInspect saved offline: ${vehicleData['tireSerialNo']}');
    return false; // caller knows: savedOffline = true
  }

  Future<bool> _callUpdateInspection(Map<String, dynamic> data) async {
    final headers = await SecureStorage.authHeaders();
    final url     = Uri.parse("${ApiConstants.baseUrl}/api/Inspection/UpdateInspection/");
    AppLogger.d("🟢 PUT UpdateInspection => ${jsonEncode(data)}");

    final response = await http.put(url, headers: headers, body: jsonEncode(data))
        .timeout(const Duration(seconds: 20));

    AppLogger.d("🟡 UpdateInspection STATUS => ${response.statusCode}");
    AppLogger.d("🟡 UpdateInspection BODY => ${response.body}");

    if (response.statusCode == 200) return true;
    throw Exception("UpdateInspection failed (${response.statusCode}): ${response.body}");
  }

  // ═══════════════════════════════════════════════════════════
  //  Remove Tires for Rotation
  //  Returns: true = online success, false = saved offline
  // ═══════════════════════════════════════════════════════════
  Future<bool> removeTiresForRotation({required List<Map<String, dynamic>> tiresData}) async {
    final isOnline = await _isOnline();

    if (isOnline) {
      try {
        final headers  = await SecureStorage.authHeaders();
        final url      = Uri.parse("${ApiConstants.baseUrl}/api/Inspection/RemoveTire");
        AppLogger.d("🔄 RemoveTire BODY => ${jsonEncode(tiresData)}");

        final response = await http.put(url, headers: headers, body: jsonEncode(tiresData))
            .timeout(const Duration(seconds: 20));

        AppLogger.d("🔄 RemoveTire STATUS => ${response.statusCode}");
        if (response.statusCode == 200) return true;
      } catch (e) {
        AppLogger.d('⚠️ RemoveTire online failed: $e');
      }
    }

    // ── Offline: save each tire as pending ───────────────────
    for (final tire in tiresData) {
      await OfflineHiveService.addPendingOperation(
        opType:     'rotateTireRemove',
        payload:    tire,
        endpoint:   '/api/Inspection/RemoveTire',
        httpMethod: 'PUT',
      );
    }
    AppLogger.d('📦 RemoveTire (${tiresData.length} tires) saved offline');
    return false;
  }

  // ═══════════════════════════════════════════════════════════
  //  Install Tire at Position (rotation step)
  //  Returns: true = online success, false = saved offline
  // ═══════════════════════════════════════════════════════════
  Future<bool> installTireAtPosition({required Map<String, dynamic> tireData}) async {
    final isOnline = await _isOnline();

    if (isOnline) {
      try {
        final headers  = await SecureStorage.authHeaders();
        final url      = Uri.parse("${ApiConstants.baseUrl}/api/Inspection/InstallTire");
        AppLogger.d("🔄 InstallTire BODY => ${jsonEncode(tireData)}");

        final response = await http.put(url, headers: headers, body: jsonEncode(tireData))
            .timeout(const Duration(seconds: 20));

        AppLogger.d("🔄 InstallTire STATUS => ${response.statusCode}");
        if (response.statusCode == 200) return true;
      } catch (e) {
        AppLogger.d('⚠️ InstallTire online failed: $e');
      }
    }

    // ── Offline ───────────────────────────────────────────────
    await OfflineHiveService.addPendingOperation(
      opType:     'rotateTireInstall',
      payload:    tireData,
      endpoint:   '/api/Inspection/InstallTire',
      httpMethod: 'PUT',
    );
    AppLogger.d('📦 InstallTire (rotation) saved offline: ${tireData['tireSerialNo']}');
    return false;
  }

  // ═══════════════════════════════════════════════════════════
  //  Upload Inspection Images
  //  ✅ FIX: Offline check add kiya — offline ho toh skip karo (empty string return)
  //  Pehle: offline pe timeout exception throw hoti thi → controller crash → logout
  //  Ab: offline detect ho toh '' return karo, images locally save rehti hain
  // ═══════════════════════════════════════════════════════════
  Future<String> uploadInspectionImages({required List<File> images, required String vehicleId}) async {
    // ✅ FIX: Offline ho toh upload try mat karo — sirf empty string return karo
    // Images local storage mein hain, sync ke waqt retry hoga
    final online = await _isOnline();
    if (!online) {
      AppLogger.d("📦 uploadInspectionImages: Offline — skipping upload, images saved locally");
      return '';
    }

    try {
      final headers = await SecureStorage.authHeaders();
      headers.remove('Content-Type');
      final url     = Uri.parse("${ApiConstants.baseUrl}/api/Inspection/CreateImages?vehicleId=$vehicleId");
      final request = http.MultipartRequest('POST', url);
      request.headers.addAll(headers);

      for (final file in images) {
        final ext       = file.path.split('.').last.toLowerCase();
        final mediaType = ext == 'png' ? MediaType('image', 'png') : MediaType('image', 'jpeg');
        request.files.add(await http.MultipartFile.fromPath('imgsrc', file.path, contentType: mediaType));
      }

      final streamed = await request.send().timeout(const Duration(seconds: 30));
      final response = await http.Response.fromStream(streamed);
      AppLogger.d("📸 UploadImages STATUS => ${response.statusCode}");

      if (response.statusCode == 200) {
        try {
          final j = jsonDecode(response.body);
          return j['imagesLocation'] ?? j['imageUrl'] ?? '';
        } catch (_) { return ''; }
      }
      return '';
    } catch (e) {
      AppLogger.d("❌ uploadInspectionImages: $e");
      // ✅ FIX: Exception pe bhi empty string return karo — crash nahi hona chahiye
      return '';
    }
  }

  // ═══════════════════════════════════════════════════════════
  //  Fetch Inspection Images
  // ═══════════════════════════════════════════════════════════
  Future<List<String>> fetchInspectionImages(String vehicleId) async {
    try {
      final headers  = await SecureStorage.authHeaders();
      final url      = Uri.parse("${ApiConstants.baseUrl}/api/Inspection/ListImages?vehicleId=$vehicleId");
      final response = await http.get(url, headers: headers);
      AppLogger.d("🖼️ ListImages STATUS => ${response.statusCode}");

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map && data['message'] is String) {
          final msg = (data['message'] as String).trim();
          if (msg.isEmpty) return [];
          return msg.split(',').map((e) => e.trim()).where((e) => e.startsWith('http')).toList();
        }
      }
      return [];
    } catch (e) {
      AppLogger.d("❌ fetchInspectionImages: $e");
      return [];
    }
  }

  // ═══════════════════════════════════════════════════════════
  //  Get Inspection Record (Online + Offline Cache)
  // ═══════════════════════════════════════════════════════════
  Future<VehicleInspectionResponse?> getInspectionRecord(String vehicleId) async {
    final int? vIdInt = int.tryParse(vehicleId);
    if (vIdInt != null && vIdInt < 0) {
      final realId = await _resolveRealVehicleId(vehicleId);
      if (realId != null) {
        AppLogger.d('🔑 TempId $vehicleId resolved to realId $realId — using real inspection cache');
        return getInspectionRecord(realId.toString());
      }
      return _buildOfflineInspectionResponse(vIdInt);
    }

    final isOnline = await _isOnline();

    if (isOnline) {
      try {
        final headers  = await SecureStorage.authHeaders();
        final url      = Uri.parse("${ApiConstants.baseUrl}/api/Inspection/GetInspectionRecordForVehicle/$vehicleId");
        final response = await http.get(url, headers: headers)
            .timeout(const Duration(seconds: 20));

        AppLogger.d("🟡 GetInspectionRecord STATUS => ${response.statusCode}");
        if (response.statusCode == 200) {
          final jsonData = jsonDecode(response.body);
          if (jsonData["didError"] == true) {
            Get.snackbar("Backend Error", jsonData["errorMessage"] ?? "Unknown error");
            return null;
          }

          // ✅ Protection check — recently submitted vehicle ka cache overwrite mat karo
          final prefs       = await SharedPreferences.getInstance();
          final protectedAt = prefs.getInt('cache_protected_$vehicleId');
          final isProtected = protectedAt != null &&
              (DateTime.now().millisecondsSinceEpoch - protectedAt) < 300000;

          if (isProtected) {
            AppLogger.d('🔒 Cache save skipped — protected: vehicleId=$vehicleId');
            // ✅ Patched cache se return karo — server ka fresh (stale) data nahi
            final cached = OfflineHiveService.getInspectionCache(vehicleId);
            if (cached != null) {
              return VehicleInspectionResponse.fromJson(jsonDecode(cached));
            }
            // Cache nahi mila toh server data return karo (fallback)
            return VehicleInspectionResponse.fromJson(jsonData);
          }

          // ✅ Normal case — cache save karo
          await OfflineHiveService.saveInspectionCache(vehicleId, response.body);
          AppLogger.d('💾 Inspection cached for vehicle $vehicleId');

          return VehicleInspectionResponse.fromJson(jsonData);
        }
        return null;
      } catch (e) {
        AppLogger.d("❌ getInspectionRecord online error: $e — trying cache...");
        // Fall through to offline cache
      }
    }

    // ── OFFLINE: Hive cache se load karo ─────────────────────
    final cached = OfflineHiveService.getInspectionCache(vehicleId);
    if (cached != null) {
      AppLogger.d('📦 GetInspectionRecord: Loading from Hive cache (vehicleId=$vehicleId)');
      try {
        final jsonData = jsonDecode(cached);
        final result   = VehicleInspectionResponse.fromJson(jsonData);
        return result;
      } catch (e) {
        AppLogger.d("❌ Cache parse error: $e");
        return null;
      }
    }

    // ── No cache available ────────────────────────────────────
    AppLogger.d('⚠️ Cache miss for vehicleId=$vehicleId — trying offline fallback');
    final fallbackInt = int.tryParse(vehicleId);
    if (fallbackInt != null) {
      final fallback = _buildOfflineInspectionResponse(fallbackInt);
      if (fallback != null) {
        AppLogger.d('📦 Fallback offline response built for vehicleId=$vehicleId');
        return fallback;
      }
    }
    AppLogger.d('❌ No inspection cache for vehicle $vehicleId');
    return null;
  }
  Future<bool> updateHours(String vehicleId, String hours) async {
    await Future.delayed(const Duration(seconds: 1));
    return true;
  }

  // ── Helper: SP se tempId → realId resolve karo ───────────────────────────
  Future<int?> _resolveRealVehicleId(String tempId) async {
    try {
      // ✅ Step 1: SP mein persisted mapping check karo (naye syncs ke liye)
      final prefs  = await SharedPreferences.getInstance();
      final realId = prefs.getInt('vehicle_real_id_$tempId');
      if (realId != null) return realId;

      // ✅ Step 2: Purane syncs ke liye (fix se pehle wale) — 
      // InspectionCache scan karo. Agar tempId ki cache exist nahi karta
      // aur vehicle box mein bhi nahi hai, toh shayad migrate ho chuki hai.
      // Hum yahan kuch nahi kar sakte directly — caller ko null milega
      // aur woh online fetch ya cache se load karega.
      return null;
    } catch (e) {
      AppLogger.d('⚠️ _resolveRealVehicleId error: $e');
      return null;
    }
  }

  // ── Helper: Offline vehicle ke liye basic inspection response banao ──
  VehicleInspectionResponse? _buildOfflineInspectionResponse(int vehicleId) {
    final h = OfflineHiveService.getVehicleById(vehicleId);
    if (h == null) {
      AppLogger.d('❌ Offline vehicle not found for inspection: vehicleId=$vehicleId');
      return null;
    }
    AppLogger.d('📦 Building offline inspection response: vehicleId=$vehicleId');

    List<InstalledTire> cachedTires = [];
    final cachedJson = OfflineHiveService.getInspectionCache(vehicleId.toString());
    if (cachedJson != null) {
      try {
        final decoded = jsonDecode(cachedJson) as Map<String, dynamic>;
        final model = decoded['model'] as Map<String, dynamic>?;
        final rawTires = model?['installedTires'] as List<dynamic>? ?? [];
        cachedTires = rawTires
            .whereType<Map<String, dynamic>>()
            .map((t) => InstalledTire.fromJson(t))
            .toList();
        AppLogger.d('📦 Offline vehicle: ${cachedTires.length} cached tire(s) loaded');
      } catch (e) {
        AppLogger.d('⚠️ Offline inspection cache parse error: $e');
      }
    }

    // ✅ mileageType ko string mein convert karo
    // trackingMethod: 1=Hours, 2=Distance, 3=Both
    final int trackingVal = h.trackingMethod ??
        int.tryParse(h.mileageType ?? '3') ?? 3;

    String vehicleMileageType;
    switch (trackingVal) {
      case 1:
        vehicleMileageType = 'Hours';
        break;
      case 2:
        vehicleMileageType = 'Distance';
        break;
      case 3:
        vehicleMileageType = 'Both';
        break;
      default:
        vehicleMileageType = h.mileageType ?? 'Both';
    }

    AppLogger.d('📦 Offline mileageType: $vehicleMileageType (raw: ${h.mileageType}, tracking: ${h.trackingMethod})');

    final model = VehicleInspectionModel(
      vehicleId:           vehicleId,
      vehicleNumber:       h.vehicleNumber,
      vehicleType:         h.typeName ?? '',
      vehicleModel:        h.modelName ?? '',
      axleConfig:          h.axleConfig ?? '22',
      vehicleManufacturer: h.manufacturerName ?? '',
      tireSize:            h.tireSizeName ?? '',
      tireSizeId:          h.tireSizeId,
      installedTires:      cachedTires,
      lastRecordedHours:   h.currentHours,
      lastRecordedMiles:   h.currentMiles,
      vehicleMileageType:  vehicleMileageType,
      comments: h.severityComments ?? '',

    );

    return VehicleInspectionResponse(
      didError: false,
      message: 'Offline vehicle',
      model: model,
    );
  }
  // ─── Helper ───────────────────────────────────────────────
  static Future<bool> _isOnline() async {
    final results = await Connectivity().checkConnectivity();
    return results.any((r) => r != ConnectivityResult.none);
  }
}