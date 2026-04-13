import 'dart:convert';
import 'package:hive_flutter/hive_flutter.dart';

class HiveService {
  static const _tireBox     = 'tires';
  static const _vehicleBox  = 'vehicles';
  static const _masterBox   = 'master_data';
  static const _accountBox  = 'accounts';
  static const _locationBox = 'locations';
  static const _piBox           = 'pending_installs';
  static const _poBox           = 'pending_operations';
  static const _metaBox         = 'app_meta';
  static const _inspectionBox   = 'inspections_cache';

  static int _cachedTyreCount    = 0;
  static int _cachedVehicleCount = 0;

  static int get tyreCount    => _cachedTyreCount;
  static int get vehicleCount => _cachedVehicleCount;

  // Init
  static Future<void> init() async {
    await Hive.initFlutter();
    await Future.wait([
      Hive.openBox<String>(_tireBox),
      Hive.openBox<String>(_vehicleBox),
      Hive.openBox<String>(_masterBox),
      Hive.openBox<String>(_accountBox),
      Hive.openBox<String>(_locationBox),
      Hive.openBox<Map>(_piBox),
      Hive.openBox<Map>(_poBox),
      Hive.openBox<String>(_metaBox),
      Hive.openBox<String>(_inspectionBox),
    ]);



    // ✅ App start pe box.length se cache load — O(1), no JSON decode
    _cachedTyreCount    = Hive.box<String>(_tireBox).length;
    _cachedVehicleCount = Hive.box<String>(_vehicleBox).length;

    print('✅ Hive: all boxes opened');
    print('⚡ Cached: $_cachedVehicleCount vehicles, $_cachedTyreCount tyres');
  }

  // TIRES
// --- VEHICLES SAVE ---
  static Future<void> saveVehicles(List<Map<String, dynamic>> vehicles) async {
    final box = Hive.box<String>(_vehicleBox);

    // 1. Purana kachra saaf karo (147 delete) ✅
    await box.clear();

    final Map<String, String> toWrite = {};
    for (final v in vehicles) {
      final key = (v['vehicleId'] ?? v['id'] ?? '').toString();
      if (key.isEmpty) continue;
      toWrite[key] = jsonEncode(v);
    }

    // 2. Naya fresh data daalo
    await box.putAll(toWrite);
    _cachedVehicleCount = box.length;
    print('✅ Hive: ${vehicles.length} fresh vehicles saved.');
  }

  // --- TIRES SAVE ---
  static Future<void> saveTires(List<Map<String, dynamic>> tires) async {
    final box = Hive.box<String>(_tireBox);

    // 1. Purana data clear ✅
    await box.clear();

    final Map<String, String> toWrite = {};
    for (final t in tires) {
      final key = (t['tireId'] ?? t['id'] ?? '').toString();
      if (key.isEmpty) continue;
      toWrite[key] = jsonEncode(t);
    }

    await box.putAll(toWrite);
    _cachedTyreCount = box.length;
    print('✅ Hive: ${tires.length} fresh tires saved.');
  }



  static List<Map<String, dynamic>> getAllTires({
    int? parentAccountId,
    int? locationId,
  }) {
    final box = Hive.box<String>(_tireBox);
    var result = box.values
        .map((v) => Map<String, dynamic>.from(jsonDecode(v) as Map))
        .toList();

    if (parentAccountId != null) {
      result = result
          .where((t) => t['parentAccountId'] == parentAccountId)
          .toList();
    }
    if (locationId != null) {
      result = result.where((t) => t['locationId'] == locationId).toList();
    }
    result.sort((a, b) =>
        (a['tireSerialNo'] ?? '').toString().compareTo(
          (b['tireSerialNo'] ?? '').toString(),
        ));
    return result;
  }

  static List<Map<String, dynamic>> getInventoryTires({
    int? parentAccountId,
    int? locationId,
  }) {
    var result = getAllTires(
        parentAccountId: parentAccountId, locationId: locationId);
    result = result.where((t) {
      final dId   = t['dispositionId'];
      final dName = (t['dispositionName'] ?? '').toString().toLowerCase();
      return dId == 8 || dName == 'inventory';
    }).toList();
    print('✅ Hive Inventory Tires: ${result.length}');
    return result;
  }

  static List<Map<String, dynamic>> searchInventoryTires({
    required String query,
    int? parentAccountId,
    int? locationId,
  }) {
    final q = query.toLowerCase();
    var result = getInventoryTires(
        parentAccountId: parentAccountId, locationId: locationId);
    result = result.where((t) {
      return (t['tireSerialNo']     ?? '').toString().toLowerCase().contains(q) ||
          (t['sizeName']         ?? '').toString().toLowerCase().contains(q) ||
          (t['manufacturerName'] ?? '').toString().toLowerCase().contains(q) ||
          (t['vehicleNumber']    ?? '').toString().toLowerCase().contains(q);
    }).toList();
    print('🔎 Hive Search "$query": ${result.length} results');
    return result;
  }

  static Future<void> updateTireDisposition({
    required int tireId,
    required int dispositionId,
    required String dispositionName,
    String? wheelPosition,
  }) async {
    final box = Hive.box<String>(_tireBox);
    final key = tireId.toString();
    final raw = box.get(key);
    if (raw == null) return;
    final tire = Map<String, dynamic>.from(jsonDecode(raw) as Map);
    tire['dispositionId']   = dispositionId;
    tire['dispositionName'] = dispositionName;
    tire['updatedAt']       = DateTime.now().toIso8601String();
    if (wheelPosition != null) tire['wheelPosition'] = wheelPosition;
    await box.put(key, jsonEncode(tire));
    print('✅ Hive: tireId=$tireId disposition → $dispositionName');
  }



  static List<Map<String, dynamic>> getVehicles({
    int? parentAccountId,
    int? locationId,
  }) {
    final box = Hive.box<String>(_vehicleBox);
    var result = box.values
        .map((v) => Map<String, dynamic>.from(jsonDecode(v) as Map))
        .toList();

    if (parentAccountId != null) {
      result = result
          .where((v) => v['parentAccountId'] == parentAccountId)
          .toList();
    }
    if (locationId != null) {
      result = result.where((v) => v['locationId'] == locationId).toList();
    }
    result.sort((a, b) =>
        (a['vehicleNumber'] ?? '').toString().compareTo(
          (b['vehicleNumber'] ?? '').toString(),
        ));
    print('✅ Hive Vehicles: ${result.length}');
    return result;
  }

  static List<Map<String, dynamic>> searchVehicles({
    required String query,
    int? parentAccountId,
    int? locationId,
  }) {
    final q = query.toLowerCase();
    return getVehicles(
        parentAccountId: parentAccountId, locationId: locationId)
        .where((v) =>
    (v['vehicleNumber'] ?? '').toString().toLowerCase().contains(q) ||
        (v['vehicleType']   ?? '').toString().toLowerCase().contains(q))
        .toList();
  }

  // MASTER DATA

  static Future<void> saveMasterData(Map<String, dynamic> data) async {
    final box = Hive.box<String>(_masterBox);
    await box.put('data', jsonEncode(data));
    await _updateSyncTime();
    print('✅ Hive: MasterData saved');
  }

  static Map<String, dynamic>? getMasterData() {
    final box = Hive.box<String>(_masterBox);
    final raw = box.get('data');
    if (raw == null) return null;
    return Map<String, dynamic>.from(jsonDecode(raw) as Map);
  }

  // ACCOUNTS

  static Future<void> saveAccounts(List<Map<String, dynamic>> accounts) async {
    final box = Hive.box<String>(_accountBox);
    await box.clear();
    for (var i = 0; i < accounts.length; i++) {
      await box.put(i.toString(), jsonEncode(accounts[i]));
    }
    await _updateSyncTime();
    print('✅ Hive: ${accounts.length} accounts saved');
  }

  static List<Map<String, dynamic>> getAccounts() {
    final box = Hive.box<String>(_accountBox);
    return box.values
        .map((v) => Map<String, dynamic>.from(jsonDecode(v) as Map))
        .toList();
  }

  // LOCATIONS

  static Future<void> saveLocations(List<Map<String, dynamic>> locations) async {
    final box = Hive.box<String>(_locationBox);
    await box.clear();
    for (var i = 0; i < locations.length; i++) {
      await box.put(i.toString(), jsonEncode(locations[i]));
    }
    await _updateSyncTime();
    print('✅ Hive: ${locations.length} locations saved');
  }

  static List<Map<String, dynamic>> getLocations() {
    final box = Hive.box<String>(_locationBox);
    return box.values
        .map((v) => Map<String, dynamic>.from(jsonDecode(v) as Map))
        .toList();
  }

  // PENDING INSTALLS

  static Future<void> addPendingInstall(Map<String, dynamic> payload) async {
    final box = Hive.box<Map>(_piBox);
    final record = {
      'payload':       jsonEncode(payload),
      'tireId':        payload['tireId'],
      'vehicleId':     payload['vehicleId'],
      'wheelPosition': payload['wheelPosition'],
      'tireSerialNo':  payload['tireSerialNo'],
      'createdAt':     DateTime.now().toIso8601String(),
      'syncStatus':    'pending',
    };
    await box.add(record);
    print('✅ Hive: pending install added tire=${payload['tireId']}');
  }

  static List<Map<String, dynamic>> getPendingInstalls() {
    final box = Hive.box<Map>(_piBox);
    return box
        .toMap()
        .entries
        .where((e) => e.value['syncStatus'] == 'pending')
        .map((e) {
      final m = Map<String, dynamic>.from(e.value);
      m['_hiveKey'] = e.key;
      return m;
    })
        .toList();
  }

  static Future<void> markInstallSynced(dynamic hiveKey) async {
    final box = Hive.box<Map>(_piBox);
    final rec = box.get(hiveKey);
    if (rec == null) return;
    final updated = Map<String, dynamic>.from(rec);
    updated['syncStatus'] = 'synced';
    await box.put(hiveKey, updated);
    print('✅ Hive: pending_install key=$hiveKey marked synced');
  }

  static int getPendingInstallsCount() => getPendingInstalls().length;

  // PENDING OPERATIONS

  static Future<void> addPendingOperation({
    required String opType,
    required Map<String, dynamic> payload,
    required String endpoint,
  }) async {
    final box = Hive.box<Map>(_poBox);
    final record = {
      'opType':     opType,
      'payload':    jsonEncode(payload),
      'endpoint':   endpoint,
      'createdAt':  DateTime.now().toIso8601String(),
      'syncStatus': 'pending',
      'retryCount': 0,
    };
    await box.add(record);
    print('✅ Hive: pending operation added — $opType');
  }

  static List<Map<String, dynamic>> getPendingOperations() {
    final box = Hive.box<Map>(_poBox);
    return box
        .toMap()
        .entries
        .where((e) => e.value['syncStatus'] == 'pending')
        .map((e) {
      final m = Map<String, dynamic>.from(e.value);
      m['_hiveKey'] = e.key;
      return m;
    })
        .toList();
  }

  static Future<void> markOperationSynced(dynamic hiveKey) async {
    final box = Hive.box<Map>(_poBox);
    final rec = box.get(hiveKey);
    if (rec == null) return;
    final updated = Map<String, dynamic>.from(rec);
    updated['syncStatus'] = 'synced';
    await box.put(hiveKey, updated);
    print('✅ Hive: pending_operation key=$hiveKey marked synced');
  }

  static Future<void> incrementRetryCount(dynamic hiveKey) async {
    final box = Hive.box<Map>(_poBox);
    final rec = box.get(hiveKey);
    if (rec == null) return;
    final updated = Map<String, dynamic>.from(rec);
    updated['retryCount'] = (updated['retryCount'] ?? 0) + 1;
    await box.put(hiveKey, updated);
  }

  static int getPendingOperationsCount() => getPendingOperations().length;

  // TOTAL PENDING
  static int getTotalPendingCount() =>
      getPendingInstallsCount() + getPendingOperationsCount();

  // META
  static Future<void> _updateSyncTime() async {
    final box = Hive.box<String>(_metaBox);
    await box.put('lastSyncedAt', DateTime.now().toIso8601String());
  }

  static String? getLastSyncedAt() {
    final box = Hive.box<String>(_metaBox);
    return box.get('lastSyncedAt');
  }

  // CLEAR

  static Future<void> clearDataOnly() async {
    await Hive.box<String>(_tireBox).clear();
    await Hive.box<String>(_vehicleBox).clear();
    await Hive.box<String>(_masterBox).clear();
    await Hive.box<String>(_accountBox).clear();
    await Hive.box<String>(_locationBox).clear();
    // ✅ Cache reset
    _cachedTyreCount    = 0;
    _cachedVehicleCount = 0;
    print('✅ Hive: data cleared');
  }

  static Future<void> clearAll() async {
    await clearDataOnly();
    await Hive.box<Map>(_piBox).clear();
    await Hive.box<Map>(_poBox).clear();
    await Hive.box<String>(_metaBox).clear();
    print('✅ Hive: ALL boxes cleared');
  }

  // ─── OFFLINE VEHICLE (single record, temp negative ID) ──────────────────
  static Future<void> saveOfflineVehicle(Map<String, dynamic> vehicle) async {
    final box = Hive.box<String>(_vehicleBox);
    final key = (vehicle['vehicleId'] ?? vehicle['_tempId']).toString();
    await box.put(key, jsonEncode(vehicle));
    _cachedVehicleCount = box.length;
    print('📦 Hive: offline vehicle saved key=$key');
  }

  /// Remove offline vehicle by tempId (called after successful API sync)
  static Future<void> removeOfflineVehicle(int tempId) async {
    final box = Hive.box<String>(_vehicleBox);
    await box.delete(tempId.toString());
    _cachedVehicleCount = box.length;
    print('✅ Hive: offline vehicle removed tempId=$tempId');
  }

  // ─── OFFLINE TYRE (single record, temp negative ID) ─────────────────────
  static Future<void> saveOfflineTyre(Map<String, dynamic> tyre) async {
    final box = Hive.box<String>(_tireBox);
    final key = (tyre['tireId'] ?? tyre['_tempId']).toString();
    await box.put(key, jsonEncode(tyre));
    _cachedTyreCount = box.length;
    print('📦 Hive: offline tyre saved key=$key');
  }

  /// Remove offline tyre by tempId (called after successful API sync)
  static Future<void> removeOfflineTyre(int tempId) async {
    final box = Hive.box<String>(_tireBox);
    await box.delete(tempId.toString());
    _cachedTyreCount = box.length;
    print('✅ Hive: offline tyre removed tempId=$tempId');
  }

  // ─── GET OFFLINE PENDING VEHICLES ───────────────────────────────────────
  static List<Map<String, dynamic>> getOfflinePendingVehicles() {
    final box = Hive.box<String>(_vehicleBox);
    return box.values
        .map((v) => Map<String, dynamic>.from(jsonDecode(v) as Map))
        .where((v) => v['_offlineStatus'] == 'pending_create')
        .toList();
  }

  // ─── GET OFFLINE PENDING TYRES ───────────────────────────────────────────
  static List<Map<String, dynamic>> getOfflinePendingTyres() {
    final box = Hive.box<String>(_tireBox);
    return box.values
        .map((v) => Map<String, dynamic>.from(jsonDecode(v) as Map))
        .where((v) => v['_offlineStatus'] == 'pending_create')
        .toList();
  }

  // ─── UPDATE VEHICLE AFTER SYNC (replace temp with real ID) ──────────────
  static Future<void> replaceOfflineVehicleWithReal({
    required int tempId,
    required int realId,
    required Map<String, dynamic> realData,
  }) async {
    final box = Hive.box<String>(_vehicleBox);
    // Delete temp entry
    await box.delete(tempId.toString());
    // Save real entry
    final cleaned = Map<String, dynamic>.from(realData);
    cleaned.remove('_offlineStatus');
    cleaned.remove('_tempId');
    cleaned.remove('_createdAt');
    await box.put(realId.toString(), jsonEncode(cleaned));
    _cachedVehicleCount = box.length;
    print('✅ Hive: offline vehicle replaced tempId=$tempId → realId=$realId');
  }

  // ─── UPDATE TYRE AFTER SYNC (replace temp with real ID) ─────────────────
  static Future<void> replaceOfflineTyreWithReal({
    required int tempId,
    required int realId,
    required Map<String, dynamic> realData,
  }) async {
    final box = Hive.box<String>(_tireBox);
    await box.delete(tempId.toString());
    final cleaned = Map<String, dynamic>.from(realData);
    cleaned.remove('_offlineStatus');
    cleaned.remove('_tempId');
    cleaned.remove('_createdAt');
    await box.put(realId.toString(), jsonEncode(cleaned));
    _cachedTyreCount = box.length;
    print('✅ Hive: offline tyre replaced tempId=$tempId → realId=$realId');
  }

  // Backward-compat aliases
  static Future<void> saveTiresCompat(List<Map<String, dynamic>> t) =>
      saveTires(t);
  static Future<void> saveVehiclesCompat(List<Map<String, dynamic>> v) =>
      saveVehicles(v);
}

// Extra lookup helpers
extension HiveServiceLookup on HiveService {
  static Map<String, dynamic>? getTireById(int tireId) {
    final box = Hive.box<String>('tires');
    final raw = box.get(tireId.toString());
    if (raw == null) return null;
    return Map<String, dynamic>.from(jsonDecode(raw) as Map);
  }

  static Map<String, dynamic>? getVehicleById(int vehicleId) {
    final box = Hive.box<String>('vehicles');
    final raw = box.get(vehicleId.toString());
    if (raw == null) return null;
    return Map<String, dynamic>.from(jsonDecode(raw) as Map);
  }
}