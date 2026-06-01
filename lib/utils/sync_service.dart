import 'package:hive_flutter/hive_flutter.dart';
import '../models/inspection_hive_model.g.dart';
import '../models/inspection_hive_models.dart';
import 'package:emtrack/utils/app_logger.dart';

/// Ek jagah se saari Hive box operations — inspection sync ke liye
class SyncHiveService {
  static const String _inspectionBoxName = 'inspectionBox';

  // ─── Box open karo (main.dart se call karo) ───────────────────────────────
  static Future<void> init() async {
    // Adapter register karo (agar pehle register nahi hua)
    if (!Hive.isAdapterRegistered(1)) {
      Hive.registerAdapter(InspectionHiveModelAdapter());
    }
    // Box open karo
    if (!Hive.isBoxOpen(_inspectionBoxName)) {
      await Hive.openBox<InspectionHiveModel>(_inspectionBoxName);
    }
  }

  static Box<InspectionHiveModel> get _box =>
      Hive.box<InspectionHiveModel>(_inspectionBoxName);

  // ─── SAVE: Naya inspection Hive me save karo (unsynced) ──────────────────
  /// Call karo jab user inspection complete kare (inspect/install/remove)
  static Future<String> saveUnsyncedInspection(
      Map<String, dynamic> data) async {
    final id = DateTime.now().millisecondsSinceEpoch.toString();
    data['id']       = id;
    data['isSynced'] = false;
    data['syncedAt'] = null;

    final model = InspectionHiveModel.fromMap(data);
    await _box.put(id, model);
    AppLogger.d('📦 Hive: Saved unsynced inspection [$id] — ${model.vehicleNumber}');
    return id;
  }

  // ─── GET: Unsynced list (isSynced == false) ───────────────────────────────
  static List<InspectionHiveModel> getUnsyncedList() {
    return _box.values.where((e) => !e.isSynced).toList()
      ..sort((a, b) => b.inspectionDate.compareTo(a.inspectionDate));
  }

  // ─── GET: Synced history list (isSynced == true) ─────────────────────────
  static List<InspectionHiveModel> getSyncedList() {
    return _box.values.where((e) => e.isSynced).toList()
      ..sort((a, b) => (b.syncedAt ?? '').compareTo(a.syncedAt ?? ''));
  }

  // ─── COUNT helpers (home dashboard ke liye) ───────────────────────────────
  static int unsyncedCount()    => getUnsyncedList().length;
  static int syncedCount()      => getSyncedList().length;
  static int pendingCount()     => _box.values.where((e) => e.status == 'P').length;
  static int approvedCount()    => _box.values.where((e) => e.status == 'A' && !e.isSynced).length;
  static int rejectedCount()    => _box.values.where((e) => e.status == 'R').length;

  /// Last synced inspection ki date return karo
  static String? lastSyncedDate() {
    final synced = getSyncedList();
    if (synced.isEmpty) return null;
    return synced.first.syncedAt;
  }

  // ─── SYNC: ek inspection ko synced mark karo ─────────────────────────────
  /// API success ke baad call karo
  static Future<void> markAsSynced(String id) async {
    final model = _box.get(id);
    if (model == null) {
      AppLogger.d('⚠️ Hive: markAsSynced — id [$id] not found');
      return;
    }
    model.isSynced = true;
    model.syncedAt = DateTime.now().toIso8601String();
    await model.save(); // HiveObject ka save() — in-place update
    AppLogger.d('✅ Hive: Marked synced [$id] — ${model.vehicleNumber}');
  }

  // ─── DELETE: Unsynced inspection delete karo ─────────────────────────────
  static Future<void> deleteInspection(String id) async {
    await _box.delete(id);
    AppLogger.d('🗑️ Hive: Deleted inspection [$id]');
  }

  // ─── STATUS UPDATE: status field update karo ─────────────────────────────
  static Future<void> updateStatus(String id, String newStatus,
      {String? rejectionReason}) async {
    final model = _box.get(id);
    if (model == null) return;
    model.status = newStatus;
    if (rejectionReason != null) model.rejectionReason = rejectionReason;
    await model.save();
    AppLogger.d('🔄 Hive: Updated status [$id] → $newStatus');
  }

  // ─── CLEAR ALL (logout ke waqt) ───────────────────────────────────────────
  static Future<void> clearAll() async {
    await _box.clear();
    AppLogger.d('🧹 Hive: inspectionBox cleared');
  }

  // ─── BOX CLOSE (app close ke waqt) ───────────────────────────────────────
  static Future<void> close() async {
    if (Hive.isBoxOpen(_inspectionBoxName)) {
      await _box.close();
    }
  }
}