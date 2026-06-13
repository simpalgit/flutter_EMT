import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../models/inspection_hive_models.dart';
import '../services/inspection_service.dart';
import '../utils/app_snackbar.dart';
import 'home_controller.dart';
import 'package:emtrack/utils/app_logger.dart';

Future<Map<String, int>> _syncAllInIsolate(bool _) async {
  final svc = InspectionService();
  return svc.syncAll();
}

Future<bool> syncSingleInIsolate(Map<String, dynamic> args) async {
  return false;
}

class InspectionController extends GetxController
    with GetSingleTickerProviderStateMixin {
  final InspectionService _service = InspectionService();

  late TabController tabController;

  final unsyncedList = <InspectionHiveModel>[].obs;
  final syncedList = <InspectionHiveModel>[].obs;

  final isLoading = false.obs;
  final isSyncingAll = false.obs;

  final syncingIds = <String>{}.obs;

  int get unsyncedCount => unsyncedList.length;
  int get syncedCount => syncedList.length;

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

  Future<void> _checkConnectivity() async {
    final result = await Connectivity().checkConnectivity();
    isOnline.value = result.any((r) => r != ConnectivityResult.none);
  }

  void _listenConnectivity() {
    Connectivity().onConnectivityChanged.listen((result) {
      final wasOffline = !isOnline.value;
      isOnline.value = result.any((r) => r != ConnectivityResult.none);

      if (wasOffline && isOnline.value && unsyncedList.isNotEmpty) {
        _triggerAutoSync();
      }
    });
  }

  Future<void> _triggerAutoSync() async {
    await Future.delayed(const Duration(seconds: 2));
    if (!isOnline.value || unsyncedList.isEmpty) return;

    try {
      final result = await compute(_syncAllInIsolate, true);
      await loadData();
      _refreshHomeCount();
      final success = result['success'] ?? 0;
      if (success > 0) {
        AppSnackbar.success(
          'All Vehicle inspections synced successfully.',
          title: 'Syncing Successful.',
        );
      }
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
      AppLogger.d(
          '📋 Loaded — Unsynced: ${unsyncedList.length}, Synced: ${syncedList.length}');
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

  // ✅ FIXED: UI lock completely removed, user jitni baar chahe click kar sakta hai
  Future<void> syncSingle(InspectionHiveModel inspection) async {
    if (!isOnline.value) {
      _showSyncUnsuccessfulToast(
        'A Vehicle inspections unsynced successful.',
      );
      return;
    }

    syncingIds.add(inspection.id);

    // ✅ FIX: Ek pura frame paint hone do taaki loader turant screen pe dikhe.
    // Iske bina, agla heavy/sync kaam UI thread ko turant occupy kar leta tha
    // aur tap "freeze" jaisa lagta tha (loader baad mein, dusre tap par dikhta tha).
    await WidgetsBinding.instance.endOfFrame;

    try {
      final ok = await _service.syncInspection(inspection);
      await loadData();
      _refreshHomeCount();

      if (ok) {
        _showSyncSuccessfulToast(
          'All Vehicle inspections synced successfully.',
        );
      }
    } catch (e) {
      AppLogger.d('❌ syncSingle error: $e');
    } finally {
      syncingIds.remove(inspection.id);
    }
  }

  // ✅ FIXED: UI unblocked completely so that click action never freezes execution thread
  Future<void> syncAll() async {
    if (!isOnline.value) {
      // ─── OFFLINE: Old app exact message hamesha fire hoga bina UI lock kiye ───
      _showSyncUnsuccessfulToast(
        'ALL Vehicle inspections unsynced successful.',
      );
      return;
    }

    if (unsyncedList.isEmpty) return;

    isSyncingAll.value = true;

    // ✅ FIX: Ek pura frame paint hone do taaki "Sync All" loader turant dikhe.
    // Pehle yahan sirf `Future.delayed(Duration.zero)` tha jo ek microtask
    // skip karta tha, par ek pura frame render hone ki guarantee nahi deta.
    // Isliye loader render hone se pehle hi heavy sync kaam shuru ho jaata
    // tha aur UI freeze jaisa feel hota tha — tap "lost" lagta tha.
    await WidgetsBinding.instance.endOfFrame;

    try {
      final result = await _runSyncInBackground();

      await loadData();
      _refreshHomeCount();

      final success = result['success'] ?? 0;

      if (success > 0 || unsyncedList.isEmpty) {
        _showSyncSuccessfulToast(
          'All Vehicle inspections synced successfully.',
        );
      }
    } catch (e) {
      AppLogger.d('❌ syncAll error: $e');
      await loadData();
      _refreshHomeCount();
    } finally {
      isSyncingAll.value = false;
    }
  }

  // Background mein sync karo — UI ko frame yield (syncAll mein) pehle hi mil gaya hai
  Future<Map<String, int>> _runSyncInBackground() async {
    return _service.syncAll();
  }

  // ─── OLD APP STYLE POP MESSAGES ──────────────────────────────────────────
  void _showSyncSuccessfulToast(String body) {
    Get.snackbar(
      'Syncing Successful.',
      body,
      backgroundColor: Colors.green.shade700,
      colorText: Colors.white,
      snackPosition: SnackPosition.TOP,
      margin: const EdgeInsets.all(10),
      borderRadius: 8,
      duration: const Duration(seconds: 3),
      icon: const Icon(Icons.check_circle, color: Colors.white),
    );
  }

  void _showSyncUnsuccessfulToast(String body) {
    Get.snackbar(
      'Syncing UnSuccessful.',
      body,
      backgroundColor: Colors.red.shade700, // ✅ Fixed background to red for unsuccess toast
      colorText: Colors.white,
      snackPosition: SnackPosition.TOP,
      margin: const EdgeInsets.all(10),
      borderRadius: 8,
      duration: const Duration(seconds: 3),
      icon: const Icon(Icons.error, color: Colors.white),
    );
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