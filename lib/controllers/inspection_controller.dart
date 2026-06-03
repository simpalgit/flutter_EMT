import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../models/inspection_hive_models.dart';
import '../services/inspection_service.dart';
import '../utils/app_snackbar.dart';
import 'home_controller.dart';
import 'package:emtrack/utils/app_logger.dart';

class InspectionController extends GetxController
    with GetSingleTickerProviderStateMixin {
  final InspectionService _service = InspectionService();

  late TabController tabController;

  // ─── Observable lists ──────────────────────────────────────────────────────
  final unsyncedList = <InspectionHiveModel>[].obs;
  final syncedList = <InspectionHiveModel>[].obs;

  // ─── Loading states ────────────────────────────────────────────────────────
  final isLoading = false.obs;
  final isSyncingAll = false.obs;

  // ─── Syncing state per card (id → bool) ───────────────────────────────────
  final syncingIds = <String>{}.obs;

  // ─── Counts ───────────────────────────────────────────────────────────────
  int get unsyncedCount => unsyncedList.length;
  int get syncedCount => syncedList.length;

  // ─── Network status ────────────────────────────────────────────────────────
  final isOnline = true.obs;

  @override
  void onInit() {
    super.onInit();
    final initialIndex = (Get.arguments is int) ? Get.arguments as int : 0;
    tabController =
        TabController(length: 2, vsync: this, initialIndex: initialIndex);
    _checkConnectivity();
    _listenConnectivity();
    loadData();
  }

  // ─── Connectivity ──────────────────────────────────────────────────────────
  Future<void> _checkConnectivity() async {
    final result = await Connectivity().checkConnectivity();
    isOnline.value = result != ConnectivityResult.none;
  }

  void _listenConnectivity() {
    Connectivity().onConnectivityChanged.listen((result) {
      final wasOffline = !isOnline.value;
      isOnline.value = result != ConnectivityResult.none;

      if (wasOffline && isOnline.value && unsyncedList.isNotEmpty) {
        _triggerAutoSync();
      }
    });
  }

  Future<void> _triggerAutoSync() async {
    await Future.delayed(const Duration(seconds: 2));
    if (!isOnline.value || unsyncedList.isEmpty) return;

    // ✅ OLD APP STYLE: auto-sync silently, sirf success toast
    try {
      final result = await _service.syncAll();
      await loadData();
      _refreshHomeCount();
      final success = result['success'] ?? 0;
      if (success > 0) {
        Get.snackbar(
          'Auto-Sync Complete',
          '$success inspection(s) synced.',
          snackPosition: SnackPosition.TOP,
          backgroundColor: Colors.green,
          colorText: Colors.white,
          duration: const Duration(seconds: 3),
        );
      }
      // ✅ OLD APP STYLE: fail pe koi popup nahi
    } catch (e) {
      AppLogger.d('⚠️ Auto-sync error: $e');
    }
  }

  // ─── Hive se data load karo ───────────────────────────────────────────────
  Future<void> loadData() async {
    isLoading.value = true;
    try {
      unsyncedList.value = await _service.getUnsyncedInspections();
      syncedList.value = await _service.getSyncedInspections();
      AppLogger.d('📋 Loaded — Unsynced: ${unsyncedList.length}, Synced: ${syncedList.length}');
      _refreshHomeCount();
    } catch (e) {
      AppLogger.d('❌ loadData error: $e');
    } finally {
      isLoading.value = false;
    }
  }

  void _refreshHomeCount() {
    try {
      if (!Get.isRegistered<HomeController>()) return;
      final hc = Get.find<HomeController>();

      if (hc.isSyncing.value) return;

      hc.unsyncedInspectionCount.value = unsyncedList.length;
      hc.syncedInspectionCount.value = syncedList.length;

      if (hc.homeData.value != null) {
        hc.homeData.value = hc.homeData.value!.copyWith(
          unsyncedInspections: unsyncedList.length,
          syncedInspections: syncedList.length,
        );
      }
      hc.homeData.refresh();
    } catch (_) {}
  }

  // ─── Single inspection sync ────────────────────────────────────────────────
  // OLD APP STYLE: fire karo, turant return, koi failed/retry popup nahi.
  // Success toast dikhao, fail silently — next sync pe retry hoga auto.
  Future<void> syncSingle(InspectionHiveModel inspection) async {
    if (!isOnline.value) {
      Get.snackbar(
        'No Internet',
        'Please connect to internet to sync inspections.',
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.red.shade700,
        colorText: Colors.white,
      );
      return;
    }

    syncingIds.add(inspection.id);

    try {
      final ok = await _service.syncInspection(inspection);
      await loadData();
      _refreshHomeCount();
      if (ok) {
        AppSnackbar.success(
          'Inspection synced successfully.',
          title: 'Synced',
        );
      }
      // ✅ OLD APP STYLE: fail hone par koi popup nahi — silently skip
    } catch (e) {
      AppLogger.d('❌ syncSingle error: $e');
      // ✅ OLD APP STYLE: exception pe bhi koi popup nahi
    } finally {
      syncingIds.remove(inspection.id);
    }
  }

  // ─── Saare unsynced sync karo ─────────────────────────────────────────────
  // OLD APP STYLE: fire & forget — sab API calls fire karo, ek success toast,
  // koi "Sync Failed" / "Partial Sync" popup nahi.
  Future<void> syncAll() async {
    if (!isOnline.value) {
      Get.snackbar(
        'No Internet',
        'Please connect to internet to sync inspections.',
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.red.shade700,
        colorText: Colors.white,
      );
      return;
    }

    if (unsyncedList.isEmpty) return;

    isSyncingAll.value = true;

    try {
      final result = await _service.syncAll();
      await loadData();
      _refreshHomeCount();

      final success = result['success'] ?? 0;
      // ✅ OLD APP STYLE: sirf success toast — no failed/retry popup
      if (success > 0) {
        AppSnackbar.success(
          '$success inspection(s) synced successfully.',
          title: 'Sync Successful',
        );
      }
      // ✅ OLD APP STYLE: fail ya partial fail pe koi popup nahi
    } catch (e) {
      AppLogger.d('❌ syncAll error: $e');
      // ✅ OLD APP STYLE: exception pe bhi koi popup nahi
      await loadData();
      _refreshHomeCount();
    } finally {
      isSyncingAll.value = false;
    }
  }

  // ─── Inspection delete karo ───────────────────────────────────────────────
  Future<void> deleteInspection(InspectionHiveModel inspection) async {
    await _service.deleteInspection(inspection.id);
    await loadData();
    _refreshHomeCount();
    Get.snackbar(
      'Deleted',
      'Inspection for ${inspection.vehicleNumber} deleted.',
      snackPosition: SnackPosition.TOP,
      backgroundColor: Colors.red.shade700,
      colorText: Colors.white,
    );
  }

  String formatDate(String isoDate) {
    try {
      final dt = DateTime.parse(isoDate).toLocal();
      final months = [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
      ];
      final h =
      dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
      final m = dt.minute.toString().padLeft(2, '0');
      final am = dt.hour >= 12 ? 'PM' : 'AM';
      return '${dt.day} ${months[dt.month - 1]} ${dt.year}, $h:$m $am';
    } catch (_) {
      return isoDate;
    }
  }

  @override
  void onClose() {
    tabController.dispose();
    super.onClose();
  }
}