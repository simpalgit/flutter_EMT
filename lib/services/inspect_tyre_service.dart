import 'dart:convert';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:emtrack/services/offline_hive_service.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/secure_storage.dart';
import 'global_logout_handler.dart';
import 'package:emtrack/utils/app_logger.dart';

// ============================================================
//  InspectTyreService — Online + Offline Support
//
//  Online  → PUT /api/Inspection/InspectTire → returns true
//  Offline → OfflineHiveService pending queue → throws _OfflineSavedException
//
//  Controller catch block: if 'Saved offline' → orange snackbar
// ============================================================

class InspectTyreService {
  final String baseUrl = "https://emtrackotrapi-staging.azurewebsites.net";

  // ═══════════════════════════════════════════════════════════
  //  Submit — connectivity check → online try → offline fallback
  // ═══════════════════════════════════════════════════════════
  Future<bool> submitInspection(Map<String, dynamic> data) async {
    // ── 0. Resolve tempIds → realIds (SP se) ─────────────────
    final prefs = await SharedPreferences.getInstance();

    final rawTireId = data['tireId'];
    if (rawTireId != null) {
      final tireIdStr = rawTireId.toString();
      if (tireIdStr.startsWith('-')) {
        final realTireId = prefs.getInt('tyre_real_id_$tireIdStr');
        if (realTireId != null && realTireId > 0) {
          AppLogger.d('🔑 InspectTyre: tempTireId $tireIdStr → realId $realTireId');
          data['tireId'] = realTireId;
        }
      }
    }

    final rawVehicleId = data['vehicleId'];
    if (rawVehicleId != null) {
      final vIdStr = rawVehicleId.toString();
      if (vIdStr.startsWith('-')) {
        final realVehicleId = prefs.getInt('vehicle_real_id_$vIdStr');
        if (realVehicleId != null && realVehicleId > 0) {
          AppLogger.d('🔑 InspectTyre: tempVehicleId $vIdStr → realId $realVehicleId');
          data['vehicleId'] = realVehicleId;
        }
      }
    }

    // ── 1. Connectivity check ─────────────────────────────────
    final results = await Connectivity().checkConnectivity();
    final isOnline = results.any((r) => r != ConnectivityResult.none);

    if (isOnline) {
      try {
        final ok = await _callApi(data);
        if (ok) return true;
        // API returned failure even online → save offline
      } catch (e) {
        AppLogger.d('⚠️ InspectTyre API failed: $e');
        // fall through to offline
      }
    }

    // ── 2. Offline — save to pending queue ───────────────────
    await OfflineHiveService.addPendingOperation(
      opType:     'inspectTyre',
      payload:    data,
      endpoint:   '/api/Inspection/InspectTire',
      httpMethod: 'PUT',
    );

    // ✅ FIX: InspectionCache bhi update karo taaki jab user view kare
    // toh fresh tire data dikhe (tread, pressure, etc.) — warna purana data dikhta hai
    final vehicleId = data['vehicleId'];
    if (vehicleId != null) {
      await OfflineHiveService.updateTireInInspectionCache(
        vehicleId.toString(),
        data,
      );
      AppLogger.d('🔄 InspectionCache updated offline for inspectTyre: vehicleId=$vehicleId');
    }

    AppLogger.d('📦 InspectTyre saved offline (will sync later)');
    throw _OfflineSavedException('Saved offline');
  }

  // ─── Raw API call ─────────────────────────────────────────
  Future<bool> _callApi(Map<String, dynamic> data) async {
    final cookie = await SecureStorage.getCookie();
    if (cookie == null || cookie.isEmpty) throw Exception("Authentication cookie missing");

    final url = Uri.parse('$baseUrl/api/Inspection/InspectTire');
    AppLogger.d("📤 InspectTyre REQUEST: ${jsonEncode(data)}");

    final response = await http.put(
      url,
      headers: {
        "Content-Type": "application/json",
        "Accept":       "application/json",
        "Cookie":       cookie,
      },
      body: jsonEncode(data),
    ).timeout(const Duration(seconds: 20));

    AppLogger.d("📡 InspectTyre STATUS: ${response.statusCode}");
    AppLogger.d("📥 InspectTyre BODY: ${response.body}");

    if (response.statusCode == 200) {
      final decoded = jsonDecode(response.body);
      if (decoded is Map) {
        if (decoded["didError"] == false) return true;
        throw Exception(decoded["errorMessage"] ?? "Inspection failed");
      }
      return true;
    }
    if (response.statusCode == 401 || response.statusCode == 403) {
      Get.find<GlobalLogoutHandler>().forceLogout();
      throw Exception("Session expired.");
    }
    throw Exception("InspectTyre failed (${response.statusCode})");
  }

  // ═══════════════════════════════════════════════════════════
  //  GET — Tire Details by TireId — Online + Offline Cache
  // ═══════════════════════════════════════════════════════════
  Future<Map<String, dynamic>> getTireById(int tireId) async {
    // ✅ FIX: Offline-created tyre (negative tempId) — seedha Hive se load karo
    if (tireId < 0) {
      AppLogger.d('📦 InspectTyre: Offline-created tyre (tempId=$tireId) — Hive se load');
      final hiveTyre = OfflineHiveService.getTyreById(tireId);
      if (hiveTyre != null) {
        return {
          'tireId':            hiveTyre.tireId,
          'tireSerialNo':      hiveTyre.serialNumber,
          'manufacturerId':    hiveTyre.manufacturerId,
          'sizeId':            hiveTyre.tireSizeId,
          'typeId':            hiveTyre.tireTypeId,
          'dispositionId':     hiveTyre.dispositionId,
          'vehicleId':         hiveTyre.vehicleId,
          'wheelPosition':     hiveTyre.wheelPosition,
          'outsideTread':      hiveTyre.outsideTread,
          'middleTread':       hiveTyre.middleTread,
          'insideTread':       hiveTyre.insideTread,
          'currentPressure':   hiveTyre.currentPressure,
          'currentTreadDepth': hiveTyre.currentTreadDepth,
          'currentHours':      hiveTyre.currentHours,
          'currentMiles':      hiveTyre.currentMiles,
        };
      }
      throw Exception('Offline tyre data not found for tempId=$tireId');
    }

    // ── 1. Connectivity check ─────────────────────────────────
    final results  = await Connectivity().checkConnectivity();
    final isOnline = results.any((r) => r != ConnectivityResult.none);

    if (isOnline) {
      try {
        final cookie = await SecureStorage.getCookie();
        if (cookie == null || cookie.isEmpty) throw Exception("Authentication cookie missing");

        final url = Uri.parse('$baseUrl/api/Tire/GetById/$tireId');
        final response = await http.get(
          url,
          headers: {"Accept": "application/json", "Cookie": cookie},
        ).timeout(const Duration(seconds: 20));

        AppLogger.d("📡 GetTireById STATUS: ${response.statusCode}");
        if (response.statusCode == 200) {
          final decoded = jsonDecode(response.body);
          if (decoded is Map && decoded["didError"] == false) {
            // ✅ Online: cache karo future offline ke liye
            await OfflineHiveService.saveTireDetailCache(tireId, response.body);
            return decoded["model"] ?? {};
          }
          throw Exception(decoded["errorMessage"] ?? "Failed to load tire");
        }
        if (response.statusCode == 401 || response.statusCode == 403) {
          Get.find<GlobalLogoutHandler>().forceLogout();
          throw Exception("Session expired.");
        }
        throw Exception("GetTireById failed (${response.statusCode})");
      } catch (e) {
        AppLogger.d('⚠️ InspectTyre.getTireById online failed: $e — trying cache');
        // fall through to offline
      }
    }

    // ── 2. OFFLINE: tire detail cache se load ─────────────────
    final cached = OfflineHiveService.getTireDetailCache(tireId);
    if (cached != null) {
      AppLogger.d('📦 InspectTyre: Loading from detail cache (tireId=$tireId)');
      try {
        final decoded = jsonDecode(cached);
        return (decoded['model'] as Map<String, dynamic>?) ?? {};
      } catch (e) {
        AppLogger.d('❌ InspectTyre cache parse error: $e');
      }
    }

    // ── 3. Fallback: TyreBox se basic data ───────────────────
    final hiveTyre = OfflineHiveService.getTyreById(tireId);
    if (hiveTyre != null) {
      AppLogger.d('📦 InspectTyre: Basic data from TyreBox (tireId=$tireId)');
      return {
        'tireId':            hiveTyre.tireId,
        'tireSerialNo':      hiveTyre.serialNumber,
        'manufacturerId':    hiveTyre.manufacturerId,
        'sizeId':            hiveTyre.tireSizeId,
        'typeId':            hiveTyre.tireTypeId,
        'dispositionId':     hiveTyre.dispositionId,
        'vehicleId':         hiveTyre.vehicleId,
        'wheelPosition':     hiveTyre.wheelPosition,
        'outsideTread':      hiveTyre.outsideTread,
        'middleTread':       hiveTyre.middleTread,
        'insideTread':       hiveTyre.insideTread,
        'currentPressure':   hiveTyre.currentPressure,
        'currentTreadDepth': hiveTyre.currentTreadDepth,
        'currentHours':      hiveTyre.currentHours,
        'currentMiles':      hiveTyre.currentMiles,
      };
    }

    // ── 4. No data — throw graceful error ────────────────────
    throw Exception('No offline data for tireId=$tireId. Please inspect this tire while online first.');
  }

  // ═══════════════════════════════════════════════════════════
  //  POST — Upload Tire Images (multipart)
  // ═══════════════════════════════════════════════════════════
  Future<String> uploadTireImages({required List<File> images, required int tireId}) async {
    try {
      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) throw Exception("Authentication cookie missing");

      final url     = Uri.parse('$baseUrl/api/Tire/CreateImages?tireId=$tireId');
      final request = http.MultipartRequest('POST', url);
      request.headers.addAll({"Accept": "application/json", "Cookie": cookie});

      for (final file in images) {
        final ext       = file.path.split('.').last.toLowerCase();
        final mediaType = ext == 'png' ? MediaType('image', 'png') : MediaType('image', 'jpeg');
        request.files.add(await http.MultipartFile.fromPath('imgsrc', file.path, contentType: mediaType));
      }

      final streamed = await request.send();
      final response = await http.Response.fromStream(streamed);
      AppLogger.d("📸 UPLOAD STATUS => ${response.statusCode}");

      if (response.statusCode == 200) {
        try {
          final j = jsonDecode(response.body);
          return j['imagesLocation'] ?? j['imageUrl'] ?? '';
        } catch (_) { return ''; }
      }
      return '';
    } catch (e) {
      AppLogger.d("❌ uploadTireImages: $e");
      return '';
    }
  }

  // ═══════════════════════════════════════════════════════════
  //  GET — Tire Images list
  // ═══════════════════════════════════════════════════════════
  Future<List<String>> fetchTireImages(int tireId, {int? vehicleId}) async {
    try {
      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) return [];
      if (vehicleId == null || vehicleId <= 0) return [];

      final url      = Uri.parse('$baseUrl/api/Inspection/ListImages?vehicleId=$vehicleId');
      final response = await http.get(url, headers: {"Accept": "application/json", "Cookie": cookie});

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
      AppLogger.d("❌ fetchTireImages: $e");
      return [];
    }
  }
}

// Internal exception — signals offline save to controller
class _OfflineSavedException implements Exception {
  final String message;
  _OfflineSavedException(this.message);
  @override String toString() => message;
}