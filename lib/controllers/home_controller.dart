import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hive/hive.dart';
import '../models/home_model.dart';
import '../models/statical_model.dart';
import '../services/api_service.dart';
import '../services/home_service.dart';
import '../services/master_data_service.dart';
import '../utils/hive_service.dart';
import '../utils/secure_storage.dart';

class HomeController extends GetxController {

  var isLoading                = false.obs;
  var username                 = ''.obs;
  RxBool isCreateOpen          = false.obs;
  RxBool isUserMenuOpen        = false.obs;
  RxBool isGrandparentMenuOpen = false.obs;
  RxBool isUserOpen            = false.obs;

  var homeCount = Rxn<DashboardModel>();
  RxInt tyreCount    = 0.obs;
  RxInt vehicleCount = 0.obs;
  var homeData  = Rxn<HomeModel>();

  RxString selectedParentAccountName = ''.obs;
  RxString selectedLocationName      = ''.obs;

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

  void openUserMenu()    => isUserOpen.value = true;
  void closeUserMenu()   => isUserOpen.value = false;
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

  /// ─── Step 1: Hive se instant load (sirf account-filtered data) ─────────────
  /// Counts: pehle SecureStorage ka cached Dashboard count use karo
  /// (ye last baar API se aaya tha — sahi number hai, koi jump nahi)
  Future<void> _loadFromHive() async {
    final name         = await SecureStorage.getUserProfileName();
    final parentName   = await SecureStorage.getParentAccountName();
    final locationName = await SecureStorage.getLocationName();
    final role         = await SecureStorage.getUserProfileRole() ?? '';
    final lastInspe    = await SecureStorage.getLastInspectionDate();

    if (name         != null && name.isNotEmpty) username.value = name;
    if (parentName   != null) selectedParentAccountName.value   = parentName;
    if (locationName != null) selectedLocationName.value        = locationName;

    // ✅ SecureStorage mein last Dashboard API count cached hai
    // Pehli baar (fresh install) mein null aayega — tab Hive filtered count use karo
    final cachedVehicle = SecureStorage.getLastVehicleCount();
    final cachedTyre    = SecureStorage.getLastTyreCount();

    if (cachedVehicle != null && cachedTyre != null) {
      // ✅ Cached count — bilkul sahi, koi jump nahi hoga
      vehicleCount.value = cachedVehicle;
      tyreCount.value    = cachedTyre;
      print('⚡ Instant load (Cached Dashboard): $cachedVehicle vehicles, $cachedTyre tyres');
    } else {
      // Fresh install — Hive filtered count fallback
      final parentAccountIdStr = await SecureStorage.getParentAccountId();
      final int? pId           = int.tryParse(parentAccountIdStr ?? '');
      final vList = HiveService.getVehicles(parentAccountId: pId);
      final tList = HiveService.getAllTires(parentAccountId: pId);
      vehicleCount.value = vList.length;
      tyreCount.value    = tList.length;
      print('⚡ Instant load (Hive fallback): ${vehicleCount.value} vehicles, ${tyreCount.value} tyres');
    }

    homeData.value = HomeModel(
      username:            name        ?? 'User',
      parentAccount:       parentName  ?? '',
      location:            locationName ?? '',
      role:                role,
      lastInspection:      lastInspe   ?? '--',
      unsyncedInspections: 0,
      syncedInspections:   0,
      totalTyres:          tyreCount.value,
      vehicles:            vehicleCount.value,
      appVersion:          '1.0',
      imageUrl:            '',
    );
  }

  /// ─── Step 2: Background API se fresh data — single source of truth ─────────
  /// Dashboard API → vehicleCount + tyreCount update
  /// Vehicle/Tyre list API → Hive update (for next app open)
  Future<void> _backgroundRefresh() async {
    try {
      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) return;

      final parentAccountId = await SecureStorage.getParentAccountId();

      // Saare API calls parallel mein
      final results = await Future.wait([
        HomeService.fetchHomeData(),                          // results[0]
        HomeService.fetchReportDashboardHomeData(),          // results[1] ← primary count source
        if (parentAccountId != null && parentAccountId.isNotEmpty)
          HomeService.fetchVehicleRawList(parentAccountId)  // results[2]
        else
          Future.value(null),
        if (parentAccountId != null && parentAccountId.isNotEmpty)
          HomeService.fetchTyreRawList(parentAccountId)     // results[3]
        else
          Future.value(null),
      ]);

      // ─── Dashboard API → Final count (web portal ke saath match) ───────────
      final dash = results[1] as DashboardModel?;
      if (dash != null) {
        homeCount.value    = dash;
        // Ab sirf Dashboard API ka count use karo — ye web portal se match karta hai
        vehicleCount.value = dash.vehicleCount    ?? vehicleCount.value;
        tyreCount.value    = dash.totalTiresCount ?? tyreCount.value;

        // homeData bhi sync karo
        final cur = homeData.value;
        if (cur != null) {
          homeData.value = HomeModel(
            username:            cur.username,
            parentAccount:       cur.parentAccount,
            location:            cur.location,
            role:                cur.role,
            lastInspection:      cur.lastInspection,
            unsyncedInspections: cur.unsyncedInspections,
            syncedInspections:   cur.syncedInspections,
            totalTyres:          dash.totalTiresCount ?? cur.totalTyres,
            vehicles:            dash.vehicleCount    ?? cur.vehicles,
            appVersion:          cur.appVersion,
            imageUrl:            cur.imageUrl,
          );
        }
        print('✅ Dashboard counts synced: ${vehicleCount.value} vehicles, ${tyreCount.value} tyres');
        // ✅ SecureStorage mein save karo — agla app open instant sahi count dikhayega
        await SecureStorage.saveDashboardCounts(
          vehicleCount: vehicleCount.value,
          tyreCount:    tyreCount.value,
        );
      }

      // ─── Vehicle list → Hive save (next app open ke liye) ──────────────────
      final rawV = results[2] as List<Map<String, dynamic>>?;
      if (rawV != null && rawV.isNotEmpty) {
        await HiveService.saveVehicles(rawV);
        print('✅ Vehicles list updated in Hive: ${rawV.length}');
        // Agar Dashboard API nahi aya toh Hive count use karo
        if (dash == null) vehicleCount.value = rawV.length;
      }

      // ─── Tyre list → Hive save ───────────────────────────────────────────────
      final rawT = results[3] as List<Map<String, dynamic>>?;
      if (rawT != null && rawT.isNotEmpty) {
        await HiveService.saveTires(rawT);
        print('✅ Tyres list updated in Hive: ${rawT.length}');
        if (dash == null) tyreCount.value = rawT.length;
      }

      // MasterData background refresh
      MasterDataService().fetchMasterDataFromApi().then((fresh) {
        HiveService.saveMasterData(fresh);
      }).catchError((_) {});

      _loadPendingCount();
    } catch (e) {
      print('❌ Background refresh ERROR: $e');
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

  Future<void> fetchReportDashboardDataHome() async {
    try {
      final response = await HomeService.fetchReportDashboardHomeData();
      if (response != null) {
        homeCount.value    = response;
        vehicleCount.value = response.vehicleCount    ?? vehicleCount.value;
        tyreCount.value    = response.totalTiresCount ?? tyreCount.value;
      }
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
        username:            cur.username,
        parentAccount:       parentAccountName,
        location:            locationName,
        role:                cur.role,
        lastInspection:      cur.lastInspection,
        unsyncedInspections: cur.unsyncedInspections,
        syncedInspections:   cur.syncedInspections,
        totalTyres:          cur.totalTyres,
        vehicles:            cur.vehicles,
        appVersion:          cur.appVersion,
        imageUrl:            cur.imageUrl,
      );
    }
  }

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
        Get.snackbar(
            'Sync Complete',
            syncedCount == 0 ? 'All data synced!' : 'Synced $syncedCount items!',
            snackPosition: SnackPosition.BOTTOM,
            backgroundColor: Colors.green,
            colorText: Colors.white,
            duration: const Duration(seconds: 3));
      } else {
        Get.snackbar(
            'Sync Partial', 'Synced: $syncedCount, Failed: $failedCount',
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

  Future<void> loadTyreCountByAccount() async {
    // Dashboard API se fresh count lo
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
    await HiveService.clearAll();
  }
}