import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:emtrack/models/masterDataMobileModel/Tire_remove_reason_model.dart';
import 'package:emtrack/models/masterDataMobileModel/tire_desposition_model.dart';
import 'package:emtrack/models/masterDataMobileModel/master_model.dart';
import 'package:emtrack/services/api_constants.dart';
import 'package:emtrack/services/offline_hive_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:emtrack/utils/app_logger.dart';

class RemoveTyreService {
  static MasterModel? _cachedMaster;

  Future<bool> submitRemoveTyre(Map<String, dynamic> data) async {
    // ── 0. Resolve tempIds → realIds (SP se) ─────────────────
    final prefs = await SharedPreferences.getInstance();

    final rawTireId = data['tireId'];
    if (rawTireId != null) {
      final tireIdStr = rawTireId.toString();
      if (tireIdStr.startsWith('-')) {
        final realTireId = prefs.getInt('tyre_real_id_$tireIdStr');
        if (realTireId != null && realTireId > 0) {
          AppLogger.d('🔑 RemoveTyre: tempTireId $tireIdStr → realId $realTireId');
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
          AppLogger.d('🔑 RemoveTyre: tempVehicleId $vIdStr → realId $realVehicleId');
          data['vehicleId'] = realVehicleId;
        }
      }
    }

    final results = await Connectivity().checkConnectivity();
    final isOnline = results.any((r) => r != ConnectivityResult.none);

    AppLogger.d('🌐 RemoveTyre isOnline: $isOnline');

    if (isOnline) {
      try {
        final ok = await _callApi(data);
        if (ok) {
          // ✅ FIX Bug-Remove-Sync: Online remove successful — protect tireId from
          // saveTyres() overwrite. Server propagation delay ki wajah se API fresh
          // data mein yeh tire abhi bhi "Installed" dikh sakta hai.
          final rawTId = data['tireId'];
          if (rawTId != null) {
            final tId = rawTId is int ? rawTId : (int.tryParse(rawTId.toString()) ?? 0);
            if (tId > 0) OfflineHiveService.markTireAsRecentlyRemoved(tId);
          }
          await _updateLocalOnRemove(data);
          AppLogger.d('✅ RemoveTyre online success');
          return true;
        }
        AppLogger.d('⚠️ RemoveTyre API returned false — saving offline');
      } catch (e) {
        AppLogger.d('⚠️ RemoveTyre API exception: $e — saving offline');
      }
    } else {
      AppLogger.d('📵 RemoveTyre no internet — saving offline');
    }

    await OfflineHiveService.addPendingOperation(
      opType: 'removeTyre',
      payload: data,
      endpoint: '/api/Inspection/RemoveTire',
      httpMethod: 'PUT',
    );
    await _updateLocalOnRemove(data);
    AppLogger.d('📦 RemoveTyre saved offline (will sync later)');
    throw _OfflineSavedException('Saved offline');
  }

  Future<void> _updateLocalOnRemove(Map<String, dynamic> data) async {
    final tireId = data['tireId'];
    final vehicleId = data['vehicleId'];

    final rawDispName = (data['dispositionName']?.toString() ?? '').trim();
    final rawDispId = data['dispositionId'];

    final dispId = rawDispName.isNotEmpty
        ? _dispositionNameToId(rawDispName)
        : (rawDispId is int
        ? rawDispId
        : (int.tryParse(rawDispId.toString()) ?? 8));

    final dispName = rawDispName.isNotEmpty
        ? rawDispName
        : _dispositionIdToName(dispId);

    if (tireId != null) {
      final tId = tireId is int ? tireId : int.tryParse(tireId.toString());
      if (tId != null && tId > 0) {
        await OfflineHiveService.updateTyreDisposition(
          tireId: tId,
          dispositionId: dispId,
          dispositionName: dispName,
          wheelPosition: null,
          vehicleId: null,
        );
        AppLogger.d('🔄 TyreHive remove updated: tireId=$tId → disposition=$dispName (id=$dispId)');
      }
    }
    if (vehicleId != null) {
      final vId = vehicleId is int
          ? vehicleId
          : int.tryParse(vehicleId.toString());
      if (vId != null && vId > 0) {
        await OfflineHiveService.updateVehicleTireCount(vId, -1);
        // ✅ FIX: Naya synced vehicle Hive VehicleBox mein nahi hoga — yeh normal hai
        // UI update AllVehicleController ke through ho jaata hai
      }
    }
  }

  // ✅ FIX: "OnHold", "on hold", "on-hold" sab handle karo
  // Server "OnHold" bhejta hai (bina space), UI "On Hold" dikhata hai
  int _dispositionNameToId(String name) {
    final normalized = name.toLowerCase().replaceAll(RegExp(r'[\s\-_]'), '');
    switch (normalized) {
      case 'scrap':     return 1;
      case 'repair':    return 2;
      case 'retread':   return 3;
      case 'onhold':    return 4;  // ✅ "OnHold", "on hold", "on-hold" → 4
      case 'installed': return 7;
      case 'inventory': return 8;
      default:          return 8;
    }
  }

  String _dispositionIdToName(int id) {
    switch (id) {
      case 1:  return 'Scrap';
      case 2:  return 'Repair';
      case 3:  return 'Retread';
      case 4:  return 'On Hold';
      case 7:  return 'Installed';
      case 8:  return 'Inventory';
      default: return 'Inventory';
    }
  }

  Future<bool> _callApi(Map<String, dynamic> data) async {
    final url = Uri.parse("${ApiConstants.baseUrl}/api/Inspection/RemoveTire");
    final cookies = await SecureStorage.getCookie();

    AppLogger.d('🍪 Cookie present: ${cookies != null && cookies.isNotEmpty}');
    AppLogger.d('📤 RemoveTyre URL: $url');

    final cleanData = Map<String, dynamic>.from(data);
    final rim = cleanData['rimDispositionId'];
    if (rim == null || rim == '' || rim.toString().isEmpty) {
      cleanData['rimDispositionId'] = 0;
    } else {
      cleanData['rimDispositionId'] = rim is int
          ? rim
          : (int.tryParse(rim.toString()) ?? 0);
    }

    final body = jsonEncode([cleanData]);
    AppLogger.d('📤 RemoveTyre body: $body');

    try {
      final response = await http.put(
        url,
        headers: {
          "Content-Type": "application/json",
          if (cookies != null) "Cookie": cookies,
        },
        body: body,
      ).timeout(const Duration(seconds: 30));

      AppLogger.d('📡 RemoveTyre STATUS: ${response.statusCode}');
      AppLogger.d('📡 RemoveTyre BODY: ${response.body}');

      if (response.statusCode == 200) {
        try {
          final decoded = jsonDecode(response.body);
          if (decoded is Map && decoded['didError'] == true) {
            AppLogger.d('❌ Server didError: ${decoded['errorMessage']}');
            return false;
          }
        } catch (_) {}
        return true;
      }
      AppLogger.d('❌ RemoveTyre HTTP ${response.statusCode} — body: ${response.body}');
      return false;
    } catch (e) {
      AppLogger.d('❌ RemoveTyre network exception: $e');
      rethrow;
    }
  }

  Future<MasterModel?> getMasterData() async {
    if (_cachedMaster != null) {
      AppLogger.d('⚡ RemoveTyre: MasterData from memory cache');
      return _cachedMaster;
    }

    final cachedJson = OfflineHiveService.getMasterDataJson();
    if (cachedJson != null) {
      try {
        final jsonMap = jsonDecode(cachedJson);
        if (jsonMap["model"] != null) {
          _cachedMaster = MasterModel.fromJson(jsonMap["model"]);
          AppLogger.d('📦 RemoveTyre: MasterData from Hive JSON cache');
          return _cachedMaster;
        }
      } catch (e) {
        AppLogger.d('❌ RemoveTyre MasterData cache parse error: $e');
      }
    }

    try {
      final results = await Connectivity().checkConnectivity();
      final isOnline = results.any((r) => r != ConnectivityResult.none);

      if (isOnline) {
        final url = Uri.parse("${ApiConstants.baseUrl}/api/MasterData/GetMasterDataMobile");
        final cookies = await SecureStorage.getCookie();
        if (cookies == null || cookies.isEmpty) throw Exception("No cookie");

        final response = await http
            .get(url, headers: {
          "Content-Type": "application/json",
          "Cookie": cookies,
        })
            .timeout(const Duration(seconds: 15));

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          if (data is Map<String, dynamic> && data["model"] != null) {
            await OfflineHiveService.saveMasterDataJson(response.body);
            _cachedMaster = MasterModel.fromJson(data["model"]);
            AppLogger.d('✅ RemoveTyre: MasterData fetched from API');
            return _cachedMaster;
          }
        }
      }
    } catch (e) {
      AppLogger.d("⚠️ RemoveTyre getMasterData online failed: $e");
    }

    AppLogger.d("❌ RemoveTyre: No master data available");
    return null;
  }

  Future<List<TireRemovalReason>> getRemovalReason() async {
    final hiveReasons = OfflineHiveService.getTireRemovalReasons();
    if (hiveReasons.isNotEmpty) {
      try {
        return hiveReasons
            .map((e) => TireRemovalReason.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      } catch (_) {}
    }
    final master = await getMasterData();
    if (master == null) return [];
    return master.tireRemovalReasons;
  }

  Future<List<TireDisposition>> getDispositions() async {
    final hiveDisp = OfflineHiveService.getTireDispositions();
    if (hiveDisp.isNotEmpty) {
      try {
        return hiveDisp
            .map((e) => TireDisposition.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      } catch (_) {}
    }
    final master = await getMasterData();
    if (master == null) return [];
    return master.tireDispositions;
  }
}

class _OfflineSavedException implements Exception {
  final String message;
  _OfflineSavedException(this.message);
  @override
  String toString() => message;
}