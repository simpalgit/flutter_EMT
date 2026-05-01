import 'package:hive_flutter/hive_flutter.dart';
import '../models/offline_hive_adaptive.dart';
import '../models/offline_hive_models.dart';

// ============================================================
//  OfflineHiveService
//
//  Ek jagah se saari Hive box operations manage karo.
//  Ionic app ke SqliteManagerService ka Flutter equivalent.
//
//  BOXES:
//    masterDataBox       → MasterDataHiveModel    (typeId 2)
//    vehicleBox          → VehicleHiveModel        (typeId 3)
//    tyreBox             → TyreHiveModel           (typeId 4)
//    accountBox          → AccountHiveModel        (typeId 5)
//    locationBox         → LocationHiveModel       (typeId 6)
//    pendingOpsBox       → PendingOperationHiveModel (typeId 7)
// ============================================================

class OfflineHiveService {
  // ─── Box Names ────────────────────────────────────────────
  static const _masterBox   = 'masterDataBox';
  static const _vehicleBox  = 'vehicleBox';
  static const _tyreBox     = 'tyreBox';
  static const _accountBox  = 'accountBox';
  static const _locationBox = 'locationBox';
  static const _pendingBox  = 'pendingOpsBox';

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
      Hive.registerAdapter<PendingOperationHiveModel>(PendingOperationHiveModelAdapter());
    }

    await _openIfClosed<MasterDataHiveModel>(_masterBox);
    await _openIfClosed<VehicleHiveModel>(_vehicleBox);
    await _openIfClosed<TyreHiveModel>(_tyreBox);
    await _openIfClosed<AccountHiveModel>(_accountBox);
    await _openIfClosed<LocationHiveModel>(_locationBox);
    await _openIfClosed<PendingOperationHiveModel>(_pendingBox);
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
  static Box<MasterDataHiveModel>      get _master   => Hive.box<MasterDataHiveModel>(_masterBox);
  static Box<VehicleHiveModel>         get _vehicles => Hive.box<VehicleHiveModel>(_vehicleBox);
  static Box<TyreHiveModel>            get _tyres    => Hive.box<TyreHiveModel>(_tyreBox);
  static Box<AccountHiveModel>         get _accounts => Hive.box<AccountHiveModel>(_accountBox);
  static Box<LocationHiveModel>        get _locs     => Hive.box<LocationHiveModel>(_locationBox);
  static Box<PendingOperationHiveModel> get _pending => Hive.box<PendingOperationHiveModel>(_pendingBox);

  // ════════════════════════════════════════════════════════════
  //  MASTER DATA
  // ════════════════════════════════════════════════════════════

  /// API response save karo (ek hi entry — 'master' key)
  static Future<void> saveMasterData(Map<String, dynamic> data) async {
    final box = Hive.box<MasterDataHiveModel>(_masterBox);

    final model = MasterDataHiveModel.fromApiMap(data);

    await box.put('master', model);   // ✅ key based save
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
  static List<Map<String, dynamic>> getTireSizesByManufacturer(int manufacturerId) {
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

    await box.clear();

    final items = list.map((e) => VehicleHiveModel.fromMap(e)).toList();

    await box.addAll(items);
  }
  /// Saari vehicles (by account/location filter)
  static List<VehicleHiveModel> getVehicles({
    int? parentAccountId,
    int? locationId,
  }) {
    return _vehicles.values.where((v) {
      if (parentAccountId != null && v.parentAccountId != parentAccountId) return false;
      if (locationId != null && locationId != 0 && v.locationId != locationId) return false;
      return true;
    }).toList();
  }

  static VehicleHiveModel? getVehicleById(int vehicleId) =>
      _vehicles.get(vehicleId.toString());

  static int vehicleCount({int? parentAccountId}) {
    if (parentAccountId == null) return _vehicles.length;
    return _vehicles.values.where((v) => v.parentAccountId == parentAccountId).length;
  }

  /// Offline mein naya vehicle save karo (pending sync)
  static Future<String> saveOfflineVehicle(Map<String, dynamic> data) async {
    final tempId = -DateTime.now().millisecondsSinceEpoch; // negative = temp
    data['vehicleId'] = tempId;
    data['isPendingSync'] = true;
    final v = VehicleHiveModel.fromMap(data);
    await _vehicles.put(tempId.toString(), v);
    print('📦 Offline vehicle saved: tempId=$tempId');
    return tempId.toString();
  }

  static Future<void> deleteVehicle(int vehicleId) async {
    await _vehicles.delete(vehicleId.toString());
  }

  static Future<void> clearVehicles() async => await _vehicles.clear();

  // ════════════════════════════════════════════════════════════
  //  TYRES
  // ════════════════════════════════════════════════════════════

  static Future<void> saveTyres(List<Map<String, dynamic>> list) async {
    final box = Hive.box<TyreHiveModel>(_tyreBox);

    await box.clear();

    final items = list.map((e) => TyreHiveModel.fromMap(e)).toList();

    await box.addAll(items);
  }
  /// Saare tyres by account (All Tyres screen ke liye)
  static List<TyreHiveModel> getAllTyres({int? parentAccountId}) {
    return _tyres.values.where((t) {
      if (parentAccountId != null && t.parentAccountId != parentAccountId) return false;
      return true;
    }).toList();
  }

  /// Inventory tyres (vehicleId == null)
  static List<TyreHiveModel> getInventoryTyres({
    int? parentAccountId,
    int? locationId,
  }) {
    return _tyres.values.where((t) {
      if (t.vehicleId != null) return false;
      if (parentAccountId != null && t.parentAccountId != parentAccountId) return false;
      if (locationId != null && locationId != 0 && t.locationId != locationId) return false;
      return true;
    }).toList();
  }

  /// Vehicle pe installed tyres
  static List<TyreHiveModel> getTyresByVehicle(int vehicleId) =>
      _tyres.values.where((t) => t.vehicleId == vehicleId).toList();

  static TyreHiveModel? getTyreById(int tireId) =>
      _tyres.get(tireId.toString());

  static int tyreCount({int? parentAccountId}) {
    if (parentAccountId == null) return _tyres.length;
    return _tyres.values.where((t) => t.parentAccountId == parentAccountId).length;
  }

  /// Offline mein naya tyre save karo
  static Future<String> saveOfflineTyre(Map<String, dynamic> data) async {
    final tempId = -DateTime.now().millisecondsSinceEpoch;
    data['tireId'] = tempId;
    data['isPendingSync'] = true;
    final t = TyreHiveModel.fromMap(data);
    await _tyres.put(tempId.toString(), t);
    print('📦 Offline tyre saved: tempId=$tempId');
    return tempId.toString();
  }

  /// Tyre ki disposition update karo (install/remove ke baad)
  static Future<void> updateTyreDisposition({
    required int tireId,
    required int dispositionId,
    required String dispositionName,
    String? wheelPosition,
    int? vehicleId,
  }) async {
    final t = _tyres.get(tireId.toString());
    if (t == null) return;
    t.dispositionId = dispositionId;
    t.dispositionName = dispositionName;
    t.wheelPosition = wheelPosition;
    t.vehicleId = vehicleId;
    await t.save();
    print('🔄 Tyre disposition updated: $tireId → $dispositionName');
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
    print('📋 Pending op added: $opType [$id]');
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
    print('✅ Pending op synced: $id');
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
    print('🧹 Cleared ${synced.length} synced operations');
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
  //  CLEAR ALL (logout ke waqt)
  // ════════════════════════════════════════════════════════════

  static Future<void> clearAll() async {
    await _master.clear();
    await _vehicles.clear();
    await _tyres.clear();
    await _accounts.clear();
    await _locs.clear();
    await _pending.clear();
    print('🧹 OfflineHiveService: All boxes cleared');
  }

  // ════════════════════════════════════════════════════════════
  //  CLOSE (app close ke waqt — optional)
  // ════════════════════════════════════════════════════════════

  static Future<void> closeAll() async {
    for (final name in [_masterBox, _vehicleBox, _tyreBox, _accountBox, _locationBox, _pendingBox]) {
      if (Hive.isBoxOpen(name)) await Hive.box(name).close();
    }
  }

  // ─── private helper ───────────────────────────────────────
  static List<Map<String, dynamic>> _castList(List<Map<dynamic, dynamic>>? raw) {
    if (raw == null) return [];
    return raw.map((m) => Map<String, dynamic>.from(m)).toList();
  }
}