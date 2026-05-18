import 'dart:convert';
import 'package:get/get_navigation/src/root/parse_route.dart';
import 'package:http/http.dart' as http;
import 'package:emtrack/services/offline_hive_service.dart';
import '../models/inspection_hive_models.dart';
import '../models/offline_hive_models.dart';
import '../utils/secure_storage.dart';
import '../utils/sync_service.dart';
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
    final ops = OfflineHiveService.getAllPendingOps()
        .where((op) => _inspOpTypes.contains(op.opType) && op.isSynced)
        .toList();

    // Group by vehicleId → ek vehicle = ek card
    final grouped = _groupOpsByVehicle(ops, isSynced: true);

    // Legacy SyncHiveService
    grouped.addAll(SyncHiveService.getSyncedList());

    grouped.sort((a, b) => (b.syncedAt ?? '').compareTo(a.syncedAt ?? ''));
    return grouped;
  }

  // ─── GROUP ops by vehicleId → returns one card per vehicle ───────────────
  static List<InspectionHiveModel> _groupOpsByVehicle(
      List<PendingOperationHiveModel> ops, {required bool isSynced}) {

    // ✅ FIX: Only valid-vehicleId ops — skip orphan ops (vehicleId empty/0)
    // Group strictly by vehicleId
    final Map<String, List<PendingOperationHiveModel>> groups = {};

    for (final op in ops) {
      final p = Map<String, dynamic>.from(op.payload);
      final vid = p['vehicleId']?.toString() ?? '';
      // Skip ops with no valid vehicleId
      if (vid.isEmpty || vid == '0') continue;
      groups.putIfAbsent(vid, () => []).add(op);
    }

    final result = <InspectionHiveModel>[];

    for (final entry in groups.entries) {
      final vehicleId  = entry.key;
      final opsInGroup = entry.value;

      // Sort chronologically — first op = representative
      opsInGroup.sort((a, b) => a.createdAt.compareTo(b.createdAt));
      final rep = opsInGroup.first;
      final p   = Map<String, dynamic>.from(rep.payload);

      String vehicleNumber = '';
      String accountName   = '';
      String locationName  = '';
      String requestorName = '';
      String comments      = '';
      int    parentAccountId = 0;
      int    locationId      = 0;
      String inspectionDate  = rep.createdAt;
      String? syncedAt       = rep.syncedAt;

      // ✅ FIX: Sabse informative op se metadata lo (any op in group)
      // PRIORITY: updateVehicle op mein latest vehicleNumber hota hai — pehle check karo
      final updateVehicleOp = opsInGroup.firstWhereOrNull(
            (op) => op.opType == 'updateVehicle',
      );
      if (updateVehicleOp != null) {
        final uvp = Map<String, dynamic>.from(updateVehicleOp.payload);
        final updatedVehicleNo = uvp['vehicleNumber']?.toString() ?? '';
        if (updatedVehicleNo.isNotEmpty) {
          vehicleNumber = updatedVehicleNo;
          print('🔄 Card vehicleNumber from updateVehicle op: $vehicleNumber');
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
        // Use earliest inspectionDate
        final d = pp['inspectionDate']?.toString() ?? '';
        if (d.isNotEmpty && (inspectionDate == rep.createdAt || d.compareTo(inspectionDate) < 0)) {
          inspectionDate = d;
        }
        if (syncedAt == null && op.syncedAt != null) syncedAt = op.syncedAt;
      }

      // ✅ KEY FIX: inspectedTyreCount = sirf tire-level ops count karo
      // vehicleInspect ek vehicle-level op hai — tire count mein mat gino
      // Tire ops: inspectTyre, installTyre, removeTyre, rotateTireRemove, rotateTireInstall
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
      final inspectedTireIds = <String>{};
      for (final op in tireOpsInGroup) {
        final pp  = Map<String, dynamic>.from(op.payload);
        final tid = pp['tireId']?.toString() ?? '';
        final wp  = pp['wheelPosition']?.toString() ?? '';
        final key = tid.isNotEmpty && tid != '0' ? tid : wp;
        if (key.isNotEmpty) inspectedTireIds.add(key);
      }
      final inspectedCount = inspectedTireIds.isNotEmpty
          ? inspectedTireIds.length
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
        id:                 vehicleId,  // vehicleId = card ka unique id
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

    print('📦 saveInspectionOffline → saved [${_opTypeFromAction(action)}]');
  }

  // ─── SINGLE SYNC (syncs ALL ops for this vehicleId) ──────────────────────
  Future<bool> syncInspection(InspectionHiveModel inspection) async {
    // Find all ops for this vehicleId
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

    // Legacy path
    return _syncLegacy(inspection);
  }

  // ─── SYNC ALL ──────────────────────────────────────────────────────────────
  Future<Map<String, int>> syncAll() async {
    int success = 0, failed = 0;

    final ops = OfflineHiveService.getPendingOperations()
        .where((op) => _inspOpTypes.contains(op.opType))
        .toList();

    for (final op in ops) {
      final ok = await _callApiForOp(op);
      if (ok) {
        await OfflineHiveService.markOperationSynced(op.id);
        success++;
      } else {
        await OfflineHiveService.incrementRetryCount(op.id, error: 'API failure');
        failed++;
      }
      await Future.delayed(const Duration(milliseconds: 300));
    }

    for (final ins in SyncHiveService.getUnsyncedList()) {
      final ok = await _syncLegacy(ins);
      ok ? success++ : failed++;
    }

    print('✅ InspectionService.syncAll — success: $success, failed: $failed');
    return {'success': success, 'failed': failed};
  }

  // ─── DELETE (deletes ALL ops for this vehicleId) ──────────────────────────
  Future<void> deleteInspection(String vehicleIdOrOpId) async {
    // Try to delete all ops matching vehicleId in payload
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

      payload['rimDispositionId'] = '';
      payload.remove('isPendingSync');
      // Remove display-only fields before sending to API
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
      final body = jsonEncode(payload);

      final response = op.httpMethod.toUpperCase() == 'PUT'
          ? await http.put(uri, headers: headers, body: body)
          .timeout(const Duration(seconds: 30))
          : await http.post(uri, headers: headers, body: body)
          .timeout(const Duration(seconds: 30));

      print('📡 [${op.httpMethod}] ${op.endpoint} → ${response.statusCode}');
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (e) {
      print('❌ _callApiForOp [${op.opType}]: $e');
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
      print('❌ _syncLegacy: $e');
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