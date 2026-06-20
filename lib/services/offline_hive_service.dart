import 'dart:convert';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/offline_hive_adaptive.dart';
import '../models/offline_hive_models.dart';
import 'package:emtrack/utils/app_logger.dart';

class OfflineHiveService {
  // ─── Box Names
  static const _masterBox = 'masterDataBox';
  static const _vehicleBox = 'vehicleBox';
  static const _tyreBox = 'tyreBox';
  static const _accountBox = 'accountBox';
  static const _locationBox = 'locationBox';
  static const _pendingBox = 'pendingOpsBox';
  static const _inspectionCacheBox = 'inspectionCacheBox';


  static final Map<String, int> _vehicleRealIdMap = {};

  // ✅ FIX Bug-Remove-Sync: Track recently online-removed tireIds.
  // saveTyres() ke time API se stale "Installed" data aata hai (server propagation delay).
  // Ye set ensure karta hai ki jo tyre hum abhi remove kar chuke hain,
  // woh API fresh data se "Installed" ban ke Hive mein wapas na aaye.
  // 5 minutes ke baad entries expire ho jaati hain.
  static final Map<int, DateTime> _recentlyRemovedTireIds = {};

  /// Online remove ke baad call karo — tireId ko protected set mein daalo
  static void markTireAsRecentlyRemoved(int tireId) {
    _recentlyRemovedTireIds[tireId] = DateTime.now();
    AppLogger.d('🔒 markTireAsRecentlyRemoved: tireId=$tireId protected from saveTyres overwrite');
  }

  /// 5 min se purani entries expire karo
  static void _evictExpiredRemovedTires() {
    final cutoff = DateTime.now().subtract(const Duration(minutes: 5));
    _recentlyRemovedTireIds.removeWhere((_, ts) => ts.isBefore(cutoff));
  }

  static Map<String, int> getVehicleRealIdMappingsSync() =>
      Map.unmodifiable(_vehicleRealIdMap);

  static void registerVehicleRealId({required String tempId, required int realId}) {
    _vehicleRealIdMap[tempId] = realId;
  }

  // ─── INIT: main.dart se call karo ─────────────────────────
  static Future<void> init() async {
    if (!Hive.isAdapterRegistered(2)) {
      Hive.registerAdapter<MasterDataHiveModel>(MasterDataHiveModelAdapter());
    }
    if (!Hive.isAdapterRegistered(3)) {
      Hive.registerAdapter<VehicleHiveModel>(VehicleHiveModelAdapter());
    }
    if (!Hive.isAdapterRegistered(4)) {
      Hive.registerAdapter<TyreHiveModel>(TyreHiveModelAdapter());
    }
    if (!Hive.isAdapterRegistered(5)) {
      Hive.registerAdapter<AccountHiveModel>(AccountHiveModelAdapter());
    }
    if (!Hive.isAdapterRegistered(6)) {
      Hive.registerAdapter<LocationHiveModel>(LocationHiveModelAdapter());
    }
    if (!Hive.isAdapterRegistered(7)) {
      Hive.registerAdapter<PendingOperationHiveModel>(
        PendingOperationHiveModelAdapter(),
      );
    }

    // Encryption hata di — Android Keystore call splash ko 5+ min block karta tha
    await _openIfClosed<MasterDataHiveModel>(_masterBox);
    await _openIfClosed<VehicleHiveModel>(_vehicleBox);
    await _openIfClosed<TyreHiveModel>(_tyreBox);
    await _openIfClosed<AccountHiveModel>(_accountBox);
    await _openIfClosed<LocationHiveModel>(_locationBox);
    await _openIfClosed<PendingOperationHiveModel>(_pendingBox);
    await _openIfClosed<String>(_inspectionCacheBox);
  }

  static void _registerIfNeeded(int id, TypeAdapter adapter) {
    if (!Hive.isAdapterRegistered(id)) {
      Hive.registerAdapter(adapter);
    }
  }

  static Future<void> _openIfClosed<T>(String name) async {
    if (!Hive.isBoxOpen(name)) {
      await Hive.openBox<T>(name);
    }
  }



  // ─── Box Getters ──────────────────────────────────────────
  static Box<MasterDataHiveModel> get _master =>
      Hive.box<MasterDataHiveModel>(_masterBox);
  static Box<VehicleHiveModel> get _vehicles =>
      Hive.box<VehicleHiveModel>(_vehicleBox);
  static Box<TyreHiveModel> get _tyres => Hive.box<TyreHiveModel>(_tyreBox);
  static Box<AccountHiveModel> get _accounts =>
      Hive.box<AccountHiveModel>(_accountBox);
  static Box<LocationHiveModel> get _locs =>
      Hive.box<LocationHiveModel>(_locationBox);
  static Box<PendingOperationHiveModel> get _pending =>
      Hive.box<PendingOperationHiveModel>(_pendingBox);
  static Box<String> get _inspCache => Hive.box<String>(_inspectionCacheBox);

  // ════════════════════════════════════════════════════════════
  //  MASTER DATA
  // ════════════════════════════════════════════════════════════

  static Future<void> saveMasterData(Map<String, dynamic> data) async {
    final box = Hive.box<MasterDataHiveModel>(_masterBox);

    final model = MasterDataHiveModel.fromApiMap(data);

    await box.put('master', model);
  }

  static MasterDataHiveModel? getMasterData() => _master.get('master');

  static bool hasMasterData() => _master.containsKey('master');

  static List<Map<String, dynamic>> getAxleConfigs() =>
      _castList(_master.get('master')?.axleConfigs);

  static List<Map<String, dynamic>> getCasingConditions() =>
      _castList(_master.get('master')?.casingConditions);

  static List<Map<String, dynamic>> getTireDispositions() =>
      _castList(_master.get('master')?.tireDispositions);

  static List<Map<String, dynamic>> getTireManufacturers() =>
      _castList(_master.get('master')?.tireManufacturers);

  static List<Map<String, dynamic>> getTireRemovalReasons() =>
      _castList(_master.get('master')?.tireRemovalReasons);

  static List<Map<String, dynamic>> getTireSizes() =>
      _castList(_master.get('master')?.tireSizes);

  static List<Map<String, dynamic>> getTireTypes() =>
      _castList(_master.get('master')?.tireTypes);

  static List<Map<String, dynamic>> getStarRatings() =>
      _castList(_master.get('master')?.starRatings);

  static List<Map<String, dynamic>> getPlyRatings() =>
      _castList(_master.get('master')?.plyRatings);

  static List<Map<String, dynamic>> getWearConditions() =>
      _castList(_master.get('master')?.wearConditions);

  static List<Map<String, dynamic>> getTireStatus() =>
      _castList(_master.get('master')?.tireStatus);

  static List<Map<String, dynamic>> getTireIndCodes() =>
      _castList(_master.get('master')?.tireIndCodes);

  static List<Map<String, dynamic>> getTireCompounds() =>
      _castList(_master.get('master')?.tireCompounds);

  static List<Map<String, dynamic>> getTireLoadRatings() =>
      _castList(_master.get('master')?.tireLoadRatings);

  static List<Map<String, dynamic>> getTireSpeedRatings() =>
      _castList(_master.get('master')?.tireSpeedRatings);

  static List<Map<String, dynamic>> getTireFillTypes() =>
      _castList(_master.get('master')?.tireFillTypes);

  static List<Map<String, dynamic>> getVehicleManufacturers() =>
      _castList(_master.get('master')?.vehicleManufacturers);

  static List<Map<String, dynamic>> getVehicleTypes() =>
      _castList(_master.get('master')?.vehicleTypes);

  static List<Map<String, dynamic>> getVehicleModels() =>
      _castList(_master.get('master')?.vehicleModels);

  static List<Map<String, dynamic>> getVehicleIcons() =>
      _castList(_master.get('master')?.vehicleIcons);

  // manufacturerId se filtered tireSizes
  static List<Map<String, dynamic>> getTireSizesByManufacturer(
      int manufacturerId,
      ) {
    return getTireSizes()
        .where((s) => s['tireManufacturerId'] == manufacturerId)
        .toList();
  }

  // ════════════════════════════════════════════════════════════
  //  VEHICLES
  // ════════════════════════════════════════════════════════════

  static Future<void> saveVehicles(List<Map<String, dynamic>> list) async {
    final box = Hive.box<VehicleHiveModel>(_vehicleBox);

    final serverIds = list
        .map((e) => e['vehicleId'])
        .where((id) => id != null)
        .toSet();

    final pendingVehicles = box.toMap().entries.where((e) {
      final v = e.value;
      if (v.isPendingSync != true) return false;
      if (serverIds.contains(v.vehicleId)) return false;
      return true;
    }).toList();

    final Map<int, Map<String, dynamic>> latestUpdatePayloads = {};
    try {
      final allOps = getAllPendingOps();
      for (final op in allOps) {
        if (op.isSynced) continue;
        if (op.opType != 'updateVehicle') continue;
        final vId = op.payload['vehicleId'];
        if (vId == null) continue;
        final id = vId is int ? vId : int.tryParse(vId.toString());
        if (id == null) continue;
        // Latest op win kare (ops list mein chronological order assumed)
        latestUpdatePayloads[id] = Map<String, dynamic>.from(
          op.payload.map((k, v) => MapEntry(k.toString(), v)),
        );
      }
    } catch (_) {}

    await box.clear();

    final items = list.map((e) => VehicleHiveModel.fromMap(e)).toList();
    await box.addAll(items);

    for (final entry in pendingVehicles) {
      var pending = entry.value;
      final alreadyExists = box.values.any(
            (v) => v.vehicleId == pending.vehicleId,
      );
      if (!alreadyExists) {

        final updatePayload = latestUpdatePayloads[pending.vehicleId];
        if (updatePayload != null) {
          final merged = pending.toMap()..addAll(updatePayload);
          merged['isPendingSync'] = true;
          try {
            pending = VehicleHiveModel.fromMap(
              merged.map((k, v) => MapEntry(k.toString(), v)),
            );
          } catch (_) {}
        }
        await box.put(entry.key, pending);
        AppLogger.d('📦 Restored pending vehicle: vehicleId=${pending.vehicleId}');
      }
    }
  }
  static List<VehicleHiveModel> getVehicles({
    int? parentAccountId,
    int? locationId,
  }) {
    return _vehicles.values.where((v) {
      if (parentAccountId != null && v.parentAccountId != parentAccountId) {
        return false;
      }
      if (locationId != null && locationId != 0 && v.locationId != locationId) {
        return false;
      }
      return true;
    }).toList();
  }

  static VehicleHiveModel? getVehicleById(int vehicleId) {
    try {
      return _vehicles.values.firstWhere((e) => e.vehicleId == vehicleId);
    } catch (_) {
      return null;
    }
  }

  static int vehicleCount({int? parentAccountId}) {
    if (parentAccountId == null) return _vehicles.length;
    return _vehicles.values
        .where((v) => v.parentAccountId == parentAccountId)
        .length;
  }

  static Future<String> saveOfflineVehicle(Map<String, dynamic> data) async {
    final tempId = -DateTime.now().millisecondsSinceEpoch;
    data['vehicleId'] = tempId;
    data['isPendingSync'] = true;
    final v = VehicleHiveModel.fromMap(data);
    await _vehicles.put(tempId.toString(), v);
    AppLogger.d('📦 Offline vehicle saved: tempId=$tempId');
    return tempId.toString();
  }

  static Future<void> deleteVehicle(int vehicleId) async {
    await _vehicles.delete(vehicleId.toString());
  }

  static Future<void> replaceVehicleTempId({
    required int tempId,
    required int realId,
  }) async {
    final existing = _vehicles.get(tempId.toString());
    if (existing == null) return;


    final updatedMap = <String, dynamic>{
      'vehicleId': realId,
      'vehicleNumber': existing.vehicleNumber,
      'typeName': existing.typeName,
      'manufacturerName': existing.manufacturerName,
      'tireSizeName': existing.tireSizeName,
      'tireSize': existing.tireSizeName,
      'axleConfig': existing.axleConfig,
      'axleConfigId': existing.axleConfigId,
      'trackingMethod': existing.trackingMethod,
      'mileageType': existing.mileageType,
      'currentHours': existing.currentHours,
      'currentMiles': existing.currentMiles,
      'tireCount': existing.tireCount,
      'parentAccountId': existing.parentAccountId,
      'locationId': existing.locationId,
      'isPendingSync': false,
      'savedAt': DateTime.now().toIso8601String(),


    };
    final updated = VehicleHiveModel.fromMap({
      ...updatedMap,
      'isPendingSync': false,  // ✅ Explicitly false
    });
    await _vehicles.delete(tempId.toString());
    await _vehicles.put(realId.toString(), updated);

    await _vehicles.delete(tempId.toString());
    await _vehicles.put(realId.toString(), updated);
    AppLogger.d('🔄 VehicleBox: tempId=$tempId replaced with realId=$realId');


    final oldCacheKey = 'insp_$tempId';
    final newCacheKey = 'insp_$realId';
    final cachedJson = _inspCache.get(oldCacheKey);
    if (cachedJson != null) {
      try {
        final decoded = jsonDecode(cachedJson) as Map<String, dynamic>;
        final model = decoded['model'] as Map<String, dynamic>?;
        if (model != null) {
          model['vehicleId'] = realId;
          decoded['model'] = model;
        }
        await _inspCache.put(newCacheKey, jsonEncode(decoded));
        await _inspCache.delete(oldCacheKey);
        AppLogger.d('🔄 InspectionCache migrated: $oldCacheKey → $newCacheKey');
      } catch (e) {
        await _inspCache.put(newCacheKey, cachedJson);
        await _inspCache.delete(oldCacheKey);
        AppLogger.d('🔄 InspectionCache migrated (raw): $oldCacheKey → $newCacheKey');
      }
    }
  }

  static Future<void> replaceTyreTempId({
    required int tempId,
    required int realId,
  }) async {
    final existing = _tyres.get(tempId.toString());
    if (existing == null) return;

    final updatedMap = <String, dynamic>{
      'tireId': realId,
      'serialNumber': existing.serialNumber,
      'manufacturerId': existing.manufacturerId,
      'manufacturerName': existing.manufacturerName,
      'tireSizeId': existing.tireSizeId,
      'tireSizeName': existing.tireSizeName,
      'tireTypeId': existing.tireTypeId,
      'tireTypeName': existing.tireTypeName,
      'dispositionId': existing.dispositionId,
      'dispositionName': existing.dispositionName,
      'tireStatusId': existing.tireStatusId,
      'tireStatusName': existing.tireStatusName,
      'vehicleId': existing.vehicleId,
      'wheelPosition': existing.wheelPosition,
      'parentAccountId': existing.parentAccountId,
      'locationId': existing.locationId,
      'outsideTread': existing.outsideTread,
      'insideTread': existing.insideTread,
      'originalTread': existing.originalTread,
      'removeAt': existing.removeAt,
      'currentHours': existing.currentHours,
      'currentMiles': existing.currentMiles,
      'purchaseCost': existing.purchaseCost,
      'starRatingId': existing.starRatingId,
      'mileageType': existing.mileageType,
      'isPendingSync': false,
      'savedAt': DateTime.now().toIso8601String(),
    };

    final updated = TyreHiveModel.fromMap(updatedMap);
    await _tyres.delete(tempId.toString());
    await _tyres.put(realId.toString(), updated);
    AppLogger.d('🔄 TyreBox: tempId=$tempId replaced with realId=$realId');


    final prefix = 'insp_';
    final keysToUpdate = _inspCache.keys
        .where((k) => k.toString().startsWith(prefix))
        .toList();

    for (final key in keysToUpdate) {
      final cachedJson = _inspCache.get(key.toString());
      if (cachedJson == null) continue;
      try {
        final decoded = jsonDecode(cachedJson) as Map<String, dynamic>;
        final model = decoded['model'] as Map<String, dynamic>?;
        if (model == null) continue;
        final installedTires = model['installedTires'] as List<dynamic>?;
        if (installedTires == null) continue;

        bool changed = false;
        for (int i = 0; i < installedTires.length; i++) {
          final t = installedTires[i];
          if (t is Map && t['tireId']?.toString() == tempId.toString()) {
            final updated = Map<String, dynamic>.from(t);
            updated['tireId'] = realId;
            installedTires[i] = updated;
            changed = true;
          }
        }

        if (changed) {
          model['installedTires'] = installedTires;
          decoded['model'] = model;
          await _inspCache.put(key.toString(), jsonEncode(decoded));
          AppLogger.d(
            '🔄 InspectionCache tireId updated: tempId=$tempId → realId=$realId in $key',
          );
        }
      } catch (e) {
        AppLogger.d('⚠️ InspectionCache tireId update error for $key: $e');
      }
    }

    final oldTireKey = 'tire_$tempId';
    final newTireKey = 'tire_$realId';
    final tireCached = _inspCache.get(oldTireKey);
    if (tireCached != null) {
      await _inspCache.put(newTireKey, tireCached);
      await _inspCache.delete(oldTireKey);
      AppLogger.d('🔄 TireDetailCache migrated: $oldTireKey → $newTireKey');
    }
  }

  static Future<void> updateTyreVehicleId({
    required int tireId,
    required int vehicleId,
  }) async {
    TyreHiveModel? t;
    try {
      t = _tyres.values.firstWhere((e) => e.tireId == tireId);
    } catch (_) {
      return;
    }
    t.vehicleId = vehicleId;
    await t.save();
    AppLogger.d(
      '🔄 TyreBox vehicleId updated: tireId=$tireId → vehicleId=$vehicleId',
    );
  }

  static Future<void> clearVehicles() async => await _vehicles.clear();

  static Future<void> updateVehicleTireCount(int vehicleId, int delta) async {
    VehicleHiveModel? v;
    try {
      v = _vehicles.values.firstWhere((e) => e.vehicleId == vehicleId);
    } catch (_) {
      AppLogger.d(
        '⚠️ updateVehicleTireCount: vehicleId=$vehicleId not found in Hive',
      );
      return;
    }
    final newCount = (v.tireCount + delta).clamp(0, 999);
    v.tireCount = newCount;
    await v.save();
    AppLogger.d('🔄 VehicleBox tireCount updated: vehicleId=$vehicleId → $newCount');
  }

  static Future<void> updateVehicleHours(
      int vehicleId,
      double hours,
      double miles, {
        String? lastRecordedDate,
      }) async {
    VehicleHiveModel? v;
    try {
      v = _vehicles.values.firstWhere((e) => e.vehicleId == vehicleId);
    } catch (_) {
      AppLogger.d(
        '⚠️ updateVehicleHours: vehicle not found in Hive for id=$vehicleId',
      );
      return;
    }
    if (hours > 0) v.currentHours = hours;
    if (miles > 0) v.currentMiles = miles;

    if (lastRecordedDate != null && lastRecordedDate.isNotEmpty) {
      v.lastRecordedDate = lastRecordedDate;
    }

    v.savedAt = DateTime.now().toIso8601String();
    await v.save();
    AppLogger.d(
      '🔄 VehicleBox hours updated: vehicleId=$vehicleId → hours=$hours, miles=$miles, date=$lastRecordedDate',
    );
  }

  static String _mileageTypeToStr(int trackingMethod) {
    switch (trackingMethod) {
      case 1: return 'Hours';
      case 2: return 'Distance';
      case 3: return 'Both';
      default: return 'Hours';
    }
  }


  static Future<void> addTireToInspectionCache(
      String vehicleId,
      Map<String, dynamic> tirePayload,
      ) async {
    final cached = getInspectionCache(vehicleId);
    Map<String, dynamic> jsonData;
    if (cached != null) {
      try {
        jsonData = jsonDecode(cached) as Map<String, dynamic>;
      } catch (_) {
        return;
      }
    } else {

      final vIdInt = int.tryParse(vehicleId);
      if (vIdInt == null) return;
      final h = getVehicleById(vIdInt);
      if (h == null) return;

      jsonData = {
        'didError': false,
        'message': 'Offline vehicle',
        'model': {
          'vehicleId': vIdInt,
          'vehicleNumber': h.vehicleNumber,
          'vehicleType': h.typeName ?? '',
          'vehicleModel': h.modelName ?? '',
          'axleConfig': h.axleConfig ?? '22',
          'vehicleManufacturer': h.manufacturerName ?? '',
          'tireSize': h.tireSizeName ?? '',
          'tireSizeId': h.tireSizeId ?? 0,
          'lastRecordedHours': h.currentHours,
          'lastRecordedMiles': h.currentMiles,
          'comments': h.severityComments ?? '',
          'vehicleMileageType': _mileageTypeToStr(h.trackingMethod ?? 1),
          'installedTires': <dynamic>[],
        },
      };
    }

    final model = jsonData['model'] as Map<String, dynamic>?;
    if (model == null) return;

    final List<dynamic> existingTires =
        (model['installedTires'] as List<dynamic>?) ?? [];

    final wheelPos = tirePayload['wheelPosition']?.toString() ?? '';
    existingTires.removeWhere((t) {
      final pos = (t is Map) ? t['wheelPosition']?.toString() ?? '' : '';
      return pos == wheelPos;
    });

    final newTire = <String, dynamic>{
      'tireId': tirePayload['tireId'],
      'tireSerialNo': tirePayload['tireSerialNo'],
      'wheelPosition': tirePayload['wheelPosition'],
      'outsideTread': tirePayload['outsideTread'] ?? 0.0,
      'middleTread': tirePayload['middleTread'] ?? 0.0,
      'insideTread': tirePayload['insideTread'] ?? 0.0,
      'currentTreadDepth': tirePayload['currentTreadDepth'] ?? 0.0,
      'currentPressure': tirePayload['currentPressure'] ?? 0.0,
      'currentHours': tirePayload['currentHours'] ?? 0.0,
      'currentMiles': tirePayload['currentMiles'] ?? 0.0,
      'dispositionId': tirePayload['dispositionId'] ?? 0,
      'percentageWorn': tirePayload['percentageWorn'] ?? 0.0,
      'brandNo': tirePayload['brandNo'] ?? '',
      'casingConditionId': tirePayload['casingConditionId'] ?? 0,
      'wearConditionId': tirePayload['wearConditionId'] ?? 0,
      'comments': tirePayload['comments'] ?? '',
      'inspectionDate':
      tirePayload['inspectionDate'] ?? DateTime.now().toIso8601String(),
    };
    existingTires.add(newTire);

    model['installedTires'] = existingTires;
    jsonData['model'] = model;

    await saveInspectionCache(vehicleId, jsonEncode(jsonData));
    AppLogger.d('🔄 InspectionCache updated: vehicleId=$vehicleId, wheel=$wheelPos');
  }

  static Future<void> updateTireInInspectionCache(
      String vehicleId,
      Map<String, dynamic> tirePayload,
      ) async {
    final cached = getInspectionCache(vehicleId);
    if (cached == null) return;
    Map<String, dynamic> jsonData;
    try {
      jsonData = jsonDecode(cached) as Map<String, dynamic>;
    } catch (_) {
      return;
    }

    final model = jsonData['model'] as Map<String, dynamic>?;
    if (model == null) return;

    final List<dynamic> existingTires =
        (model['installedTires'] as List<dynamic>?) ?? [];
    final tireId = tirePayload['tireId'];
    final wheelPos = tirePayload['wheelPosition']?.toString() ?? '';

    for (int i = 0; i < existingTires.length; i++) {
      final t = existingTires[i];
      if (t is Map &&
          (t['tireId'] == tireId ||
              t['wheelPosition']?.toString() == wheelPos)) {
        final updated = Map<String, dynamic>.from(t);
        if (tirePayload['tireSerialNo'] != null) {
          updated['tireSerialNo'] = tirePayload['tireSerialNo'];
        }
        if (tirePayload['serialNumber'] != null) {
          updated['tireSerialNo'] = tirePayload['serialNumber'];
        }
        if (tirePayload['sizeName'] != null) {
          updated['sizeName'] = tirePayload['sizeName'];
        }
        if (tirePayload['typeName'] != null) {
          updated['typeName'] = tirePayload['typeName'];
        }
        if (tirePayload['manufacturerName'] != null) {
          updated['manufacturerName'] = tirePayload['manufacturerName'];
        }
        if (tirePayload['brandNo'] != null) {
          updated['brandNo'] = tirePayload['brandNo'];
        }
        if (tirePayload['dispositionId'] != null) {
          updated['dispositionId'] = tirePayload['dispositionId'];
        }
        if (tirePayload['dispositionName'] != null) {
          updated['dispositionName'] = tirePayload['dispositionName'];
        }
        if (tirePayload['sizeId'] != null) {
          updated['sizeId'] = tirePayload['sizeId'];
        }
        if (tirePayload['typeId'] != null) {
          updated['typeId'] = tirePayload['typeId'];
        }
        if (tirePayload['manufacturerId'] != null) {
          updated['manufacturerId'] = tirePayload['manufacturerId'];
        }
        if (tirePayload['originalTread'] != null) {
          updated['originalTread'] = tirePayload['originalTread'];
        }
        if (tirePayload['removeAt'] != null) {
          updated['removeAt'] = tirePayload['removeAt'];
        }
        if (tirePayload['outsideTread'] != null) {
          updated['outsideTread'] = tirePayload['outsideTread'];
        }
        if (tirePayload['middleTread'] != null) {
          updated['middleTread'] = tirePayload['middleTread'];
        }
        if (tirePayload['insideTread'] != null) {
          updated['insideTread'] = tirePayload['insideTread'];
        }
        if (tirePayload['currentTreadDepth'] != null) {
          updated['currentTreadDepth'] = tirePayload['currentTreadDepth'];
        }
        if (tirePayload['currentPressure'] != null) {
          updated['currentPressure'] = tirePayload['currentPressure'];
        }
        if (tirePayload['currentHours'] != null) {
          updated['currentHours'] = tirePayload['currentHours'];
        }
        if (tirePayload['currentMiles'] != null) {
          updated['currentMiles'] = tirePayload['currentMiles'];
        }
        if (tirePayload['percentageWorn'] != null) {
          updated['percentageWorn'] = tirePayload['percentageWorn'];
        }
        if (tirePayload['casingConditionId'] != null) {
          updated['casingConditionId'] = tirePayload['casingConditionId'];
        }
        if (tirePayload['wearConditionId'] != null) {
          updated['wearConditionId'] = tirePayload['wearConditionId'];
        }
        if (tirePayload['comments'] != null) {
          updated['comments'] = tirePayload['comments'];
        }
        updated['inspectionDate'] =
            tirePayload['inspectionDate'] ?? DateTime.now().toIso8601String();
        existingTires[i] = updated;
        break;
      }
    }

    model['installedTires'] = existingTires;
    jsonData['model'] = model;
    await saveInspectionCache(vehicleId, jsonEncode(jsonData));
    AppLogger.d(
      '🔄 InspectionCache tireData updated: vehicleId=$vehicleId, tireId=$tireId',
    );
  }

  static Future<void> patchTireInAllInspectionCaches(
      int tireId, Map<String, dynamic> payload) async {
    try {
      final allKeys = listInspectionCacheKeys();
      for (final vehicleIdKey in allKeys) {
        final cached = getInspectionCache(vehicleIdKey);
        if (cached == null) continue;

        Map<String, dynamic> jsonData;
        try {
          jsonData = jsonDecode(cached) as Map<String, dynamic>;
        } catch (_) {
          continue;
        }

        final model = jsonData['model'] as Map<String, dynamic>?;
        if (model == null) continue;

        final List<dynamic> tires =
            (model['installedTires'] as List<dynamic>?) ?? [];
        bool changed = false;

        for (int i = 0; i < tires.length; i++) {
          final t = tires[i];
          if (t is! Map) continue;
          final tIdInCache = t['tireId'];
          if (tIdInCache == null) continue;
          final tIdInt = tIdInCache is int
              ? tIdInCache
              : (int.tryParse(tIdInCache.toString()) ?? 0);
          if (tIdInt != tireId) continue;

          final updated = Map<String, dynamic>.from(t);
          if (payload['tireSerialNo'] != null) {
            updated['tireSerialNo'] = payload['tireSerialNo'];
          }
          if (payload['serialNumber'] != null) {
            updated['tireSerialNo'] = payload['serialNumber'];
          }
          if (payload['sizeName'] != null) {
            updated['sizeName'] = payload['sizeName'];
          }
          if (payload['typeName'] != null) {
            updated['typeName'] = payload['typeName'];
          }
          if (payload['manufacturerName'] != null) {
            updated['manufacturerName'] = payload['manufacturerName'];
          }
          if (payload['brandNo'] != null) {
            updated['brandNo'] = payload['brandNo'];
          }
          if (payload['dispositionId'] != null) {
            updated['dispositionId'] = payload['dispositionId'];
          }
          if (payload['dispositionName'] != null) {
            updated['dispositionName'] = payload['dispositionName'];
          }
          if (payload['sizeId'] != null) updated['sizeId'] = payload['sizeId'];
          if (payload['typeId'] != null) updated['typeId'] = payload['typeId'];
          if (payload['manufacturerId'] != null) {
            updated['manufacturerId'] = payload['manufacturerId'];
          }
          if (payload['originalTread'] != null) {
            updated['originalTread'] = payload['originalTread'];
          }
          if (payload['removeAt'] != null) {
            updated['removeAt'] = payload['removeAt'];
          }
          // Measurement fields
          if (payload['outsideTread'] != null) {
            updated['outsideTread'] = payload['outsideTread'];
          }
          if (payload['middleTread'] != null) {
            updated['middleTread'] = payload['middleTread'];
          }
          if (payload['insideTread'] != null) {
            updated['insideTread'] = payload['insideTread'];
          }
          if (payload['currentTreadDepth'] != null) {
            updated['currentTreadDepth'] = payload['currentTreadDepth'];
          }
          if (payload['currentPressure'] != null) {
            updated['currentPressure'] = payload['currentPressure'];
          }

          if (payload['currentHours'] != null) {
            updated['currentHours'] = payload['currentHours'];
          }
          if (payload['currentMiles'] != null) {
            updated['currentMiles'] = payload['currentMiles'];
          }

          tires[i] = updated;
          changed = true;
          AppLogger.d(
            '🔄 patchTireInAllInspectionCaches: vehicleId=$vehicleIdKey tireId=$tireId patched',
          );
          break;
        }

        if (changed) {
          model['installedTires'] = tires;
          jsonData['model'] = model;
          await saveInspectionCache(vehicleIdKey, jsonEncode(jsonData));
        }
      }
    } catch (e) {
      AppLogger.d('⚠️ patchTireInAllInspectionCaches error: $e');
    }
  }

  //  TYRES
  static String _dispositionIdToName(int id) {
    switch (id) {
      case 1: return 'Scrap';
      case 2: return 'Repair';
      case 3: return 'Retread';
      case 4: return 'On Hold';
      case 7: return 'Installed';
      case 8: return 'Inventory';
      default: return 'Inventory';
    }
  }

  static Future<void> saveTyres(List<Map<String, dynamic>> list) async {
    final box = Hive.box<TyreHiveModel>(_tyreBox);

    // ✅ FIX Bug-A: isPendingSync=true (offline-created) tires preserve karo —
    // saveTyres box.clear() karta hai jisse sync-pending tires delete ho jaate hain.
    final pendingTires = box.values
        .where((t) => t.isPendingSync == true)
        .toList();

    // ✅ FIX Bug-B: Offline remove kiye gaye tires ki updated disposition preserve karo.
    // Jab user offline me tire remove karta hai → Hive me disposition update hoti hai
    // (e.g. Scrap/Repair) lekin isPendingSync=false rehta hai.
    // saveTyres API data se overwrite karta hai → offline-removed tires wapas
    // "Installed" ban jaate hain aur Remove Reason me nahi dikhte.
    // Fix: pendingOps me 'removeTyre' wale tireIds ki Hive entry preserve karo.
    final pendingRemoveTireIds = <int>{};
    try {
      for (final op in getAllPendingOps()) {
        if (op.opType == 'removeTyre' || op.opType == 'rotateTireRemove') {
          try {
            final payload = op.payload is Map
                ? op.payload as Map<String, dynamic>
                : (jsonDecode(op.payload.toString()) as dynamic);
            final raw = payload is List ? payload.first : payload;
            final tId = raw['tireId'];
            if (tId != null) {
              pendingRemoveTireIds.add(
                tId is int ? tId : (int.tryParse(tId.toString()) ?? 0),
              );
            }
          } catch (_) {}
        }
      }
    } catch (_) {}

    // tires whose offline-remove is pending — snapshot before clear
    final removePendingTires = pendingRemoveTireIds.isEmpty
        ? <TyreHiveModel>[]
        : box.values
        .where((t) =>
    t.tireId != null &&
        pendingRemoveTireIds.contains(t.tireId))
        .toList();

    await box.clear();

    // ✅ FIX Bug-Remove-Sync: Expire old entries, then filter API list.
    // Server propagation delay ki wajah se API response mein recently-removed
    // tires abhi bhi "Installed" dikh rahe hote hain. Inhe Hive mein overwrite
    // hone se rokne ke liye, API list se filter karo. Removed Hive entry
    // removePendingTires ya _recentlyRemovedTireIds loop mein restore hogi.
    _evictExpiredRemovedTires();
    final filteredList = _recentlyRemovedTireIds.isEmpty
        ? list
        : list.where((e) {
      final rawId = e['tireId'];
      if (rawId == null) return true;
      final tId = rawId is int ? rawId : (int.tryParse(rawId.toString()) ?? 0);
      if (_recentlyRemovedTireIds.containsKey(tId)) {
        AppLogger.d(
          '🚫 saveTyres: skipping API entry for recently-removed tireId=$tId (server still shows Installed)',
        );
        return false;
      }
      return true;
    }).toList();

    final items = filteredList.map((e) => TyreHiveModel.fromMap(e)).toList();
    await box.addAll(items);

    final savedIds = items.map((t) => t.tireId).toSet();

    // Restore offline-created tires (avoid duplicates by tireId)
    for (final pt in pendingTires) {
      if (pt.tireId != null && !savedIds.contains(pt.tireId)) {
        await box.put(pt.tireId.toString(), pt);
      }
    }

    // Restore offline-removed tires — overwrite the server's stale "Installed" entry
    // so the correct removal disposition (Scrap/Repair/etc) is visible in AllTyre tabs.
    for (final rt in removePendingTires) {
      if (rt.tireId != null) {
        await box.put(rt.tireId.toString(), rt);
        AppLogger.d(
          '🔄 saveTyres: offline-removed tireId=${rt.tireId} disposition preserved (${rt.dispositionName})',
        );
      }
    }

    // ✅ FIX Bug-4: Pending updateTyre ops ko API fresh data ke upar re-apply karo.
    // Jab user offline mein tyre edit karta hai (e.g. serialNo 0123 → 0123A),
    // saveTyres() API ka original data overwrite kar deta tha — rename revert ho jaata tha.
    // Fix: unsynced updateTyre ops ke payloads ko fresh Hive entry par patch karo.
    try {
      for (final op in getPendingOperations()) {
        if (op.opType != 'updateTyre') continue;
        final payload = Map<String, dynamic>.from(op.payload);
        final rawId = payload['tireId'];
        if (rawId == null) continue;
        final tId = rawId is int ? rawId : (int.tryParse(rawId.toString()) ?? 0);
        if (tId <= 0) continue;
        final existing = _tyres.values.where((t) => t.tireId == tId).toList();
        if (existing.isEmpty) continue;
        final t = existing.first;
        // Re-apply only the fields that were changed — same logic as updateTyreInBox
        if (payload['tireSerialNo'] != null) t.serialNumber = payload['tireSerialNo'].toString();
        if (payload['serialNumber'] != null) t.serialNumber = payload['serialNumber'].toString();
        if (payload['dispositionId'] != null) {
          t.dispositionId = _toIntSafe(payload['dispositionId']);
        }
        if (payload['tireStatusId'] != null) {
          t.tireStatusId = _toIntSafe(payload['tireStatusId']);
        }
        if (payload['manufacturerId'] != null) {
          t.manufacturerId = _toIntSafe(payload['manufacturerId']);
        }
        if (payload['sizeId'] != null) t.tireSizeId = _toIntSafe(payload['sizeId']);
        if (payload['typeId'] != null) t.tireTypeId = _toIntSafe(payload['typeId']);
        if (payload['outsideTread'] != null) {
          t.outsideTread = _toDoubleSafe(payload['outsideTread']);
        }
        if (payload['insideTread'] != null) {
          t.insideTread = _toDoubleSafe(payload['insideTread']);
        }
        if (payload['middleTread'] != null) {
          t.middleTread = _toDoubleSafe(payload['middleTread']);
        }
        if (payload['originalTread'] != null) {
          t.originalTread = _toDoubleSafe(payload['originalTread']);
        }
        if (payload['removeAt'] != null) {
          t.removeAt = _toDoubleSafe(payload['removeAt']);
        }
        if (payload['purchasedTread'] != null) {
          t.purchasedTread = _toDoubleSafe(payload['purchasedTread']);
        }
        await t.save();
        AppLogger.d('🔄 saveTyres: pending updateTyre re-applied for tireId=$tId (serialNo=${t.serialNumber})');
      }
    } catch (e) {
      AppLogger.d('⚠️ saveTyres: updateTyre re-apply error: $e');
    }
  }

  static List<TyreHiveModel> getAllTyres({int? parentAccountId}) {
    return _tyres.values.where((t) {
      if (parentAccountId != null && t.parentAccountId != parentAccountId) {
        return false;
      }
      return true;
    }).toList();
  }

  static List<TyreHiveModel> getInventoryTyres({
    int? parentAccountId,
    int? locationId,
  }) {
    return _tyres.values.where((t) {
      if (parentAccountId != null && t.parentAccountId != parentAccountId) {
        return false;
      }
      if (locationId != null && locationId != 0 && t.locationId != locationId) {
        return false;
      }

      final dispId = t.dispositionId ?? 0;

      if (dispId == 7) return false;

      if (t.vehicleId != null && t.vehicleId! > 0) return false;

      if (dispId != 8 && dispId != 0) return false;

      return true;
    }).toList();
  }
  static List<TyreHiveModel> getTyresByVehicle(int vehicleId) =>
      _tyres.values.where((t) => t.vehicleId == vehicleId).toList();

  static TyreHiveModel? getTyreById(int tireId) {
    try {
      return _tyres.values.firstWhere((e) => e.tireId == tireId);
    } catch (_) {
      return null;
    }
  }

  static int tyreCount({int? parentAccountId}) {
    if (parentAccountId == null) return _tyres.length;
    return _tyres.values
        .where((t) => t.parentAccountId == parentAccountId)
        .length;
  }

  static Future<String> saveOfflineTyre(Map<String, dynamic> data) async {
    final tempId = -DateTime.now().millisecondsSinceEpoch;
    data['tireId'] = tempId;
    data['isPendingSync'] = true;
    final t = TyreHiveModel.fromMap(data);
    await _tyres.put(tempId.toString(), t);
    AppLogger.d('📦 Offline tyre saved: tempId=$tempId');
    return tempId.toString();
  }

  static Future<void> updateTyreDisposition({
    required int tireId,
    required int dispositionId,
    required String dispositionName,
    String? wheelPosition,
    int? vehicleId,
    double? outsideTread,
    double? middleTread,
    double? insideTread,
    double? currentTreadDepth,
    double? currentPressure,
    double? currentHours,
    double? currentMiles,
    int? wearConditionId,
    int? casingConditionId,
    String? comments,
  }) async {
    TyreHiveModel? t;
    try {
      t = _tyres.values.firstWhere((e) => e.tireId == tireId);
    } catch (_) {
      return;
    }
    t.dispositionId = dispositionId;
    t.dispositionName = dispositionName.isNotEmpty
        ? dispositionName
        : _dispositionIdToName(dispositionId);
    t.tireStatusName = t.dispositionName;
    if (wheelPosition != null) t.wheelPosition = wheelPosition.isEmpty ? null : wheelPosition;
    if (vehicleId != null) t.vehicleId = (vehicleId == 0) ? null : vehicleId;

    if (outsideTread != null && outsideTread > 0) t.outsideTread = outsideTread;
    if (middleTread != null && middleTread > 0) t.middleTread = middleTread;
    if (insideTread != null && insideTread > 0) t.insideTread = insideTread;
    if (currentTreadDepth != null && currentTreadDepth > 0) t.currentTreadDepth = currentTreadDepth;
    if (currentPressure != null && currentPressure > 0) t.currentPressure = currentPressure;
    if (currentHours != null && currentHours > 0) t.currentHours = currentHours;
    if (currentMiles != null && currentMiles > 0) t.currentMiles = currentMiles;
    if (wearConditionId != null && wearConditionId > 0) t.wearConditionId = wearConditionId;
    if (casingConditionId != null && casingConditionId > 0) t.casingConditionId = casingConditionId;
    if (comments != null && comments.isNotEmpty) t.comments = comments;

    await t.save();
    AppLogger.d('🔄 Tyre disposition updated: $tireId → $dispositionName');

    await _patchTireDetailCacheDisposition(
      tireId: tireId,
      dispositionId: dispositionId,
      dispositionName: dispositionName,
      wheelPosition: wheelPosition,
      vehicleId: vehicleId,
    );
  }

  static Future<void> _patchTireDetailCacheDisposition({
    required int tireId,
    required int dispositionId,
    required String dispositionName,
    String? wheelPosition,
    int? vehicleId,
  }) async {
    try {
      final cached = getTireDetailCache(tireId);
      if (cached == null) return;

      final decoded = jsonDecode(cached) as Map<String, dynamic>;
      final model = decoded['model'] as Map<String, dynamic>?;
      if (model == null) return;

      model['dispositionId'] = dispositionId;
      model['dispositionName'] = dispositionName;
      model['tireStatusId'] = dispositionId;

      if (vehicleId == null || vehicleId == 0) {
        model['vehicleId'] = null;
        model['vehicleNumber'] = null;
        model['wheelPosition'] = null;
        model['mountStatus'] = 'Not Mounted';
        model['isMountToRim'] = false;
      } else {
        if (wheelPosition != null) model['wheelPosition'] = wheelPosition;
        model['vehicleId'] = vehicleId;
      }

      decoded['model'] = model;
      await saveTireDetailCache(tireId, jsonEncode(decoded));
      AppLogger.d(
        '🔄 TireDetailCache patched: tireId=$tireId → disposition=$dispositionName (id=$dispositionId)',
      );
    } catch (e) {
      AppLogger.d('⚠️ TireDetailCache patch error: $e');
    }
  }

  // ✅ SHARED FIX (Install-tab-stuck bug): Pehle yeh post-sync Hive update
  // sirf ManualSyncService (network_sync_servives.dart) mein hota tha.
  // Inspection-view page ke "Sync All" / single "Sync" button alag engine
  // (InspectionService) use karte hain jo sirf op.isSynced=true karta tha —
  // Hive ka tyreBox entry (vehicleId/wheelPosition/dispositionId) kabhi
  // update nahi hota tha. Isliye removed tyre online sync ho jaane ke baad
  // bhi "Install" tab mein dikhta rehta tha (Hive abhi bhi purana data
  // rakhta tha), aur dobara sync karne se bhi kuch nahi badalta tha kyunki
  // op already isSynced tha — koi bhi engine usko dobara process nahi karta.
  // Fix: ek common function jo DONO sync engines (ManualSyncService aur
  // InspectionService) call karte hain taaki Hive + AllTyreController
  // hamesha turant aur consistently update ho, chahe sync kahin se bhi ho.
  static Future<void> applyPostSyncTyreUpdate({
    required String opType,
    required Map<String, dynamic> payload,
  }) async {
    try {
      if (opType == 'removeTyre' || opType == 'rotateTireRemove') {
        final rawTireId = payload['tireId'];
        if (rawTireId == null) return;
        final tIdInt = rawTireId is int
            ? rawTireId
            : (int.tryParse(rawTireId.toString()) ?? 0);
        if (tIdInt <= 0) return;

        final rawDispId = payload['dispositionId'] ?? 8;
        final dispId = rawDispId is int
            ? rawDispId
            : (int.tryParse(rawDispId.toString()) ?? 8);
        final dispName = (payload['dispositionName']?.toString().isNotEmpty ?? false)
            ? payload['dispositionName'].toString()
            : _dispositionIdToName(dispId);

        // Server propagation delay protect karo — saveTyres() ka stale
        // "Installed" overwrite kuch der ke liye ignore hoga.
        markTireAsRecentlyRemoved(tIdInt);

        await updateTyreDisposition(
          tireId: tIdInt,
          dispositionId: dispId,
          dispositionName: dispName,
          vehicleId: 0,
          wheelPosition: '',
        );
        AppLogger.d(
            '✅ applyPostSyncTyreUpdate[removeTyre]: Hive updated tireId=$tIdInt → $dispName (vehicleId cleared)');
      } else if (opType == 'installTyre' || opType == 'rotateTireInstall') {
        final rawTireId = payload['tireId'];
        final rawVehicleId = payload['vehicleId'];
        if (rawTireId == null) return;
        final tIdInt = rawTireId is int
            ? rawTireId
            : (int.tryParse(rawTireId.toString()) ?? 0);
        if (tIdInt <= 0) return;
        final vIdInt = rawVehicleId is int
            ? rawVehicleId
            : (int.tryParse(rawVehicleId?.toString() ?? '0') ?? 0);
        final wheelPos = payload['wheelPosition']?.toString() ?? '';

        await updateTyreDisposition(
          tireId: tIdInt,
          dispositionId: 7, // Installed
          dispositionName: 'Installed',
          vehicleId: vIdInt,
          wheelPosition: wheelPos,
        );
        AppLogger.d(
            '✅ applyPostSyncTyreUpdate[installTyre]: Hive updated tireId=$tIdInt → Installed (vehicleId=$vIdInt pos=$wheelPos)');
      } else {
        return;
      }

      // AllTyreController in-memory list bhi update karo (agar screen open hai)
      // taaki user ko app restart/refresh kiye bina turant sahi tab dikhe.
      _notifyPostSyncTyreListeners();
    } catch (e) {
      AppLogger.d('⚠️ applyPostSyncTyreUpdate error: $e');
    }
  }

  static void _notifyPostSyncTyreListeners() {
    for (final cb in List<void Function()>.from(_postSyncTyreListeners)) {
      try {
        cb();
      } catch (_) {}
    }
  }

  /// Public wrapper — dusre sync engines (jaise ManualSyncService) jo apna
  /// khud ka Hive update already kar chuke hain, sirf listeners ko notify
  /// karne ke liye yeh call kar sakte hain (duplicate Hive write nahi hoga).
  static void notifyPostSyncTyreListenersExternal() {
    _notifyPostSyncTyreListeners();
  }

  /// Sync engines is list mein apna refresh callback register karte hain
  /// (e.g. AllTyreController.reapplyFilters) taaki offline_hive_service.dart
  /// ko seedhe AllTyreController import na karna pade (no circular import).
  static final List<void Function()> _postSyncTyreListeners = [];

  static void registerPostSyncTyreListener(void Function() callback) {
    if (!_postSyncTyreListeners.contains(callback)) {
      _postSyncTyreListeners.add(callback);
    }
  }

  static void unregisterPostSyncTyreListener(void Function() callback) {
    _postSyncTyreListeners.remove(callback);
  }

  static Future<void> updateTyreInBox(
      int tireId,
      Map<String, dynamic> payload,
      ) async {
    TyreHiveModel? t;
    try {
      t = _tyres.values.firstWhere((e) => e.tireId == tireId);
    } catch (_) {
      return;
    }

    if (payload['tireSerialNo'] != null) {
      t.serialNumber = payload['tireSerialNo'].toString();
    }
    if (payload['serialNumber'] != null) {
      t.serialNumber = payload['serialNumber'].toString();
    }
    if (payload['manufacturerId'] != null) {
      t.manufacturerId = _toIntSafe(payload['manufacturerId']);
    }
    if (payload['sizeId'] != null) t.tireSizeId = _toIntSafe(payload['sizeId']);
    if (payload['typeId'] != null) t.tireTypeId = _toIntSafe(payload['typeId']);
    if (payload['dispositionId'] != null) {
      t.dispositionId = _toIntSafe(payload['dispositionId']);
    }
    if (payload['tireStatusId'] != null) {
      t.tireStatusId = _toIntSafe(payload['tireStatusId']);
    }
    if (payload['tireStatusName'] != null && payload['tireStatusName'].toString().isNotEmpty) {
      t.tireStatusName = payload['tireStatusName'].toString();
    }
    if (payload['mileageType'] != null) {
      t.mileageType = payload['mileageType'].toString();
    }
    if (payload['starRatingId'] != null) {
      t.starRatingId = _toIntSafe(payload['starRatingId']);
    }
    if (payload['outsideTread'] != null) {
      t.outsideTread = _toDoubleSafe(payload['outsideTread']);
    }
    if (payload['insideTread'] != null) {
      t.insideTread = _toDoubleSafe(payload['insideTread']);
    }
    if (payload['currentPressure'] != null) {
      t.currentPressure = _toDoubleSafe(payload['currentPressure']);
    }
    if (payload['wearConditionId'] != null) {
      t.wearConditionId = _toIntSafe(payload['wearConditionId']);
    }
    if (payload['casingConditionId'] != null) {
      t.casingConditionId = _toIntSafe(payload['casingConditionId']);
    }
    if (payload['originalTread'] != null) {
      t.originalTread = _toDoubleSafe(payload['originalTread']);
    }
    if (payload['removeAt'] != null) {
      t.removeAt = _toDoubleSafe(payload['removeAt']);
    }
    if (payload['purchasedTread'] != null) {
      t.purchasedTread = _toDoubleSafe(payload['purchasedTread']);
    }
    if (payload['currentHours'] != null) {
      t.currentHours = _toDoubleSafe(payload['currentHours']);
    }
    if (payload['currentMiles'] != null) {
      t.currentMiles = _toDoubleSafe(payload['currentMiles']);
    }
    if (payload['purchaseCost'] != null) {
      t.purchaseCost = _toDoubleSafe(payload['purchaseCost']);
    }
    if (payload['casingValue'] != null) {
      t.casingValue = _toDoubleSafe(payload['casingValue']);
    }
    if (payload['fillCost'] != null) {
      t.fillCost = _toDoubleSafe(payload['fillCost']);
    }
    if (payload['repairCost'] != null) {
      t.repairCost = _toDoubleSafe(payload['repairCost']);
    }
    if (payload['retreadCost'] != null) {
      t.retreadCost = _toDoubleSafe(payload['retreadCost']);
    }
    if (payload['warrantyAdjustment'] != null) {
      t.warrantyAdjustment = _toDoubleSafe(payload['warrantyAdjustment']);
    }
    if (payload['costAdjustment'] != null) {
      t.costAdjustment = _toDoubleSafe(payload['costAdjustment']);
    }
    if (payload['soldAmount'] != null) {
      t.soldAmount = _toDoubleSafe(payload['soldAmount']);
    }
    if (payload['netCost'] != null) {
      t.netCost = _toDoubleSafe(payload['netCost']);
    }
    if (payload['loadRatingId'] != null) {
      t.loadRatingId = _toIntSafe(payload['loadRatingId']);
    }
    if (payload['speedRatingId'] != null) {
      t.speedRatingId = _toIntSafe(payload['speedRatingId']);
    }
    if (payload['compoundId'] != null) {
      t.compoundId = _toIntSafe(payload['compoundId']);
    }
    if (payload['indCodeId'] != null) {
      t.indCodeId = _toIntSafe(payload['indCodeId']);
    }
    if (payload['fillTypeId'] != null) {
      t.fillTypeId = _toIntSafe(payload['fillTypeId']);
    }
    if (payload['lotNo'] != null) t.lotNo = payload['lotNo'].toString();
    if (payload['poNo'] != null) t.poNo = payload['poNo'].toString();
    if (payload['evaluationNo'] != null) {
      t.evaluationNo = payload['evaluationNo'].toString();
    }
    if (payload['registeredDate'] != null) {
      t.registeredDate = payload['registeredDate'].toString();
    }
    if (payload['plyId'] != null) {
      t.plyId = _toIntSafe(payload['plyId']);
    }
    if (payload['middleTread'] != null) {
      t.middleTread = _toDoubleSafe(payload['middleTread']);
    }
    if (payload['comments'] != null && payload['comments'].toString().isNotEmpty) {
      t.comments = payload['comments'].toString();
    }

    t.savedAt = DateTime.now().toIso8601String();
    await t.save();
    AppLogger.d('🔄 TyreBox updated locally: tireId=$tireId');
  }

  static int? _toIntSafe(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    return int.tryParse(v.toString());
  }

  static double? _toDoubleSafe(dynamic v) {
    if (v == null) return null;
    if (v is double) return v;
    return double.tryParse(v.toString());
  }

  static Future<void> deleteTyre(int tireId) async {
    await _tyres.delete(tireId.toString());
  }

  static Future<void> clearTyres() async => await _tyres.clear();

  //  ACCOUNTS
  static Future<void> saveAccounts(List<Map<String, dynamic>> list) async {
    final box = Hive.box<AccountHiveModel>(_accountBox);

    await box.clear();

    final items = list.map((e) => AccountHiveModel.fromMap(e)).toList();

    await box.addAll(items);
  }

  static List<AccountHiveModel> getAccounts() => _accounts.values.toList();

  static AccountHiveModel? getAccountById(int id) =>
      _accounts.get(id.toString());

  static Future<void> clearAccounts() async => await _accounts.clear();

  //  LOCATIONS
  static Future<void> saveLocations(List<Map<String, dynamic>> list) async {
    final box = Hive.box<LocationHiveModel>(_locationBox);

    await box.clear();

    final items = list.map((e) => LocationHiveModel.fromMap(e)).toList();

    await box.addAll(items);
  }

  static List<LocationHiveModel> getLocations({int? parentAccountId}) {
    if (parentAccountId == null) return _locs.values.toList();
    return _locs.values
        .where((l) => l.parentAccountId == parentAccountId)
        .toList();
  }

  static Future<void> clearLocations() async => await _locs.clear();
  //  PENDING OPERATIONS QUEUE
  static Future<String> addPendingOperation({
    required String opType,
    required Map<String, dynamic> payload,
    required String endpoint,
    String httpMethod = 'POST',
  }) async {
    // ✅ FIX (old-app-style sync): Old (Ionic) app kabhi alag-alag
    // install/remove "events" queue nahi karta tha — woh hamesha tyre ke
    // ek hi local row ko latest state ke saath update karke, sirf wahi
    // CURRENT state ek baar server pe push karta tha. Isliye install→remove
    // (ya remove→install) jaise sequences mein kabhi race/order issue
    // nahi aata tha — sirf AAKHRI action hi maayne rakhta tha.
    //
    // Naye app mein har action apna alag pending-op banata tha, jo parallel
    // sync hone par kabhi bhi wrong order mein resolve ho sakte the.
    //
    // Fix: jab bhi 'installTyre' ya 'removeTyre' queue ho, usi tireId ke
    // pehle se pending (abhi sync na hue) installTyre/removeTyre ops ko
    // hata do — sirf naya/latest action hi pending rahega. Result: ek
    // tyre ke liye hamesha sirf ek hi final-state push hoga, bilkul old
    // app jaisa.
    if (opType == 'installTyre' || opType == 'removeTyre') {
      final tireIdKey = payload['tireId']?.toString();
      if (tireIdKey != null && tireIdKey.isNotEmpty) {
        final superseded = _pending.values
            .where((op) =>
        !op.isSynced &&
            (op.opType == 'installTyre' || op.opType == 'removeTyre') &&
            op.payload['tireId']?.toString() == tireIdKey)
            .toList();
        for (final old in superseded) {
          await _pending.delete(old.key);
          AppLogger.d(
              '🔁 Superseded old ${old.opType} for tireId=$tireIdKey by new $opType (old-app style: latest state wins)');
        }
      }
    }

    final id = DateTime.now().millisecondsSinceEpoch.toString();
    final op = PendingOperationHiveModel(
      id: id,
      opType: opType,
      payload: Map<dynamic, dynamic>.from(payload),
      endpoint: endpoint,
      httpMethod: httpMethod,
      createdAt: DateTime.now().toIso8601String(),
    );
    await _pending.put(id, op);
    AppLogger.d('📋 Pending op added: $opType [$id]');
    return id;
  }

  // ✅ FIX (clone/serial sync bug): jab koi offline-created tyre
  // (negative/temp tireId, jiska 'createTyre' pending op abhi sync nahi hua)
  // edit kiya jaata hai, to nayi 'updateTyre' op queue karne ke bajaye
  // edit ko seedha pending 'createTyre' op ke payload mein merge karo.
  //
  // ❌ PURANA BEHAVIOUR (bug): createTyre op apna STALE payload (jis waqt
  // tyre create hua tha, us waqt ka serial no.) leke sync hota tha, aur
  // rename sirf ek ALAG 'updateTyre' op mein jaata tha jo baad mein resolve
  // hoti thi. Isse server pe tyre PURANE serial (e.g. "TI1") ke saath thodi
  // der ke liye ban jaata — aur agar isi window mein koi DUSRA tyre wahi
  // purana serial use kar raha ho (jaise clone karte waqt), uska createTyre
  // clash/fail ho jaata. Wo tyre kabhi server/web portal pe banta hi nahi
  // (sirf local mobile cache mein "pending" dikhta reh jaata), aur us pe
  // rotation jaisi actions bhi fail hoti (kyunki usko kabhi real tireId
  // milta hi nahi).
  //
  // ✅ FIX: edit ko create payload mein merge karo, taaki create hote hi
  // LATEST/correct data (renamed serial included) ek hi shot mein server pe
  // jaaye — koi stale intermediate state kabhi bane hi na.
  static Future<bool> mergeIntoPendingCreateTyre(
      int tempTireId, Map<String, dynamic> updates) async {
    final matches = _pending.values
        .where((op) =>
    !op.isSynced &&
        op.opType == 'createTyre' &&
        op.payload['tireId']?.toString() == tempTireId.toString())
        .toList();

    if (matches.isEmpty) return false;

    for (final op in matches) {
      final merged = Map<String, dynamic>.from(op.payload);
      updates.forEach((key, value) {
        if (key == 'tireId') return; // temp ID kabhi overwrite nahi karna
        merged[key] = value;
      });
      op.payload = Map<dynamic, dynamic>.from(merged);
      await op.save();
    }

    AppLogger.d(
        '🔁 Edit pending createTyre payload mein merge ki — tempId=$tempTireId (stale-serial race se bachne ke liye)');
    return true;
  }

  static List<PendingOperationHiveModel> getPendingOperations() =>
      _pending.values.where((op) => !op.isSynced).toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

  static List<PendingOperationHiveModel> getAllPendingOps() =>
      _pending.values.toList();

  static int pendingOperationsCount() =>
      _pending.values.where((op) => !op.isSynced).length;

  static Future<void> markOperationSynced(String id) async {
    final op = _pending.get(id);
    if (op == null) return;
    op.isSynced = true;
    op.syncedAt = DateTime.now().toIso8601String();
    op.lastError = null;
    await op.save();
    AppLogger.d('✅ Pending op synced: $id');
  }

  static Future<void> incrementRetryCount(String id, {String? error}) async {
    final op = _pending.get(id);
    if (op == null) return;
    op.retryCount++;
    op.lastError = error;
    await op.save();
  }

  static Future<void> deletePendingOperation(String id) async {
    await _pending.delete(id);
  }

  static Future<void> clearSyncedOperations() async {
    final synced = _pending.values.where((op) => op.isSynced).toList();
    for (final op in synced) {
      await op.delete();
    }
    AppLogger.d('🧹 Cleared ${synced.length} synced operations');
  }


  static Set<int> getPendingInstallTireIds(int vehicleId) {
    final pendingTireIds = <int>{};

    for (final op in getPendingOperations()) {
      if (op.opType != 'installTyre') continue;

      final payload = Map<String, dynamic>.from(op.payload);
      final payloadVehicleId = payload['vehicleId'];
      final payloadTireId    = payload['tireId'];

      final opVehicleId = payloadVehicleId is int
          ? payloadVehicleId
          : int.tryParse(payloadVehicleId?.toString() ?? '');

      if (opVehicleId == null || opVehicleId != vehicleId) continue;

      if (payloadTireId != null) {
        final tId = payloadTireId is int
            ? payloadTireId
            : int.tryParse(payloadTireId.toString());
        if (tId != null) {
          pendingTireIds.add(tId);
          AppLogger.d('⚠️ PendingInstall tireId=$tId for vehicleId=$vehicleId');
        }
      }
    }

    return pendingTireIds;
  }


  static Map<String, int> getSummaryCounts({int? parentAccountId}) {
    return {
      'vehicles': vehicleCount(parentAccountId: parentAccountId),
      'tyres': tyreCount(parentAccountId: parentAccountId),
      'pendingOps': pendingOperationsCount(),
    };
  }


  static Future<void> saveInspectionCache(
      String vehicleId,
      String jsonString,
      ) async {
    await _inspCache.put('insp_$vehicleId', jsonString);
    AppLogger.d('💾 Inspection cache saved: vehicleId=$vehicleId');
  }

  static String? getInspectionCache(String vehicleId) =>
      _inspCache.get('insp_$vehicleId');

  static List<String> listInspectionCacheKeys() {
    return _inspCache.keys
        .whereType<String>()
        .where((k) => k.startsWith('insp_'))
        .map((k) => k.replaceFirst('insp_', ''))
        .where((k) => int.tryParse(k) != null)
        .toList();
  }

  static bool hasInspectionCache(String vehicleId) =>
      _inspCache.containsKey('insp_$vehicleId');

  static Future<void> clearInspectionCache(String vehicleId) async =>
      await _inspCache.delete('insp_$vehicleId');

  static List<int> getAllCachedPositiveVehicleIds() {
    const prefix = 'insp_';
    final result = <int>[];
    for (final key in _inspCache.keys) {
      final keyStr = key.toString();
      if (!keyStr.startsWith(prefix)) continue;
      final idStr = keyStr.substring(prefix.length);
      final id = int.tryParse(idStr);
      if (id != null && id > 0) result.add(id);
    }
    return result;
  }



  static Future<void> saveVehicleDetailCache(
      int vehicleId,
      String jsonString,
      ) async {
    await _inspCache.put('vehicleDetail_$vehicleId', jsonString);
    AppLogger.d('💾 Vehicle detail cache saved: vehicleId=$vehicleId');
  }

  static String? getVehicleDetailCache(int vehicleId) =>
      _inspCache.get('vehicleDetail_$vehicleId');

  static bool hasVehicleDetailCache(int vehicleId) =>
      _inspCache.containsKey('vehicleDetail_$vehicleId');

  static Future<void> clearVehicleDetailCache(int vehicleId) async =>
      await _inspCache.delete('vehicleDetail_$vehicleId');



  static Future<void> saveTireDetailCache(int tireId, String jsonString) async {
    await _inspCache.put('tire_$tireId', jsonString);
    AppLogger.d('💾 Tire detail cache saved: tireId=$tireId');
  }

  static String? getTireDetailCache(int tireId) =>
      _inspCache.get('tire_$tireId');

  static bool hasTireDetailCache(int tireId) =>
      _inspCache.containsKey('tire_$tireId');

  static Future<void> clearTireDetailCache(int tireId) async {
    await _inspCache.delete('tire_$tireId');
    AppLogger.d('🗑️ Tire detail cache cleared: tireId=$tireId');
  }



  static Future<void> saveMasterDataJson(String jsonString) async {
    await _inspCache.put('master_data_json', jsonString);
    AppLogger.d('💾 Master data JSON cached');
  }

  static String? getMasterDataJson() => _inspCache.get('master_data_json');



  static Future<void> clearAll() async {
    await _master.clear();
    await _vehicles.clear();
    await _tyres.clear();
    await _accounts.clear();
    await _locs.clear();
    await _pending.clear();
    await _inspCache.clear();
    AppLogger.d('🧹 OfflineHiveService: All boxes cleared');
  }



  static Future<void> closeAll() async {
    for (final name in [
      _masterBox,
      _vehicleBox,
      _tyreBox,
      _accountBox,
      _locationBox,
      _pendingBox,
      _inspectionCacheBox,
    ]) {
      if (Hive.isBoxOpen(name)) await Hive.box(name).close();
    }
  }
  static Future<void> setVehicleTireCount(int vehicleId, int count) async {
    VehicleHiveModel? v;
    try {
      v = _vehicles.values.firstWhere((e) => e.vehicleId == vehicleId);
    } catch (_) {
      return;
    }
    v.tireCount = count;
    await v.save();
    AppLogger.d('🔄 VehicleBox tireCount set: vehicleId=$vehicleId → $count');
  }

  static List<Map<String, dynamic>> _castList(
      List<Map<dynamic, dynamic>>? raw,
      ) {
    if (raw == null) return [];
    return raw.map((m) => Map<String, dynamic>.from(m)).toList();
  }
}