import 'dart:async';
import 'dart:io';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:get/get.dart';
import '../inspection/vehicle_inspe_controller.dart';
import '../utils/sync_service.dart';
import 'master_data_service.dart';
import 'offline_hive_service.dart';
import '../inspection/vehicle_inspe_service.dart';
// ✅ removeTyre sync ke baad AllTyreController live update ke liye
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
          final result = await syncNow();
          // ✅ FIX Bug1: Show popup after auto-sync too
          try {
            if (!result.alreadyRunning && result.errorMessage == null) {
              // ✅ Sirf success ya partial success pe snackbar dikhao
              // Failed-only pe koi popup nahi
              if (result.successCount > 0) {
                Get.snackbar(
                  result.isSuccess ? 'Sync Complete ✅' : 'Sync ⚠️',
                  result.message,
                  backgroundColor:
                  result.isSuccess ? const Color(0xFF4CAF50) : const Color(0xFFFF9800),
                  colorText: Colors.white,
                  snackPosition: SnackPosition.TOP,
                  margin: const EdgeInsets.all(10),
                  duration: const Duration(seconds: 4),
                  icon: Icon(
                    result.isSuccess ? Icons.cloud_done : Icons.sync_problem,
                    color: Colors.white,
                  ),
                );
              }
            }
          } catch (_) {}
        }
      }});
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
        result.errorMessage = 'No Internet, Please check your network.';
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
    } finally { // 🔥 FIXED: Changed 'final' to 'finally'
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

    // ✅ FIX: Persisted tyre mappings load karo (previous sync sessions ke liye)
    try {
      final prefs = await SharedPreferences.getInstance();
      final allKeys = prefs.getKeys();
      for (final key in allKeys) {
        if (key.startsWith('tyre_real_id_')) {
          final tempId = key.replaceFirst('tyre_real_id_', '');
          final realId = prefs.getInt(key);
          if (realId != null && realId > 0) {
            tyreTempToReal[tempId] = realId;
            print('🔑 Loaded persisted tyreId mapping: $tempId → $realId');
          }
        }
      }
    } catch (e) {
      print('⚠️ Failed to load persisted tyreId mappings: $e');
    }

    // Persist kiye gaye vehicleId mappings load karo SharedPreferences se
    try {
      final prefs = await SharedPreferences.getInstance();
      final allKeys = prefs.getKeys();
      for (final key in allKeys) {
        if (key.startsWith('vehicle_real_id_')) {
          final tempId = key.replaceFirst('vehicle_real_id_', '');
          final realId = prefs.getInt(key);
          if (realId != null && realId > 0) {
            vehicleTempToReal[tempId] = realId;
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

            await _persistVehicleIdMapping(tempId: tempId, realId: realId);

            // ✅ FIX: _migrateDeltaKeys HAMESHA call karo — controller alive ho ya na ho.
            // Pehle sirf live controller ke andar call hota tha → controller delete ho
            // chuka hota tha → vehicle_images_ key kabhi migrate nahi hoti thi →
            // sync ke baad image_key naye realId se load hoti thi jo empty hoti thi →
            // images nahi dikhti thi.
            await _migrateDeltaKeys(
              tempId: tempId,
              realId: realId.toString(),
            );
            await _migrateInspectionCache(
              tempId: tempId,
              realId: realId.toString(),
            );
            print('🔑 Delta + InspectionCache migrated: $tempId → $realId');

            try {
              if (Get.isRegistered<VehicleInspeController>()) {
                final ctrl = Get.find<VehicleInspeController>();
                if (ctrl.vehicleId.value == tempId) {
                  ctrl.vehicleId.value = realId.toString();
                  print(
                    '🔄 Live VehicleInspeController vehicleId updated: $tempId → $realId',
                  );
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

        // Safe cleanup
        payload.remove('tireId');
        payload.remove('mountedRimId');
        payload.remove('isPendingSync');

        // Dynamic check if vehicleId inside tyre payload is a tempId
        final rawVehicleId = payload['vehicleId']?.toString() ?? '';
        if (rawVehicleId.startsWith('-')) {
          final resolvedVehicleId = vehicleTempToReal[rawVehicleId];
          if (resolvedVehicleId != null) {
            payload['vehicleId'] = resolvedVehicleId;
          }
        }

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
            // ✅ FIX: Tyre mapping persist karo next session ke liye
            try {
              final prefs = await SharedPreferences.getInstance();
              await prefs.setInt('tyre_real_id_$tempId', realId);
              print('🔑 TyreId mapping persisted: $tempId → $realId');
            } catch (e) {
              print('⚠️ TyreId mapping persist error: $e');
            }
            await OfflineHiveService.replaceTyreTempId(
              tempId: int.tryParse(tempId) ?? 0,
              realId: realId,
            );

            try {
              if (Get.isRegistered<VehicleInspeController>()) {
                final ctrl = Get.find<VehicleInspeController>();
                ctrl.fetchInspectionData();
                print(
                  '🔄 Live VehicleInspeController refreshed after tyre sync',
                );
              }
            } catch (_) {}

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
    // ════════════════════════════════════════════════════════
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

        final rawVehicleId = payload['vehicleId'];
        final vehicleIdStr = rawVehicleId?.toString() ?? '';
        if (vehicleIdStr.isNotEmpty) {
          if (vehicleTempToReal.containsKey(vehicleIdStr)) {
            final resolved = vehicleTempToReal[vehicleIdStr]!;
            payload['vehicleId'] = resolved;
            print(
              '🔄 updateVehicle: Resolved vehicleId $vehicleIdStr → $resolved (in-memory)',
            );
          } else {
            final prefs = await SharedPreferences.getInstance();
            final spKey = 'vehicle_real_id_$vehicleIdStr';
            final persistedId = prefs.getInt(spKey);
            if (persistedId != null && persistedId > 0) {
              payload['vehicleId'] = persistedId;
              vehicleTempToReal[vehicleIdStr] = persistedId;
              print(
                '🔄 updateVehicle: Resolved vehicleId $vehicleIdStr → $persistedId (SharedPrefs)',
              );
            } else if (vehicleIdStr.startsWith('-')) {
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

    // ─── PASS 2.6: updateTyre ────────────────────────────────────────────────
    // ✅ FIX: updateTyre ops pehle sync hone chahiye taaki PASS 3 (installTyre/inspect)
    // mein updated serial number aur fields ka use ho sake.
    final updateTyreOps = remainingOps
        .where((op) => op.opType == 'updateTyre')
        .toList();
    final remainingOps2 = remainingOps
        .where((op) => op.opType != 'updateTyre')
        .toList();

    for (final op in updateTyreOps) {
      try {
        final payload = Map<String, dynamic>.from(op.payload);
        payload.remove('isPendingSync');
        // ✅ FIX: Server-computed read-only fields hata do — API 500 deta hai inpe
        payload.remove('tireStatusName');
        payload.remove('dispositionName');

        // Resolve tempId if needed
        final rawTireId = payload['tireId'];
        if (rawTireId != null) {
          final tireIdStr = rawTireId.toString();
          if (tireIdStr.startsWith('-')) {
            final realTireId = tyreTempToReal[tireIdStr];
            if (realTireId != null) {
              payload['tireId'] = realTireId;
              print('🔄 updateTyre: Resolved tireId $tireIdStr → $realTireId');
            } else {
              print('⚠️ updateTyre: tempTireId $tireIdStr not resolved — skipping');
              result.failCount++;
              result.failedOps.add('updateTyre-unresolved');
              continue;
            }
          }
        }

        // ✅ FIX: vehicleId bhi resolve karo — agar tempId hai toh API 500 deta hai
        final rawVehicleId = payload['vehicleId'];
        if (rawVehicleId != null) {
          final vIdStr = rawVehicleId.toString();
          if (vIdStr.startsWith('-')) {
            // In-memory map mein check karo pehle
            if (vehicleTempToReal.containsKey(vIdStr)) {
              payload['vehicleId'] = vehicleTempToReal[vIdStr];
              print('🔄 updateTyre: Resolved vehicleId $vIdStr → ${payload['vehicleId']} (in-memory)');
            } else {
              // SharedPrefs se try karo
              final spKey = 'vehicle_real_id_$vIdStr';
              final prefs = await SharedPreferences.getInstance();
              final persistedId = prefs.getInt(spKey);
              if (persistedId != null) {
                payload['vehicleId'] = persistedId;
                vehicleTempToReal[vIdStr] = persistedId;
                print('🔄 updateTyre: Resolved vehicleId $vIdStr → $persistedId (SharedPrefs)');
              } else {
                // vehicleId unresolved — remove it so API uses existing vehicle on server
                payload.remove('vehicleId');
                print('⚠️ updateTyre: vehicleId $vIdStr unresolved — removing from payload');
              }
            }
          }
        }

        // Tread null safety (same as EditTyreService)
        final treadKeys = ['removeAt', 'originalTread', 'purchasedTread',
          'outsideTread', 'middleTread', 'insideTread',
          'averageTreadDepth', 'currentTreadDepth'];
        for (final key in treadKeys) {
          if (payload[key] == null) payload[key] = 0.0;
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
          final tId = payload['tireId'];
          print('✅ Synced [updateTyre] — tireId=$tId');

          // ✅ FIX: Hive TyreBox update karo so AllTyres screen fresh data dikhaaye
          if (tId != null) {
            final tIdInt = tId is int ? tId : (int.tryParse(tId.toString()) ?? 0);
            if (tIdInt > 0) {
              await OfflineHiveService.updateTyreInBox(tIdInt, payload);
              // ✅ FIX: TireDetailCache bhi update karo (TyreView ke liye)
              await OfflineHiveService.saveTireDetailCache(
                tIdInt,
                jsonEncode({'didError': false, 'model': payload}),
              );
              // ✅ FIX: Inspection cache mein bhi tire ka serialNo aur fields patch karo
              // Taaki VehicleInspect screen pe updated data dikhe
              await OfflineHiveService.patchTireInAllInspectionCaches(tIdInt, payload);
              print('💾 TyreBox + TireDetailCache + InspectionCache updated post-sync: tireId=$tIdInt');
            }
          }

          // AllTyreController live update
          if (Get.isRegistered<AllTyreController>()) {
            try {
              Get.find<AllTyreController>().reapplyFilters();
            } catch (e) {
              print('⚠️ AllTyreController update error: $e');
            }
          }
        } else {
          await OfflineHiveService.incrementRetryCount(
            op.id,
            error: 'API returned failure for updateTyre',
          );
          result.failCount++;
          result.failedOps.add('updateTyre');
          print('⚠️ Failed [updateTyre] — tireId=${payload['tireId']}');
        }
      } catch (e) {
        await OfflineHiveService.incrementRetryCount(
          op.id,
          error: e.toString(),
        );
        result.failCount++;
        result.failedOps.add('updateTyre');
        print('❌ Error [updateTyre]: $e');
      }
    }

    // ════════════════════════════════════════════════════════
    // PASS 3: installTyre, inspectTyre, vehicleInspect, removeTyre, rotate*
    // ════════════════════════════════════════════════════════
    for (final op in remainingOps2) {
      try {
        final payload = Map<String, dynamic>.from(op.payload);

        // ✅ Temp tireId resolution
        final rawTireId = payload['tireId'];
        if (rawTireId != null) {
          final tireIdStr = rawTireId.toString();
          if (tireIdStr.startsWith('-')) {
            final realTireId = tyreTempToReal[tireIdStr];
            if (realTireId == null) {
              await OfflineHiveService.incrementRetryCount(
                op.id,
                error: 'Waiting for createTyre to sync (tempTireId=$tireIdStr)',
              );
              result.failCount++;
              result.failedOps.add('${op.opType}(tireId not resolved)');
              continue;
            }
            payload['tireId'] = realTireId;
            print('🔄 Resolved tireId: $tireIdStr → $realTireId');
          }
        }

        // ✅ Temp vehicleId resolution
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
              continue;
            }
            payload['vehicleId'] = realVehicleId;
            print('🔄 Resolved vehicleId: $vIdStr → $realVehicleId');
          }
        }

        if (op.opType == 'inspectTyre') {
          final vId = payload['vehicleId'];
          if (vId == null || vId == 0 || vId.toString() == 'null') {
            final tId = payload['tireId'];
            if (tId != null) {
              final tireIdInt = tId is int
                  ? tId
                  : (int.tryParse(tId.toString()) ?? 0);
              final hiveTyre = OfflineHiveService.getTyreById(tireIdInt);
              var vehId = hiveTyre?.vehicleId;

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
                await OfflineHiveService.incrementRetryCount(
                  op.id,
                  error: 'vehicleId null in inspectTyre payload',
                );
                result.failCount++;
                result.failedOps.add('inspectTyre(vehicleId null)');
                continue;
              }
            }
          }
        }

        // ════════════════════════════════════════════════════════
        // ✅ FIX: vehicleInspect — offline pe locally saved images
        //    ko sync ke waqt server par upload karo, tab payload
        //    mein imagesLocation fill karo.
        //    Pehle: offline inspect → imagesLocation='' → API ko
        //    bhi '' milta tha → server pe images kabhi save nahi
        //    hoti thi → sync ke baad bhi images nahi dikhti thi.
        //    Ab:   sync loop mein pehle images upload → location
        //    milti hai → payload mein set → API call → server pe
        //    images store → view mein sahi dikhti hain.
        // ════════════════════════════════════════════════════════
        if (op.opType == 'vehicleInspect') {
          final currentImagesLocation =
              payload['imagesLocation']?.toString() ?? '';
          if (currentImagesLocation.isEmpty) {
            try {
              final prefs = await SharedPreferences.getInstance();
              final vIdForImages = payload['vehicleId']?.toString() ?? '';
              if (vIdForImages.isNotEmpty) {
                final localPaths =
                    prefs.getStringList('vehicle_images_$vIdForImages') ?? [];
                final localFiles = localPaths
                    .map((p) => File(p))
                    .where(
                        (f) => !f.path.startsWith('http') && f.existsSync())
                    .toList();

                if (localFiles.isNotEmpty) {
                  print(
                    '📸 vehicleInspect sync: ${localFiles.length} local image(s) found — uploading...',
                  );
                  final inspeService = VehicleInspeService();
                  final uploadedLocation =
                  await inspeService.uploadInspectionImages(
                    images: localFiles,
                    vehicleId: vIdForImages,
                  );
                  if (uploadedLocation.isNotEmpty) {
                    payload['imagesLocation'] = uploadedLocation;
                    print(
                      '📸 vehicleInspect sync: Images uploaded → $uploadedLocation',
                    );
                    // ✅ Local image paths ab server pe hain — prefs se clear karo
                    await prefs.remove('vehicle_images_$vIdForImages');
                    print(
                      '🗑️ vehicleInspect sync: Local image prefs cleared for vehicleId=$vIdForImages',
                    );
                  } else {
                    print(
                      '⚠️ vehicleInspect sync: Image upload returned empty — will retry next sync',
                    );
                  }
                }
              }
            } catch (e) {
              print('⚠️ vehicleInspect sync image upload error: $e');
            }
          }
        }
        // ════════════════════════════════════════════════════════

        // Mandatory cleanup parameters mapping structure before serialization
        if (op.opType == 'installTyre' ||
            op.opType == 'inspectTyre' ||
            op.opType == 'vehicleInspect' ||
            op.opType == 'rotateTireRemove' ||
            op.opType == 'rotateTireInstall') {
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

        // Dynamic List Object wrapping for strict API payload structures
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

        final vId = payload['vehicleId'];
        final tId = payload['tireId'];
        final vehicleIdStr = vId?.toString() ?? '';
        final tireIdStr = tId?.toString() ?? '';

        if (vehicleIdStr.startsWith('-') || tireIdStr.startsWith('-')) {
          print(
            '⏳ Skipped SyncHive inspection — negative IDs not resolved yet '
                '(vehicleId=$vehicleIdStr, tireId=$tireIdStr). ',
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
          print('fake Inspection synced: ${ins.vehicleNumber}');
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

    // ✅ FIX: 409 = Duplicate serial number — tyre already exists on server.
    // Fetch its real ID so we can resolve tempId and sync dependent ops.
    if (resp.statusCode == 409 && endpoint.contains('/api/Tire')) {
      final serialNo = payload['tireSerialNo']?.toString() ?? '';
      final accountId = payload['parentAccountId'];
      if (serialNo.isNotEmpty && accountId != null) {
        print('🔄 409 duplicate tyre — fetching existing ID for serial="$serialNo"');
        final existingId = await _fetchExistingTyreId(
          serialNo: serialNo,
          accountId: accountId.toString(),
          cookie: cookie,
        );
        if (existingId != null && existingId > 0) {
          print('✅ Found existing tyre on server: tireId=$existingId (serial="$serialNo")');
          return existingId;
        }
      }
    }

    return null;
  }

  // ─── Fetch existing tyre ID by serial number from server ──
  static Future<int?> _fetchExistingTyreId({
    required String serialNo,
    required String accountId,
    required String cookie,
  }) async {
    try {
      final uri = Uri.parse('$_baseUrl/api/Tire/GetTiresByAccount/$accountId');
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
        print('⚠️ Serial "$serialNo" not found in account $accountId tyre list');
      }
    } catch (e) {
      print('⚠️ _fetchExistingTyreId error: $e');
    }
    return null;
  }

  static Future<void> _migrateDeltaKeys({
    required String tempId,
    required String realId,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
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
        }
      }
      print('🔑 All SP deltas migrated for Vehicle $realId');
    } catch (e) {
      print('⚠️ _migrateDeltaKeys error: $e');
    }
  }

  static Future<void> _persistVehicleIdMapping({
    required String tempId,
    required int realId,
  }) async {
    try {
      OfflineHiveService.registerVehicleRealId(tempId: tempId, realId: realId);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('vehicle_real_id_$tempId', realId);
      print('🔑 VehicleId mapping persisted: $tempId → $realId');
    } catch (e) {
      print('⚠️ _persistVehicleIdMapping error: $e');
    }
  }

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
      print('⚠️ _migrateInspectionCache error: $e');
    }
  }

  static Future<bool> isOnline() async {
    final r = await Connectivity().checkConnectivity();
    return r.any((r) => r != ConnectivityResult.none);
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

  String get message {
    if (alreadyRunning) return 'Sync already running';
    if (errorMessage != null) return errorMessage!;
    if (totalProcessed == 0) return 'No pending data';
    if (isSuccess) return '$successCount items synced ✅';
    if (hasPartialSuccess) return '$successCount synced, $failCount failed ⚠️';
    return '$failCount not sync❌';
  }
}