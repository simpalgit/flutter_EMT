import 'dart:async';
import 'dart:io';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart' as http_parser show MediaType;
import 'package:get/get.dart';
import '../inspection/vehicle_inspe_controller.dart';
import '../models/offline_hive_models.dart';
import '../utils/sync_service.dart';
import 'master_data_service.dart';
import 'offline_hive_service.dart';
import '../inspection/vehicle_inspe_service.dart';
import '../controllers/all_tyre_controller.dart';
import '../models/tyre_model.dart';
import 'package:emtrack/utils/app_logger.dart';

class ManualSyncService {
  static String? _baseUrl;
  static Future<String?> Function()? _getCookie;
  static bool _isSyncing = false;
  static StreamSubscription? _connectivitySub;

  // ─── Setup ────────────────────────────────────────────────
  static void setup({
    required String baseUrl,
    required Future<String?> Function() getCookie,
    bool enableAutoSync = true,
  }) {
    _baseUrl = baseUrl;
    _getCookie = getCookie;
    AppLogger.d('✅ ManualSyncService: Ready');
    if (enableAutoSync) _startConnectivityListener();
  }

  static void _startConnectivityListener() {
    _connectivitySub?.cancel();
    bool _wasOffline = false;
    _connectivitySub =
        Connectivity().onConnectivityChanged.listen((results) async {
          final online = results.any((r) => r != ConnectivityResult.none);
          if (!online) {
            _wasOffline = true;
            return;
          }
          if (_wasOffline && online) {
            _wasOffline = false;
            await Future.delayed(const Duration(seconds: 3));
            final pending = pendingCount();
            if (pending > 0 && !_isSyncing) {
              AppLogger.d('🔄 Auto-sync triggered ($pending pending)');
              await syncNow();
            }
          }
        });
    AppLogger.d('📡 ManualSyncService: Auto-sync listener started');
  }

  static void dispose() {
    _connectivitySub?.cancel();
    _connectivitySub = null;
  }

  // ─── Main sync entry point (Old-app style: fire & forget) ─
  // Old app jaisa: sab API calls ek saath fire ho jaate hain,
  // function turant return karta hai bina results ka wait kiye.
  // Isliye sync button press karte hi screen freeze nahi hoti.
  static Future<SyncResult> syncNow() async {
    if (_isSyncing) return SyncResult(alreadyRunning: true);
    _isSyncing = true;
    final result = SyncResult();

    try {
      final online = await isOnline();
      if (!online) {
        result.errorMessage = 'No Internet, Please check your network.';
        _isSyncing = false;
        return result;
      }

      final prefs = await SharedPreferences.getInstance();
      final cookie = await _getCookie?.call() ?? '';

      // Fire karo background mein
      _fireAllOperations(result, prefs, cookie);

      // ✅ Turant success mark karo — UI freeze nahi hogi
      result.successCount = pendingCount(); // kitne pending the
      AppLogger.d('🚀 Sync fired — returning success immediately');

    } catch (e) {
      result.errorMessage = e.toString();
      AppLogger.d('⚠️ syncNow error: $e');
    } finally {
      // ✅ Thodi der baad isSyncing false karo — double trigger rokne ke liye
      Future.delayed(const Duration(seconds: 10), () {
        _isSyncing = false;
      });
    }
    return result;
  }
  // ─── Fire all ops without awaiting (old-app style) ───────
  // postNewVehicleApi(), postNewTireApi(), postEditTireApi(),
  // updateHoursAPICalling() — old app mein yeh sab ek saath
  // fire hote the, koi bhi doosre ka wait nahi karta tha.
  static void _fireAllOperations(
      SyncResult result, SharedPreferences prefs, String cookie) {
    final allOps = OfflineHiveService.getPendingOperations();

    // ── 1. Pending ops: sab parallel fire karo ────────────
    if (allOps.isNotEmpty) {
      _pushPendingOperationsFireForget(result, prefs, cookie, allOps);
    }

    // ── 2. SyncHive inspections: parallel fire karo ────────
    _pushPendingInspectionsFireForget(result, cookie);

    // ── 3. MasterData: background refresh (old app style) ─
    MasterDataService().refreshMasterData().catchError((e) {
      AppLogger.d('⚠️ MasterData refresh failed — $e');
    });
  }

  // ─── Fire-forget: pending ops (old-app style) ────────────
  // Old app mein postNewVehicleApi(), postNewTireApi() etc.
  // kisi ka bhi wait nahi karte the. Yahan bhi same approach:
  // Future chhod do background mein, caller block nahi hoga.
  static void _pushPendingOperationsFireForget(SyncResult result,
      SharedPreferences prefs, String cookie,
      List<PendingOperationHiveModel> allOps) {
    // Sequentially process karo lekin AWAIT mat karo caller se
    Future(() async {
      try {
        await _pushPendingOperationsWithCookie(result, prefs, cookie, allOps);
        AppLogger.d('✅ Pending ops done (fire-forget)');
      } catch (e) {
        AppLogger.d('⚠️ Fire-forget ops error: $e');
      }
    });
  }

  // ─── Fire-forget: SyncHive inspections ───────────────────
  static void _pushPendingInspectionsFireForget(
      SyncResult result, String cookie) {
    Future(() async {
      try {
        await _pushPendingInspections(result, cookieOverride: cookie);
        AppLogger.d('✅ Inspections done (fire-forget)');
      } catch (e) {
        AppLogger.d('⚠️ Fire-forget inspections error: $e');
      }
    });
  }

  // ─── Core: push pending ops ──────────────────────────────
  static Future<void> _pushPendingOperations(
      SyncResult result, SharedPreferences prefs) async {
    final cookie = await _getCookie?.call() ?? '';
    final allOps = OfflineHiveService.getPendingOperations();
    await _pushPendingOperationsWithCookie(result, prefs, cookie, allOps);
  }

  static Future<void> _pushPendingOperationsWithCookie(SyncResult result,
      SharedPreferences prefs, String cookie,
      List<PendingOperationHiveModel> allOps) async {
    if (allOps.isEmpty) {
      AppLogger.d('📋 No pending operations');
      return;
    }

    AppLogger.d(
        '📋 ${allOps.length} pending operations — syncing (parallel where possible)...');

    final createVehicleOps =
    allOps.where((op) => op.opType == 'createVehicle').toList();
    final createTyreOps =
    allOps.where((op) => op.opType == 'createTyre').toList();
    final otherOps = allOps
        .where(
            (op) => op.opType != 'createVehicle' && op.opType != 'createTyre')
        .toList();

    final Map<String, int> vehicleTempToReal = {};
    final Map<String, int> tyreTempToReal = {};

    final allKeys = prefs.getKeys();

    // Load persisted tyre mappings
    for (final key in allKeys) {
      if (key.startsWith('tyre_real_id_')) {
        final tempId = key.replaceFirst('tyre_real_id_', '');
        final realId = prefs.getInt(key);
        if (realId != null && realId > 0) {
          tyreTempToReal[tempId] = realId;
          AppLogger.d('🔑 Loaded tyreId mapping: $tempId → $realId');
        }
      }
    }

    // Load persisted vehicle mappings
    for (final key in allKeys) {
      if (key.startsWith('vehicle_real_id_')) {
        final tempId = key.replaceFirst('vehicle_real_id_', '');
        final realId = prefs.getInt(key);
        if (realId != null && realId > 0) {
          vehicleTempToReal[tempId] = realId;
          OfflineHiveService.registerVehicleRealId(
              tempId: tempId, realId: realId);
          AppLogger.d('🔑 Loaded vehicleId mapping: $tempId → $realId');
        }
      }
    }

    // ═══════════════════════════════════════════════════════
    // PASS 1: createVehicle — sequential
    // ═══════════════════════════════════════════════════════
    for (final op in createVehicleOps) {
      try {
        final payload = Map<String, dynamic>.from(op.payload);
        final tempId = payload['vehicleId']?.toString();

        payload.remove('vehicleId');
        payload.remove('isPendingSync');

        final realId = await _callApiGetId(
          endpoint: op.endpoint,
          method: op.httpMethod,
          payload: payload,
          cookie: cookie,
          idField: 'insertedId',
        );

        if (realId != null && realId > 0) {
          await OfflineHiveService.markOperationSynced(op.id);
          result.successCount++;
          AppLogger.d('✅ createVehicle → realId=$realId (was $tempId)');
          if (tempId != null) {
            vehicleTempToReal[tempId] = realId;
            await OfflineHiveService.replaceVehicleTempId(
              tempId: int.tryParse(tempId) ?? 0,
              realId: realId,
            );

            await prefs.setInt('vehicle_real_id_$tempId', realId);
            AppLogger.d('🔑 VehicleId mapping persisted: $tempId → $realId');
            OfflineHiveService.registerVehicleRealId(
                tempId: tempId, realId: realId);

            await Future.wait([
              _migrateDeltaKeys(
                  tempId: tempId, realId: realId.toString(), prefs: prefs),
              _migrateInspectionCache(
                  tempId: tempId, realId: realId.toString()),
            ]);
            AppLogger.d('🔑 Delta + InspectionCache migrated: $tempId → $realId');

            try {
              if (Get.isRegistered<VehicleInspeController>()) {
                final ctrl = Get.find<VehicleInspeController>();
                if (ctrl.vehicleId.value == tempId) {
                  ctrl.vehicleId.value = realId.toString();
                  ctrl.fetchInspectionData();
                }
              }
            } catch (_) {}
          }
        } else {
          await OfflineHiveService.incrementRetryCount(op.id,
              error: 'No insertedId');
          result.failCount++;
          result.failedOps.add(op.opType);
        }
      } catch (e) {
        await OfflineHiveService.incrementRetryCount(op.id,
            error: e.toString());
        result.failCount++;
        result.failedOps.add(op.opType);
        AppLogger.d('❌ createVehicle error: $e');
      }
    }

    // ═══════════════════════════════════════════════════════
    // PASS 2: createTyre — sequential
    // ═══════════════════════════════════════════════════════
    for (final op in createTyreOps) {
      try {
        final payload = Map<String, dynamic>.from(op.payload);
        final tempId = payload['tireId']?.toString();

        // ✅ FIX: Remove all fields not expected by /api/Tire POST
        payload.remove('tireId');
        payload.remove('mountedRimId');
        payload.remove('isPendingSync');
        payload.remove('serialNumber');       // duplicate of tireSerialNo
        payload.remove('tireSizeId');         // duplicate of sizeId
        payload.remove('tireTypeId');         // duplicate of typeId
        payload.remove('dispositionName');    // server needs ID not name
        payload.remove('tireTypeName');
        payload.remove('manufacturerName');
        payload.remove('tireSizeName');
        payload.remove('tireStatusName');
        payload.remove('vehicleId');          // tyre create pe vehicleId nahi chahiye

        final rawMileage = payload['mileageType'];
        if (rawMileage is int) {
          payload['mileageType'] = rawMileage.toString();
        }
        if (payload['mileageType'] == null ||
            payload['mileageType'].toString().isEmpty) {
          payload['mileageType'] = '1';
        }

        // ✅ FIX: registeredDate — ".000" suffix hata do
        final rawDate = payload['registeredDate']?.toString();
        if (rawDate != null && rawDate.contains('.')) {
          payload['registeredDate'] = rawDate.split('.')[0];
        }

        // ✅ FIX: Required fields jo API expect karta hai
        payload['isMountToRim'] ??= false;
        payload['mountedRimSerialNo'] ??= null;
        payload['wheelPosition'] ??= null;
        payload['recommendedPressure'] ??= 0.0;
        payload['currentPressure'] ??= 0.0;
        payload['repairCount'] ??= 0;
        payload['retreadCount'] ??= 0;
        payload['imagesLocation'] ??= null;
        payload['isEditable'] ??= false;

        // ✅ FIX: Sanitize decimal fields — null → 0.0
        final treadKeys = [
          'removeAt', 'originalTread', 'purchasedTread',
          'outsideTread', 'middleTread', 'insideTread',
          'averageTreadDepth', 'currentTreadDepth',
          'currentHours', 'currentMiles', 'percentageWorn',
          'purchaseCost', 'casingValue', 'fillCost',
          'repairCost', 'retreadCost', 'warrantyAdjustment',
          'costAdjustment', 'soldAmount', 'netCost',
          'recommendedPressure', 'currentPressure',
        ];
        for (final key in treadKeys) {
          if (payload[key] == null) payload[key] = 0.0;
          if (payload[key] is String) {
            payload[key] = double.tryParse(payload[key]) ?? 0.0;
          }
        }

        // ✅ FIX: Sanitize int fields — null → 0
        final intKeys = [
          'starRatingId', 'plyId', 'indCodeId', 'compoundId',
          'loadRatingId', 'speedRatingId', 'fillTypeId',
          'dispositionId', 'tireStatusId', 'repairCount', 'retreadCount',
        ];
        for (final key in intKeys) {
          if (payload[key] == null) payload[key] = 0;
          if (payload[key] is String) {
            payload[key] = int.tryParse(payload[key]) ?? 0;
          }
        }

        AppLogger.d('📤 CREATE TYRE FINAL PAYLOAD: ${jsonEncode(payload)}');

        final realId = await _callApiGetId(
          endpoint: op.endpoint,
          method: op.httpMethod,
          payload: payload,
          cookie: cookie,
          idField: 'insertedId',
        );

        if (realId != null && realId > 0) {
          await OfflineHiveService.markOperationSynced(op.id);
          result.successCount++;
          AppLogger.d('✅ createTyre → realId=$realId (was $tempId)');
          if (tempId != null) {
            tyreTempToReal[tempId] = realId;
            await prefs.setInt('tyre_real_id_$tempId', realId);
            AppLogger.d('🔑 TyreId mapping persisted: $tempId → $realId');

            await OfflineHiveService.replaceTyreTempId(
              tempId: int.tryParse(tempId) ?? 0,
              realId: realId,
            );

            final rawVehicleIdForCache = op.payload['vehicleId']?.toString() ?? '';
            final resolvedVIdForCache = vehicleTempToReal[rawVehicleIdForCache] ??
                (rawVehicleIdForCache.isNotEmpty &&
                    !rawVehicleIdForCache.startsWith('-')
                    ? int.tryParse(rawVehicleIdForCache)
                    : null);
            if (resolvedVIdForCache != null) {
              await _migrateTireIdsInInspectionCache(
                vehicleId: resolvedVIdForCache.toString(),
                tyreTempToReal: {tempId: realId},
                prefs: prefs,
              );
            }

            try {
              if (Get.isRegistered<VehicleInspeController>()) {
                Get.find<VehicleInspeController>().fetchInspectionData();
              }
            } catch (_) {}

            // Update tyre vehicleId in hive if vehicleId was temp
            if (rawVehicleIdForCache.startsWith('-')) {
              final resolvedVehicleId =
              vehicleTempToReal[rawVehicleIdForCache];
              if (resolvedVehicleId != null) {
                await OfflineHiveService.updateTyreVehicleId(
                  tireId: realId,
                  vehicleId: resolvedVehicleId,
                );
              }
            }
          }
        } else {
          await OfflineHiveService.incrementRetryCount(op.id,
              error: 'No insertedId');
          result.failCount++;
          result.failedOps.add(op.opType);
        }
      } catch (e) {
        await OfflineHiveService.incrementRetryCount(op.id,
            error: e.toString());
        result.failCount++;
        result.failedOps.add(op.opType);
        AppLogger.d('❌ createTyre error: $e');
      }
    }

    // ═══════════════════════════════════════════════════════
    // PASS 2.5 + 2.6: updateVehicle + updateTyre — PARALLEL
    // ═══════════════════════════════════════════════════════
    final updateVehicleOps =
    otherOps.where((op) => op.opType == 'updateVehicle').toList();
    final updateTyreOps =
    otherOps.where((op) => op.opType == 'updateTyre').toList();
    final remainingOps2Raw = otherOps
        .where((op) =>
    op.opType != 'updateVehicle' && op.opType != 'updateTyre')
        .toList();

    // ✅ CRITICAL FIX: rotateTireRemove/rotateTireInstall duplicate ops remove karo
    // Yeh tab hota tha jab tires list mein duplicate tempId+realId dono the
    // aur submitRotationOnly ne dono ke liye ops queue kiye.
    // Fix: same opType+tireId+vehicleId wale ops mein sirf pehla rakho.
    final seenRotateKeys = <String>{};
    final remainingOps2 = <PendingOperationHiveModel>[];
    for (final op in remainingOps2Raw) {
      if (op.opType == 'rotateTireRemove' || op.opType == 'rotateTireInstall') {
        final p = Map<String, dynamic>.from(op.payload);
        final tId = p['tireId']?.toString() ?? '';
        final vId = p['vehicleId']?.toString() ?? '';
        final pos = p['wheelPosition']?.toString() ?? '';
        final key = '${op.opType}_${tId}_${vId}_$pos';
        if (seenRotateKeys.contains(key)) {
          AppLogger.d('⚠️ Sync dedup: skipping duplicate ${op.opType} tireId=$tId pos=$pos');
          // Mark as synced so it doesn't retry
          OfflineHiveService.markOperationSynced(op.id).catchError((_) {});
          continue;
        }
        seenRotateKeys.add(key);
      }
      remainingOps2.add(op);
    }

    await Future.wait([
      // ── updateVehicle parallel ──────────────────────────
      ...updateVehicleOps.map((op) async {
        try {
          final payload = Map<String, dynamic>.from(op.payload);
          payload.remove('isPendingSync');

          final vehicleIdStr = payload['vehicleId']?.toString() ?? '';
          if (vehicleIdStr.isNotEmpty) {
            if (vehicleTempToReal.containsKey(vehicleIdStr)) {
              payload['vehicleId'] = vehicleTempToReal[vehicleIdStr]!;
            } else {
              final spKey = 'vehicle_real_id_$vehicleIdStr';
              final persistedId = prefs.getInt(spKey);
              if (persistedId != null && persistedId > 0) {
                payload['vehicleId'] = persistedId;
                vehicleTempToReal[vehicleIdStr] = persistedId;
              } else if (vehicleIdStr.startsWith('-')) {
                result.failCount++;
                result.failedOps.add('updateVehicle-unresolved');
                return;
              }
            }
          }

          final success = await _callApiWithBody(
            endpoint: op.endpoint,
            method: op.httpMethod,
            body: jsonEncode(payload),
            cookie: cookie,
          );

          if (success) {
            await OfflineHiveService.markOperationSynced(op.id);
            result.successCount++;
            final resolvedVId = payload['vehicleId'];
            AppLogger.d('✅ Synced [updateVehicle] — vehicleId=$resolvedVId');
            if (resolvedVId != null) {
              final resolvedInt = resolvedVId is int
                  ? resolvedVId
                  : (int.tryParse(resolvedVId.toString()) ?? 0);
              if (resolvedInt > 0) {
                await OfflineHiveService.saveVehicleDetailCache(
                  resolvedInt,
                  jsonEncode({'didError': false, 'model': payload}),
                );
              }
            }
          } else {
            await OfflineHiveService.incrementRetryCount(op.id,
                error: 'API returned failure for updateVehicle');
            result.failCount++;
            result.failedOps.add('updateVehicle');
          }
        } catch (e) {
          await OfflineHiveService.incrementRetryCount(op.id,
              error: e.toString());
          result.failCount++;
          result.failedOps.add('updateVehicle');
          AppLogger.d('❌ Error [updateVehicle]: $e');
        }
      }),

      // ── updateTyre parallel ─────────────────────────────
      ...updateTyreOps.map((op) async {
        try {
          final payload = Map<String, dynamic>.from(op.payload);
          payload.remove('isPendingSync');
          payload.remove('tireStatusName');
          payload.remove('dispositionName');

          final rawTireId = payload['tireId'];
          if (rawTireId != null) {
            final tireIdStr = rawTireId.toString();
            if (tireIdStr.startsWith('-')) {
              final realTireId = tyreTempToReal[tireIdStr];
              if (realTireId != null) {
                payload['tireId'] = realTireId;
              } else {
                result.failCount++;
                result.failedOps.add('updateTyre-unresolved');
                return;
              }
            }
          }

          final rawVehicleId = payload['vehicleId'];
          if (rawVehicleId != null) {
            final vIdStr = rawVehicleId.toString();
            if (vIdStr.startsWith('-')) {
              if (vehicleTempToReal.containsKey(vIdStr)) {
                payload['vehicleId'] = vehicleTempToReal[vIdStr];
              } else {
                final persistedId = prefs.getInt('vehicle_real_id_$vIdStr');
                if (persistedId != null) {
                  payload['vehicleId'] = persistedId;
                  vehicleTempToReal[vIdStr] = persistedId;
                } else {
                  payload.remove('vehicleId');
                }
              }
            }
          }

          // ✅ mileageType string enforce
          final rawMileage = payload['mileageType'];
          if (rawMileage is int) {
            payload['mileageType'] = rawMileage.toString();
          }

          final treadKeys = [
            'removeAt', 'originalTread', 'purchasedTread',
            'outsideTread', 'middleTread', 'insideTread',
            'averageTreadDepth', 'currentTreadDepth'
          ];
          for (final key in treadKeys) {
            if (payload[key] == null) payload[key] = 0.0;
          }

          final success = await _callApiWithBody(
            endpoint: op.endpoint,
            method: op.httpMethod,
            body: jsonEncode(payload),
            cookie: cookie,
          );

          if (success) {
            await OfflineHiveService.markOperationSynced(op.id);
            result.successCount++;
            final tId = payload['tireId'];
            AppLogger.d('✅ Synced [updateTyre] — tireId=$tId');
            if (tId != null) {
              final tIdInt =
              tId is int ? tId : (int.tryParse(tId.toString()) ?? 0);
              if (tIdInt > 0) {
                await Future.wait([
                  OfflineHiveService.updateTyreInBox(tIdInt, payload),
                  OfflineHiveService.saveTireDetailCache(
                    tIdInt,
                    jsonEncode({'didError': false, 'model': payload}),
                  ),
                  OfflineHiveService.patchTireInAllInspectionCaches(
                      tIdInt, payload),
                ]);
              }
            }
            if (Get.isRegistered<AllTyreController>()) {
              try {
                Get.find<AllTyreController>().reapplyFilters();
              } catch (e) {}
            }
          } else {
            await OfflineHiveService.incrementRetryCount(op.id,
                error: 'API returned failure for updateTyre');
            result.failCount++;
            result.failedOps.add('updateTyre');
          }
        } catch (e) {
          await OfflineHiveService.incrementRetryCount(op.id,
              error: e.toString());
          result.failCount++;
          result.failedOps.add('updateTyre');
          AppLogger.d('❌ Error [updateTyre]: $e');
        }
      }),
    ], eagerError: false);

    // ═══════════════════════════════════════════════════════
    // PASS 3: installTyre, vehicleInspect, removeTyre etc — PARALLEL
    // ═══════════════════════════════════════════════════════
    // ✅ FIX Bug-3: PASS 2 ke baad tyreTempToReal map refresh karo SharedPreferences se.
    // createTyre PASS 2 mein prefs.setInt karta hai. Lekin agar same run mein
    // tyreTempToReal map pehle load hua tha (aur createTyre tab nahi tha),
    // toh installTyre PASS 3 mein tempId unresolved reh jaata tha.
    // Fix: PASS 2 complete hone ke baad prefs se sabhi tyre_real_id_ mappings reload karo.
    for (final key in prefs.getKeys()) {
      if (key.startsWith('tyre_real_id_')) {
        final tempKey = key.replaceFirst('tyre_real_id_', '');
        final realId = prefs.getInt(key);
        if (realId != null && realId > 0 && !tyreTempToReal.containsKey(tempKey)) {
          tyreTempToReal[tempKey] = realId;
          AppLogger.d('🔑 PASS3 reload: tempTireId $tempKey → $realId');
        }
      }
    }

    await Future.wait(
      remainingOps2.map((op) async {
        try {
          final payload = Map<String, dynamic>.from(op.payload);

          // Temp tireId resolution
          final rawTireId = payload['tireId'];
          if (rawTireId != null) {
            final tireIdStr = rawTireId.toString();
            if (tireIdStr.startsWith('-')) {
              final realTireId = tyreTempToReal[tireIdStr];
              if (realTireId == null) {
                await OfflineHiveService.incrementRetryCount(
                  op.id,
                  error:
                  'Waiting for createTyre to sync (tempTireId=$tireIdStr)',
                );
                result.failCount++;
                result.failedOps
                    .add('${op.opType}(tireId not resolved)');
                return;
              }
              payload['tireId'] = realTireId;
            }
          }

          // Temp vehicleId resolution
          final rawVehicleId = payload['vehicleId'];
          if (rawVehicleId != null) {
            final vIdStr = rawVehicleId.toString();
            if (vIdStr.startsWith('-')) {
              final realVehicleId = vehicleTempToReal[vIdStr];
              if (realVehicleId == null) {
                await OfflineHiveService.incrementRetryCount(
                  op.id,
                  error:
                  'Waiting for createVehicle to sync (tempVehicleId=$vIdStr)',
                );
                result.failCount++;
                result.failedOps
                    .add('${op.opType}(vehicleId not resolved)');
                return;
              }
              payload['vehicleId'] = realVehicleId;
            }
          }

          // inspectTyre — vehicleId null fix
          if (op.opType == 'inspectTyre') {
            final vId = payload['vehicleId'];
            if (vId == null || vId == 0 || vId.toString() == 'null') {
              final tId = payload['tireId'];
              if (tId != null) {
                final tireIdInt =
                tId is int ? tId : (int.tryParse(tId.toString()) ?? 0);
                final hiveTyre = OfflineHiveService.getTyreById(tireIdInt);
                var vehId = hiveTyre?.vehicleId;
                if (vehId == null || vehId == 0) {
                  try {
                    final allKeys2 =
                    OfflineHiveService.listInspectionCacheKeys();
                    for (final key in allKeys2) {
                      final cached =
                      OfflineHiveService.getInspectionCache(key);
                      if (cached == null) continue;
                      final jsonData =
                      jsonDecode(cached) as Map<String, dynamic>;
                      final innerModel =
                      jsonData['model'] as Map<String, dynamic>?;
                      if (innerModel == null) continue;
                      final tires =
                      innerModel['installedTires'] as List<dynamic>?;
                      if (tires == null) continue;
                      final found = tires.any(
                            (t) =>
                        t is Map &&
                            t['tireId']?.toString() ==
                                tireIdInt.toString(),
                      );
                      if (found) {
                        vehId = int.tryParse(key);
                        break;
                      }
                    }
                  } catch (e) {}
                }
                if (vehId != null && vehId != 0) {
                  payload['vehicleId'] = vehId;
                } else {
                  await OfflineHiveService.incrementRetryCount(op.id,
                      error: 'vehicleId null in inspectTyre payload');
                  result.failCount++;
                  result.failedOps.add('inspectTyre(vehicleId null)');
                  return;
                }
              }
            }
          }

          // vehicleInspect — offline images upload
          if (op.opType == 'vehicleInspect') {
            final currentImagesLocation =
                payload['imagesLocation']?.toString() ?? '';
            if (currentImagesLocation.isEmpty) {
              try {
                final vIdForImages =
                    payload['vehicleId']?.toString() ?? '';
                if (vIdForImages.isNotEmpty) {
                  final localPaths =
                      prefs.getStringList('vehicle_images_$vIdForImages') ??
                          [];
                  final localFiles = localPaths
                      .map((p) => File(p))
                      .where((f) =>
                  !f.path.startsWith('http') && f.existsSync())
                      .toList();
                  if (localFiles.isNotEmpty) {
                    AppLogger.d(
                        '📸 vehicleInspect sync: ${localFiles.length} local image(s) — uploading...');
                    final inspeService = VehicleInspeService();
                    final uploadedLocation =
                    await inspeService.uploadInspectionImages(
                      images: localFiles,
                      vehicleId: vIdForImages,
                    );
                    if (uploadedLocation.isNotEmpty) {
                      payload['imagesLocation'] = uploadedLocation;
                      await prefs.remove('vehicle_images_$vIdForImages');
                    }
                  }
                }
              } catch (e) {
                AppLogger.d('⚠️ vehicleInspect sync image upload error: $e');
              }
            }
          }

          // ✅ FIX: inspectTyre — offline images upload during sync
          // Jab inspect tyre offline save hota tha, image locally save hoti thi.
          // Sync ke baad yeh images server pe upload honi chahiye, warna image nahi dikhti.
          if (op.opType == 'inspectTyre') {
            final currentImagesLocation =
                payload['imagesLocation']?.toString() ?? '';
            if (currentImagesLocation.isEmpty) {
              try {
                final tireIdForImages =
                    payload['tireId']?.toString() ?? '';
                if (tireIdForImages.isNotEmpty) {
                  final localPaths =
                      prefs.getStringList('inspect_tire_images_$tireIdForImages') ??
                          [];
                  final localFiles = localPaths
                      .map((p) => File(p))
                      .where((f) =>
                  !f.path.startsWith('http') && f.existsSync())
                      .toList();
                  if (localFiles.isNotEmpty) {
                    AppLogger.d(
                        '📸 inspectTyre sync: ${localFiles.length} image(s) — uploading for tireId=$tireIdForImages...');
                    // InspectTyreService ka uploadTireImages use karo
                    final tireIdInt = int.tryParse(tireIdForImages) ?? 0;
                    if (tireIdInt > 0) {
                      final uploadReq = http.MultipartRequest(
                        'POST',
                        Uri.parse('${_baseUrl ?? ''}/api/Tire/CreateImages?tireId=$tireIdInt'),
                      );
                      uploadReq.headers.addAll({
                        'Accept': 'application/json',
                        if (cookie.isNotEmpty) 'Cookie': cookie,
                      });
                      for (final file in localFiles) {
                        final ext = file.path.split('.').last.toLowerCase();
                        final mediaType = ext == 'png'
                            ? 'image/png'
                            : 'image/jpeg';
                        uploadReq.files.add(await http.MultipartFile.fromPath(
                          'imgsrc',
                          file.path,
                          contentType: http_parser.MediaType.parse(mediaType),
                        ));
                      }
                      try {
                        final streamed = await uploadReq.send();
                        final uploadResp = await http.Response.fromStream(streamed);
                        if (uploadResp.statusCode == 200) {
                          try {
                            final j = jsonDecode(uploadResp.body);
                            final loc = j['imagesLocation'] ?? j['imageUrl'] ?? '';
                            if (loc.toString().isNotEmpty) {
                              payload['imagesLocation'] = loc;
                              await prefs.remove('inspect_tire_images_$tireIdForImages');
                              AppLogger.d('✅ inspectTyre images uploaded: $loc');
                            }
                          } catch (_) {}
                        }
                      } catch (e) {
                        AppLogger.d('⚠️ inspectTyre image upload failed: $e');
                      }
                    }
                  }
                }
              } catch (e) {
                AppLogger.d('⚠️ inspectTyre sync image upload error: $e');
              }
            }
          }

          // Cleanup before API call
          if (op.opType == 'installTyre' ||
              op.opType == 'inspectTyre' ||
              op.opType == 'vehicleInspect' ||
              op.opType == 'rotateTireRemove' ||
              op.opType == 'rotateTireInstall') {
            final existingRim = payload['rimDispositionId'];
            if (existingRim == null ||
                existingRim == '' ||
                existingRim == 0) {
              payload['rimDispositionId'] = 0;
            }
            payload.remove('isPendingSync');
          } else if (op.opType == 'updateHours') {
            if (payload['inspectionDate'] is DateTime) {
              payload['inspectionDate'] =
                  (payload['inspectionDate'] as DateTime).toIso8601String();
            }
            payload.remove('isPendingSync');
          } else {
            payload.remove('isPendingSync');
          }

          final apiBody =
          (op.opType == 'removeTyre' || op.opType == 'rotateTireRemove')
              ? jsonEncode([payload])
              : jsonEncode(payload);

          final success = await _callApiWithBody(
            endpoint: op.endpoint,
            method: op.httpMethod,
            body: apiBody,
            cookie: cookie,
          );

          if (success) {
            await OfflineHiveService.markOperationSynced(op.id);
            result.successCount++;
            AppLogger.d('✅ Synced [${op.opType}] — ${op.id}');

            final rawVId = payload['vehicleId'];
            final vId = rawVId?.toString() ?? '';
            if (vId.isNotEmpty) {
              await prefs.setInt(
                'cache_protected_$vId',
                DateTime.now().millisecondsSinceEpoch,
              );
            }

            if (op.opType == 'removeTyre' ||
                op.opType == 'rotateTireRemove') {
              try {
                final tireId = payload['tireId'];
                final dispId = payload['dispositionId'] ?? 8;
                final dispName = payload['dispositionName'] != null &&
                    payload['dispositionName'].toString().isNotEmpty
                    ? payload['dispositionName'].toString()
                    : 'Inventory';
                final tIdInt = tireId is int
                    ? tireId
                    : (int.tryParse(tireId.toString()) ?? 0);
                final resolvedDispId = dispId is int
                    ? dispId
                    : (int.tryParse(dispId.toString()) ?? 8);

                // ✅ FIX Bug-app2+app5: Sync ke baad Hive mein bhi disposition update karo.
                // Pehle sirf AllTyreController in-memory update hota tha. Jab screen dobara
                // open hoti hai toh Hive se data load hota hai — Hive mein vehicleId/wheelPosition
                // purana tha isliye tyre Installed tab mein wapas dikhta tha.
                // ✅ FIX Bug-Remove-Sync: Sync ke baad bhi tire ko protect karo.
                // saveTyres() jo baad mein call hogi woh server se stale "Installed"
                // data la sakti hai — is protection se Hive overwrite nahi hoga.
                if (tIdInt > 0) {
                  OfflineHiveService.markTireAsRecentlyRemoved(tIdInt);
                }

                if (tIdInt > 0) {
                  await OfflineHiveService.updateTyreDisposition(
                    tireId: tIdInt,
                    dispositionId: resolvedDispId,
                    dispositionName: dispName,
                    vehicleId: 0,       // vehicleId clear karo (no longer installed)
                    wheelPosition: '',  // wheelPosition clear karo
                  );
                  AppLogger.d(
                      '✅ Sync removeTyre: Hive updated tireId=$tIdInt → $dispName (vehicleId cleared)');
                }

                // AllTyreController in-memory update (agar screen open hai)
                if (Get.isRegistered<AllTyreController>()) {
                  final allTyreCtrl = Get.find<AllTyreController>();
                  final idx = allTyreCtrl.allTyres
                      .indexWhere((t) => t.tireId == tIdInt);
                  if (idx != -1) {
                    final old = allTyreCtrl.allTyres[idx];
                    allTyreCtrl.allTyres[idx] = TyreModel(
                      tireId: old.tireId,
                      tireSerialNo: old.tireSerialNo,
                      brandNo: old.brandNo,
                      sizeName: old.sizeName,
                      sizeId: old.sizeId,
                      typeName: old.typeName,
                      typeId: old.typeId,
                      tireStatusName: dispName,
                      vehicleId: null,
                      vehicleNumber: null,
                      wheelPosition: null,
                      dispositionId: resolvedDispId,
                      dispositionName: dispName,
                      dispositionGroupId: old.dispositionGroupId,
                      manufacturerName: old.manufacturerName,
                      manufacturerId: old.manufacturerId,
                      currentTreadDepth: old.currentTreadDepth,
                      outsideTread: old.outsideTread,
                      insideTread: old.insideTread,
                      currentPressure: old.currentPressure,
                      inspectionDate: old.inspectionDate,
                      evaluationNo: old.evaluationNo,
                      lotNo: old.lotNo,
                      poNo: old.poNo,
                      mileageType: old.mileageType,
                      currentHours: old.currentHours,
                      currentMiles: old.currentMiles,
                      originalTread: old.originalTread,
                      purchasedTread: old.purchasedTread,
                      removeAt: old.removeAt,
                      starRatingId: old.starRatingId,
                      compoundId: old.compoundId,
                      loadRatingId: old.loadRatingId,
                      speedRatingId: old.speedRatingId,
                      fillTypeId: old.fillTypeId,
                      purchaseCost: old.purchaseCost,
                      casingValue: old.casingValue,
                      fillCost: old.fillCost,
                      repairCost: old.repairCost,
                      retreadCost: old.retreadCost,
                      costAdjustment: old.costAdjustment,
                      netCost: old.netCost,
                    );
                    allTyreCtrl.allTyres.refresh();
                    allTyreCtrl.reapplyFilters();
                    AppLogger.d(
                        '✅ Sync removeTyre: AllTyreController updated tireId=$tIdInt');
                  } else {
                    // ✅ FIX Bug-app5: tireId list mein nahi mila (cloned+installed offline tire).
                    // Hive update upar ho chuka hai. reapplyFilters() se UI theek ho jaayegi.
                    allTyreCtrl.reapplyFilters();
                    AppLogger.d(
                        '⚠️ Sync removeTyre: tireId=$tIdInt not in allTyres — Hive updated, reapplyFilters called');
                  }
                }
              } catch (e) {
                AppLogger.d('⚠️ Sync removeTyre post-update error: $e');
              }
            }

            if (op.opType == 'installTyre' ||
                op.opType == 'vehicleInspect' ||
                op.opType == 'inspectTyre' ||
                op.opType == 'rotateTireRemove' ||
                op.opType == 'rotateTireInstall') {
              // ✅ FIX Bug-app5: installTyre sync ke baad Hive mein vehicleId +
              // wheelPosition + dispositionId=7 (Installed) update karo.
              // Pehle yeh nahi hota tha — isliye agar user offline mein install karta tha
              // aur phir offline mein remove karta tha, removeTyre ke Hive update ke baad
              // vehicleId null ho jaata tha. Lekin agar installTyre ne kabhi Hive update
              // nahi kiya tha toh Hive mein pehle se hi vehicleId null/0 tha —
              // aur _isInstalledOffline check vehicleId se bhi decide karta hai.
              // Yeh fix ensure karta hai ki installTyre sync ke baad Hive correct state mein ho.
              if (op.opType == 'installTyre') {
                try {
                  final rawTireIdForInstall = payload['tireId'];
                  final rawVIdForInstall = payload['vehicleId'];
                  final wheelPosForInstall = payload['wheelPosition']?.toString() ?? '';
                  if (rawTireIdForInstall != null) {
                    final tIdInstall = rawTireIdForInstall is int
                        ? rawTireIdForInstall
                        : (int.tryParse(rawTireIdForInstall.toString()) ?? 0);
                    final vIdInstall = rawVIdForInstall is int
                        ? rawVIdForInstall
                        : (int.tryParse(rawVIdForInstall?.toString() ?? '0') ?? 0);
                    if (tIdInstall > 0) {
                      await OfflineHiveService.updateTyreDisposition(
                        tireId: tIdInstall,
                        dispositionId: 7, // Installed
                        dispositionName: 'Installed',
                        vehicleId: vIdInstall,
                        wheelPosition: wheelPosForInstall,
                      );
                      AppLogger.d(
                          '✅ Sync installTyre: Hive updated tireId=$tIdInstall → Installed (vehicleId=$vIdInstall pos=$wheelPosForInstall)');
                    }
                  }
                } catch (e) {
                  AppLogger.d('⚠️ Sync installTyre Hive update error: $e');
                }
              }

              try {
                final vId2 = payload['vehicleId'];
                if (vId2 != null && vId2.toString().isNotEmpty) {
                  if (Get.isRegistered<VehicleInspeController>()) {
                    final ctrl = Get.find<VehicleInspeController>();
                    if (ctrl.vehicleId.value == vId2.toString()) {
                      ctrl.isOffline.value = false;
                    }
                  }
                  VehicleInspeService()
                      .getInspectionRecord(vId2.toString())
                      .catchError((_) {});
                }
              } catch (e) {}

              // ✅ FIX: inspectTyre ke baad imagesLocation Hive + cache mein save karo
              // Sync ke baad image upload hoti hai aur imagesLocation milta hai.
              // Agar yeh Hive mein save nahi hua toh user ko image nahi dikhegi.
              if (op.opType == 'inspectTyre') {
                final uploadedLoc = payload['imagesLocation']?.toString() ?? '';
                final rawTireId = payload['tireId'];
                if (uploadedLoc.isNotEmpty && rawTireId != null) {
                  final tIdInt = rawTireId is int
                      ? rawTireId
                      : (int.tryParse(rawTireId.toString()) ?? 0);
                  if (tIdInt > 0) {
                    try {
                      // 1. Hive tyre box update
                      await OfflineHiveService.updateTyreInBox(tIdInt, {
                        'imagesLocation': uploadedLoc,
                      });

                      // 2. Tire detail cache update
                      final existing = OfflineHiveService.getTireDetailCache(tIdInt);
                      if (existing != null) {
                        try {
                          final map = jsonDecode(existing) as Map<String, dynamic>;
                          final model = map['model'] as Map<String, dynamic>?;
                          if (model != null) {
                            model['imagesLocation'] = uploadedLoc;
                            map['model'] = model;
                            await OfflineHiveService.saveTireDetailCache(
                              tIdInt,
                              jsonEncode(map),
                            );
                          }
                        } catch (_) {}
                      }

                      // 3. All inspection caches update
                      await OfflineHiveService.patchTireInAllInspectionCaches(
                        tIdInt,
                        {'imagesLocation': uploadedLoc},
                      );

                      // 4. SP key: local paths ki jagah server URL save karo
                      // Taaki _loadSavedImages dobara open hone pe server images dikhaaye
                      await prefs.setStringList(
                        'inspect_tire_images_$tIdInt',
                        uploadedLoc
                            .split(',')
                            .map((e) => e.trim())
                            .where((e) => e.startsWith('http'))
                            .toList(),
                      );

                      AppLogger.d('✅ inspectTyre imagesLocation saved to Hive+SP: tireId=$tIdInt loc=$uploadedLoc');
                    } catch (e) {
                      AppLogger.d('⚠️ inspectTyre post-sync imagesLocation save error: $e');
                    }
                  }
                }
              }
            }
          } else {
            await OfflineHiveService.incrementRetryCount(op.id,
                error: 'API returned failure');
            result.failCount++;
            result.failedOps.add(op.opType);
            AppLogger.d('⚠️ Failed [${op.opType}]');

            if (op.opType == 'inspectTyre' ||
                op.opType == 'vehicleInspect') {
              try {
                final vId3 = payload['vehicleId'];
                if (vId3 != null) {
                  await OfflineHiveService.updateTireInInspectionCache(
                    vId3.toString(),
                    payload,
                  );
                }
              } catch (e) {}
            }
          }
        } catch (e) {
          await OfflineHiveService.incrementRetryCount(op.id,
              error: e.toString());
          result.failCount++;
          result.failedOps.add(op.opType);
          AppLogger.d('❌ Error [${op.opType}]: $e');
        }
      }),
      eagerError: false,
    );
  }

  // ─── PASS 4: SyncHive inspections — PARALLEL ─────────────
  static Future<void> _pushPendingInspections(SyncResult result,
      {String? cookieOverride}) async {
    final unsynced = SyncHiveService.getUnsyncedList();
    if (unsynced.isEmpty) {
      AppLogger.d('📋 No pending inspections');
      return;
    }

    AppLogger.d(
        '📋 ${unsynced.length} pending inspections — syncing parallel...');
    final cookie = cookieOverride ?? await _getCookie?.call() ?? '';

    await Future.wait(
      unsynced.map((ins) async {
        try {
          final payload = ins.toMap();
          final vehicleIdStr = payload['vehicleId']?.toString() ?? '';
          final tireIdStr = payload['tireId']?.toString() ?? '';

          if (vehicleIdStr.startsWith('-') || tireIdStr.startsWith('-')) {
            result.failCount++;
            result.failedOps
                .add('inspection:${ins.vehicleNumber}(waiting for IDs)');
            return;
          }

          final success = await _callApi(
            endpoint: '/api/Inspection/InspectTireMobile',
            method: 'POST',
            payload: payload,
            cookie: cookie,
          );

          if (success) {
            await SyncHiveService.markAsSynced(ins.id);
            result.successCount++;
            AppLogger.d('✅ Inspection synced: ${ins.vehicleNumber}');
          } else {
            result.failCount++;
            result.failedOps.add('inspection:${ins.vehicleNumber}');
          }
        } catch (e) {
          result.failCount++;
          AppLogger.d('❌ Inspection sync error: $e');
        }
      }),
      eagerError: false,
    );
  }

  // ─── HTTP helpers ─────────────────────────────────────────
  static Future<bool> _callApi({
    required String endpoint,
    required String method,
    required Map<String, dynamic> payload,
    required String cookie,
  }) async {
    return _callApiWithBody(
      endpoint: endpoint,
      method: method,
      body: jsonEncode(payload),
      cookie: cookie,
    );
  }

  static Future<bool> _callApiWithBody({
    required String endpoint,
    required String method,
    required String body,
    required String cookie,
  }) async {
    if (_baseUrl == null) return false;
    final uri = Uri.parse('$_baseUrl$endpoint');
    final hdrs = {
      'Content-Type': 'application/json',
      if (cookie.isNotEmpty) 'Cookie': cookie,
    };

    final resp = method.toUpperCase() == 'PUT'
        ? await http
        .put(uri, headers: hdrs, body: body)
        .timeout(const Duration(seconds: 30))
        : await http
        .post(uri, headers: hdrs, body: body)
        .timeout(const Duration(seconds: 30));

    AppLogger.d('📡 [$method] $endpoint → ${resp.statusCode}');
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      AppLogger.d('📥 Response: ${resp.body}');
    }
    return resp.statusCode >= 200 && resp.statusCode < 300;
  }

  static Future<int?> _callApiGetId({
    required String endpoint,
    required String method,
    required Map<String, dynamic> payload,
    required String cookie,
    required String idField,
  }) async {
    if (_baseUrl == null) return null;
    final uri = Uri.parse('$_baseUrl$endpoint');
    final hdrs = {
      'Content-Type': 'application/json',
      if (cookie.isNotEmpty) 'Cookie': cookie,
    };
    final body = jsonEncode(payload);

    final resp = method.toUpperCase() == 'PUT'
        ? await http
        .put(uri, headers: hdrs, body: body)
        .timeout(const Duration(seconds: 30))
        : await http
        .post(uri, headers: hdrs, body: body)
        .timeout(const Duration(seconds: 30));

    AppLogger.d('📡 [$method] $endpoint → ${resp.statusCode}');
    AppLogger.d('📥 Response: ${resp.body}');

    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      try {
        final decoded = jsonDecode(resp.body);
        if (decoded is Map) {
          if (decoded['didError'] == true) {
            AppLogger.d('⚠️ API didError: ${decoded['errorMessage']}');
            return null;
          }
          final id = decoded[idField];
          if (id is int && id > 0) return id;
          if (id is String) return int.tryParse(id);
        }
      } catch (e) {}
    }

    // 409 = duplicate serial number
    if (resp.statusCode == 409 && endpoint.contains('/api/Tire')) {
      final serialNo = payload['tireSerialNo']?.toString() ?? '';
      final accountId = payload['parentAccountId'];
      if (serialNo.isNotEmpty && accountId != null) {
        AppLogger.d(
            '🔄 409 duplicate tyre — fetching existing ID for serial="$serialNo"');
        final existingId = await _fetchExistingTyreId(
          serialNo: serialNo,
          accountId: accountId.toString(),
          cookie: cookie,
        );
        if (existingId != null && existingId > 0) return existingId;
      }
    }

    return null;
  }

  static Future<int?> _fetchExistingTyreId({
    required String serialNo,
    required String accountId,
    required String cookie,
  }) async {
    try {
      final uri =
      Uri.parse('$_baseUrl/api/Tire/GetTiresByAccount/$accountId');
      final resp = await http.get(
        uri,
        headers: {
          'Content-Type': 'application/json',
          if (cookie.isNotEmpty) 'Cookie': cookie,
        },
      ).timeout(const Duration(seconds: 30));

      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        final decoded = jsonDecode(resp.body);
        final List<dynamic> tyres = decoded is Map
            ? (decoded['model'] as List<dynamic>? ?? [])
            : (decoded is List ? decoded : []);

        for (final t in tyres) {
          if (t is Map &&
              t['tireSerialNo']?.toString().trim().toLowerCase() ==
                  serialNo.trim().toLowerCase()) {
            final id = t['tireId'];
            if (id is int && id > 0) return id;
            if (id is String) return int.tryParse(id);
          }
        }
      }
    } catch (e) {
      AppLogger.d('⚠️ _fetchExistingTyreId error: $e');
    }
    return null;
  }

  static Future<void> _migrateDeltaKeys({
    required String tempId,
    required String realId,
    required SharedPreferences prefs,
  }) async {
    try {
      final prefixes = [
        'vehicle_hours_delta_',
        'vehicle_km_delta_',
        'vehicle_prev_hours_',
        'vehicle_prev_km_',
        'tire_hours_delta_map_',
        'tire_km_delta_map_',
        'tire_comment_map_',
        'vehicle_comment_',
        'vehicle_images_',
        'server_hours_',
        'server_km_',
      ];

      await Future.wait(prefixes.map((prefix) async {
        final oldKey = '$prefix$tempId';
        final newKey = '$prefix$realId';
        if (prefs.containsKey(oldKey)) {
          final val = prefs.get(oldKey);
          if (val is List<String>) {
            await prefs.setStringList(newKey, val);
          } else if (val is String) {
            await prefs.setString(newKey, val);
          } else if (val is double) {
            await prefs.setDouble(newKey, val);
          } else if (val is int) {
            await prefs.setInt(newKey, val);
          } else if (val is bool) {
            await prefs.setBool(newKey, val);
          }
        }
      }));

      AppLogger.d('🔑 All SP deltas migrated for Vehicle $realId');
    } catch (e) {
      AppLogger.d('⚠️ _migrateDeltaKeys error: $e');
    }
  }

  static Future<void> _migrateInspectionCache({
    required String tempId,
    required String realId,
  }) async {
    try {
      final oldCache = OfflineHiveService.getInspectionCache(tempId);
      if (oldCache != null) {
        await OfflineHiveService.saveInspectionCache(realId, oldCache);
        await OfflineHiveService.clearInspectionCache(tempId);
        AppLogger.d('🔑 InspectionCache migrated: insp_$tempId → insp_$realId');
      }
    } catch (e) {
      AppLogger.d('⚠️ _migrateInspectionCache error: $e');
    }
  }

  /// Inspection cache ke andar tempTireIds → realIds replace karo
  static Future<void> _migrateTireIdsInInspectionCache({
    required String vehicleId,
    required Map<String, int> tyreTempToReal,
    required SharedPreferences prefs,
  }) async {
    try {
      final cached = OfflineHiveService.getInspectionCache(vehicleId);
      if (cached == null) return;

      final map = jsonDecode(cached) as Map<String, dynamic>;
      final model = map['model'] as Map<String, dynamic>?;
      if (model == null) return;

      bool changed = false;

      final tires = model['installedTires'] as List<dynamic>?;
      if (tires != null) {
        for (int i = 0; i < tires.length; i++) {
          final tire = tires[i];
          if (tire is Map) {
            final tIdStr = tire['tireId']?.toString() ?? '';
            if (tIdStr.startsWith('-')) {
              int? realTireId = tyreTempToReal[tIdStr];
              realTireId ??= prefs.getInt('tyre_real_id_$tIdStr');
              if (realTireId != null && realTireId > 0) {
                (tires[i] as Map)['tireId'] = realTireId;
                changed = true;
                AppLogger.d(
                    '🔑 Cache tireId patched: $tIdStr → $realTireId (vehicle=$vehicleId)');
              }
            }
          }
        }
      }

      final tireData = model['tireData'] as Map<String, dynamic>?;
      if (tireData != null) {
        final keysToMigrate = <String, String>{};
        for (final key in tireData.keys) {
          if (key.startsWith('-')) {
            int? realTireId = tyreTempToReal[key];
            realTireId ??= prefs.getInt('tyre_real_id_$key');
            if (realTireId != null && realTireId > 0) {
              keysToMigrate[key] = realTireId.toString();
            }
          }
        }
        for (final entry in keysToMigrate.entries) {
          tireData[entry.value] = tireData.remove(entry.key);
          changed = true;
          AppLogger.d(
              '🔑 Cache tireData key patched: ${entry.key} → ${entry.value} (vehicle=$vehicleId)');
        }
      }

      if (changed) {
        await OfflineHiveService.saveInspectionCache(
            vehicleId, jsonEncode(map));
        AppLogger.d(
            '✅ InspectionCache tireIds patched for vehicle=$vehicleId');
      }
    } catch (e) {
      AppLogger.d('⚠️ _migrateTireIdsInInspectionCache error: $e');
    }
  }

  static Future<bool> isOnline() async {
    final r = await Connectivity().checkConnectivity();
    if (!r.any((r) => r != ConnectivityResult.none)) return false;
    try {
      final result = await InternetAddress.lookup('google.com')
          .timeout(const Duration(seconds: 4));
      return result.isNotEmpty && result[0].rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  static int pendingCount() =>
      OfflineHiveService.pendingOperationsCount() +
          SyncHiveService.unsyncedCount();

  static bool get isSyncing => _isSyncing;
}

class SyncResult {
  int successCount = 0;
  int failCount = 0;
  List<String> failedOps = [];
  String? errorMessage;
  bool alreadyRunning;

  SyncResult({this.alreadyRunning = false});

  bool get isSuccess =>
      errorMessage == null && !alreadyRunning && failCount == 0;
  bool get hasPartialSuccess => successCount > 0 && failCount > 0;
  int get totalProcessed => successCount + failCount;
}