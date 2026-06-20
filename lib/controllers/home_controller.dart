import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:emtrack/inspection/vehicle_inspe_service.dart';
import 'package:emtrack/services/all_vehicles_services.dart';
import 'package:emtrack/services/tyre_view_service.dart';
import 'package:emtrack/services/update_vehicle_service.dart';
import 'package:emtrack/utils/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../models/home_model.dart';
import '../models/statical_model.dart';
import '../services/home_service.dart';
import '../services/master_data_service.dart';
import '../services/network_sync_servives.dart';
import '../services/offline_hive_service.dart';
import '../utils/secure_storage.dart';
import 'inspection_controller.dart';
import '../models/inspection_hive_models.dart';
import '../services/inspection_service.dart';
import 'package:emtrack/utils/app_logger.dart';

class HomeController extends GetxController {
  var isLoading = false.obs;
  var isSyncing = false.obs;
  var username = ''.obs;
  RxBool isCreateOpen = false.obs;
  RxBool isUserMenuOpen = false.obs;
  RxBool isGrandparentMenuOpen = false.obs;
  RxBool isUserOpen = false.obs;

  var homeCount = Rxn<DashboardModel>();
  RxInt tyreCount = 0.obs;
  RxInt vehicleCount = 0.obs;
  var homeData = Rxn<HomeModel>();

  RxString selectedParentAccountName = ''.obs;
  RxString selectedLocationName = ''.obs;
  RxInt pendingCount = 0.obs;

  // Inspection count cards
  RxInt unsyncedInspectionCount = 0.obs;
  RxInt syncedInspectionCount = 0.obs;
  final RxInt vehicleInspectionCount = 0.obs;
  final RxInt tireInspectionCount = 0.obs;

  // Last inspection date
  RxString lastInspectionDate = ''.obs;

  String get role => homeData.value?.role ?? '';
  String get parentAccount => homeData.value?.parentAccount ?? '';
  String get location => homeData.value?.location ?? '';
  String get imageUrl => homeData.value?.imageUrl ?? '';
  int get totalTyres => homeData.value?.totalTyres ?? 0;
  int get vehicles => homeData.value?.vehicles ?? 0;
  int get unsynced => homeData.value?.unsyncedInspections ?? 0;
  int get synced => homeData.value?.syncedInspections ?? 0;
  String get lastInspection => lastInspectionDate.value.isNotEmpty
      ? lastInspectionDate.value
      : (homeData.value?.lastInspection ?? '—');
  String get appVersion => homeData.value?.appVersion ?? '1.0';

  void updateInspectionCounts({required int unsynced, required int synced}) {
    unsyncedInspectionCount.value = unsynced;
    syncedInspectionCount.value = synced;

    if (homeData.value != null) {
      homeData.value = homeData.value!.copyWith(
        unsyncedInspections: unsynced,
        syncedInspections: synced,
      );
      homeData.refresh();
    }
  }

  void openCreateMenu() {
    isCreateOpen.value = true;
    isUserOpen.value = false;
  }

  void closeCreateMenu() => isCreateOpen.value = false;

  void openUserMenu() {
    isUserOpen.value = true;
    isCreateOpen.value = false;
  }

  void closeUserMenu() => isUserOpen.value = false;

  @override
  void onInit() {
    super.onInit();
    _initHome();
  }

  Future<void> _initHome() async {
    await _refreshInspectionCounts();
    await _loadFromSecureStorage();
    await _backgroundRefresh();
  }

  int _getPendingOfflineTyreCount() {
    try {
      return OfflineHiveService.getAllPendingOps()
          .where((op) =>
      !op.isSynced &&
          (op.opType == 'createTyre' ||
              op.opType == 'addTyre' ||
              op.opType == 'submitTyre'))
          .length;
    } catch (e) {
      return 0;
    }
  }

  int _getPendingOfflineVehicleCount() {
    try {
      return OfflineHiveService.getAllPendingOps()
          .where((op) =>
      !op.isSynced &&
          (op.opType == 'createVehicle' ||
              op.opType == 'addVehicle' ||
              op.opType == 'submitVehicle'))
          .length;
    } catch (e) {
      return 0;
    }
  }

  // ✅ FIX (count-mismatch bug): Home pehle apna khud ka simple vehicleId-set
  // wala count nikalta tha — jabki ViewInspectionPage InspectionService ke
  // _groupOpsByVehicle (temp/real-id normalize + pending-vehicle exclusion
  // logic) se count nikalti hai. Dono alag tareeke se calculate hone ki
  // wajah se Home aur Inspection-page ke counts kabhi-kabhi match nahi karte
  // the. Fix: Home ab WAHI InspectionService methods call karta hai jo
  // ViewInspectionPage use karti hai — taaki count hamesha EXACT same rahe.
  final InspectionService _inspectionService = InspectionService();

  Future<void> _refreshInspectionCounts() async {
    try {
      final unsynced = await _inspectionService.getUnsyncedInspections();
      final synced = await _inspectionService.getSyncedInspections();

      unsyncedInspectionCount.value = unsynced.length;
      syncedInspectionCount.value = synced.length;

      if (homeData.value != null) {
        homeData.value = homeData.value!.copyWith(
          unsyncedInspections: unsyncedInspectionCount.value,
          syncedInspections: syncedInspectionCount.value,
        );
      }
      homeData.refresh();
    } catch (e) {
      AppLogger.d('❌ _refreshInspectionCounts error: $e');
    }
  }

  void refreshCounts() {
    loadTyreCountByAccount();
    loadVehicleCountByAccount();
    _refreshLastInspectionDate();
    // ✅ Sync button par sirf counts refresh hote hain — koi actual sync
    // call yahan se trigger NAHI hota. Sync sirf ViewInspectionPage se hi
    // hoga (syncSingle/syncAll), jaisa user ne chaha.
    _refreshInspectionCounts();
  }

  Future<void> refreshCountsFromHive() async {
    loadTyreCountByAccount();
    loadVehicleCountByAccount();
    await _refreshInspectionCounts();
    _refreshLastInspectionDate();
  }

  Future<void> _refreshLastInspectionDate() async {
    final saved = await SecureStorage.getLastInspectionDate();
    if (saved != null && saved.isNotEmpty) {
      lastInspectionDate.value = saved;
      final cur = homeData.value;
      if (cur != null) {
        homeData.value = HomeModel(
          username: cur.username,
          parentAccount: cur.parentAccount,
          location: cur.location,
          role: cur.role,
          lastInspection: saved,
          unsyncedInspections: unsyncedInspectionCount.value,
          syncedInspections: syncedInspectionCount.value,
          totalTyres: tyreCount.value,
          vehicles: vehicleCount.value,
          appVersion: cur.appVersion,
          imageUrl: cur.imageUrl,
        );
      }
    }
  }

  Future<void> _loadFromSecureStorage() async {
    await SecureStorage.loadAll();

    final name = await SecureStorage.getUserProfileName();
    final parentName = await SecureStorage.getParentAccountName();
    final locationName = await SecureStorage.getLocationName();
    final role = await SecureStorage.getUserProfileRole() ?? '';
    final lastInspe = await SecureStorage.getLastInspectionDate();

    if (name != null && name.isNotEmpty) username.value = name;
    selectedParentAccountName.value = parentName ?? 'Select Account';
    selectedLocationName.value = locationName ?? 'Select Location';

    if (lastInspe != null && lastInspe.isNotEmpty) {
      lastInspectionDate.value = lastInspe;
    }

    final cachedVehicle = SecureStorage.getLastVehicleCount() ?? 0;
    final cachedTyre = SecureStorage.getLastTyreCount() ?? 0;

    vehicleCount.value = cachedVehicle + _getPendingOfflineVehicleCount();
    tyreCount.value = cachedTyre + _getPendingOfflineTyreCount();

    homeData.value = HomeModel(
      username: name ?? 'User',
      parentAccount: selectedParentAccountName.value,
      location: selectedLocationName.value,
      role: role,
      lastInspection: lastInspe ?? '--',
      unsyncedInspections: unsyncedInspectionCount.value,
      syncedInspections: syncedInspectionCount.value,
      totalTyres: tyreCount.value,
      vehicles: vehicleCount.value,
      appVersion: '1.0',
      imageUrl: '',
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
        homeCount.value = dash;
        final baseVehicle = dash.vehicleCount ?? 0;
        final baseTyre = dash.totalTiresCount ?? 0;

        await SecureStorage.saveDashboardCounts(
          vehicleCount: baseVehicle,
          tyreCount: baseTyre,
        );

        vehicleCount.value = baseVehicle + _getPendingOfflineVehicleCount();
        tyreCount.value = baseTyre + _getPendingOfflineTyreCount();
        _updateHomeDataCounts();
      }

      await _refreshLastInspectionDate();

      MasterDataService().fetchMasterData(forceRefresh: true).catchError((_) {});
      _silentFullPreCache().catchError((_) {});
    } catch (e) {
    }
  }

  static bool _isCaching = false;

  Future<void> _silentFullPreCache() async {
    if (_isCaching) return;
    _isCaching = true;
    try {
      final results = await Connectivity().checkConnectivity();
      final online = results.any((r) => r != ConnectivityResult.none);
      if (!online) return;

      final parentIdStr = await SecureStorage.getParentAccountId();
      if (parentIdStr == null || parentIdStr.isEmpty || parentIdStr == '0')
        return;
      final parentId = int.tryParse(parentIdStr);
      if (parentId == null) return;


      final inspeService = VehicleInspeService();
      final vehicleService = UpdateVehicleService();
      final tyreViewService = TyreViewService();
      final vehicleApiSvc = AllVehicleService();

      try {
        final vehicles = await vehicleApiSvc.getVehiclesByAccount(
            parentAccountId: parentId);
        await OfflineHiveService.saveVehicles(
          vehicles
              .map((v) => v.toJson()..['parentAccountId'] = parentId)
              .toList(),
        );
      } catch (e) {}

      final hivVehicles =
      OfflineHiveService.getVehicles(parentAccountId: parentId);
      for (final v in hivVehicles) {
        if (v.vehicleId <= 0) continue;
        try {
          await inspeService.getInspectionRecord(v.vehicleId.toString());
          if (!OfflineHiveService.hasVehicleDetailCache(v.vehicleId)) {
            await vehicleService.getVehicleById(v.vehicleId);
          }
          await Future.delayed(const Duration(milliseconds: 200));
        } catch (e) {}
      }

      final hivTyres =
      OfflineHiveService.getAllTyres(parentAccountId: parentId);
      for (final t in hivTyres) {
        if (t.tireId <= 0) continue;
        try {
          if (!OfflineHiveService.hasTireDetailCache(t.tireId)) {
            await tyreViewService.fetchTyreDetailsById(t.tireId);
          }
          await Future.delayed(const Duration(milliseconds: 200));
        } catch (e) {}
      }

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
      tyreCount.value = 0;
      selectedParentAccountName.value = newAccountName;
      selectedLocationName.value = newLocationName;

      final cur = homeData.value;
      if (cur != null) {
        homeData.value = HomeModel(
          username: cur.username,
          parentAccount: newAccountName,
          location: newLocationName,
          role: cur.role,
          lastInspection: lastInspectionDate.value.isNotEmpty
              ? lastInspectionDate.value
              : cur.lastInspection,
          unsyncedInspections: unsyncedInspectionCount.value,
          syncedInspections: syncedInspectionCount.value,
          totalTyres: 0,
          vehicles: 0,
          appVersion: cur.appVersion,
          imageUrl: cur.imageUrl,
        );
      }

      final dash = await HomeService.fetchReportDashboardHomeDataWithIds(
        accountId: newAccountId,
        locationId: newLocationId,
      );

      if (dash != null) {
        final baseVehicle = dash.vehicleCount ?? 0;
        final baseTyre = dash.totalTiresCount ?? 0;
        await SecureStorage.saveDashboardCounts(
          vehicleCount: baseVehicle,
          tyreCount: baseTyre,
        );
        vehicleCount.value = baseVehicle + _getPendingOfflineVehicleCount();
        tyreCount.value = baseTyre + _getPendingOfflineTyreCount();
        _updateHomeDataCounts();
      }

      _isCaching = false;
      _silentFullPreCache().catchError((_) {});
    } finally {
      isLoading.value = false;
    }
  }

  void _updateHomeDataCounts() {
    final cur = homeData.value;
    if (cur != null) {
      homeData.value = HomeModel(
        username: cur.username,
        parentAccount: cur.parentAccount,
        location: cur.location,
        role: cur.role,
        lastInspection: lastInspectionDate.value.isNotEmpty
            ? lastInspectionDate.value
            : cur.lastInspection,
        unsyncedInspections: unsyncedInspectionCount.value,
        syncedInspections: syncedInspectionCount.value,
        totalTyres: tyreCount.value,
        vehicles: vehicleCount.value,
        appVersion: cur.appVersion,
        imageUrl: cur.imageUrl,
      );
    }
  }

  void incrementVehicleCount() {
    vehicleCount.value = vehicleCount.value + 1;
    _updateHomeDataCounts();
    final pendingV = _getPendingOfflineVehicleCount();
    final pendingT = _getPendingOfflineTyreCount();
    final baseV = (vehicleCount.value - pendingV).clamp(0, 999999);
    final baseT = (tyreCount.value - pendingT).clamp(0, 999999);
    SecureStorage.saveDashboardCounts(vehicleCount: baseV, tyreCount: baseT);
  }

  void incrementTyreCount() {
    tyreCount.value = tyreCount.value + 1;
    _updateHomeDataCounts();
    final pendingV = _getPendingOfflineVehicleCount();
    final pendingT = _getPendingOfflineTyreCount();
    final baseV = (vehicleCount.value - pendingV).clamp(0, 999999);
    final baseT = (tyreCount.value - pendingT).clamp(0, 999999);
    SecureStorage.saveDashboardCounts(vehicleCount: baseV, tyreCount: baseT);
  }

  Future<void> fetchHome() async {
    isLoading.value = true;
    try {
      final response = await HomeService.fetchHomeData();
      if (response != null) {
        homeData.value = response;
        if (response.parentAccount.isNotEmpty) {
          selectedParentAccountName.value = response.parentAccount;
        }
        if (response.location.isNotEmpty) {
          selectedLocationName.value = response.location;
        }
        if (response.username.isNotEmpty) username.value = response.username;
      }
      _updateHomeDataCounts();
      await _refreshLastInspectionDate();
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
    int baseCount = SecureStorage.getLastTyreCount() ?? 0;
    try {
      final dash = await HomeService.fetchReportDashboardHomeData();
      if (dash != null) {
        baseCount = dash.totalTiresCount ?? baseCount;
        await SecureStorage.saveDashboardCounts(
          vehicleCount: SecureStorage.getLastVehicleCount() ?? 0,
          tyreCount: baseCount,
        );
      }
    } catch (e) {}
    tyreCount.value = baseCount + _getPendingOfflineTyreCount();
    _updateHomeDataCounts();
  }

  Future<void> loadVehicleCountByAccount() async {
    int baseCount = SecureStorage.getLastVehicleCount() ?? 0;
    try {
      final dash = await HomeService.fetchReportDashboardHomeData();
      if (dash != null) {
        baseCount = dash.vehicleCount ?? baseCount;
        await SecureStorage.saveDashboardCounts(
          vehicleCount: baseCount,
          tyreCount: SecureStorage.getLastTyreCount() ?? 0,
        );
      }
    } catch (e) {}
    vehicleCount.value = baseCount + _getPendingOfflineVehicleCount();
    _updateHomeDataCounts();
  }

  Future<void> clearLocalStorage() async {}

  void _rollbackSyncCounts(int prevUnsynced, int prevSynced) {
    unsyncedInspectionCount.value = prevUnsynced;
    syncedInspectionCount.value = prevSynced;
    if (homeData.value != null) {
      homeData.value = homeData.value!.copyWith(
        unsyncedInspections: prevUnsynced,
        syncedInspections: prevSynced,
      );
    }
    homeData.refresh();
    try {
      if (Get.isRegistered<InspectionController>()) {
        Get.find<InspectionController>().loadData();
      }
    } catch (_) {}
  }
}