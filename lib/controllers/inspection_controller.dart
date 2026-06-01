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

      // ✅ Home bhi update karo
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
// ✅ KEY FIX: loadData ke baad HomeController ko override mat karo
// agar HomeController ne already instant update kiya hai
  Future<void> loadData() async {
    isLoading.value = true;
    try {
      unsyncedList.value = await _service.getUnsyncedInspections();
      syncedList.value = await _service.getSyncedInspections();
      AppLogger.d('📋 Loaded — Unsynced: ${unsyncedList.length}, Synced: ${syncedList.length}');

      // ✅ Sirf tab HomeController update karo jab InspectionController
      // khud active hai (Home se sync ke baad nahi)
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

      // ✅ FIX: Agar HomeController sync chal raha hai toh override mat karo
      if (hc.isSyncing.value) return; // ← YEH LINE ADD KARO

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
  // ─── Single inspection sync (Optimistic instant update) ──────────────────
  Future<void> syncSingle(InspectionHiveModel inspection) async {
    if (!isOnline.value) {
      _showOfflineSnack();
      return;
    }

    syncingIds.add(inspection.id);

    // ✅ INSTANT UI UPDATE — InspectionController list turant update
    unsyncedList.remove(inspection);
    syncedList.insert(0, inspection);

    // ✅ HomeController bhi INSTANTLY update — Hive ka wait nahi
    _refreshHomeCount();

    // Background mein API call
    _service.syncInspection(inspection).then((ok) {
      if (!ok) {
        // ❌ API fail — rollback karo
        syncedList.remove(inspection);
        unsyncedList.insert(0, inspection);
        _refreshHomeCount();
        _showSyncFailSnack(inspection.vehicleNumber);
      }
      // Real Hive data se refresh (background, silent)
      loadData();
    }).catchError((e) {
      // ❌ Exception — rollback karo
      syncedList.remove(inspection);
      unsyncedList.insert(0, inspection);
      _refreshHomeCount();
      _showSyncFailSnack(inspection.vehicleNumber);
    }).whenComplete(() {
      syncingIds.remove(inspection.id);
    });
  }

  // ─── Saare unsynced sync karo (Optimistic instant update) ────────────────
  Future<void> syncAll() async {
    if (!isOnline.value) {
      _showOfflineSnack();
      return;
    }

    if (unsyncedList.isEmpty) return;

    isSyncingAll.value = true;

    // ✅ INSTANT UI UPDATE — saari unsynced items turant synced mein move karo
    final movedItems = List<InspectionHiveModel>.from(unsyncedList);
    unsyncedList.clear();
    syncedList.insertAll(0, movedItems);

    // ✅ HomeController bhi INSTANTLY update — Hive ka wait nahi
    _refreshHomeCount();

    // ✅ Snackbar turant dikhao
    AppSnackbar.success(
      'ALL Vehicle inspection synced successful',
      title: 'Syncing Successful.',
    );

    // Background mein actual API call
    _service.syncAll().then((result) {
      final success = result['success'] ?? 0;
      final failed = result['failed'] ?? 0;

      if (failed > 0) {
        // ❌ Kuch fail hua — real Hive data se refresh karo
        loadData().then((_) => _refreshHomeCount());
        AppSnackbar.success(
          'ALL Vehicle inspection unsynced successful.',
          title: 'Syncing UnSuccessful.',
        );
      } else {
        // ✅ Sab success — silent refresh
        loadData().then((_) => _refreshHomeCount());
      }
    }).catchError((e) {
      // ❌ Exception — rollback karo
      unsyncedList.addAll(movedItems);
      syncedList.removeWhere((i) => movedItems.contains(i));
      _refreshHomeCount();
      AppSnackbar.success(
        'ALL Vehicle inspection unsynced successful.',
        title: 'Syncing UnSuccessful.',
      );
    }).whenComplete(() {
      isSyncingAll.value = false;
    });
  }

  // ✅ KEY FIX: Direct list.length se HomeController instantly update karo
  // Hive read nahi — zero delay
  // void _refreshHomeCount() {
  //   try {
  //     if (!Get.isRegistered<HomeController>()) return;
  //     final hc = Get.find<HomeController>();
  //
  //     // ✅ Direct assign — no Hive, no async, no delay
  //     hc.unsyncedInspectionCount.value = unsyncedList.length;
  //     hc.syncedInspectionCount.value = syncedList.length;
  //
  //     // ✅ homeData bhi turant update karo taaki Obx rebuild ho
  //     if (hc.homeData.value != null) {
  //       hc.homeData.value = hc.homeData.value!.copyWith(
  //         unsyncedInspections: unsyncedList.length,
  //         syncedInspections: syncedList.length,
  //       );
  //     }
  //     hc.homeData.refresh();
  //   } catch (_) {}
  // }

  // ─── Inspection delete karo ───────────────────────────────────────────────
  Future<void> deleteInspection(InspectionHiveModel inspection) async {
    await _service.deleteInspection(inspection.id);
    await loadData();
    // ✅ Delete ke baad bhi home update karo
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
    // Optional: fail snackbar dikhao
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