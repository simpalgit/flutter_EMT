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

    Get.snackbar(
      'Internet Connected',
      'Auto-syncing ${unsyncedList.length} pending inspection(s)...',
      snackPosition: SnackPosition.TOP,
      backgroundColor: Colors.blue.shade700,
      colorText: Colors.white,
      duration: const Duration(seconds: 3),
    );

    try {
      final result = await _service.syncAll();
      await loadData();
      _refreshHomeCount();

      final success = result['success'] ?? 0;
      final failed = result['failed'] ?? 0;

      if (success > 0 && failed > 0) {
        Get.snackbar(
          'Partial Auto-Sync',
          '$success synced, $failed still pending.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Colors.orange,
          colorText: Colors.white,
          duration: const Duration(seconds: 4),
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
  // FIX: Pehle API call karo, SUCCESS hone par hi Synced tab mein move karo.
  // Loader tab tak ghoomega jab tak actual API response nahi aata.
  Future<void> syncSingle(InspectionHiveModel inspection) async {
    if (!isOnline.value) {
      _showOfflineSnack();
      return;
    }

    // ✅ Loader start karo — response aane tak button spin karega
    syncingIds.add(inspection.id);

    try {
      final ok = await _service.syncInspection(inspection);

      if (ok) {
        // ✅ API success — ab Hive mein bhi synced hai, fresh load karo
        await loadData();
        _refreshHomeCount();
        AppSnackbar.success(
          'Inspection synced successfully.',
          title: 'Synced ✅',
        );
      } else {
        // ❌ API fail — item Unsynced mein hi rehti hai, UI nahi badle
        _showSyncFailSnack(inspection.vehicleNumber);
      }
    } catch (e) {
      AppLogger.d('❌ syncSingle error: $e');
      _showSyncFailSnack(inspection.vehicleNumber);
    } finally {
      // ✅ Loader hamesha band hoga — chahe success ho ya fail
      syncingIds.remove(inspection.id);
    }
  }

  // ─── Saare unsynced sync karo ─────────────────────────────────────────────
  // FIX: isSyncingAll = true tab se false hoga jab actual API calls complete
  // hon. Loader poori sync complete hone tak ghoomega.
  Future<void> syncAll() async {
    if (!isOnline.value) {
      _showOfflineSnack();
      return;
    }

    if (unsyncedList.isEmpty) return;

    // ✅ Loader start karo — poori API process complete hone tak
    isSyncingAll.value = true;

    try {
      // ✅ Actual API calls await karo — loader tab tak chalega
      final result = await _service.syncAll();

      final success = result['success'] ?? 0;
      final failed = result['failed'] ?? 0;

      // ✅ API complete hone ke baad fresh Hive data load karo
      await loadData();
      _refreshHomeCount();

      if (failed == 0 && success > 0) {
        // ✅ Sab success
        AppSnackbar.success(
          '$success vehicle inspection(s) synced successfully.',
          title: 'Sync Successful ✅',
        );
      } else if (success > 0 && failed > 0) {
        // ⚠️ Partial success
        Get.snackbar(
          'Partial Sync',
          '$success synced, $failed failed. Tap sync again to retry.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Colors.orange,
          colorText: Colors.white,
          duration: const Duration(seconds: 5),
        );
      } else {
        // ❌ Sab fail
        Get.snackbar(
          'Sync Failed',
          'Could not sync inspections. Please try again.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Colors.red.shade700,
          colorText: Colors.white,
          duration: const Duration(seconds: 4),
        );
      }
    } catch (e) {
      AppLogger.d('❌ syncAll error: $e');
      // ❌ Exception — data reload karo taaki accurate state dikhe
      await loadData();
      _refreshHomeCount();
      Get.snackbar(
        'Sync Error',
        'An error occurred during sync. Please try again.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red.shade700,
        colorText: Colors.white,
        duration: const Duration(seconds: 4),
      );
    } finally {
      // ✅ Loader hamesha band hoga — chahe success ho ya fail ya exception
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

  // ─── Helpers ───────────────────────────────────────────────────────────────
  void _showOfflineSnack() {
    Get.snackbar(
      'No Internet',
      'Please connect to internet to sync inspections.',
      snackPosition: SnackPosition.TOP,
      backgroundColor: Colors.red.shade700,
      colorText: Colors.white,
    );
  }

  void _showSyncFailSnack(String vehicleNo) {
    Get.snackbar(
      'Sync Failed',
      'Could not sync inspection for $vehicleNo. Please try again.',
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: Colors.red.shade700,
      colorText: Colors.white,
      duration: const Duration(seconds: 4),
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