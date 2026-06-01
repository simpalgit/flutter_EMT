import 'dart:convert';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/offline_hive_adaptive.dart';
import '../models/offline_hive_models.dart';
import '../utils/secure_hive_key.dart';
import '../utils/aes_gcm_hive_cipher.dart';
import 'package:emtrack/utils/app_logger.dart';

class OfflineHiveService {
  // ─── Box Names ────────────────────────────────────────────
  static const _masterBox = 'masterDataBox';
  static const _vehicleBox = 'vehicleBox';
  static const _tyreBox = 'tyreBox';
  static const _accountBox = 'accountBox';
  static const _locationBox = 'locationBox';
  static const _pendingBox = 'pendingOpsBox';
  static const _inspectionCacheBox = 'inspectionCacheBox'; // JSON string cache

  // ✅ BUG FIX: In-memory tempId → realId map.
  // SP async hai, isliye _groupOpsByVehicle (sync) yahan se read karta hai.
  // Network sync service is map mein write karta hai jab createVehicle sync hota hai.
  static final Map<String, int> _vehicleRealIdMap = {};

  /// Sync (non-async) access to tempId → realId mappings.
  static Map<String, int> getVehicleRealIdMappingsSync() =>
      Map.unmodifiable(_vehicleRealIdMap);

  /// Sync ke time network_sync_service yahan write karta hai.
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

    // VAPT Fix #4: All Hive boxes opened with AES encryption
    // Key is generated securely and stored in Android Keystore via flutter_secure_storage
    final cipher = await _getCipher();

    await _openIfClosedEncrypted<MasterDataHiveModel>(_masterBox, cipher);
    await _openIfClosedEncrypted<VehicleHiveModel>(_vehicleBox, cipher);
    await _openIfClosedEncrypted<TyreHiveModel>(_tyreBox, cipher);
    await _openIfClosedEncrypted<AccountHiveModel>(_accountBox, cipher);
    await _openIfClosedEncrypted<LocationHiveModel>(_locationBox, cipher);
    await _openIfClosedEncrypted<PendingOperationHiveModel>(_pendingBox, cipher);
    await _openIfClosedEncrypted<String>(_inspectionCacheBox, cipher);
  }

  // ─── ENCRYPTION KEY (VAPT Fix #4 #5) ─────────────────────
  static AesGcmHiveCipher? _cipher;

  static Future<AesGcmHiveCipher> _getCipher() async {
    // VAPT Fix #9: Using AES-GCM-256 (replaces insecure HiveAesCipher which uses CBC)
    _cipher ??= AesGcmHiveCipher(await SecureHiveKey.getEncryptionKey());
    return _cipher!;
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

  // VAPT Fix #4: Encrypted box opener
  static Future<void> _openIfClosedEncrypted<T>(String name, HiveCipher cipher) async {
    if (!Hive.isBoxOpen(name)) {
      await Hive.openBox<T>(name, encryptionCipher: cipher);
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

  /// API response save karo (ek hi entry — 'master' key)
  static Future<void> saveMasterData(Map<String, dynamic> data) async {
    final box = Hive.box<MasterDataHiveModel>(_masterBox);

    final model = MasterDataHiveModel.fromApiMap(data);

    await box.put('master', model); // ✅ key based save
  }

  static MasterDataHiveModel? getMasterData() => _master.get('master');

  static bool hasMasterData() => _master.containsKey('master');

  // ─── Helpers — dropdown lists ke liye ────────────────────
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

  /// API list save karo (bulk)
  static Future<void> saveVehicles(List<Map<String, dynamic>> list) async {
    final box = Hive.box<VehicleHiveModel>(_vehicleBox);

    // ✅ Server se aaye IDs collect karo
    final serverIds = list
        .map((e) => e['vehicleId'])
        .where((id) => id != null)
        .toSet();

    // ✅ Pending vehicles bachao — LEKIN sirf woh jo server list mein NAHI aaye
    // (agar server ne realId return kar diya toh uski tempId entry restore mat karo)
    final pendingVehicles = box.toMap().entries.where((e) {
      final v = e.value;
      if (v.isPendingSync != true) return false;
      // ✅ KEY FIX: Agar is vehicle ka koi mapping already hai server IDs mein
      // toh restore mat karo (sync ho chuka hai)
      if (serverIds.contains(v.vehicleId)) return false;
      return true;
    }).toList();

    // ✅ BUG FIX: saveVehicles ke baad pending vehicle purane data se restore hoti thi.
    // Agar offline mein updateVehicle kiya tha, toh Hive mein updated fields
    // (vehicleNumber, manufacturer, etc.) save the — lekin pendingVehicles list
    // box.clear() se PEHLE collect hoti hai, isliye woh stale data tha.
    // Fix: Latest unsynced updateVehicle ops se payload nikaalo aur restore ke waqt apply karo.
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

    // Pending restore (sirf genuine unsync wale)
    for (final entry in pendingVehicles) {
      var pending = entry.value;
      final alreadyExists = box.values.any(
            (v) => v.vehicleId == pending.vehicleId,
      );
      if (!alreadyExists) {
        // ✅ BUG FIX: Agar is vehicle ka updateVehicle pending op hai,
        // toh latest payload se fields patch karke restore karo — nahi toh
        // old vehicleNumber/manufacturer card pe dikhta tha.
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
  /// Saari vehicles (by account/location filter)
  static List<VehicleHiveModel> getVehicles({
    int? parentAccountId,
    int? locationId,
  }) {
    return _vehicles.values.where((v) {
      if (parentAccountId != null && v.parentAccountId != parentAccountId)
        return false;
      if (locationId != null && locationId != 0 && v.locationId != locationId)
        return false;
      return true;
    }).toList();
  }

  static VehicleHiveModel? getVehicleById(int vehicleId) {
    // ✅ FIX: keys are auto-increment ints (addAll), not vehicleId strings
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

  /// Offline mein naya vehicle save karo (pending sync)
  static Future<String> saveOfflineVehicle(Map<String, dynamic> data) async {
    final tempId = -DateTime.now().millisecondsSinceEpoch; // negative = temp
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

  /// ✅ NEW: Offline vehicle ka tempId (negative) ko real server ID se replace karo
  /// Sync ke baad call karo taaki local Hive mein sahi vehicleId rahe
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

    // ✅ FIX: InspectionCache key bhi tempId → realId migrate karo
    // Warna sync ke baad vehicle view karne pe blank dikhta hai
    // (cache 'insp_-123' pe hai lekin lookup 'insp_456' se hota hai)
    final oldCacheKey = 'insp_$tempId';
    final newCacheKey = 'insp_$realId';
    final cachedJson = _inspCache.get(oldCacheKey);
    if (cachedJson != null) {
      try {
        // vehicleId andar bhi update karo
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
        // fallback: bina parse ke as-is copy
        await _inspCache.put(newCacheKey, cachedJson);
        await _inspCache.delete(oldCacheKey);
        AppLogger.d('🔄 InspectionCache migrated (raw): $oldCacheKey → $newCacheKey');
      }
    }
  }

  /// ✅ NEW: Offline tyre ka tempId (negative) ko real server ID se replace karo
  /// Sync ke baad call karo taaki local Hive mein sahi tireId rahe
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

    // ✅ FIX: InspectionCache ke andar installedTires list mein bhi tireId update karo
    // Warna sync ke baad tire view karne pe tireId purana (negative) rehta hai
    // Saare vehicles ki cache scan karo aur jo bhi tempTireId match kare update karo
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

    // ✅ FIX: Tire detail cache key bhi migrate karo (tire_<tempId> → tire_<realId>)
    final oldTireKey = 'tire_$tempId';
    final newTireKey = 'tire_$realId';
    final tireCached = _inspCache.get(oldTireKey);
    if (tireCached != null) {
      await _inspCache.put(newTireKey, tireCached);
      await _inspCache.delete(oldTireKey);
      AppLogger.d('🔄 TireDetailCache migrated: $oldTireKey → $newTireKey');
    }
  }

  /// ✅ NEW: Tyre ka vehicleId update karo (jab vehicle tempId → realId replace ho)
  static Future<void> updateTyreVehicleId({
    required int tireId,
    required int vehicleId,
  }) async {
    // ✅ FIX: keys are auto-increment ints (addAll), not tireId strings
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

  /// ✅ Vehicle ka tireCount update karo (install/remove ke baad)
  static Future<void> updateVehicleTireCount(int vehicleId, int delta) async {
    // ✅ FIX: saveVehicles addAll() use karta hai — keys auto-increment integers hain,
    // vehicleId string nahi. Isliye values mein iterate karke sahi vehicle dhundho.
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

  /// ✅ Vehicle ke currentHours/Miles aur lastRecordedDate update karo
  static Future<void> updateVehicleHours(
      int vehicleId,
      double hours,
      double miles, {
        String? lastRecordedDate,
      }) async {
    // ✅ FIX: keys are auto-increment ints (addAll), not vehicleId strings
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

    // ✅ FIX: lastRecordedDate bhi persist karo (offline reload ke liye)
    if (lastRecordedDate != null && lastRecordedDate.isNotEmpty) {
      v.lastRecordedDate = lastRecordedDate;
    }

    v.savedAt = DateTime.now().toIso8601String();
    await v.save();
    AppLogger.d(
      '🔄 VehicleBox hours updated: vehicleId=$vehicleId → hours=$hours, miles=$miles, date=$lastRecordedDate',
    );
  }

  /// ✅ Helper: trackingMethod int ko string mein convert karo
  static String _mileageTypeToStr(int trackingMethod) {
    switch (trackingMethod) {
      case 1: return 'Hours';
      case 2: return 'Distance';
      case 3: return 'Both';
      default: return 'Hours';
    }
  }

  /// ✅ Inspection cache mein installed tire add/update karo
  /// (offline install ke baad diagram aur view screen sahi dikhe)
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
      // ✅ FIX: Offline naye vehicle ke liye bhi cache create karo
      // Hive se vehicle info lo aur empty cache banao
      final vIdInt = int.tryParse(vehicleId);
      if (vIdInt == null) return;
      final h = getVehicleById(vIdInt);
      if (h == null) return; // vehicle hi nahi mila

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
          // ✅ FIX: comments field add karo taaki VehicleInspeView mein dikhe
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

    // Remove existing tire at same wheelPosition
    final wheelPos = tirePayload['wheelPosition']?.toString() ?? '';
    existingTires.removeWhere((t) {
      final pos = (t is Map) ? t['wheelPosition']?.toString() ?? '' : '';
      return pos == wheelPos;
    });

    // Build new tire entry matching InstalledTire.fromJson format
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

  /// ✅ Inspection cache se tire ka data update karo (inspect ke baad tread/pressure update)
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
        // ✅ FIX: Update ALL editable fields — identity, display AND inspection fields
        final updated = Map<String, dynamic>.from(t);
        // ── Identity / display fields (edit tyre se aate hain) ──
        if (tirePayload['tireSerialNo'] != null)
          updated['tireSerialNo'] = tirePayload['tireSerialNo'];
        if (tirePayload['serialNumber'] != null)
          updated['tireSerialNo'] = tirePayload['serialNumber'];
        if (tirePayload['sizeName'] != null)
          updated['sizeName'] = tirePayload['sizeName'];
        if (tirePayload['typeName'] != null)
          updated['typeName'] = tirePayload['typeName'];
        if (tirePayload['manufacturerName'] != null)
          updated['manufacturerName'] = tirePayload['manufacturerName'];
        if (tirePayload['brandNo'] != null)
          updated['brandNo'] = tirePayload['brandNo'];
        if (tirePayload['dispositionId'] != null)
          updated['dispositionId'] = tirePayload['dispositionId'];
        if (tirePayload['dispositionName'] != null)
          updated['dispositionName'] = tirePayload['dispositionName'];
        if (tirePayload['sizeId'] != null)
          updated['sizeId'] = tirePayload['sizeId'];
        if (tirePayload['typeId'] != null)
          updated['typeId'] = tirePayload['typeId'];
        if (tirePayload['manufacturerId'] != null)
          updated['manufacturerId'] = tirePayload['manufacturerId'];
        if (tirePayload['originalTread'] != null)
          updated['originalTread'] = tirePayload['originalTread'];
        if (tirePayload['removeAt'] != null)
          updated['removeAt'] = tirePayload['removeAt'];
        // ── Inspection / measurement fields ──
        if (tirePayload['outsideTread'] != null)
          updated['outsideTread'] = tirePayload['outsideTread'];
        if (tirePayload['middleTread'] != null)
          updated['middleTread'] = tirePayload['middleTread'];
        if (tirePayload['insideTread'] != null)
          updated['insideTread'] = tirePayload['insideTread'];
        if (tirePayload['currentTreadDepth'] != null)
          updated['currentTreadDepth'] = tirePayload['currentTreadDepth'];
        if (tirePayload['currentPressure'] != null)
          updated['currentPressure'] = tirePayload['currentPressure'];
        if (tirePayload['currentHours'] != null)
          updated['currentHours'] = tirePayload['currentHours'];
        if (tirePayload['currentMiles'] != null)
          updated['currentMiles'] = tirePayload['currentMiles'];
        if (tirePayload['percentageWorn'] != null)
          updated['percentageWorn'] = tirePayload['percentageWorn'];
        if (tirePayload['casingConditionId'] != null)
          updated['casingConditionId'] = tirePayload['casingConditionId'];
        if (tirePayload['wearConditionId'] != null)
          updated['wearConditionId'] = tirePayload['wearConditionId'];
        if (tirePayload['comments'] != null)
          updated['comments'] = tirePayload['comments'];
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

  // ✅ FIX: Saare inspection caches mein ek specific tireId ke fields patch karo
  // edit_tyre_service (online + offline save) aur network_sync_servives (updateTyre sync) dono use karte hain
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
          // Identity / display fields
          if (payload['tireSerialNo'] != null)
            updated['tireSerialNo'] = payload['tireSerialNo'];
          if (payload['serialNumber'] != null)
            updated['tireSerialNo'] = payload['serialNumber'];
          if (payload['sizeName'] != null)
            updated['sizeName'] = payload['sizeName'];
          if (payload['typeName'] != null)
            updated['typeName'] = payload['typeName'];
          if (payload['manufacturerName'] != null)
            updated['manufacturerName'] = payload['manufacturerName'];
          if (payload['brandNo'] != null)
            updated['brandNo'] = payload['brandNo'];
          if (payload['dispositionId'] != null)
            updated['dispositionId'] = payload['dispositionId'];
          if (payload['dispositionName'] != null)
            updated['dispositionName'] = payload['dispositionName'];
          if (payload['sizeId'] != null) updated['sizeId'] = payload['sizeId'];
          if (payload['typeId'] != null) updated['typeId'] = payload['typeId'];
          if (payload['manufacturerId'] != null)
            updated['manufacturerId'] = payload['manufacturerId'];
          if (payload['originalTread'] != null)
            updated['originalTread'] = payload['originalTread'];
          if (payload['removeAt'] != null)
            updated['removeAt'] = payload['removeAt'];
          // Measurement fields
          if (payload['outsideTread'] != null)
            updated['outsideTread'] = payload['outsideTread'];
          if (payload['middleTread'] != null)
            updated['middleTread'] = payload['middleTread'];
          if (payload['insideTread'] != null)
            updated['insideTread'] = payload['insideTread'];
          if (payload['currentTreadDepth'] != null)
            updated['currentTreadDepth'] = payload['currentTreadDepth'];
          if (payload['currentPressure'] != null)
            updated['currentPressure'] = payload['currentPressure'];
          // ✅ FIX: Offline edit ke baad hours/miles bhi inspection cache mein update karo
          // Pehle yeh 2 fields missing the — isliye vehicle screen pe purani values dikhti thin
          if (payload['currentHours'] != null)
            updated['currentHours'] = payload['currentHours'];
          if (payload['currentMiles'] != null)
            updated['currentMiles'] = payload['currentMiles'];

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

  // ════════════════════════════════════════════════════════════
  //  TYRES
  // ════════════════════════════════════════════════════════════

  // ✅ Helper: dispositionId se name resolve karo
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

    await box.clear();

    final items = list.map((e) => TyreHiveModel.fromMap(e)).toList();

    await box.addAll(items);
  }

  /// Saare tyres by account (All Tyres screen ke liye)
  static List<TyreHiveModel> getAllTyres({int? parentAccountId}) {
    return _tyres.values.where((t) {
      if (parentAccountId != null && t.parentAccountId != parentAccountId)
        return false;
      return true;
    }).toList();
  }

  /// Inventory tyres (vehicleId == null or 0) — Search Install & Inspect ke liye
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
  /// Vehicle pe installed tyres
  static List<TyreHiveModel> getTyresByVehicle(int vehicleId) =>
      _tyres.values.where((t) => t.vehicleId == vehicleId).toList();

  static TyreHiveModel? getTyreById(int tireId) {
    // ✅ FIX: keys are auto-increment ints (addAll), not tireId strings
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

  /// Offline mein naya tyre save karo
  static Future<String> saveOfflineTyre(Map<String, dynamic> data) async {
    final tempId = -DateTime.now().millisecondsSinceEpoch;
    data['tireId'] = tempId;
    data['isPendingSync'] = true;
    final t = TyreHiveModel.fromMap(data);
    await _tyres.put(tempId.toString(), t);
    AppLogger.d('📦 Offline tyre saved: tempId=$tempId');
    return tempId.toString();
  }

  /// Tyre ki disposition update karo (install/remove ke baad)
  static Future<void> updateTyreDisposition({
    required int tireId,
    required int dispositionId,
    required String dispositionName,
    String? wheelPosition,
    int? vehicleId,
    // ✅ FIX: Install ke baad measurement fields bhi update karo
    // Taaki SearchVehicleTyreController se inspect karne pe latest values milein
    double? outsideTread,
    double? middleTread,
    double? insideTread,
    double? currentTreadDepth,
    double? currentPressure,
    double? currentHours,
    double? currentMiles,
    // ✅ FIX: wear/casing condition aur comments bhi save karo
    int? wearConditionId,
    int? casingConditionId,
    String? comments,
  }) async {
    // ✅ FIX: keys are auto-increment ints (addAll), not tireId strings
    TyreHiveModel? t;
    try {
      t = _tyres.values.firstWhere((e) => e.tireId == tireId);
    } catch (_) {
      return;
    }
    t.dispositionId = dispositionId;
    // ✅ FIX: dispositionName empty nahi honi chahiye — agar empty hai toh id se resolve karo
    t.dispositionName = dispositionName.isNotEmpty
        ? dispositionName
        : _dispositionIdToName(dispositionId);
    // ✅ FIX: tireStatusName bhi sync karo — _hiveToTyreModels() isme se read karta hai
    t.tireStatusName = t.dispositionName;
    // ✅ FIX: null se existing values overwrite mat karo
    // lekin 0 ya '' explicitly pass kiya gaya toh clear karo (remove ke liye)
    if (wheelPosition != null) t.wheelPosition = wheelPosition.isEmpty ? null : wheelPosition;
    if (vehicleId != null) t.vehicleId = (vehicleId == 0) ? null : vehicleId;

    // ✅ FIX: Measurement fields update karo agar pass kiye gaye hain
    if (outsideTread != null && outsideTread > 0) t.outsideTread = outsideTread;
    if (middleTread != null && middleTread > 0) t.middleTread = middleTread;
    if (insideTread != null && insideTread > 0) t.insideTread = insideTread;
    if (currentTreadDepth != null && currentTreadDepth > 0) t.currentTreadDepth = currentTreadDepth;
    if (currentPressure != null && currentPressure > 0) t.currentPressure = currentPressure;
    if (currentHours != null && currentHours > 0) t.currentHours = currentHours;
    if (currentMiles != null && currentMiles > 0) t.currentMiles = currentMiles;
    // ✅ FIX: wear/casing/comments update karo
    if (wearConditionId != null && wearConditionId > 0) t.wearConditionId = wearConditionId;
    if (casingConditionId != null && casingConditionId > 0) t.casingConditionId = casingConditionId;
    if (comments != null && comments.isNotEmpty) t.comments = comments;

    await t.save();
    AppLogger.d('🔄 Tyre disposition updated: $tireId → $dispositionName');

    // ✅ FIX: Tire detail cache (JSON) bhi patch karo
    // Edit screen offline mein detail cache se load karta hai — wahan purana dispositionId rehta tha
    await _patchTireDetailCacheDisposition(
      tireId: tireId,
      dispositionId: dispositionId,
      dispositionName: dispositionName,
      wheelPosition: wheelPosition,
      vehicleId: vehicleId,
    );
  }

  /// Tire detail cache (JSON string) mein disposition patch karo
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

      // disposition fields patch karo
      model['dispositionId'] = dispositionId;
      model['dispositionName'] = dispositionName;
      model['tireStatusId'] = dispositionId;

      // ✅ FIX: vehicleId=0 aur vehicleId=null dono ko "remove" treat karo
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

  /// Edit Tyre ke baad TyreBox mein bhi update karo (All Tyres list refresh ke liye)
  static Future<void> updateTyreInBox(
      int tireId,
      Map<String, dynamic> payload,
      ) async {
    // ✅ FIX: keys are auto-increment ints (addAll), not tireId strings
    TyreHiveModel? t;
    try {
      t = _tyres.values.firstWhere((e) => e.tireId == tireId);
    } catch (_) {
      return;
    }

    // Update all editable fields from payload
    if (payload['tireSerialNo'] != null)
      t.serialNumber = payload['tireSerialNo'].toString();
    if (payload['serialNumber'] != null)
      t.serialNumber = payload['serialNumber'].toString();
    if (payload['manufacturerId'] != null)
      t.manufacturerId = _toIntSafe(payload['manufacturerId']);
    if (payload['sizeId'] != null) t.tireSizeId = _toIntSafe(payload['sizeId']);
    if (payload['typeId'] != null) t.tireTypeId = _toIntSafe(payload['typeId']);
    if (payload['dispositionId'] != null)
      t.dispositionId = _toIntSafe(payload['dispositionId']);
    if (payload['tireStatusId'] != null)
      t.tireStatusId = _toIntSafe(payload['tireStatusId']);
    // ✅ FIX Bug3&4: tireStatusName bhi update karo so offline list pe status dikhay
    if (payload['tireStatusName'] != null && payload['tireStatusName'].toString().isNotEmpty)
      t.tireStatusName = payload['tireStatusName'].toString();
    if (payload['mileageType'] != null)
      t.mileageType = payload['mileageType'].toString();
    if (payload['starRatingId'] != null)
      t.starRatingId = _toIntSafe(payload['starRatingId']);
    if (payload['outsideTread'] != null)
      t.outsideTread = _toDoubleSafe(payload['outsideTread']);
    if (payload['insideTread'] != null)
      t.insideTread = _toDoubleSafe(payload['insideTread']);
    // ✅ FIX Bug 1: currentPressure, wearConditionId, casingConditionId bhi update karo
    // Taaki next offline inspect mein fresh values aayein (0 se nahi)
    if (payload['currentPressure'] != null)
      t.currentPressure = _toDoubleSafe(payload['currentPressure']);
    if (payload['wearConditionId'] != null)
      t.wearConditionId = _toIntSafe(payload['wearConditionId']);
    if (payload['casingConditionId'] != null)
      t.casingConditionId = _toIntSafe(payload['casingConditionId']);
    if (payload['originalTread'] != null)
      t.originalTread = _toDoubleSafe(payload['originalTread']);
    if (payload['removeAt'] != null)
      t.removeAt = _toDoubleSafe(payload['removeAt']);
    if (payload['purchasedTread'] != null)
      t.purchasedTread = _toDoubleSafe(payload['purchasedTread']);
    if (payload['currentHours'] != null)
      t.currentHours = _toDoubleSafe(payload['currentHours']);
    if (payload['currentMiles'] != null)
      t.currentMiles = _toDoubleSafe(payload['currentMiles']);
    if (payload['purchaseCost'] != null)
      t.purchaseCost = _toDoubleSafe(payload['purchaseCost']);
    if (payload['casingValue'] != null)
      t.casingValue = _toDoubleSafe(payload['casingValue']);
    if (payload['fillCost'] != null)
      t.fillCost = _toDoubleSafe(payload['fillCost']);
    if (payload['repairCost'] != null)
      t.repairCost = _toDoubleSafe(payload['repairCost']);
    if (payload['retreadCost'] != null)
      t.retreadCost = _toDoubleSafe(payload['retreadCost']);
    if (payload['warrantyAdjustment'] != null)
      t.warrantyAdjustment = _toDoubleSafe(payload['warrantyAdjustment']);
    if (payload['costAdjustment'] != null)
      t.costAdjustment = _toDoubleSafe(payload['costAdjustment']);
    if (payload['soldAmount'] != null)
      t.soldAmount = _toDoubleSafe(payload['soldAmount']);
    if (payload['netCost'] != null)
      t.netCost = _toDoubleSafe(payload['netCost']);
    if (payload['loadRatingId'] != null)
      t.loadRatingId = _toIntSafe(payload['loadRatingId']);
    if (payload['speedRatingId'] != null)
      t.speedRatingId = _toIntSafe(payload['speedRatingId']);
    if (payload['compoundId'] != null)
      t.compoundId = _toIntSafe(payload['compoundId']);
    if (payload['indCodeId'] != null)
      t.indCodeId = _toIntSafe(payload['indCodeId']);
    if (payload['fillTypeId'] != null)
      t.fillTypeId = _toIntSafe(payload['fillTypeId']);
    if (payload['lotNo'] != null) t.lotNo = payload['lotNo'].toString();
    if (payload['poNo'] != null) t.poNo = payload['poNo'].toString();
    if (payload['evaluationNo'] != null)
      t.evaluationNo = payload['evaluationNo'].toString();
    if (payload['registeredDate'] != null)
      t.registeredDate = payload['registeredDate'].toString();
    // ✅ FIX: plyId aur middleTread bhi update karo offline edit ke baad
    if (payload['plyId'] != null)
      t.plyId = _toIntSafe(payload['plyId']);
    if (payload['middleTread'] != null)
      t.middleTread = _toDoubleSafe(payload['middleTread']);
    // ✅ FIX: comments save karo taaki SearchVehicleTyre se inspect karne pe dikhe
    if (payload['comments'] != null && payload['comments'].toString().isNotEmpty)
      t.comments = payload['comments'].toString();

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

  // ════════════════════════════════════════════════════════════
  //  ACCOUNTS
  // ════════════════════════════════════════════════════════════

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

  // ════════════════════════════════════════════════════════════
  //  LOCATIONS
  // ════════════════════════════════════════════════════════════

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

  // ════════════════════════════════════════════════════════════
  //  PENDING OPERATIONS QUEUE
  //  Ionic: createVehicle, editTire, updateHours tables ka equivalent
  // ════════════════════════════════════════════════════════════

  /// Offline operation queue mein daalo
  static Future<String> addPendingOperation({
    required String opType,
    required Map<String, dynamic> payload,
    required String endpoint,
    String httpMethod = 'POST',
  }) async {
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

  static List<PendingOperationHiveModel> getPendingOperations() =>
      _pending.values.where((op) => !op.isSynced).toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt)); // FIFO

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

  // ════════════════════════════════════════════════════════════
  //  PENDING INSTALL TIRE IDs (Rotate block logic ke liye)
  //  Old app: SELECT * FROM inspectTires WHERE action='Install' AND vehicleId=X
  //  Flutter: Hive pending ops mein se 'installTyre' type dhundo
  // ════════════════════════════════════════════════════════════

  /// Wo tireIds return karo jinpar offline Install pending hai aur abhi sync nahi hua.
  /// Rotate ke waqt in tires ko drag-drop se block kiya jayega.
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
        // ✅ FIX: tId > 0 condition hatao — negative tempIds bhi include karo
        if (tId != null) {
          pendingTireIds.add(tId);
          AppLogger.d('⚠️ PendingInstall tireId=$tId for vehicleId=$vehicleId');
        }
      }
    }

    return pendingTireIds;
  }
  // ════════════════════════════════════════════════════════════
  //  SUMMARY / COUNT (Dashboard ke liye)
  // ════════════════════════════════════════════════════════════

  static Map<String, int> getSummaryCounts({int? parentAccountId}) {
    return {
      'vehicles': vehicleCount(parentAccountId: parentAccountId),
      'tyres': tyreCount(parentAccountId: parentAccountId),
      'pendingOps': pendingOperationsCount(),
    };
  }

  // ════════════════════════════════════════════════════════════
  //  VEHICLE INSPECTION CACHE
  //  Online response JSON ko vehicleId key se save karo
  //  Offline pe isi se load karo
  // ════════════════════════════════════════════════════════════

  /// API response JSON string save karo (vehicleId key se)
  static Future<void> saveInspectionCache(
      String vehicleId,
      String jsonString,
      ) async {
    await _inspCache.put('insp_$vehicleId', jsonString);
    AppLogger.d('💾 Inspection cache saved: vehicleId=$vehicleId');
  }

  /// Cached JSON string lo (null if not found)
  static String? getInspectionCache(String vehicleId) =>
      _inspCache.get('insp_$vehicleId');

  // ✅ FIX: inspectTyre sync vehicleId resolution ke liye
  // Saare inspection cache keys return karo (vehicle IDs without 'insp_' prefix)
  static List<String> listInspectionCacheKeys() {
    return _inspCache.keys
        .whereType<String>()
        .where((k) => k.startsWith('insp_'))
        .map((k) => k.replaceFirst('insp_', ''))
        .where((k) => int.tryParse(k) != null) // sirf numeric vehicleIds
        .toList();
  }

  /// Kya cache available hai?
  static bool hasInspectionCache(String vehicleId) =>
      _inspCache.containsKey('insp_$vehicleId');

  /// Ek vehicle ki cache delete karo
  static Future<void> clearInspectionCache(String vehicleId) async =>
      await _inspCache.delete('insp_$vehicleId');

  /// Saare positive vehicleIds return karo jinka inspection cache exist karta hai
  /// (Used for: purane tempId wale synced vehicles ko dhundne ke liye)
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

  // ════════════════════════════════════════════════════════════
  //  VEHICLE DETAIL CACHE (View + Edit Vehicle offline ke liye)
  //  key = 'vehicleDetail_<vehicleId>'
  // ════════════════════════════════════════════════════════════

  /// Vehicle detail API response JSON save karo (online pe auto-cache)
  static Future<void> saveVehicleDetailCache(
      int vehicleId,
      String jsonString,
      ) async {
    await _inspCache.put('vehicleDetail_$vehicleId', jsonString);
    AppLogger.d('💾 Vehicle detail cache saved: vehicleId=$vehicleId');
  }

  /// Cached vehicle detail JSON lo (null if not found)
  static String? getVehicleDetailCache(int vehicleId) =>
      _inspCache.get('vehicleDetail_$vehicleId');

  /// Kya vehicle detail cache available hai?
  static bool hasVehicleDetailCache(int vehicleId) =>
      _inspCache.containsKey('vehicleDetail_$vehicleId');

  /// Vehicle detail cache delete karo
  static Future<void> clearVehicleDetailCache(int vehicleId) async =>
      await _inspCache.delete('vehicleDetail_$vehicleId');

  // ════════════════════════════════════════════════════════════
  //  TIRE DETAIL CACHE (View Tire offline ke liye)
  //  Same inspectionCacheBox use karta hai, key = 'tire_<tireId>'
  // ════════════════════════════════════════════════════════════

  /// Tire detail API response JSON save karo
  static Future<void> saveTireDetailCache(int tireId, String jsonString) async {
    await _inspCache.put('tire_$tireId', jsonString);
    AppLogger.d('💾 Tire detail cache saved: tireId=$tireId');
  }

  /// Cached tire detail JSON lo (null if not found)
  static String? getTireDetailCache(int tireId) =>
      _inspCache.get('tire_$tireId');

  /// Kya tire detail cache available hai?
  static bool hasTireDetailCache(int tireId) =>
      _inspCache.containsKey('tire_$tireId');

  /// ✅ FIX: Web portal edits ke baad stale cache clear karo
  static Future<void> clearTireDetailCache(int tireId) async {
    await _inspCache.delete('tire_$tireId');
    AppLogger.d('🗑️ Tire detail cache cleared: tireId=$tireId');
  }

  // ════════════════════════════════════════════════════════════
  //  MASTER DATA CACHE (View Tire offline ke liye)
  //  key = 'master_data_json'
  // ════════════════════════════════════════════════════════════

  /// Master data API response JSON save karo
  static Future<void> saveMasterDataJson(String jsonString) async {
    await _inspCache.put('master_data_json', jsonString);
    AppLogger.d('💾 Master data JSON cached');
  }

  /// Cached master data JSON lo
  static String? getMasterDataJson() => _inspCache.get('master_data_json');

  // ════════════════════════════════════════════════════════════
  //  CLEAR ALL (logout ke waqt)
  // ════════════════════════════════════════════════════════════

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

  // ════════════════════════════════════════════════════════════
  //  CLOSE (app close ke waqt — optional)
  // ════════════════════════════════════════════════════════════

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

  // offline_hive_service.dart mein add karo
  static Future<void> setVehicleTireCount(int vehicleId, int count) async {
    // ✅ FIX: keys are auto-increment ints (addAll), not vehicleId strings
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

  // ─── private helper ───────────────────────────────────────
  static List<Map<String, dynamic>> _castList(
      List<Map<dynamic, dynamic>>? raw,
      ) {
    if (raw == null) return [];
    return raw.map((m) => Map<String, dynamic>.from(m)).toList();
  }
}
