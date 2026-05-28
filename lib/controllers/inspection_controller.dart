import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../models/inspection_hive_models.dart';
import '../services/inspection_service.dart';
import '../utils/app_snackbar.dart';
import 'home_controller.dart';

class InspectionController extends GetxController
    with GetSingleTickerProviderStateMixin {
  final InspectionService _service = InspectionService();

  late TabController tabController;

  // ─── Observable lists ─────────────────────────────────────────────────────
  final unsyncedList = <InspectionHiveModel>[].obs;
  final syncedList   = <InspectionHiveModel>[].obs;


  // ─── Loading states ────────────────────────────────────────────────────────
  final isLoading     = false.obs;
  final isSyncingAll  = false.obs;

  // ─── Syncing state per card (vehicleId → bool) ────────────────────────────
  final syncingIds = <String>{}.obs;

  // ─── Counts (home dashboard ko bhi update karna ho to yahan se lo) ────────
  int get unsyncedCount  => unsyncedList.length;
  int get syncedCount    => syncedList.length;

  // ─── Network status ────────────────────────────────────────────────────────
  final isOnline = true.obs;

  @override
  void onInit() {
    super.onInit();
    // Argument se initial tab decide karo (0 = Unsynced, 1 = Synced)
    final initialIndex = (Get.arguments is int) ? Get.arguments as int : 0;
    tabController = TabController(length: 2, vsync: this, initialIndex: initialIndex);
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

      // ✅ Auto-sync: Internet wapas aaya to automatically sync karo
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

      try {
        if (Get.isRegistered<HomeController>()) {
          Get.find<HomeController>().refreshCounts();
        }
      } catch (_) {}

      final success = result['success'] ?? 0;
      final failed  = result['failed']  ?? 0;

      if (failed == 0 && success > 0) {
      } else if (success > 0 && failed > 0) {
        Get.snackbar(
          'Partial Auto-Sync',
          '\$success synced, \$failed still pending.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Colors.orange,
          colorText: Colors.white,
          duration: const Duration(seconds: 4),
        );
      }
    } catch (e) {
      print('⚠️ Auto-sync error: \$e');
    }
  }

    // ─── Data load karo Hive se ───────────────────────────────────────────────
  Future<void> loadData() async {
    isLoading.value = true;
    try {
      unsyncedList.value = await _service.getUnsyncedInspections();
      syncedList.value   = await _service.getSyncedInspections();
      print('📋 Loaded — Unsynced: ${unsyncedList.length}, Synced: ${syncedList.length}');
    } catch (e) {
      print('❌ loadData error: $e');
    } finally {
      isLoading.value = false;
    }
  }

  // ─── Single inspection sync karo ──────────────────────────────────────────
  Future<void> syncSingle(InspectionHiveModel inspection) async {
    if (!isOnline.value) {
      _showOfflineSnack();
      return;
    }

    syncingIds.add(inspection.id);

    try {
      final ok = await _service.syncInspection(inspection);
      if (ok) {
        await loadData();
        // Sync hone ke turant baad Home controller ko update karein
        if (Get.isRegistered<HomeController>()) {
          Get.find<HomeController>().refreshCounts();
        await loadData(); // list refresh karo
      }} else {
        _showSyncFailSnack(inspection.vehicleNumber);
      }
    } catch (e) {
      _showSyncFailSnack(inspection.vehicleNumber);
    } finally {
      syncingIds.remove(inspection.id);
    }
  }

  // ─── Saare unsynced sync karo ──────────────────────────────────────────────
// ─── Saare unsynced sync karo ──────────────────────────────────────────────
  Future<void> syncAll() async {
    if (!isOnline.value) {
      _showOfflineSnack();
      return;
    }

    if (unsyncedList.isEmpty) return;

    isSyncingAll.value = true;
    try {
      final result = await _service.syncAll();
      final success = result['success'] ?? 0;
      final failed  = result['failed']  ?? 0;

      await loadData();

      // Home count refresh
      if (Get.isRegistered<HomeController>()) {
        Get.find<HomeController>().refreshCounts();
      }

      // ✅ Ab yahan AppSnackbar ka use karein jaisa Home screen pe hai
      if (failed == 0 && success > 0) {
        AppSnackbar.success(
          "ALL Vehicle inspection unsynced successful.",
          title: 'Syncing UnSuccessful.',
        );
      } else if (success > 0 && failed > 0) {
        AppSnackbar.success(
          "ALL Vehicle inspection unsynced successful.",
          title: 'Syncing UnSuccessful.',
        );
      } else if (failed > 0) {
        AppSnackbar.success(
          "ALL Vehicle inspection synced successful",
          title: 'Syncing Successful.',
        );
      }
    } catch (e) {
      AppSnackbar.success(
        "ALL Vehicle inspection unsynced successful.",
        title: 'Syncing UnSuccessful.',
      );
    } finally {
      isSyncingAll.value = false;
    }
  }
  // ─── Inspection delete karo ────────────────────────────────────────────────
  Future<void> deleteInspection(InspectionHiveModel inspection) async {
    await _service.deleteInspection(inspection.id);
    await loadData();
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
  }

  /// Formatted date string for display
  String formatDate(String isoDate) {
    try {
      final dt = DateTime.parse(isoDate).toLocal();
      final months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
      final h  = dt.hour   > 12 ? dt.hour   - 12 : (dt.hour   == 0 ? 12 : dt.hour);
      final m  = dt.minute.toString().padLeft(2, '0');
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