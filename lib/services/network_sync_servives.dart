import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:http/http.dart' as http;
import 'package:get/get.dart';
import '../inspection/vehicle_inspe_controller.dart';
import '../utils/sync_service.dart';
import 'master_data_service.dart';
import 'offline_hive_service.dart';
import '../inspection/vehicle_inspe_service.dart';
// ✅ FIX: removeTyre sync ke baad AllTyreController live update ke liye
import '../controllers/all_tyre_controller.dart';
import '../models/tyre_model.dart';

class ManualSyncService {
  static String? _baseUrl;
  static Future<String?> Function()? _getCookie;
  static bool _isSyncing = false;
  static StreamSubscription? _connectivitySub;

  // ─── Setup
  static void setup({
    required String baseUrl,
    required Future<String?> Function() getCookie,
    bool enableAutoSync = true,
  }) {
    _baseUrl = baseUrl;
    _getCookie = getCookie;
    print('✅ ManualSyncService: Ready');
    if (enableAutoSync) _startConnectivityListener();
  }

  static void _startConnectivityListener() {
    _connectivitySub?.cancel();
    bool _wasOffline = false;
    _connectivitySub = Connectivity().onConnectivityChanged.listen((
      results,
    ) async {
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
          print('🔄 Auto-sync triggered ($pending pending)');
          await syncNow();
        }
      }
    });
    print('📡 ManualSyncService: Auto-sync listener started');
  }

  static void dispose() {
    _connectivitySub?.cancel();
    _connectivitySub = null;
  }

  // ─── Main sync entry point ────────────────────────────────
  static Future<SyncResult> syncNow() async {
    if (_isSyncing) return SyncResult(alreadyRunning: true);
    _isSyncing = true;
    final result = SyncResult();

    try {
      final online = await isOnline();
      if (!online) {
        result.errorMessage = 'Internet nahi hai. Connect karke retry karo.';
        return result;
      }

      // ── Ordered sync with tempId resolution ──────────────
      await _pushPendingOperations(result);

      // ── SyncHiveService inspections ───────────────────────
      await _pushPendingInspections(result);

      // ── Master data refresh ───────────────────────────────
      try {
        await MasterDataService().refreshMasterData();
        print('✅ MasterData refreshed');
      } catch (e) {
        print('⚠️ MasterData refresh failed — $e');
      }

      print(
        '✅ Sync complete — ${result.successCount} synced, ${result.failCount} failed',
      );
    } catch (e) {
      result.errorMessage = e.toString();
      print('⚠️ syncNow error: $e');
    } finally {
      _isSyncing = false;
    }
    return result;
  }

  // ─── Core: push pending ops in dependency order ───────────
  static Future<void> _pushPendingOperations(SyncResult result) async {
    final allOps = OfflineHiveService.getPendingOperations();
    if (allOps.isEmpty) {
      print('📋 No pending operations');
      return;
    }

    print('📋 ${allOps.length} pending operations — syncing in order...');
    final cookie = await _getCookie?.call() ?? '';

    // ── Separate by type ──────────────────────────────────
    final createVehicleOps = allOps
        .where((op) => op.opType == 'createVehicle')
        .toList();
    final createTyreOps = allOps
        .where((op) => op.opType == 'createTyre')
        .toList();
    final otherOps = allOps
        .where(
          (op) => op.opType != 'createVehicle' && op.opType != 'createTyre',
        )
        .toList();

    // ── tempId → realId maps (built as we sync) ───────────
    final Map<String, int> vehicleTempToReal = {};
    final Map<String, int> tyreTempToReal = {};

    // ✅ FIX: Previous sessions mein persist kiye gaye vehicleId mappings load karo
    // Agar removeTyre alag session mein sync ho raha hai toh vehicleTempToReal empty hota tha
    // SharedPreferences mein saved mappings se pre-populate karo
    try {
      final prefs = await SharedPreferences.getInstance();
      final allKeys = prefs.getKeys();
      for (final key in allKeys) {
        if (key.startsWith('vehicle_real_id_')) {
          final tempId = key.replaceFirst('vehicle_real_id_', '');
          final realId = prefs.getInt(key);
          if (realId != null && realId > 0) {
            vehicleTempToReal[tempId] = realId;
            // ✅ BUG FIX: In-memory map bhi populate karo taaki inspection cards
            // turant realId dikhayein (sync aur unsync dono tabs mein)
            OfflineHiveService.registerVehicleRealId(
              tempId: tempId,
              realId: realId,
            );
            print('🔑 Loaded persisted vehicleId mapping: $tempId → $realId');
          }
        }
      }
    } catch (e) {
      print('⚠️ Failed to load persisted vehicleId mappings: $e');
    }

    // ════════════════════════════════════════════════════════
    // PASS 1: createVehicle
    // ════════════════════════════════════════════════════════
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
          print('✅ createVehicle → realId=$realId (was $tempId)');
          if (tempId != null) {
            vehicleTempToReal[tempId] = realId;
            await OfflineHiveService.replaceVehicleTempId(
              tempId: int.tryParse(tempId) ?? 0,
              realId: realId,
            );

            // ✅ FIX: Persist tempId→realId in SharedPreferences so future
            // navigations (after controller is gone) can resolve real vehicleId
            await _persistVehicleIdMapping(tempId: tempId, realId: realId);

            // ✅ FIX: Agar VehicleInspeController abhi usi tempId ke saath open hai
            // toh uska vehicleId update karo aur data re-fetch karo
            // Warna screen par blank data dikhta rehta hai
            try {
              if (Get.isRegistered<VehicleInspeController>()) {
                final ctrl = Get.find<VehicleInspeController>();
                if (ctrl.vehicleId.value == tempId) {
                  ctrl.vehicleId.value = realId.toString();
                  print(
                    '🔄 Live VehicleInspeController vehicleId updated: $tempId → $realId',
                  );
                  // ✅ FIX: SharedPreferences delta keys bhi migrate karo
                  // Warna tempId pe saved tire delta keys orphan ho jaati hain
                  _migrateDeltaKeys(
                    tempId: tempId!,
                    realId: realId.toString(),
                  ).catchError((_) {});
                  // ✅ FIX (BLANK VIEW): InspectionCache bhi tempId → realId migrate karo
                  // Warna fetchInspectionData() realId se cache nahi milta aur blank dikhta
                  _migrateInspectionCache(
                    tempId: tempId!,
                    realId: realId.toString(),
                  ).catchError((_) {});
                  ctrl.fetchInspectionData();
                }
              }
            } catch (_) {}
          }
        } else {
          await OfflineHiveService.incrementRetryCount(
            op.id,
            error: 'No insertedId',
          );
          result.failCount++;
          result.failedOps.add(op.opType);
          print('⚠️ createVehicle failed — no insertedId');
        }
      } catch (e) {
        await OfflineHiveService.incrementRetryCount(
          op.id,
          error: e.toString(),
        );
        result.failCount++;
        result.failedOps.add(op.opType);
        print('❌ createVehicle error: $e');
      }
    }

    // ════════════════════════════════════════════════════════
    // PASS 2: createTyre
    // ════════════════════════════════════════════════════════
    for (final op in createTyreOps) {
      try {
        final payload = Map<String, dynamic>.from(op.payload);
        final tempId = payload['tireId']?.toString();

        payload.remove('tireId');
        payload.remove('vehicleId');
        payload.remove('mountedRimId');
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
          print('✅ createTyre → realId=$realId (was $tempId)');
          if (tempId != null) {
            tyreTempToReal[tempId] = realId;
            await OfflineHiveService.replaceTyreTempId(
              tempId: int.tryParse(tempId) ?? 0,
              realId: realId,
            );

            // ✅ FIX: Agar VehicleInspeController abhi usi tempId ke saath open hai
            // toh refresh karo (tyre data bhi update ho jayega)
            try {
              if (Get.isRegistered<VehicleInspeController>()) {
                final ctrl = Get.find<VehicleInspeController>();
                // Refresh if the vehicle this tyre belongs to is currently open
                ctrl.fetchInspectionData();
                print(
                  '🔄 Live VehicleInspeController refreshed after tyre sync',
                );
              }
            } catch (_) {}

            // ✅ FIX: Tyre ke andar vehicleId bhi update karo agar woh bhi tempId hai
            // (createTyre offline hua tha aur vehicle bhi offline tha)
            final rawVehicleId = payload['vehicleId']?.toString() ?? '';
            if (rawVehicleId.startsWith('-')) {
              final resolvedVehicleId = vehicleTempToReal[rawVehicleId];
              if (resolvedVehicleId != null) {
                await OfflineHiveService.updateTyreVehicleId(
                  tireId: realId,
                  vehicleId: resolvedVehicleId,
                );
              }
            }
          }
        } else {
          await OfflineHiveService.incrementRetryCount(
            op.id,
            error: 'No insertedId',
          );
          result.failCount++;
          result.failedOps.add(op.opType);
          print('⚠️ createTyre failed — no insertedId');
        }
      } catch (e) {
        await OfflineHiveService.incrementRetryCount(
          op.id,
          error: e.toString(),
        );
        result.failCount++;
        result.failedOps.add(op.opType);
        print('❌ createTyre error: $e');
      }
    }

    // ════════════════════════════════════════════════════════
    // ─── PASS 2.5: updateVehicle ────────────────────────────────────────────
    // PASS 1 ke baad yahan aao taaki createVehicle ka realId vehicleTempToReal mein ho
    // updateVehicle payload mein tempId ho sakta hai — pehle resolve karo
    final updateVehicleOps = otherOps
        .where((op) => op.opType == 'updateVehicle')
        .toList();
    final remainingOps = otherOps
        .where((op) => op.opType != 'updateVehicle')
        .toList();

    for (final op in updateVehicleOps) {
      try {
        final payload = Map<String, dynamic>.from(op.payload);
        payload.remove('isPendingSync');

        // ✅ FIX: tempId → realId resolve karo (createVehicle sync ke baad real ID milti hai)
        final rawVehicleId = payload['vehicleId'];
        final vehicleIdStr = rawVehicleId?.toString() ?? '';
        if (vehicleIdStr.isNotEmpty) {
          // In-memory map check karo
          if (vehicleTempToReal.containsKey(vehicleIdStr)) {
            final resolved = vehicleTempToReal[vehicleIdStr]!;
            payload['vehicleId'] = resolved;
            print(
              '🔄 updateVehicle: Resolved vehicleId $vehicleIdStr → $resolved (in-memory)',
            );
          } else {
            // SharedPreferences se check karo (alag session mein sync ho raha ho toh)
            final prefs = await SharedPreferences.getInstance();
            final spKey = 'vehicle_real_id_$vehicleIdStr';
            final persistedId = prefs.getInt(spKey);
            if (persistedId != null && persistedId > 0) {
              payload['vehicleId'] = persistedId;
              vehicleTempToReal[vehicleIdStr] = persistedId; // cache karo
              print(
                '🔄 updateVehicle: Resolved vehicleId $vehicleIdStr → $persistedId (SharedPrefs)',
              );
            } else if (vehicleIdStr.startsWith('-')) {
              // Abhi bhi tempId hai aur resolve nahi hua — skip karo
              print(
                '⚠️ updateVehicle: vehicleId $vehicleIdStr abhi resolve nahi hua — skipping',
              );
              result.failCount++;
              result.failedOps.add('updateVehicle-unresolved');
              continue;
            }
          }
        }

        final apiBody = jsonEncode(payload);
        final success = await _callApiWithBody(
          endpoint: op.endpoint,
          method: op.httpMethod,
          body: apiBody,
          cookie: cookie,
        );

        if (success) {
          await OfflineHiveService.markOperationSynced(op.id);
          result.successCount++;
          final resolvedVId = payload['vehicleId'];
          print('✅ Synced [updateVehicle] — vehicleId=$resolvedVId');

          // ✅ Resolved realId se cache save karo
          if (resolvedVId != null) {
            final resolvedInt = resolvedVId is int
                ? resolvedVId
                : (int.tryParse(resolvedVId.toString()) ?? 0);
            if (resolvedInt > 0) {
              await OfflineHiveService.saveVehicleDetailCache(
                resolvedInt,
                jsonEncode({'didError': false, 'model': payload}),
              );
              print(
                '💾 VehicleDetailCache updated post-sync: vehicleId=$resolvedInt',
              );
            }
          }
        } else {
          await OfflineHiveService.incrementRetryCount(
            op.id,
            error: 'API returned failure for updateVehicle',
          );
          result.failCount++;
          result.failedOps.add('updateVehicle');
          print(
            '⚠️ Failed [updateVehicle] — vehicleId=${payload['vehicleId']}',
          );
        }
      } catch (e) {
        await OfflineHiveService.incrementRetryCount(
          op.id,
          error: e.toString(),
        );
        result.failCount++;
        result.failedOps.add('updateVehicle');
        print('❌ Error [updateVehicle]: $e');
      }
    }

    // PASS 3: installTyre, inspectTyre, vehicleInspect, rotate*, updateHours
    // ════════════════════════════════════════════════════════
    for (final op in remainingOps) {
      try {
        final payload = Map<String, dynamic>.from(op.payload);

        // ✅ FIX: Negative tireId → real tireId
        final rawTireId = payload['tireId'];
        if (rawTireId != null) {
          final tireIdStr = rawTireId.toString();
          if (tireIdStr.startsWith('-')) {
            final realTireId = tyreTempToReal[tireIdStr];
            if (realTireId == null) {
              // createTyre still pending/failed — skip, retry next sync
              await OfflineHiveService.incrementRetryCount(
                op.id,
                error: 'Waiting for createTyre to sync (tempTireId=$tireIdStr)',
              );
              result.failCount++;
              result.failedOps.add('${op.opType}(tireId not resolved)');
              print(
                '⏳ Skipped [${op.opType}] — tireId=$tireIdStr not resolved',
              );
              continue;
            }
            payload['tireId'] = realTireId;
            print('🔄 Resolved tireId: $tireIdStr → $realTireId');
          }
        }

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
              result.failedOps.add('${op.opType}(vehicleId not resolved)');
              print(
                '⏳ Skipped [${op.opType}] — vehicleId=$vIdStr not resolved',
              );
              continue;
            }
            payload['vehicleId'] = realVehicleId;
            print('🔄 Resolved vehicleId: $vIdStr → $realVehicleId');
          }
        }

        // ✅ FIX: inspectTyre mein vehicleId null/0 ho sakta hai agar
        // tire naya install hua tha aur vehicleId set nahi hua tha
        // Aise mein tireId ke vehicleId se resolve karo ya skip karo
        if (op.opType == 'inspectTyre') {
          final vId = payload['vehicleId'];
          if (vId == null || vId == 0 || vId.toString() == 'null') {
            // Tyre ka vehicleId TyreBox se dhundho
            final tId = payload['tireId'];
            if (tId != null) {
              final tireIdInt = tId is int
                  ? tId
                  : (int.tryParse(tId.toString()) ?? 0);
              final hiveTyre = OfflineHiveService.getTyreById(tireIdInt);
              var vehId = hiveTyre?.vehicleId;

              // ✅ FIX: TyreBox mein nahi mila — InspectionCache se dhundho
              // SearchVehicleTyreView se inspect karne par vehicleId TyreBox se
              // nahi milta kyunki TyreHiveModel.vehicleId kabhi set nahi hoti
              if (vehId == null || vehId == 0) {
                try {
                  final allKeys = OfflineHiveService.listInspectionCacheKeys();
                  for (final key in allKeys) {
                    final cached = OfflineHiveService.getInspectionCache(key);
                    if (cached == null) continue;
                    final jsonData = jsonDecode(cached) as Map<String, dynamic>;
                    final innerModel =
                        jsonData['model'] as Map<String, dynamic>?;
                    if (innerModel == null) continue;
                    final tires =
                        innerModel['installedTires'] as List<dynamic>?;
                    if (tires == null) continue;
                    final found = tires.any(
                      (t) =>
                          t is Map &&
                          t['tireId']?.toString() == tireIdInt.toString(),
                    );
                    if (found) {
                      vehId = int.tryParse(key);
                      print(
                        '🔄 inspectTyre vehicleId resolved from InspectionCache: $vehId (tireId=$tireIdInt)',
                      );
                      break;
                    }
                  }
                } catch (e) {
                  print('⚠️ InspectionCache vehicleId lookup error: $e');
                }
              }

              if (vehId != null && vehId != 0) {
                payload['vehicleId'] = vehId;
                print('🔄 inspectTyre vehicleId resolved: $vehId');
              } else {
                // vehicleId resolve nahi hua — skip karo
                await OfflineHiveService.incrementRetryCount(
                  op.id,
                  error: 'vehicleId null in inspectTyre payload',
                );
                result.failCount++;
                result.failedOps.add('inspectTyre(vehicleId null)');
                print('⏳ Skipped [inspectTyre] — vehicleId null, cannot sync');
                continue;
              }
            }
          }
        }

        // ✅ Operation-specific cleanup
        if (op.opType == 'installTyre' ||
            op.opType == 'inspectTyre' ||
            op.opType == 'vehicleInspect' ||
            op.opType == 'rotateTireRemove' ||
            op.opType == 'rotateTireInstall') {
          // ✅ FIX: rimDispositionId must be int 0, not empty string ''
          // Empty string causes 400 Bad Request on InspectTire endpoint
          final existingRim = payload['rimDispositionId'];
          if (existingRim == null || existingRim == '' || existingRim == 0) {
            payload['rimDispositionId'] = 0;
          }
          payload.remove('isPendingSync');
        } else if (op.opType == 'updateHours') {
          if (payload['inspectionDate'] is DateTime) {
            payload['inspectionDate'] = (payload['inspectionDate'] as DateTime)
                .toIso8601String();
          }
          payload.remove('isPendingSync');
        } else {
          payload.remove('isPendingSync');
        }

        // ✅ FIX: removeTyre + rotateTireRemove API ko array chahiye [payload], not plain object
        // Server error: "Cannot deserialize JSON object into List"
        // Online _callApi mein jsonEncode([data]) hota hai, sync mein bhi same karo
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
          print('✅ Synced [${op.opType}] — ${op.id}');
          final prefs = await SharedPreferences.getInstance();
          final rawVId = payload['vehicleId'];
          final vId = rawVId?.toString() ?? '';
          if (vId.isNotEmpty) {
            await prefs.setInt(
              'cache_protected_$vId',
              DateTime.now().millisecondsSinceEpoch,
            );
          }

          // ✅ FIX: removeTyre sync success ke baad AllTyreController mein live update karo
          // Warna tire "Installed" tab mein dikha rehta tha jab tak user manually refresh na kare
          if (op.opType == 'removeTyre' || op.opType == 'rotateTireRemove') {
            try {
              final tireId = payload['tireId'];
              final dispId = payload['dispositionId'] ?? 8;
              final dispName = payload['dispositionName'] ?? 'Inventory';
              if (Get.isRegistered<AllTyreController>()) {
                final allTyreCtrl = Get.find<AllTyreController>();
                final tIdInt = tireId is int
                    ? tireId
                    : (int.tryParse(tireId.toString()) ?? 0);
                final idx = allTyreCtrl.allTyres.indexWhere(
                  (t) => t.tireId == tIdInt,
                );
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
                    tireStatusName: dispName.toString(),
                    vehicleId: null,
                    vehicleNumber: null,
                    wheelPosition: null,
                    dispositionId: dispId is int
                        ? dispId
                        : (int.tryParse(dispId.toString()) ?? 8),
                    dispositionName: dispName.toString(),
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
                  print(
                    '🔄 Sync: AllTyreController updated for tireId=$tIdInt → $dispName',
                  );
                }
              }
            } catch (e) {
              print('⚠️ Sync AllTyre update error: $e');
            }
          }

          if (op.opType == 'installTyre' ||
              op.opType == 'vehicleInspect' ||
              op.opType == 'inspectTyre' ||
              op.opType == 'rotateTireRemove' ||
              op.opType == 'rotateTireInstall') {
            try {
              final vId = payload['vehicleId'];
              if (vId != null && vId.toString().isNotEmpty) {
                final vehicleIdStr = vId.toString();
                final inspeService = VehicleInspeService();
                inspeService
                    .getInspectionRecord(vehicleIdStr)
                    .then((response) {
                      if (response != null) {
                        print(
                          '🔄 Inspection cache refreshed post-sync: vehicleId=$vehicleIdStr',
                        );
                      }
                    })
                    .catchError((e) {
                      print('⚠️ Post-sync inspection cache refresh failed: $e');
                    });
              }
            } catch (e) {
              print('⚠️ Post-sync cache refresh error: $e');
            }
          }
        } else {
          await OfflineHiveService.incrementRetryCount(
            op.id,
            error: 'API returned failure',
          );
          result.failCount++;
          result.failedOps.add(op.opType);
          print('⚠️ Failed [${op.opType}]');

          // ✅ FIX: inspectTyre/vehicleInspect fail hone pe bhi local cache update karo
          // Taaki view screen pe tire inspection data blank na dikhe
          // Server sync baad mein retry karega, lekin user ko abhi data dikhna chahiye
          if (op.opType == 'inspectTyre' || op.opType == 'vehicleInspect') {
            try {
              final vId = payload['vehicleId'];
              if (vId != null) {
                await OfflineHiveService.updateTireInInspectionCache(
                  vId.toString(),
                  payload,
                );
                print(
                  '📦 Local cache updated after failed ${op.opType}: vehicleId=$vId',
                );
              }
            } catch (e) {
              print('⚠️ Local cache update after failure error: $e');
            }
          }
        }
      } catch (e) {
        await OfflineHiveService.incrementRetryCount(
          op.id,
          error: e.toString(),
        );
        result.failCount++;
        result.failedOps.add(op.opType);
        print('❌ Error [${op.opType}]: $e');
      }
    }
  }

  // ─── PASS 4: SyncHiveService inspections ──────────────────
  // ✅ FIX: Yahan bhi negative tireId/vehicleId check karo
  static Future<void> _pushPendingInspections(SyncResult result) async {
    final unsynced = SyncHiveService.getUnsyncedList();
    if (unsynced.isEmpty) {
      print('📋 No pending inspections');
      return;
    }

    print('📋 ${unsynced.length} pending inspections...');
    final cookie = await _getCookie?.call() ?? '';

    for (final ins in unsynced) {
      try {
        final payload = ins.toMap();

        // ✅ FIX: SyncHiveService inspections mein bhi negative IDs check karo
        // Agar vehicleId ya tireId negative hai → ye sync nahi hoga (skip)
        final vId = payload['vehicleId'];
        final tId = payload['tireId'];
        final vehicleIdStr = vId?.toString() ?? '';
        final tireIdStr = tId?.toString() ?? '';

        if (vehicleIdStr.startsWith('-') || tireIdStr.startsWith('-')) {
          print(
            '⏳ Skipped SyncHive inspection — negative IDs not resolved yet '
            '(vehicleId=$vehicleIdStr, tireId=$tireIdStr). '
            'Run sync again after createVehicle/createTyre completes.',
          );
          result.failCount++;
          result.failedOps.add(
            'inspection:${ins.vehicleNumber}(waiting for IDs)',
          );
          continue;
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
          print('✅ Inspection synced: ${ins.vehicleNumber}');
        } else {
          result.failCount++;
          result.failedOps.add('inspection:${ins.vehicleNumber}');
          print('⚠️ Inspection sync failed: ${ins.vehicleNumber}');
        }
      } catch (e) {
        result.failCount++;
        print('❌ Inspection sync error: $e');
      }
    }
  }

  // ─── HTTP: returns bool ───────────────────────────────────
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

  // ─── HTTP (raw body): returns bool ───────────────────────
  // ✅ FIX: removeTyre ke liye array body support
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

    print('📡 [$method] $endpoint → ${resp.statusCode}');
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      print('❌ [$method] $endpoint FAILED body: ${resp.body}');
    }
    return resp.statusCode >= 200 && resp.statusCode < 300;
  }

  // ─── HTTP: returns insertedId from response ───────────────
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

    print('📡 [$method] $endpoint → ${resp.statusCode}');
    print('📥 Response: ${resp.body}');

    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      try {
        final decoded = jsonDecode(resp.body);
        if (decoded is Map) {
          if (decoded['didError'] == true) {
            print('⚠️ API didError: ${decoded['errorMessage']}');
            return null;
          }
          final id = decoded[idField];
          if (id is int && id > 0) return id;
          if (id is String) return int.tryParse(id);
        }
      } catch (e) {
        print('⚠️ Response parse error: $e');
      }
    }
    return null;
  }

  static Future<void> _migrateDeltaKeys({
    required String tempId,
    required String realId,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // Saare possible keys jo VehicleInspeController use karta hai
      final prefixes = [
        'vehicle_hours_delta_',
        'vehicle_km_delta_',
        'vehicle_prev_hours_',
        'vehicle_prev_km_',
        'tire_hours_delta_map_',
        'tire_km_delta_map_',
        'tire_comment_map_', // Comments bhi migrate karo
        'vehicle_comment_',
        'vehicle_images_',
        'server_hours_', // IMPORTANT: Server base value bhi migrate karo
        'server_km_',
      ];

      for (final prefix in prefixes) {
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
          // Purana delete mat karo jab tak ensure na ho jaye (optional: delete for cleanup)
          // await prefs.remove(oldKey);
        }
      }
      print('🔑 All SP deltas migrated for Vehicle $realId');
    } catch (e) {
      print('⚠️ _migrateDeltaKeys error: $e');
    }
  }

  // ─── Persist tempId→realId mapping in SharedPreferences ────────────────────
  // Jab vehicle offline create hoti hai aur sync hoti hai, realId yahan save hoti
  // hai taaki future navigation (ViewInspectionPage → VehicleInspeView) bhi
  // real vehicleId use kar sake — even if controller already deleted ho
  static Future<void> _persistVehicleIdMapping({
    required String tempId,
    required int realId,
  }) async {
    try {
      // ✅ BUG FIX: In-memory map mein bhi register karo (sync, instant)
      // Taaki inspection card turant realId dikhaye bina SP async wait ke
      OfflineHiveService.registerVehicleRealId(tempId: tempId, realId: realId);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('vehicle_real_id_$tempId', realId);
      print('🔑 VehicleId mapping persisted: $tempId → $realId');
    } catch (e) {
      print('⚠️ _persistVehicleIdMapping error: $e');
    }
  }

  /// Resolve a tempId (negative vehicleId) to realId from SharedPreferences.
  /// Returns null if not found (vehicle still offline or never synced).
  static Future<int?> resolveVehicleRealId(String tempId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final realId = prefs.getInt('vehicle_real_id_$tempId');
      return realId;
    } catch (e) {
      print('⚠️ resolveVehicleRealId error: $e');
      return null;
    }
  }

  // Jab vehicle tempId → realId replace hota hai, toh inspection cache bhi migrate karo
  // Warna fetchInspectionData() realId se Hive cache nahi dhundh paata → blank view
  static Future<void> _migrateInspectionCache({
    required String tempId,
    required String realId,
  }) async {
    try {
      final oldCache = OfflineHiveService.getInspectionCache(tempId);
      if (oldCache != null) {
        await OfflineHiveService.saveInspectionCache(realId, oldCache);
        await OfflineHiveService.clearInspectionCache(tempId);
        print('🔑 InspectionCache migrated: insp_$tempId → insp_$realId');
      }
    } catch (e) {
      print('⚠️ _migrateInspectionCache error: \$e');
    }
  }

  // ─── Helpers ─────────────────────────────────────────────
  static Future<bool> isOnline() async {
    final r = await Connectivity().checkConnectivity();
    return r.any((r) => r != ConnectivityResult.none);
  }

  static int pendingCount() =>
      OfflineHiveService.pendingOperationsCount() +
      SyncHiveService.unsyncedCount();

  static bool get isSyncing => _isSyncing;
}

// ─── SyncResult ───────────────────────────────────────────────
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

  String get message {
    if (alreadyRunning) return 'Sync already running';
    if (errorMessage != null) return errorMessage!;
    if (totalProcessed == 0) return 'No pending data';
    if (isSuccess) return '$successCount items synced ✅';
    if (hasPartialSuccess) return '$successCount synced, $failCount failed ⚠️';
    return '$failCount items sync nahi hue ❌';
  }
}
