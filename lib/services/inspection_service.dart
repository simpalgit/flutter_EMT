import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:collection/collection.dart'; // Official collection package for firstWhereOrNull
import 'package:emtrack/services/offline_hive_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/inspection_hive_models.dart';
import '../models/offline_hive_models.dart';
import '../utils/secure_storage.dart';
import '../utils/sync_service.dart';
import 'network_sync_servives.dart'; // ✅ NEW: SyncCoordinator (shared lock)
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


  static Future<void> _loadVehicleRealIdMappings() async {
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
  }

  // ─── UNSYNCED LIST (pending tab) ─────────────────────────────────────────
  Future<List<InspectionHiveModel>> getUnsyncedInspections() async {
    await _loadVehicleRealIdMappings();
    final ops = OfflineHiveService.getPendingOperations()
        .where((op) => _inspOpTypes.contains(op.opType))
        .toList();

    final grouped = _groupOpsByVehicle(ops, isSynced: false);

    // Legacy SyncHiveService
    grouped.addAll(SyncHiveService.getUnsyncedList());

    grouped.sort((a, b) => b.inspectionDate.compareTo(a.inspectionDate));
    return grouped;
  }


  static String _normalizeVid(String vid) {
    if (vid.startsWith('-')) {
      final real = OfflineHiveService.getVehicleRealIdMappingsSync()[vid];
      if (real != null && real > 0) return real.toString();
    }
    return vid;
  }

  Future<List<InspectionHiveModel>> getSyncedInspections() async {
    await _loadVehicleRealIdMappings();
    final allOps = OfflineHiveService.getAllPendingOps()
        .where((op) => _inspOpTypes.contains(op.opType))
        .toList();

    final vehicleIdsWithAnyPending = <String>{};
    for (final op in allOps) {
      if (!op.isSynced) {
        final p = Map<String, dynamic>.from(op.payload);
        final vid = _normalizeVid(p['vehicleId']?.toString() ?? '');
        if (vid.isNotEmpty && vid != '0') {
          vehicleIdsWithAnyPending.add(vid);
        }
      }
    }

    final syncedOps = allOps.where((op) {
      if (!op.isSynced) return false;
      final p = Map<String, dynamic>.from(op.payload);
      final vid = _normalizeVid(p['vehicleId']?.toString() ?? '');
      if (vehicleIdsWithAnyPending.contains(vid)) return false;
      return true;
    }).toList();

    final grouped = _groupOpsByVehicle(syncedOps, isSynced: true);

    final legacySynced = SyncHiveService.getSyncedList().where(
          (ins) => !vehicleIdsWithAnyPending.contains(ins.vehicleId),
    );
    grouped.addAll(legacySynced);

    grouped.sort((a, b) => (b.syncedAt ?? '').compareTo(a.syncedAt ?? ''));
    return grouped;
  }

  static List<InspectionHiveModel> _groupOpsByVehicle(
      List<PendingOperationHiveModel> ops, {required bool isSynced}) {

    final Map<String, List<PendingOperationHiveModel>> groups = {};


    for (final op in ops) {
      final p = Map<String, dynamic>.from(op.payload);
      final rawVid = p['vehicleId']?.toString() ?? '';
      if (rawVid.isEmpty || rawVid == '0') continue;
      final vid = _normalizeVid(rawVid);
      groups.putIfAbsent(vid, () => []).add(op);
    }

    final allPendingDeviceOps = OfflineHiveService.getAllPendingOps();

    final result = <InspectionHiveModel>[];

    for (final entry in groups.entries) {
      final vehicleId  = entry.key;
      final opsInGroup = entry.value;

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

      final globalUpdateVehicleOp = allPendingDeviceOps.firstWhereOrNull((op) {
        if (op.opType == 'updateVehicle') {
          final uvp = Map<String, dynamic>.from(op.payload);
          final uvid = uvp['vehicleId']?.toString() ?? '';
          return _normalizeVid(uvid) == vehicleId;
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

      if (vehicleNumber.isEmpty ||
          accountName.isEmpty ||
          locationName.isEmpty ||
          requestorName.isEmpty) {
        final fallbackOp = allPendingDeviceOps.firstWhereOrNull((op) {
          if (!_inspOpTypes.contains(op.opType)) return false;
          final pp = Map<String, dynamic>.from(op.payload);
          final ppVid = pp['vehicleId']?.toString() ?? '';
          if (_normalizeVid(ppVid) != vehicleId) return false;
          final hasVNo = (pp['vehicleNumber']?.toString() ?? '').isNotEmpty;
          final hasAcc = (pp['accountName']?.toString() ?? '').isNotEmpty;
          final hasLoc = (pp['locationName']?.toString() ?? '').isNotEmpty;
          final hasReq = (pp['requestorName']?.toString() ?? '').isNotEmpty;
          return hasVNo || hasAcc || hasLoc || hasReq;
        });

        if (fallbackOp != null) {
          final fp = Map<String, dynamic>.from(fallbackOp.payload);
          if (vehicleNumber.isEmpty) {
            vehicleNumber = fp['vehicleNumber']?.toString() ?? '';
          }
          if (accountName.isEmpty) {
            accountName = fp['accountName']?.toString() ?? '';
          }
          if (locationName.isEmpty) {
            locationName = fp['locationName']?.toString() ?? '';
          }
          if (requestorName.isEmpty) {
            requestorName = fp['requestorName']?.toString() ?? '';
          }
          if (parentAccountId == 0) {
            parentAccountId = _int(fp['parentAccountId']);
          }
          if (locationId == 0) {
            locationId = _int(fp['locationId']);
          }
          AppLogger.d(
              '🔄 Card metadata back-filled from sibling op for vehicleId=$vehicleId (rotate-only group fix)');
        }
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

      final Map<String, String> uniquePositionToTireMap = {};

      for (final op in tireOpsInGroup) {
        final pp  = Map<String, dynamic>.from(op.payload);
        final tid = pp['tireId']?.toString() ?? '';
        final wp  = pp['wheelPosition']?.toString() ?? '';

        final positionKey = wp.isNotEmpty ? wp : (tid.isNotEmpty && tid != '0' ? tid : '');

        if (positionKey.isNotEmpty) {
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

  Future<bool> syncInspection(InspectionHiveModel inspection) async {
    return SyncCoordinator.runExclusive<bool>(() async {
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

        int _priority(String opType) {
          if (opType == 'removeTyre' || opType == 'rotateTireRemove') return 0;
          if (opType == 'installTyre' || opType == 'rotateTireInstall') return 1;
          return 2;
        }
        relatedOps.sort((a, b) {
          final pa = _priority(a.opType);
          final pb = _priority(b.opType);
          if (pa != pb) return pa.compareTo(pb);
          return a.createdAt.compareTo(b.createdAt);
        });

        bool anyOk = false;
        final List<PendingOperationHiveModel> stillFailed = [];
        for (final op in relatedOps) {
          final ok = await _callApiForOp(op);
          if (ok) {
            await OfflineHiveService.markOperationSynced(op.id);

            await OfflineHiveService.applyPostSyncTyreUpdate(
              opType: op.opType,
              payload: Map<String, dynamic>.from(op.payload),
            );
            anyOk = true;
          } else {
            stillFailed.add(op);
          }
        }


        if (stillFailed.isNotEmpty) {
          AppLogger.d(
              '🔁 syncInspection: ${stillFailed.length} ops failed — retrying once...');
          await Future.delayed(const Duration(seconds: 1));
          for (final op in stillFailed) {
            final ok = await _callApiForOp(op);
            if (ok) {
              await OfflineHiveService.markOperationSynced(op.id);
              await OfflineHiveService.applyPostSyncTyreUpdate(
                opType: op.opType,
                payload: Map<String, dynamic>.from(op.payload),
              );
              anyOk = true;
            }
          }
        }

        return anyOk;
      }

      return _syncLegacy(inspection);
    });
  }


  Future<Map<String, int>> syncAll() async {
    return SyncCoordinator.runExclusive<Map<String, int>>(() async {
      int success = 0, failed = 0;
      final List<PendingOperationHiveModel> failedOpsForRetry = [];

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

      final removeOps = allOps.where((op) =>
      op.opType == 'removeTyre' || op.opType == 'rotateTireRemove').toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
      final installOps = allOps.where((op) =>
      op.opType == 'installTyre' || op.opType == 'rotateTireInstall').toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
      final otherOps = allOps.where((op) =>
      op.opType != 'installTyre' &&
          op.opType != 'rotateTireInstall' &&
          op.opType != 'removeTyre' &&
          op.opType != 'rotateTireRemove').toList();

      for (final op in removeOps) {

        await Future<void>.delayed(Duration.zero);
        final ok = await _callApiForOp(op);
        if (ok) {
          await OfflineHiveService.markOperationSynced(op.id);

          await OfflineHiveService.applyPostSyncTyreUpdate(
            opType: op.opType,
            payload: Map<String, dynamic>.from(op.payload),
          );
          success++;
        } else {
          await OfflineHiveService.incrementRetryCount(op.id, error: 'API failure');
          failed++;
          failedOpsForRetry.add(op);
        }
      }

      // ── Install ops: sequential (dependency order) ──
      for (final op in installOps) {
        final ok = await _callApiForOp(op);
        if (ok) {
          await OfflineHiveService.markOperationSynced(op.id);

          await OfflineHiveService.applyPostSyncTyreUpdate(
            opType: op.opType,
            payload: Map<String, dynamic>.from(op.payload),
          );
          success++;
        } else {
          await OfflineHiveService.incrementRetryCount(op.id, error: 'API failure');
          failed++;
          failedOpsForRetry.add(op);
        }
      }

      // ── Other ops: PARALLEL (super fast — like old app fire-and-forget) ──
      final results = await Future.wait(
        otherOps.map((op) async {
          final ok = await _callApiForOp(op);
          if (ok) {
            await OfflineHiveService.markOperationSynced(op.id);
            await OfflineHiveService.applyPostSyncTyreUpdate(
              opType: op.opType,
              payload: Map<String, dynamic>.from(op.payload),
            );
            return true;
          } else {
            await OfflineHiveService.incrementRetryCount(op.id, error: 'API failure');
            return false;
          }
        }),
        eagerError: false,
      );

      for (int i = 0; i < results.length; i++) {
        if (results[i]) {
          success++;
        } else {
          failed++;
          failedOpsForRetry.add(otherOps[i]);
        }
      }

      // ── Legacy SyncHive: parallel bhi ──
      final legacyList = SyncHiveService.getUnsyncedList();
      final legacyResults = await Future.wait(
        legacyList.map((ins) => _syncLegacy(ins)),
        eagerError: false,
      );
      final List<InspectionHiveModel> legacyFailedForRetry = [];
      for (int i = 0; i < legacyResults.length; i++) {
        if (legacyResults[i]) {
          success++;
        } else {
          failed++;
          legacyFailedForRetry.add(legacyList[i]);
        }
      }

      AppLogger.d('✅ InspectionService.syncAll (pass 1) — success: $success, failed: $failed');

      if (failedOpsForRetry.isNotEmpty || legacyFailedForRetry.isNotEmpty) {
        AppLogger.d(
            '🔁 syncAll: ${failedOpsForRetry.length} ops + ${legacyFailedForRetry.length} legacy failed — running 1 auto-retry pass...');
        await Future.delayed(const Duration(seconds: 2));


        for (final key in prefs.getKeys()) {
          if (key.startsWith('vehicle_real_id_')) {
            final tempId = key.replaceFirst('vehicle_real_id_', '');
            final realId = prefs.getInt(key);
            if (realId != null && realId > 0) {
              OfflineHiveService.registerVehicleRealId(tempId: tempId, realId: realId);
            }
          }
        }


        failedOpsForRetry.sort((a, b) {
          int prio(String t) {
            if (t == 'removeTyre' || t == 'rotateTireRemove') return 0;
            if (t == 'installTyre' || t == 'rotateTireInstall') return 1;
            return 2;
          }
          final pa = prio(a.opType);
          final pb = prio(b.opType);
          if (pa != pb) return pa.compareTo(pb);
          return a.createdAt.compareTo(b.createdAt);
        });

        for (final op in failedOpsForRetry) {
          if (op.isSynced) continue;
          final ok = await _callApiForOp(op);
          if (ok) {
            await OfflineHiveService.markOperationSynced(op.id);
            await OfflineHiveService.applyPostSyncTyreUpdate(
              opType: op.opType,
              payload: Map<String, dynamic>.from(op.payload),
            );
            success++;
            failed--;
            AppLogger.d('✅ Auto-retry succeeded for [${op.opType}] ${op.id}');
          } else {
            await OfflineHiveService.incrementRetryCount(op.id, error: 'API failure (retry)');
            AppLogger.d('⚠️ Auto-retry still failed for [${op.opType}] ${op.id}');
          }
        }

        for (final ins in legacyFailedForRetry) {
          final ok = await _syncLegacy(ins);
          if (ok) {
            success++;
            failed--;
            AppLogger.d('✅ Auto-retry succeeded for legacy inspection ${ins.vehicleNumber}');
          }
        }

        AppLogger.d('🔁 Auto-retry pass complete — final success: $success, final failed: $failed');
      }

      AppLogger.d('✅ InspectionService.syncAll (final) — success: $success, failed: $failed');
      return {'success': success, 'failed': failed};
    });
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

            op.payload['tireId'] = realTireId;
            await op.save();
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

            op.payload['vehicleId'] = realVehicleId;
            await op.save();
          } else {
            // OfflineHiveService in-memory map se check karo
            final mappings = OfflineHiveService.getVehicleRealIdMappingsSync();
            final resolvedId = mappings[vIdStr];
            if (resolvedId != null && resolvedId > 0) {
              AppLogger.d('🔑 _callApiForOp: tempVehicleId $vIdStr → realId $resolvedId (Hive map)');
              payload['vehicleId'] = resolvedId;
              op.payload['vehicleId'] = resolvedId;
              await op.save();
            } else {
              AppLogger.d('⏳ _callApiForOp [${op.opType}]: vehicleId $vIdStr not resolved yet — skipping');
              return false;
            }
          }
        }
      }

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

      final isRemoveOp = op.opType == 'removeTyre' || op.opType == 'rotateTireRemove';


      final body = jsonEncode(isRemoveOp ? [payload] : payload);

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