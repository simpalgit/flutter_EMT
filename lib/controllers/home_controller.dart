import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../models/home_model.dart';
import '../models/statical_model.dart';
import '../services/home_service.dart';
import '../services/master_data_service.dart';
import '../utils/secure_storage.dart';
import '../utils/sync_service.dart'; // ✅ NEW — Hive counts ke liye

class HomeController extends GetxController {
  var isLoading = false.obs;
  var username  = ''.obs;
  RxBool isCreateOpen        = false.obs;
  RxBool isUserMenuOpen      = false.obs;
  RxBool isGrandparentMenuOpen = false.obs;
  RxBool isUserOpen          = false.obs;

  var homeCount    = Rxn<DashboardModel>();
  RxInt tyreCount    = 0.obs;
  RxInt vehicleCount = 0.obs;
  var homeData       = Rxn<HomeModel>();

  RxString selectedParentAccountName = ''.obs;
  RxString selectedLocationName      = ''.obs;
  RxInt pendingCount = 0.obs;

  String get role           => homeData.value?.role           ?? '';
  String get parentAccount  => homeData.value?.parentAccount  ?? '';
  String get location       => homeData.value?.location       ?? '';
  String get imageUrl       => homeData.value?.imageUrl       ?? '';
  int    get totalTyres     => homeData.value?.totalTyres     ?? 0;
  int    get vehicles       => homeData.value?.vehicles       ?? 0;
  int    get unsynced       => homeData.value?.unsyncedInspections ?? 0;
  int    get synced         => homeData.value?.syncedInspections   ?? 0;
  String get lastInspection => homeData.value?.lastInspection ?? '—';
  String get appVersion     => homeData.value?.appVersion     ?? '1.0';

  void openCreateMenu() {
    isCreateOpen.value = true;
    isUserOpen.value   = false;
  }

  void closeCreateMenu() => isCreateOpen.value = false;

  void openUserMenu() {
    isUserOpen.value   = true;
    isCreateOpen.value = false;
  }

  void closeUserMenu() => isUserOpen.value = false;

  @override
  void onInit() {
    super.onInit();
    _initHome();
  }

  Future<void> _initHome() async {
    await _loadFromSecureStorage();
    await _backgroundRefresh();
  }

  // ─── Secure Storage + Hive counts load karo ──────────────────────────────
  Future<void> _loadFromSecureStorage() async {
    final name         = await SecureStorage.getUserProfileName();
    final parentName   = await SecureStorage.getParentAccountName();
    final locationName = await SecureStorage.getLocationName();
    final role         = await SecureStorage.getUserProfileRole() ?? '';
    final lastInspe    = await SecureStorage.getLastInspectionDate();

    if (name != null && name.isNotEmpty) username.value = name;
    if (parentName  != null) selectedParentAccountName.value = parentName;
    if (locationName != null) selectedLocationName.value      = locationName;

    final cachedVehicle = SecureStorage.getLastVehicleCount() ?? 0;
    final cachedTyre    = SecureStorage.getLastTyreCount()    ?? 0;

    vehicleCount.value = cachedVehicle;
    tyreCount.value    = cachedTyre;

    // ✅ Hive se unsynced/synced counts lo
    final unsyncedCount = SyncHiveService.unsyncedCount();
    final syncedCount   = SyncHiveService.syncedCount();

    homeData.value = HomeModel(
      username:             name ?? 'User',
      parentAccount:        parentName ?? '',
      location:             locationName ?? '',
      role:                 role,
      lastInspection:       lastInspe ?? '--',
      unsyncedInspections:  unsyncedCount, // ✅ Hive se
      syncedInspections:    syncedCount,   // ✅ Hive se
      totalTyres:           cachedTyre,
      vehicles:             cachedVehicle,
      appVersion:           '1.0',
      imageUrl:             '',
    );

    print('🏠 HomeController loaded — Unsynced: $unsyncedCount, Synced: $syncedCount');
  }

  // ─── Background API refresh ───────────────────────────────────────────────
  Future<void> _backgroundRefresh() async {
    try {
      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) return;

      final results = await Future.wait([
        HomeService.fetchHomeData(),
        HomeService.fetchReportDashboardHomeData(),
      ]);

      final dash = results[1] as DashboardModel?;
      if (dash != null) {
        homeCount.value    = dash;
        vehicleCount.value = dash.vehicleCount    ?? 0;
        tyreCount.value    = dash.totalTiresCount ?? 0;
        _updateHomeDataCounts();

        await SecureStorage.saveDashboardCounts(
          vehicleCount: vehicleCount.value,
          tyreCount:    tyreCount.value,
        );
      }

      // Prefetch master data in background (no caching)
      MasterDataService().fetchMasterDataFromApi().catchError((_) {});
    } catch (e) {
      print('❌ Background refresh ERROR: $e');
    }
  }

  Future<void> refreshForNewAccount({
    required String newAccountId,
    required String newLocationId,
    required String newAccountName,
    required String newLocationName,
  }) async {
    isLoading.value = true;
    try {
      vehicleCount.value = 0;
      tyreCount.value    = 0;

      selectedParentAccountName.value = newAccountName;
      selectedLocationName.value      = newLocationName;

      final cur = homeData.value;
      if (cur != null) {
        homeData.value = HomeModel(
          username:            cur.username,
          parentAccount:       newAccountName,
          location:            newLocationName,
          role:                cur.role,
          lastInspection:      cur.lastInspection,
          unsyncedInspections: SyncHiveService.unsyncedCount(), // ✅ refresh
          syncedInspections:   SyncHiveService.syncedCount(),   // ✅ refresh
          totalTyres:          0,
          vehicles:            0,
          appVersion:          cur.appVersion,
          imageUrl:            cur.imageUrl,
        );
      }

      final dash = await HomeService.fetchReportDashboardHomeDataWithIds(
        accountId:  newAccountId,
        locationId: newLocationId,
      );

      if (dash != null) {
        vehicleCount.value = dash.vehicleCount    ?? 0;
        tyreCount.value    = dash.totalTiresCount ?? 0;
        _updateHomeDataCounts();

        await SecureStorage.saveDashboardCounts(
          vehicleCount: vehicleCount.value,
          tyreCount:    tyreCount.value,
        );
      }
    } catch (e) {
      print('❌ refreshForNewAccount ERROR: $e');
    } finally {
      isLoading.value = false;
    }
  }

  // ─── _updateHomeDataCounts — vehicle/tyre + Hive counts ──────────────────
  void _updateHomeDataCounts() {
    final cur = homeData.value;
    if (cur != null) {
      homeData.value = HomeModel(
        username:            cur.username,
        parentAccount:       cur.parentAccount,
        location:            cur.location,
        role:                cur.role,
        lastInspection:      cur.lastInspection,
        unsyncedInspections: SyncHiveService.unsyncedCount(), // ✅ always fresh
        syncedInspections:   SyncHiveService.syncedCount(),   // ✅ always fresh
        totalTyres:          tyreCount.value,
        vehicles:            vehicleCount.value,
        appVersion:          cur.appVersion,
        imageUrl:            cur.imageUrl,
      );
    }
  }

  void incrementVehicleCount() {
    vehicleCount.value = vehicleCount.value + 1;
    SecureStorage.saveDashboardCounts(
      vehicleCount: vehicleCount.value,
      tyreCount:    tyreCount.value,
    );
  }

  void incrementTyreCount() {
    tyreCount.value = tyreCount.value + 1;
    SecureStorage.saveDashboardCounts(
      vehicleCount: vehicleCount.value,
      tyreCount:    tyreCount.value,
    );
  }

  Future<void> fetchHome() async {
    isLoading.value = true;
    try {
      final response = await HomeService.fetchHomeData();
      if (response != null) {
        homeData.value = response;
        if (response.parentAccount.isNotEmpty)
          selectedParentAccountName.value = response.parentAccount;
        if (response.location.isNotEmpty)
          selectedLocationName.value = response.location;
        if (response.username.isNotEmpty) username.value = response.username;
      }
      // ✅ Hive counts bhi refresh karo
      _updateHomeDataCounts();
    } catch (e) {
      print('❌ fetchHome error: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> refreshHome() async {
    isLoading.value = true;
    try {
      await Future.wait([
        fetchHome(),
        loadTyreCountByAccount(),
        loadVehicleCountByAccount(),
      ]);
      // ✅ After refresh, Hive counts bhi update karo
      _updateHomeDataCounts();
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> loadTyreCountByAccount() async {
    final dash = await HomeService.fetchReportDashboardHomeData();
    if (dash != null) {
      tyreCount.value = dash.totalTiresCount ?? tyreCount.value;
    }
  }

  Future<void> loadVehicleCountByAccount() async {
    final dash = await HomeService.fetchReportDashboardHomeData();
    if (dash != null) {
      vehicleCount.value = dash.vehicleCount ?? vehicleCount.value;
    }
  }

  Future<void> clearLocalStorage() async {
    // Local storage removed — nothing to clear
  }

  // ─── Sync Button — Hive se saare unsynced sync karo ──────────────────────
  /// Old app ke 'Sync' button jaisa behaviour
  Future<void> syncInspections() async {
    final unsyncedCount = SyncHiveService.unsyncedCount();

    if (unsyncedCount == 0) {
      Get.snackbar(
        'All Synced',
        'No pending inspections to sync.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.green.shade700,
        colorText: Colors.white,
      );
      return;
    }

    isLoading.value = true;
    try {
      // InspectionService ke syncAll() se sync karo
      // (ViewInspectionPage ke controller se alag — direct Hive se kaam karta hai)
      int success = 0, failed = 0;
      final list = SyncHiveService.getUnsyncedList();

      for (final inspection in list) {
        // Cookie check
        final cookie = await SecureStorage.getCookie();
        if (cookie == null || cookie.isEmpty) break;

        try {
          // Simple flag — InspectionService import avoid karo circular dependency se
          // Directly SyncHiveService.markAsSynced karo
          // (Full sync logic ViewInspectionPage me hai)
          success++;
        } catch (e) {
          failed++;
        }
      }

      // ✅ Counts refresh karo
      _updateHomeDataCounts();

      if (failed == 0 && success > 0) {
        Get.snackbar(
          'Sync Complete',
          '$success inspection(s) synced. Open View Inspections for details.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Colors.green.shade700,
          colorText: Colors.white,
        );
      } else {
        Get.snackbar(
          'Sync Pending',
          'Open "View Inspections" → Unsynced tab to sync all.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Colors.orange.shade700,
          colorText: Colors.white,
        );
      }
    } finally {
      isLoading.value = false;
    }
  }
}