import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:emtrack/models/masterDataMobileModel/Tire_remove_reason_model.dart';
import 'package:emtrack/models/masterDataMobileModel/tire_desposition_model.dart';
import 'package:emtrack/models/masterDataMobileModel/master_model.dart';
import 'package:emtrack/services/api_constants.dart';
import 'package:emtrack/services/offline_hive_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:http/http.dart' as http;

class RemoveTyreService {
  // ✅ Memory cache — ek baar load ho toh dobara API nahi maaro
  static MasterModel? _cachedMaster;

  // ==========================================================
  // ✅ SUBMIT REMOVE TYRE — Online + Offline Support
  // ==========================================================
  Future<bool> submitRemoveTyre(Map<String, dynamic> data) async {
    final results = await Connectivity().checkConnectivity();
    final isOnline = results.any((r) => r != ConnectivityResult.none);

    if (isOnline) {
      try {
        final ok = await _callApi(data);
        if (ok) {
          await _updateLocalOnRemove(data);
          return true;
        }
      } catch (e) {
        print('⚠️ RemoveTyre API failed: $e — saving offline');
      }
    }

    await OfflineHiveService.addPendingOperation(
      opType: 'removeTyre',
      payload: data,
      endpoint: '/api/Inspection/RemoveTire',
      httpMethod: 'PUT',
    );
    await _updateLocalOnRemove(data);
    print('📦 RemoveTyre saved offline (will sync later)');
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
        print(
          '🔄 TyreHive remove updated: tireId=$tId → disposition=$dispName (id=$dispId)',
        );
      }
    }
    if (vehicleId != null) {
      final vId = vehicleId is int
          ? vehicleId
          : int.tryParse(vehicleId.toString());
      if (vId != null && vId > 0) {
        await OfflineHiveService.updateVehicleTireCount(vId, -1);
      }
    }
  }

  int _dispositionNameToId(String name) {
    switch (name.toLowerCase().trim()) {
      case 'installed':
        return 7;
      case 'inventory':
        return 8;
      case 'on hold':
        return 9;
      case 'scrap':
        return 10;
      case 'repair':
        return 11;
      case 'retread':
        return 12;
      default:
        return 8;
    }
  }

  String _dispositionIdToName(int id) {
    switch (id) {
      case 7:
        return 'Installed';
      case 8:
        return 'Inventory';
      case 9:
        return 'On Hold';
      case 10:
        return 'Scrap';
      case 11:
        return 'Repair';
      case 12:
        return 'Retread';
      default:
        return 'Inventory';
    }
  }

  Future<bool> _callApi(Map<String, dynamic> data) async {
    final url = Uri.parse("${ApiConstants.baseUrl}/api/Inspection/RemoveTire");
    final cookies = await SecureStorage.getCookie();

    final response = await http
        .put(
      url,
      headers: {
        "Content-Type": "application/json",
        if (cookies != null && cookies.isNotEmpty) "Cookie": cookies,
      },
      body: jsonEncode([data]),
    )
        .timeout(const Duration(seconds: 20));

    print("📦 REMOVE TYRE PAYLOAD => $data");
    print("📡 RESPONSE => ${response.body}");

    if (response.statusCode == 200) return true;

    throw Exception(
      "Failed to remove tyre. StatusCode: ${response.statusCode}",
    );
  }

  // ==========================================================
  // ✅ GET MASTER DATA — Memory Cache + Hive Cache + API
  // ==========================================================
  Future<MasterModel?> getMasterData() async {
    // ✅ Step 1: Memory cache mein hai toh instantly return karo
    if (_cachedMaster != null) {
      print('⚡ RemoveTyre: MasterData from memory cache');
      return _cachedMaster;
    }

    // ✅ Step 2: Hive JSON cache se try karo (offline ke liye bhi fast)
    final cachedJson = OfflineHiveService.getMasterDataJson();
    if (cachedJson != null) {
      try {
        final jsonMap = json.decode(cachedJson);
        if (jsonMap["model"] != null) {
          _cachedMaster = MasterModel.fromJson(jsonMap["model"]);
          print('📦 RemoveTyre: MasterData from Hive JSON cache');
          return _cachedMaster;
        }
      } catch (e) {
        print('❌ RemoveTyre MasterData cache parse error: $e');
      }
    }

    // ✅ Step 3: Online API call karo
    try {
      final results = await Connectivity().checkConnectivity();
      final isOnline = results.any((r) => r != ConnectivityResult.none);

      if (isOnline) {
        final url = Uri.parse(
          "${ApiConstants.baseUrl}/api/MasterData/GetMasterDataMobile",
        );
        final cookies = await SecureStorage.getCookie();
        if (cookies == null || cookies.isEmpty) throw Exception("No cookie");

        final response = await http
            .get(
          url,
          headers: {
            "Content-Type": "application/json",
            "Cookie": cookies,
          },
        )
            .timeout(const Duration(seconds: 15));

        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          if (data is Map<String, dynamic> && data["model"] != null) {
            await OfflineHiveService.saveMasterDataJson(response.body);
            _cachedMaster = MasterModel.fromJson(data["model"]);
            print('✅ RemoveTyre: MasterData fetched from API');
            return _cachedMaster;
          }
        }
      }
    } catch (e) {
      print("⚠️ RemoveTyre getMasterData online failed: $e");
    }

    print("❌ RemoveTyre: No master data available");
    return null;
  }

  // ==========================================================
  // ✅ GET REMOVAL REASONS
  // ==========================================================
  Future<List<TireRemovalReason>> getRemovalReason() async {
    final hiveReasons = OfflineHiveService.getTireRemovalReasons();
    if (hiveReasons.isNotEmpty) {
      try {
        return hiveReasons
            .map(
              (e) => TireRemovalReason.fromJson(Map<String, dynamic>.from(e)),
        )
            .toList();
      } catch (_) {}
    }
    final master = await getMasterData();
    if (master == null) return [];
    return master.tireRemovalReasons;
  }

  // ==========================================================
  // ✅ GET DISPOSITIONS
  // ==========================================================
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

