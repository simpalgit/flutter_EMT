import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:collection/collection.dart'; // Official collection package for firstWhereOrNull
import 'package:emtrack/services/offline_hive_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/inspection_hive_models.dart';
import '../models/offline_hive_models.dart';
import '../utils/secure_storage.dart';
import '../utils/sync_service.dart';
import 'package:emtrack/utils/app_logger.dart';

const _inspOpTypes = {
  'inspectTyre',
  'vehicleInspect',
  'installTyre',
  'removeTyre',
  'rotateTireRemove',
  'rotateTireInstall',
};

const _baseUrl = 'https://emtrackotrapi-staging.azurewebsites.net';

class InspectionService {

  // ─── UNSYNCED LIST (pending tab) ─────────────────────────────────────────
  Future<List<InspectionHiveModel>> getUnsyncedInspections() async {
    final ops = OfflineHiveService.getPendingOperations()
        .where((op) => _inspOpTypes.contains(op.opType))
        .toList();

    // Group by vehicleId → ek vehicle = ek card
    final grouped = _groupOpsByVehicle(ops, isSynced: false);

    // Legacy SyncHiveService
    grouped.addAll(SyncHiveService.getUnsyncedList());

    grouped.sort((a, b) => b.inspectionDate.compareTo(a.inspectionDate));
    return grouped;
  }

  // ─── SYNCED LIST (history tab) ───────────────────────────────────────────
  Future<List<InspectionHiveModel>> getSyncedInspections() async {
    final allOps = OfflineHiveService.getAllPendingOps()
        .where((op) => _inspOpTypes.contains(op.opType))
        .toList();

    // Kisi bhi vehicleId ke liye agar ek bhi unsynced op hai toh
    // us vehicle ko SYNCED tab mein mat dikhao — woh UNSYNCED tab mein hai.
    final vehicleIdsWithAnyPending = <String>{};
    for (final op in allOps) {
      if (!op.isSynced) {
        final p = Map<String, dynamic>.from(op.payload);
        final vid = p['vehicleId']?.toString() ?? '';
        if (vid.isNotEmpty && vid != '0') {
          vehicleIdsWithAnyPending.add(vid);
        }
      }
    }

    final syncedOps = allOps.where((op) {
      if (!op.isSynced) return false;
      final p = Map<String, dynamic>.from(op.payload);
      final vid = p['vehicleId']?.toString() ?? '';
      if (vehicleIdsWithAnyPending.contains(vid)) return false;
      return true;
    }).toList();

    // Group by vehicleId → ek vehicle = ek card
    final grouped = _groupOpsByVehicle(syncedOps, isSynced: true);

    // Legacy SyncHiveService
    grouped.addAll(SyncHiveService.getSyncedList());

    grouped.sort((a, b) => (b.syncedAt ?? '').compareTo(a.syncedAt ?? ''));
    return grouped;
  }

  // ─── GROUP ops by vehicleId → returns one card per vehicle ───────────────
  static List<InspectionHiveModel> _groupOpsByVehicle(
      List<PendingOperationHiveModel> ops, {required bool isSynced}) {

    // Group strictly by vehicleId
    final Map<String, List<PendingOperationHiveModel>> groups = {};

    for (final op in ops) {
      final p = Map<String, dynamic>.from(op.payload);
      final vid = p['vehicleId']?.toString() ?? '';
      if (vid.isEmpty || vid == '0') continue;
      groups.putIfAbsent(vid, () => []).add(op);
    }

    // Get all pending operations to look for updateVehicle op globally
    final allPendingDeviceOps = OfflineHiveService.getAllPendingOps();

    final result = <InspectionHiveModel>[];

    for (final entry in groups.entries) {
      final vehicleId  = entry.key;
      final opsInGroup = entry.value;

      // Sort chronologically — first op = representative
      opsInGroup.sort((a, b) => a.createdAt.compareTo(b.createdAt));
      final rep = opsInGroup.first;

      String vehicleNumber = '';
      String accountName   = '';
      String locationName  = '';
      String requestorName = '';
      String comments      = '';
      int    parentAccountId = 0;
      int    locationId      = 0;
      String inspectionDate  = rep.createdAt;
      String? syncedAt       = rep.syncedAt;

      // Dhoondho agar pure queue mein is vehicleId ka updateVehicle pending hai
      final globalUpdateVehicleOp = allPendingDeviceOps.firstWhereOrNull((op) {
        if (op.opType == 'updateVehicle') {
          final uvp = Map<String, dynamic>.from(op.payload);
          return uvp['vehicleId']?.toString() == vehicleId;
        }
        return false;
      });

      if (globalUpdateVehicleOp != null) {
        final uvp = Map<String, dynamic>.from(globalUpdateVehicleOp.payload);
        final updatedVehicleNo = uvp['vehicleNumber']?.toString() ?? '';
        if (updatedVehicleNo.isNotEmpty) {
          vehicleNumber = updatedVehicleNo;
          AppLogger.d('🔄 Card vehicleNumber updated dynamically from global updateVehicle queue: $vehicleNumber');
        }
      }

      // Check inside the inspection group as a fallback if not found globally
      if (vehicleNumber.isEmpty) {
        final updateVehicleOp = opsInGroup.firstWhereOrNull(
              (op) => op.opType == 'updateVehicle',
        );
        if (updateVehicleOp != null) {
          final uvp = Map<String, dynamic>.from(updateVehicleOp.payload);
          final updatedVehicleNo = uvp['vehicleNumber']?.toString() ?? '';
          if (updatedVehicleNo.isNotEmpty) {
            vehicleNumber = updatedVehicleNo;
            AppLogger.d('🔄 Card vehicleNumber from updateVehicle op: $vehicleNumber');
          }
        }
      }

      for (final op in opsInGroup) {
        final pp = Map<String, dynamic>.from(op.payload);
        if (vehicleNumber.isEmpty) vehicleNumber  = pp['vehicleNumber']?.toString() ?? '';
        if (accountName.isEmpty)   accountName    = pp['accountName']?.toString()   ?? '';
        if (locationName.isEmpty)  locationName   = pp['locationName']?.toString()  ?? '';
        if (requestorName.isEmpty) requestorName  = pp['requestorName']?.toString() ?? '';
        if (comments.isEmpty)      comments       = pp['comments']?.toString()      ?? '';
        if (parentAccountId == 0)  parentAccountId = _int(pp['parentAccountId']);
        if (locationId == 0)       locationId     = _int(pp['locationId']);

        final d = pp['inspectionDate']?.toString() ?? '';
        if (d.isNotEmpty && (inspectionDate == rep.createdAt || d.compareTo(inspectionDate) < 0)) {
          inspectionDate = d;
        }
        if (syncedAt == null && op.syncedAt != null) syncedAt = op.syncedAt;
      }

      // ─── 🔥 CRITICAL TIRE COUNT DUPES FIX 🔥 ───
      const _tireOps = {
        'inspectTyre',
        'installTyre',
        'removeTyre',
        'rotateTireRemove',
        'rotateTireInstall',
      };

      final tireOpsInGroup = opsInGroup
          .where((op) => _tireOps.contains(op.opType))
          .toList();

      // Ek position par multiple operations ko control karne ke liye tracker map banaya
      final Map<String, String> uniquePositionToTireMap = {};

      for (final op in tireOpsInGroup) {
        final pp  = Map<String, dynamic>.from(op.payload);
        final tid = pp['tireId']?.toString() ?? '';
        final wp  = pp['wheelPosition']?.toString() ?? '';

        // Unique reference key select karein
        final positionKey = wp.isNotEmpty ? wp : (tid.isNotEmpty && tid != '0' ? tid : '');

        if (positionKey.isNotEmpty) {
          // Agar us single position par dusri important transactional operation aayi,
          // toh data map overwrite hoga (taaki count real distinct single transaction hi rahe)
          uniquePositionToTireMap[positionKey] = tid;
        }
      }

      final inspectedCount = uniquePositionToTireMap.isNotEmpty
          ? uniquePositionToTireMap.length
          : tireOpsInGroup.length;

      int totalCount = 0;
      for (final op in opsInGroup) {
        final pp = Map<String, dynamic>.from(op.payload);
        final tc = _int(pp['totalTyreCount']);
        if (tc > totalCount) totalCount = tc;
      }
      if (totalCount == 0) totalCount = inspectedCount;

      final repOpType = opsInGroup
          .map((o) => o.opType)
          .firstWhere((t) => t == 'vehicleInspect' || t == 'inspectTyre',
          orElse: () => rep.opType);

      final model = InspectionHiveModel(
        id:                 vehicleId,
        vehicleId:          vehicleId,
        vehicleNumber:      vehicleNumber.isNotEmpty ? vehicleNumber : 'Vehicle $vehicleId',
        accountName:        accountName,
        locationName:       locationName,
        parentAccountId:    parentAccountId,
        locationId:         locationId,
        inspectionDate:     inspectionDate,
        approverName:       '',
        requestorName:      requestorName,
        comments:           comments,
        status:             'A',
        isSynced:           isSynced,
        syncedAt:           syncedAt,
        inspectedTyreCount: inspectedCount,
        totalTyreCount:     totalCount,
        rejectionReason:    null,
        approverEmail:      null,
        action:             _actionFromOpType(repOpType),
      );

      result.add(model);
    }

    return result;
  }

  // ─── SAVE OFFLINE ─────────────────────────────────────────────────────────
  Future<void> saveInspectionOffline(Map<String, dynamic> payload) async {
    final action = payload['action']?.toString() ?? 'Inspect';

    await OfflineHiveService.addPendingOperation(
      opType:     _opTypeFromAction(action),
      payload:    payload,
      endpoint:   _endpointForAction(action),
      httpMethod: 'PUT',
    );

    AppLogger.d('📦 saveInspectionOffline → saved [${_opTypeFromAction(action)}]');
  }

  // ─── SINGLE SYNC (syncs ALL ops for this vehicleId) ──────────────────────
  Future<bool> syncInspection(InspectionHiveModel inspection) async {
    final allOps = OfflineHiveService.getAllPendingOps()
        .where((o) => _inspOpTypes.contains(o.opType) && !o.isSynced)
        .toList();

    final relatedOps = inspection.vehicleId.isNotEmpty
        ? allOps.where((o) {
      final p = Map<String, dynamic>.from(o.payload);
      return p['vehicleId']?.toString() == inspection.vehicleId;
    }).toList()
        : allOps.where((o) => o.id == inspection.id).toList();

    if (relatedOps.isNotEmpty) {
      bool anyOk = false;
      for (final op in relatedOps) {
        final ok = await _callApiForOp(op);
        if (ok) {
          await OfflineHiveService.markOperationSynced(op.id);
          anyOk = true;
        }
      }
      return anyOk;
    }

    return _syncLegacy(inspection);
  }

  // ─── SYNC ALL — SUPER FAST (parallel, no delay, WorkManager/Isolate style) ─
  Future<Map<String, int>> syncAll() async {
    int success = 0, failed = 0;

    // SP se tyre/vehicle mappings pehle load karo — tempId → realId resolution ke liye
    final prefs = await SharedPreferences.getInstance();
    for (final key in prefs.getKeys()) {
      if (key.startsWith('vehicle_real_id_')) {
        final tempId = key.replaceFirst('vehicle_real_id_', '');
        final realId = prefs.getInt(key);
        if (realId != null && realId > 0) {
          OfflineHiveService.registerVehicleRealId(tempId: tempId, realId: realId);
        }
      }
    }

    final allOps = OfflineHiveService.getPendingOperations()
        .where((op) => _inspOpTypes.contains(op.opType))
        .toList();

    // ✅ OLD APP STYLE: installTyre pehle, baaki parallel — NO 300ms delay
    // Old app mein callInspectTireAPI, callInstallTireAPI sab ek saath fire hote the
    final installOps = allOps.where((op) =>
    op.opType == 'installTyre' || op.opType == 'rotateTireInstall').toList();
    final otherOps = allOps.where((op) =>
    op.opType != 'installTyre' && op.opType != 'rotateTireInstall').toList();

    // ── Install ops: sequential (dependency order) ──
    for (final op in installOps) {
      final ok = await _callApiForOp(op);
      if (ok) {
        await OfflineHiveService.markOperationSynced(op.id);
        success++;
      } else {
        await OfflineHiveService.incrementRetryCount(op.id, error: 'API failure');
        failed++;
      }
    }

    // ── Other ops: PARALLEL (super fast — like old app fire-and-forget) ──
    final results = await Future.wait(
      otherOps.map((op) async {
        final ok = await _callApiForOp(op);
        if (ok) {
          await OfflineHiveService.markOperationSynced(op.id);
          return 1;
        } else {
          await OfflineHiveService.incrementRetryCount(op.id, error: 'API failure');
          return 0;
        }
      }),
      eagerError: false,
    );

    for (final r in results) {
      if (r == 1) success++; else failed++;
    }

    // ── Legacy SyncHive: parallel bhi ──
    final legacyResults = await Future.wait(
      SyncHiveService.getUnsyncedList().map((ins) => _syncLegacy(ins)),
      eagerError: false,
    );
    for (final ok in legacyResults) {
      ok ? success++ : failed++;
    }

    AppLogger.d('✅ InspectionService.syncAll — success: $success, failed: $failed');
    return {'success': success, 'failed': failed};
  }

  // ─── DELETE (deletes ALL ops for this vehicleId) ──────────────────────────
  Future<void> deleteInspection(String vehicleIdOrOpId) async {
    final allOps = OfflineHiveService.getAllPendingOps()
        .where((o) => _inspOpTypes.contains(o.opType))
        .toList();

    bool deleted = false;
    for (final op in allOps) {
      final p = Map<String, dynamic>.from(op.payload);
      final vid = p['vehicleId']?.toString() ?? '';
      if (vid == vehicleIdOrOpId || op.id == vehicleIdOrOpId) {
        await OfflineHiveService.deletePendingOperation(op.id);
        deleted = true;
      }
    }

    if (!deleted) {
      await SyncHiveService.deleteInspection(vehicleIdOrOpId);
    }
  }

  // ─── PRIVATE: HTTP call for PendingOperationHiveModel ────────────────────
  Future<bool> _callApiForOp(PendingOperationHiveModel op) async {
    try {
      final cookie = await SecureStorage.getCookie() ?? '';
      final payload = Map<String, dynamic>.from(op.payload);


      final prefs = await SharedPreferences.getInstance();

      // TireId resolve karo
      final rawTireId = payload['tireId'];
      if (rawTireId != null) {
        final tireIdStr = rawTireId.toString();
        if (tireIdStr.startsWith('-')) {
          final realTireId = prefs.getInt('tyre_real_id_$tireIdStr');
          if (realTireId != null && realTireId > 0) {
            AppLogger.d('🔑 _callApiForOp: tempTireId $tireIdStr → realId $realTireId');
            payload['tireId'] = realTireId;
          } else {
            // RealId nahi mila — createTyre abhi sync nahi hua, skip karo
            AppLogger.d('⏳ _callApiForOp [${op.opType}]: tireId $tireIdStr not resolved yet — skipping');
            return false;
          }
        }
      }

      // VehicleId resolve karo
      final rawVehicleId = payload['vehicleId'];
      if (rawVehicleId != null) {
        final vIdStr = rawVehicleId.toString();
        if (vIdStr.startsWith('-')) {
          // Pehle SP se check karo
          final realVehicleId = prefs.getInt('vehicle_real_id_$vIdStr');
          if (realVehicleId != null && realVehicleId > 0) {
            AppLogger.d('🔑 _callApiForOp: tempVehicleId $vIdStr → realId $realVehicleId');
            payload['vehicleId'] = realVehicleId;
          } else {
            // OfflineHiveService in-memory map se check karo
            final mappings = OfflineHiveService.getVehicleRealIdMappingsSync();
            final resolvedId = mappings[vIdStr];
            if (resolvedId != null && resolvedId > 0) {
              AppLogger.d('🔑 _callApiForOp: tempVehicleId $vIdStr → realId $resolvedId (Hive map)');
              payload['vehicleId'] = resolvedId;
            } else {
              // RealId nahi mila — createVehicle abhi sync nahi hua, skip karo
              AppLogger.d('⏳ _callApiForOp [${op.opType}]: vehicleId $vIdStr not resolved yet — skipping');
              return false;
            }
          }
        }
      }

      // ✅ rimDispositionId integer hona chahiye ('' string server ko 500 deta tha)
      final existingRim = payload['rimDispositionId'];
      if (existingRim == null || existingRim == '' || existingRim == 0) {
        payload['rimDispositionId'] = 0;
      }

      // UI-only fields remove karo
      payload.remove('isPendingSync');
      payload.remove('vehicleNumber');
      payload.remove('locationName');
      payload.remove('accountName');
      payload.remove('requestorName');
      payload.remove('inspectedTyreCount');
      payload.remove('totalTyreCount');

      final uri = Uri.parse('$_baseUrl${op.endpoint}');
      final headers = {
        'Content-Type': 'application/json',
        if (cookie.isNotEmpty) 'Cookie': cookie,
      };

      // removeTyre/rotateTireRemove ke liye payload array mein wrap karo
      final isRemoveOp = op.opType == 'removeTyre' || op.opType == 'rotateTireRemove';
      final body = isRemoveOp ? jsonEncode([payload]) : jsonEncode(payload);

      AppLogger.d('📤 _callApiForOp [${op.opType}] PAYLOAD: $body');

      final response = op.httpMethod.toUpperCase() == 'PUT'
          ? await http.put(uri, headers: headers, body: body).timeout(const Duration(seconds: 30))
          : await http.post(uri, headers: headers, body: body).timeout(const Duration(seconds: 30));

      AppLogger.d('📡 [${op.httpMethod}] ${op.endpoint} → ${response.statusCode}');
      if (response.statusCode != 200) {
        AppLogger.d('❌ Response body: ${response.body}');
      }

      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (e) {
      AppLogger.d('❌ _callApiForOp [${op.opType}]: $e');
      return false;
    }
  }

  // ─── PRIVATE: Legacy SyncHiveService sync ────────────────────────────────
  Future<bool> _syncLegacy(InspectionHiveModel ins) async {
    try {
      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) return false;
      final url = Uri.parse('$_baseUrl${_endpointForAction(ins.action)}');
      final response = await http.put(url,
        headers: {'Content-Type': 'application/json', 'Cookie': cookie},
        body: jsonEncode({
          'vehicleId':      ins.vehicleId,
          'vehicleNumber':  ins.vehicleNumber,
          'parentAccountId':ins.parentAccountId,
          'locationId':     ins.locationId,
          'inspectionDate': ins.inspectionDate,
          'requestorName':  ins.requestorName,
          'comments':       ins.comments,
          'status':         ins.status,
        }),
      ).timeout(const Duration(seconds: 20));
      if (response.statusCode == 200 || response.statusCode == 201) {
        await SyncHiveService.markAsSynced(ins.id);
        return true;
      }
      return false;
    } catch (e) {
      AppLogger.d('❌ _syncLegacy: $e');
      return false;
    }
  }

  static String _opTypeFromAction(String action) {
    switch (action) {
      case 'Install': return 'installTyre';
      case 'Remove':  return 'removeTyre';
      default:        return 'vehicleInspect';
    }
  }

  String _endpointForAction(String action) {
    switch (action) {
      case 'Install': return '/api/Inspection/InstallTire';
      case 'Remove':  return '/api/Inspection/RemoveTire';
      default:        return '/api/Inspection/InspectTire';
    }
  }

  static String _actionFromOpType(String opType) {
    switch (opType) {
      case 'installTyre':
      case 'rotateTireInstall':
        return 'Install';
      case 'removeTyre':
      case 'rotateTireRemove':
        return 'Remove';
      default:
        return 'Inspect';
    }
  }

  static int _int(dynamic v) {
    if (v == null) return 0;
    if (v is int) return v;
    return int.tryParse(v.toString()) ?? 0;
  }
}