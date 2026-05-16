import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:emtrack/inspection/vehicle_inspe_service.dart';
import 'package:emtrack/services/all_vehicles_services.dart';
import 'package:emtrack/services/tyre_view_service.dart';
import 'package:emtrack/services/update_vehicle_service.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../models/home_model.dart';
import '../models/statical_model.dart';
import '../services/home_service.dart';
import '../services/master_data_service.dart';
import '../services/network_sync_servives.dart';
import '../services/offline_hive_service.dart';
import '../utils/secure_storage.dart';
import '../utils/sync_service.dart';

/// Inspection op types — InspectionService ke saath exact match hona chahiye
const _homeInspOpTypes = {
  'inspectTyre',
  'vehicleInspect',
  'installTyre',
  'removeTyre',
  'rotateTireRemove',
  'rotateTireInstall',
};

class HomeController extends GetxController {
  var isLoading = false.obs;
  var username  = ''.obs;
  RxBool isCreateOpen          = false.obs;
  RxBool isUserMenuOpen        = false.obs;
  RxBool isGrandparentMenuOpen = false.obs;
  RxBool isUserOpen            = false.obs;

  var homeCount    = Rxn<DashboardModel>();
  RxInt tyreCount    = 0.obs;
  RxInt vehicleCount = 0.obs;
  var homeData       = Rxn<HomeModel>();

  RxString selectedParentAccountName = ''.obs;
  RxString selectedLocationName      = ''.obs;
  RxInt pendingCount = 0.obs;

  // ✅ Dedicated reactive counters for Home inspection count cards
  RxInt unsyncedInspectionCount = 0.obs;
  RxInt syncedInspectionCount   = 0.obs;

  // ✅ Reactive lastInspection
  RxString lastInspectionDate = ''.obs;

  String get role           => homeData.value?.role           ?? '';
  String get parentAccount  => homeData.value?.parentAccount  ?? '';
  String get location       => homeData.value?.location       ?? '';
  String get imageUrl       => homeData.value?.imageUrl       ?? '';
  int    get totalTyres     => homeData.value?.totalTyres     ?? 0;
  int    get vehicles       => homeData.value?.vehicles       ?? 0;
  int    get unsynced       => homeData.value?.unsyncedInspections ?? 0;
  int    get synced         => homeData.value?.syncedInspections   ?? 0;
  String get lastInspection =>
      lastInspectionDate.value.isNotEmpty
          ? lastInspectionDate.value
          : (homeData.value?.lastInspection ?? '—');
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
    _refreshInspectionCounts();
    await _loadFromSecureStorage();
    await _backgroundRefresh();
  }

  // ✅ FIXED: OfflineHiveService se grouped count — ek vehicle pe ek hi count
  void _refreshInspectionCounts() {
    // ── OfflineHiveService se count (real data source) ──────────────────────
    final allOps = OfflineHiveService.getAllPendingOps()
        .where((op) => _homeInspOpTypes.contains(op.opType))
        .toList();

    // ✅ KEY FIX: Group strictly by vehicleId only.
    // Ek vehicle pe multiple ops (inspectTyre + vehicleInspect) ho sakte hain —
    // lekin count sirf 1 hona chahiye per vehicle.
    // Agar vehicleId valid nahi hai (empty/0), toh us op ko skip karo count se
    // (orphan ops — vehicle se linked nahi).
    final unsyncedVehicleIds = <String>{};
    final syncedVehicleIds   = <String>{};

    for (final op in allOps) {
      final p   = Map<String, dynamic>.from(op.payload);
      final vid = p['vehicleId']?.toString() ?? '';

      // ✅ Sirf valid vehicleId wale ops ko count karo
      // Invalid/empty vehicleId wale ops ko skip karo — woh orphan hain
      if (vid.isEmpty || vid == '0') continue;

      if (op.isSynced) {
        syncedVehicleIds.add(vid);   // Set — duplicate automatically ignore
      } else {
        unsyncedVehicleIds.add(vid); // Set — duplicate automatically ignore
      }
    }

    // ── Legacy SyncHiveService se bhi add karo ───────────────────────────────
    final legacyUnsynced = SyncHiveService.unsyncedCount();
    final legacySynced   = SyncHiveService.syncedCount();

    final totalUnsynced = unsyncedVehicleIds.length + legacyUnsynced;
    final totalSynced   = syncedVehicleIds.length   + legacySynced;

    unsyncedInspectionCount.value = totalUnsynced;
    syncedInspectionCount.value   = totalSynced;

    print('🏠 HomeController counts — Unsynced: $totalUnsynced (vehicles: ${unsyncedVehicleIds}), Synced: $totalSynced');

    if (homeData.value != null) {
      homeData.value = homeData.value!.copyWith(
        unsyncedInspections: totalUnsynced,
        syncedInspections:   totalSynced,
      );
    }

    homeData.refresh();
  }

  // ✅ refreshCounts — called from HomeView & ViewInspectionPage
  void refreshCounts() {
    loadTyreCountByAccount();
    loadVehicleCountByAccount();
    _refreshInspectionCounts();
    _refreshLastInspectionDate();
  }

  // ✅ Pull latest inspection date from SecureStorage
  Future<void> _refreshLastInspectionDate() async {
    final saved = await SecureStorage.getLastInspectionDate();
    if (saved != null && saved.isNotEmpty) {
      lastInspectionDate.value = saved;
      final cur = homeData.value;
      if (cur != null) {
        homeData.value = HomeModel(
          username:            cur.username,
          parentAccount:       cur.parentAccount,
          location:            cur.location,
          role:                cur.role,
          lastInspection:      saved,
          unsyncedInspections: unsyncedInspectionCount.value,
          syncedInspections:   syncedInspectionCount.value,
          totalTyres:          tyreCount.value,
          vehicles:            vehicleCount.value,
          appVersion:          cur.appVersion,
          imageUrl:            cur.imageUrl,
        );
      }
    }
  }

// HomeController.dart snippet (Aapke existing controller mein ye part replace karein)

  Future<void> _loadFromSecureStorage() async {
    // ✅ KEY FIX: Cache fresh reload — login ke baad ya user switch ke baad
    // SecureStorage ka in-memory cache stale ho sakta hai, loadAll() se fresh data milega
    await SecureStorage.loadAll();

    final name         = await SecureStorage.getUserProfileName();
    final parentName   = await SecureStorage.getParentAccountName();
    final locationName = await SecureStorage.getLocationName();
    final role         = await SecureStorage.getUserProfileRole() ?? '';
    final lastInspe    = await SecureStorage.getLastInspectionDate();

    // ✅ Sync reactive variables immediately
    if (name != null && name.isNotEmpty) username.value = name;
    selectedParentAccountName.value = parentName ?? 'Select Account';
    selectedLocationName.value      = locationName ?? 'Select Location';

    if (lastInspe != null && lastInspe.isNotEmpty) {
      lastInspectionDate.value = lastInspe;
    }

    final cachedVehicle = SecureStorage.getLastVehicleCount() ?? 0;
    final cachedTyre    = SecureStorage.getLastTyreCount()    ?? 0;

    vehicleCount.value = cachedVehicle;
    tyreCount.value    = cachedTyre;

    // ✅ Re-map HomeModel with current storage values
    homeData.value = HomeModel(
      username:             name ?? 'User',
      parentAccount:        selectedParentAccountName.value,
      location:             selectedLocationName.value,
      role:                 role,
      lastInspection:       lastInspe ?? '--',
      unsyncedInspections:  unsyncedInspectionCount.value,
      syncedInspections:    syncedInspectionCount.value,
      totalTyres:           cachedTyre,
      vehicles:             cachedVehicle,
      appVersion:           '1.0',
      imageUrl:             '',
    );

    homeData.refresh();
  }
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

      await _refreshLastInspectionDate();

      MasterDataService().fetchMasterData(forceRefresh: true).catchError((_) {});
      _silentFullPreCache().catchError((_) {});
    } catch (e) {
      print('❌ Background refresh ERROR: $e');
    }
  }

  static bool _isCaching = false;

  Future<void> _silentFullPreCache() async {
    if (_isCaching) return;
    _isCaching = true;

    try {
      final results = await Connectivity().checkConnectivity();
      final online = results.any((r) => r != ConnectivityResult.none);
      if (!online) {
        print('📶 SilentPreCache: Offline — skip');
        return;
      }

      final parentIdStr = await SecureStorage.getParentAccountId();
      if (parentIdStr == null || parentIdStr.isEmpty || parentIdStr == '0') return;
      final parentId = int.tryParse(parentIdStr);
      if (parentId == null) return;

      print('🔄 SilentPreCache: Start (parentId=$parentId)');

      final inspeService    = VehicleInspeService();
      final vehicleService  = UpdateVehicleService();
      final tyreViewService = TyreViewService();
      final vehicleApiSvc   = AllVehicleService();

      try {
        final vehicles = await vehicleApiSvc.getVehiclesByAccount(parentAccountId: parentId);
        await OfflineHiveService.saveVehicles(
          vehicles.map((v) => v.toJson()..['parentAccountId'] = parentId).toList(),
        );
        print('  ✅ Vehicles refreshed: ${vehicles.length}');
      } catch (e) {
        print('  ⚠️ Vehicle fetch failed: $e');
      }

      final hivVehicles = OfflineHiveService.getVehicles(parentAccountId: parentId);
      for (final v in hivVehicles) {
        if (v.vehicleId <= 0) continue;
        try {
          await inspeService.getInspectionRecord(v.vehicleId.toString());
          if (!OfflineHiveService.hasVehicleDetailCache(v.vehicleId)) {
            await vehicleService.getVehicleById(v.vehicleId);
          }
          await Future.delayed(const Duration(milliseconds: 200));
        } catch (e) {
          print('  ⚠️ Vehicle cache failed: vehicleId=${v.vehicleId}: $e');
        }
      }

      final hivTyres = OfflineHiveService.getAllTyres(parentAccountId: parentId);
      for (final t in hivTyres) {
        if (t.tireId <= 0) continue;
        try {
          if (!OfflineHiveService.hasTireDetailCache(t.tireId)) {
            await tyreViewService.fetchTyreDetailsById(t.tireId);
          }
          await Future.delayed(const Duration(milliseconds: 200));
        } catch (e) {
          print('  ⚠️ Tyre cache failed: tireId=${t.tireId}: $e');
        }
      }

      print('✅ SilentPreCache: Complete');
    } catch (e) {
      print('⚠️ SilentPreCache error: $e');
    } finally {
      _isCaching = false;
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
          lastInspection:      lastInspectionDate.value.isNotEmpty
              ? lastInspectionDate.value
              : cur.lastInspection,
          unsyncedInspections: unsyncedInspectionCount.value,
          syncedInspections:   syncedInspectionCount.value,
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

      _isCaching = false;
      _silentFullPreCache().catchError((_) {});
    } catch (e) {
      print('❌ refreshForNewAccount ERROR: $e');
    } finally {
      isLoading.value = false;
    }
  }

  void _updateHomeDataCounts() {
    final cur = homeData.value;
    if (cur != null) {
      homeData.value = HomeModel(
        username:            cur.username,
        parentAccount:       cur.parentAccount,
        location:            cur.location,
        role:                cur.role,
        lastInspection:      lastInspectionDate.value.isNotEmpty
            ? lastInspectionDate.value
            : cur.lastInspection,
        unsyncedInspections: unsyncedInspectionCount.value,
        syncedInspections:   syncedInspectionCount.value,
        totalTyres:          tyreCount.value,
        vehicles:            vehicleCount.value,
        appVersion:          cur.appVersion,
        imageUrl:            cur.imageUrl,
      );
    }
  }

  void incrementVehicleCount() {
    vehicleCount.value = vehicleCount.value + 1;
    _updateHomeDataCounts(); // ✅ FIX: homeData UI bhi turant update karo
    SecureStorage.saveDashboardCounts(
      vehicleCount: vehicleCount.value,
      tyreCount:    tyreCount.value,
    );
  }

  void incrementTyreCount() {
    tyreCount.value = tyreCount.value + 1;
    _updateHomeDataCounts(); // ✅ FIX: homeData UI bhi turant update karo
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
      _updateHomeDataCounts();
      await _refreshLastInspectionDate();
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
      _updateHomeDataCounts();
      await _refreshLastInspectionDate();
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
    // ✅ Dashboard API use karo — yeh locationId filter ke saath sahi count deta hai
    // AllVehicle screen bhi ab same locationId filter lagata hai — dono match karenge
    final dash = await HomeService.fetchReportDashboardHomeData();
    if (dash != null) {
      vehicleCount.value = dash.vehicleCount ?? vehicleCount.value;
      await SecureStorage.saveDashboardCounts(
        vehicleCount: vehicleCount.value,
        tyreCount: tyreCount.value,
      );
      _updateHomeDataCounts();
    }
  }

  Future<void> clearLocalStorage() async {}

  Future<void> syncAllData() async {
    if (isLoading.value) return;
    isLoading.value = true;
    try {
      final result = await ManualSyncService.syncNow();
      _refreshInspectionCounts();
      _updateHomeDataCounts();

      if (result.alreadyRunning) {
        return;
      }
      if (result.errorMessage != null) {
        return;
      }
    } catch (e) {
      print(e);
    } finally {
      isLoading.value = false;
    }
  }
}