import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../models/home_model.dart';
import '../models/statical_model.dart';
import '../services/home_service.dart';
import '../services/master_data_service.dart';
import '../utils/secure_storage.dart';

class HomeController extends GetxController {
  var isLoading = false.obs;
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

  String get role => homeData.value?.role ?? '';
  String get parentAccount => homeData.value?.parentAccount ?? '';
  String get location => homeData.value?.location ?? '';
  String get imageUrl => homeData.value?.imageUrl ?? '';
  int get totalTyres => homeData.value?.totalTyres ?? 0;
  int get vehicles => homeData.value?.vehicles ?? 0;
  int get unsynced => homeData.value?.unsyncedInspections ?? 0;
  int get synced => homeData.value?.syncedInspections ?? 0;
  String get lastInspection => homeData.value?.lastInspection ?? '—';
  String get appVersion => homeData.value?.appVersion ?? '1.0';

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
    await _loadFromSecureStorage();
    await _backgroundRefresh();
  }

  Future<void> _loadFromSecureStorage() async {
    final name         = await SecureStorage.getUserProfileName();
    final parentName   = await SecureStorage.getParentAccountName();
    final locationName = await SecureStorage.getLocationName();
    final role         = await SecureStorage.getUserProfileRole() ?? '';
    final lastInspe    = await SecureStorage.getLastInspectionDate();

    if (name != null && name.isNotEmpty) username.value = name;
    if (parentName != null) selectedParentAccountName.value = parentName;
    if (locationName != null) selectedLocationName.value = locationName;

    final cachedVehicle = SecureStorage.getLastVehicleCount() ?? 0;
    final cachedTyre    = SecureStorage.getLastTyreCount() ?? 0;

    vehicleCount.value = cachedVehicle;
    tyreCount.value    = cachedTyre;

    homeData.value = HomeModel(
      username: name ?? 'User',
      parentAccount: parentName ?? '',
      location: locationName ?? '',
      role: role,
      lastInspection: lastInspe ?? '--',
      unsyncedInspections: 0,
      syncedInspections: 0,
      totalTyres: cachedTyre,
      vehicles: cachedVehicle,
      appVersion: '1.0',
      imageUrl: '',
    );
  }

  Future<void> _backgroundRefresh() async {
    try {
      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) return;

      final parentAccountId = await SecureStorage.getParentAccountId();

      final results = await Future.wait([
        HomeService.fetchHomeData(),
        HomeService.fetchReportDashboardHomeData(),
      ]);

      final dash = results[1] as DashboardModel?;
      if (dash != null) {
        homeCount.value = dash;
        vehicleCount.value = dash.vehicleCount ?? 0;
        tyreCount.value    = dash.totalTiresCount ?? 0;
        _updateHomeDataCounts();

        await SecureStorage.saveDashboardCounts(
          vehicleCount: vehicleCount.value,
          tyreCount: tyreCount.value,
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
          username: cur.username,
          parentAccount: newAccountName,
          location: newLocationName,
          role: cur.role,
          lastInspection: cur.lastInspection,
          unsyncedInspections: cur.unsyncedInspections,
          syncedInspections: cur.syncedInspections,
          totalTyres: 0,
          vehicles: 0,
          appVersion: cur.appVersion,
          imageUrl: cur.imageUrl,
        );
      }

      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) return;

      final locationIdInt = int.tryParse(newLocationId) ?? 0;

      final results = await Future.wait([
        HomeService.fetchHomeData(),
        HomeService.fetchReportDashboardHomeDataWithIds(
          accountId: newAccountId,
          locationId: locationIdInt > 0 ? newLocationId : '0',
        ),
      ]);

      final dash = results[1] as DashboardModel?;
      if (dash != null) {
        homeCount.value    = dash;
        vehicleCount.value = dash.vehicleCount ?? 0;
        tyreCount.value    = dash.totalTiresCount ?? 0;
        _updateHomeDataCounts();

        await SecureStorage.saveDashboardCounts(
          vehicleCount: vehicleCount.value,
          tyreCount: tyreCount.value,
        );
      }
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
        username: cur.username,
        parentAccount: cur.parentAccount,
        location: cur.location,
        role: cur.role,
        lastInspection: cur.lastInspection,
        unsyncedInspections: cur.unsyncedInspections,
        syncedInspections: cur.syncedInspections,
        totalTyres: tyreCount.value,
        vehicles: vehicleCount.value,
        appVersion: cur.appVersion,
        imageUrl: cur.imageUrl,
      );
    }
  }

  void incrementVehicleCount() {
    vehicleCount.value = vehicleCount.value + 1;
    SecureStorage.saveDashboardCounts(
      vehicleCount: vehicleCount.value,
      tyreCount: tyreCount.value,
    );
  }

  void incrementTyreCount() {
    tyreCount.value = tyreCount.value + 1;
    SecureStorage.saveDashboardCounts(
      vehicleCount: vehicleCount.value,
      tyreCount: tyreCount.value,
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
      }
    } catch (e) {
      print('Home fetch error: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> refreshHome() async {
    isLoading.value = true;
    try {
      await _backgroundRefresh();
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> refreshHomeBackground() async {
    try {
      await _backgroundRefresh();
    } catch (_) {}
  }

  void updateSelectedAccount({
    required String parentAccountName,
    required String locationName,
  }) {
    selectedParentAccountName.value = parentAccountName;
    selectedLocationName.value      = locationName;
    final cur = homeData.value;
    if (cur != null) {
      homeData.value = HomeModel(
        username: cur.username,
        parentAccount: parentAccountName,
        location: locationName,
        role: cur.role,
        lastInspection: cur.lastInspection,
        unsyncedInspections: cur.unsyncedInspections,
        syncedInspections: cur.syncedInspections,
        totalTyres: cur.totalTyres,
        vehicles: cur.vehicles,
        appVersion: cur.appVersion,
        imageUrl: cur.imageUrl,
      );
    }
  }

  Future<void> loadSelectedAccountData() async {
    final p = await SecureStorage.getParentAccountName();
    final l = await SecureStorage.getLocationName();
    if (p != null && p.isNotEmpty) selectedParentAccountName.value = p;
    if (l != null && l.isNotEmpty) selectedLocationName.value = l;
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

  // syncInspections removed — no offline queue exists anymore
  Future<void> syncInspections() async {
    Get.snackbar(
      'Info',
      'All operations are now synced in real time.',
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: Colors.blue,
      colorText: Colors.white,
    );
  }
}
