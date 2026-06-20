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
      // ✅ FIX: compute() (isolate) hataya — Hive isolate-safe nahi hai.
      // Seedha main thread mein syncAll() call karo, old app jaise.
      final result = await _service.syncAll();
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

  // ✅ FIX (6-8 taps bug): pehle yahan `if (!isOnline.value) return;` tha —
  // connectivity_plus ka isOnline flag sirf WiFi/Mobile-data CONNECTED hai
  // ya nahi batata hai, REAL internet hai ya nahi ye check nahi karta, aur
  // kabhi-kabhi stale (purana/galat) value rakhta hai jab tak listener
  // dobara fire na ho. Isliye actual internet on hone ke baad bhi pehla
  // click silently kuch nahi karta tha (sirf ek "unsuccessful" toast),
  // aur user ko 6-8 baar tap karna padta tha jab tak listener update na ho.
  // Fix: ab seedha sync attempt karo — agar real mein internet nahi hai
  // toh http call khud fail/timeout hoga aur false return karega, jo already
  // handle hota hai (item unsynced hi rehta hai). Single tap = sync turant
  // start.
  Future<void> syncSingle(InspectionHiveModel inspection) async {
    syncingIds.add(inspection.id);

    await WidgetsBinding.instance.endOfFrame;

    try {
      final ok = await _service.syncInspection(inspection);
      await loadData();
      _refreshHomeCount();

      if (ok) {
        _showSyncSuccessfulToast(
          'A Vehicle inspections synced successfully.',
        );
      } else {
        _showSyncUnsuccessfulToast(
          'A Vehicle inspections unsynced successful.',
        );
      }
    } catch (e) {
      AppLogger.d('❌ syncSingle error: $e');
    } finally {
      syncingIds.remove(inspection.id);
    }
  }

  // ✅ FIX (6-8 taps bug): same wajah se syncAll() ka isOnline gate bhi hataya.
  Future<void> syncAll() async {
    if (unsyncedList.isEmpty) return;

    isSyncingAll.value = true;

    await WidgetsBinding.instance.endOfFrame;

    try {
      // ✅ FIX: Old app jaisa — seedha syncAll() await karo, koi isolate nahi.
      // compute() Hive ke saath kaam nahi karta — isliye sync "Syncing..." mein
      // phansa rehta tha. Ab direct call se 1–2 sec mein complete ho jaata hai.
      final result = await _service.syncAll();

      await loadData();
      _refreshHomeCount();

      final success = result['success'] ?? 0;

      if (success > 0 || unsyncedList.isEmpty) {
        _showSyncSuccessfulToast(
          'All Vehicle inspections synced successfully.',
        );
      } else {
        _showSyncUnsuccessfulToast(
          'ALL Vehicle inspections unsynced successful.',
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

  // ✅ REMOVED: _runSyncInBackground() — ye isolate use karta tha jo Hive ke
  // saath incompatible hai. Direct _service.syncAll() use karo.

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
      backgroundColor: Colors.green.shade700,
      colorText: Colors.white,
      snackPosition: SnackPosition.TOP,
      margin: const EdgeInsets.all(10),
      borderRadius: 8,
      duration: const Duration(seconds: 3),
      icon: const Icon(Icons.error, color: Colors.white),
    );
  }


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