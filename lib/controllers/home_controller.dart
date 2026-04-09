import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../models/home_model.dart';
import '../models/statical_model.dart';
import '../services/api_service.dart';
import '../services/home_service.dart';
import '../services/master_data_service.dart';
import '../utils/hive_service.dart';
import '../utils/secure_storage.dart';

class HomeController extends GetxController {
  var isLoading            = false.obs;
  var username             = ''.obs;
  RxBool isCreateOpen      = false.obs;
  RxBool isUserMenuOpen    = false.obs;
  RxBool isGrandparentMenuOpen = false.obs;
  RxBool isUserOpen        = false.obs;

  var homeData  = Rxn<HomeModel>();
  var homeCount = Rxn<DashboardModel>();

  RxString selectedParentAccountName = ''.obs;
  RxString selectedLocationName      = ''.obs;

  RxInt tyreCount    = 0.obs;
  RxInt vehicleCount = 0.obs;
  RxInt pendingCount = 0.obs;

  String get role           => homeData.value?.role ?? '';
  String get parentAccount  => homeData.value?.parentAccount ?? '';
  String get location       => homeData.value?.location ?? '';
  String get imageUrl       => homeData.value?.imageUrl ?? '';
  int    get totalTyres     => homeData.value?.totalTyres ?? 0;
  int    get vehicles       => homeData.value?.vehicles ?? 0;
  int    get unsynced       => homeData.value?.unsyncedInspections ?? 0;
  int    get synced         => homeData.value?.syncedInspections ?? 0;
  String get lastInspection => homeData.value?.lastInspection ?? '—';
  String get appVersion     => homeData.value?.appVersion ?? '1.0';

  void openUserMenu()  => isUserOpen.value = true;
  void closeUserMenu() => isUserOpen.value = false;
  void openCreateMenu()  => isCreateOpen.value = true;
  void closeCreateMenu() => isCreateOpen.value = false;

  @override
  void onInit() {
    super.onInit();
    _initHome();
  }



  Future<void> _initHome() async {
    await _loadFromHive();
    _loadPendingCount();

    _backgroundRefresh();
  }

  Future<void> _loadFromHive() async {
    // Username
    final name = await SecureStorage.getUserProfileName();
    if (name != null && name.isNotEmpty) username.value = name;

    // Account + Location names
    final parentName   = await SecureStorage.getParentAccountName();
    final locationName = await SecureStorage.getLocationName();
    final role         = await SecureStorage.getUserProfileRole() ?? '';
    final lastInspe    = await SecureStorage.getLastInspectionDate();

    if (parentName   != null) selectedParentAccountName.value = parentName;
    if (locationName != null) selectedLocationName.value      = locationName;

    // Hive se counts
    final vehicles = HiveService.getVehicles();
    final tyres    = HiveService.getAllTires();

    vehicleCount.value = vehicles.length;
    tyreCount.value    = tyres.length;

    homeData.value = HomeModel(
      username:            username.value.isNotEmpty ? username.value : 'User',
      parentAccount:       parentName  ?? '',
      location:            locationName ?? '',
      role:                role,
      lastInspection:      lastInspe ?? '--',
      unsyncedInspections: 0,
      syncedInspections:   0,
      totalTyres:          tyres.length,
      vehicles:            vehicles.length,
      appVersion:          '1.0',
      imageUrl:            '',
    );

    print('⚡ Hive instant load: ${vehicles.length} vehicles, ${tyres.length} tyres');
  }

  Future<void> _backgroundRefresh() async {
    try {
      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) return;

      // Home API
      final response = await HomeService.fetchHomeData();
      if (response != null) {
        homeData.value = response;
        if (response.parentAccount.isNotEmpty) {
          selectedParentAccountName.value = response.parentAccount;
        }
        if (response.location.isNotEmpty) {
          selectedLocationName.value = response.location;
        }
      }

      // Dashboard
      final dash = await HomeService.fetchReportDashboardHomeData();
      if (dash != null) homeCount.value = dash;

      // Refresh Hive data
      final parentAccountId = await SecureStorage.getParentAccountId();
      if (parentAccountId != null && parentAccountId.isNotEmpty) {
        final rawV = await HomeService.fetchVehicleRawList(parentAccountId);
        if (rawV != null && rawV.isNotEmpty) {
          await HiveService.saveVehicles(rawV);
          vehicleCount.value = rawV.length;
        }
        final rawT = await HomeService.fetchTyreRawList(parentAccountId);
        if (rawT != null && rawT.isNotEmpty) {
          await HiveService.saveTires(rawT);
          tyreCount.value = rawT.length;
        }
      }

      // Master data
      try {
        final fresh = await MasterDataService().fetchMasterDataFromApi();
        await HiveService.saveMasterData(fresh);
      } catch (_) {}

      _loadPendingCount();
      print('✅ Background refresh done');
    } catch (e) {
      print('⚠️ Background refresh: $e');
    }
  }

  void _loadPendingCount() {
    pendingCount.value = HiveService.getTotalPendingCount();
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
      }
    } catch (e) {
      print('Home fetch error: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> fetchReportDashboardDataHome() async {
    try {
      final response = await HomeService.fetchReportDashboardHomeData();
      if (response != null) homeCount.value = response;
    } catch (e) {
      print('Dashboard fetch error: $e');
    }
  }

  Future<void> refreshHome() async {
    isLoading.value = true;
    try {
      await _backgroundRefresh();
    } finally {
      isLoading.value = false;
    }
  }  // ── SYN
  Future<void> syncInspections() async {
    isLoading.value = true;
    try {
      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) {
        Get.snackbar('Sync Failed', 'Session expired. Please login again.',
            snackPosition: SnackPosition.BOTTOM,
            backgroundColor: Colors.red,
            colorText: Colors.white);
        return;
      }

      int syncedCount = 0;
      int failedCount = 0;

      // Pending installs
      for (final install in HiveService.getPendingInstalls()) {
        try {
          final payload  = _parsePayload(install['payload'] as String);
          final response = await ApiService.postApi(
              endpoint: '/api/Tire/InstallTire', body: payload);
          if (response != null && response['didError'] != true) {
            await HiveService.markInstallSynced(install['_hiveKey']);
            syncedCount++;
          } else {
            failedCount++;
          }
        } catch (_) {
          failedCount++;
        }
      }

      // Pending operations
      for (final op in HiveService.getPendingOperations()) {
        try {
          final payload  = _parsePayload(op['payload'] as String);
          final endpoint = op['endpoint'] as String;
          final response =
              await ApiService.postApi(endpoint: endpoint, body: payload);
          if (response != null && response['didError'] != true) {
            await HiveService.markOperationSynced(op['_hiveKey']);
            syncedCount++;
          } else {
            failedCount++;
          }
        } catch (_) {
          failedCount++;
        }
      }

      await HomeService.syncInspections();
      await refreshHome();
      _loadPendingCount();

      if (failedCount == 0) {
        Get.snackbar('Sync Complete',
            syncedCount == 0 ? 'All data synced!' : 'Synced $syncedCount items!',
            snackPosition: SnackPosition.BOTTOM,
            backgroundColor: Colors.green,
            colorText: Colors.white,
            duration: const Duration(seconds: 3));
      } else {
        Get.snackbar('Sync Partial', 'Synced: $syncedCount, Failed: $failedCount',
            snackPosition: SnackPosition.BOTTOM,
            backgroundColor: Colors.orange,
            colorText: Colors.white,
            duration: const Duration(seconds: 3));
      }
    } catch (e) {
      Get.snackbar('Sync Failed', 'Something went wrong. Try again.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Colors.red,
          colorText: Colors.white);
    } finally {
      isLoading.value = false;
    }
  }

  Map<String, dynamic> _parsePayload(String s) {
    try {
      return Map<String, dynamic>.from(
          s.startsWith('{') ? jsonDecode(s) : {});
    } catch (_) {
      return {};
    }
  }

  Future<void> loadSelectedAccountData() async {
    final p = await SecureStorage.getParentAccountName();
    final l = await SecureStorage.getLocationName();
    if (p != null && p.isNotEmpty) selectedParentAccountName.value = p;
    if (l != null && l.isNotEmpty) selectedLocationName.value = l;
  }

  void updateSelectedAccount({
    required String parentAccountName,
    required String locationName,
  }) {
    selectedParentAccountName.value = parentAccountName;
    selectedLocationName.value      = locationName;
  }

  Future<void> clearLocalStorage() async {
    await HiveService.clearAll();
  }

  Future<void> loadTyreCountByAccount() async {
    tyreCount.value = HiveService.getAllTires().length;
  }

  Future<void> loadVehicleCountByAccount() async {
    vehicleCount.value = HiveService.getVehicles().length;
  }
}
