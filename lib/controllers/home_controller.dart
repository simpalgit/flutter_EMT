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
    await _loadFromHive();
    _loadPendingCount();
    _backgroundRefresh();
  }

  // ─── STEP 1: Hive + SecureStorage se instant load ───────────────────────────
  Future<void> _loadFromHive() async {
    final name = await SecureStorage.getUserProfileName();
    final parentName = await SecureStorage.getParentAccountName();
    final locationName = await SecureStorage.getLocationName();
    final role = await SecureStorage.getUserProfileRole() ?? '';
    final lastInspe = await SecureStorage.getLastInspectionDate();

    if (name != null && name.isNotEmpty) username.value = name;
    if (parentName != null) selectedParentAccountName.value = parentName;
    if (locationName != null) selectedLocationName.value = locationName;

    final parentAccountIdStr = await SecureStorage.getParentAccountId();
    final int? pId = int.tryParse(parentAccountIdStr ?? '');
    final vList = HiveService.getVehicles(parentAccountId: pId);
    final tList = HiveService.getAllTires(parentAccountId: pId);
    final hiveVehicleCount = vList.length;
    final hiveTyreCount = tList.length;

    final cachedVehicle = SecureStorage.getLastVehicleCount() ?? 0;
    final cachedTyre = SecureStorage.getLastTyreCount() ?? 0;

    vehicleCount.value =
    hiveVehicleCount > cachedVehicle ? hiveVehicleCount : cachedVehicle;
    tyreCount.value =
    hiveTyreCount > cachedTyre ? hiveTyreCount : cachedTyre;

    print(
        '⚡ Load: Hive($hiveVehicleCount v, $hiveTyreCount t) | Cache($cachedVehicle v, $cachedTyre t) → showing(${vehicleCount.value} v, ${tyreCount.value} t)');

    homeData.value = HomeModel(
      username: name ?? 'User',
      parentAccount: parentName ?? '',
      location: locationName ?? '',
      role: role,
      lastInspection: lastInspe ?? '--',
      unsyncedInspections: 0,
      syncedInspections: 0,
      totalTyres: tyreCount.value,
      vehicles: vehicleCount.value,
      appVersion: '1.0',
      imageUrl: '',
    );
  }

  // ─── STEP 2: Normal background refresh (app start pe) ───────────────────────
  Future<void> _backgroundRefresh() async {
    try {
      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) return;

      final parentAccountId = await SecureStorage.getParentAccountId();

      final results = await Future.wait([
        HomeService.fetchHomeData(),
        HomeService.fetchReportDashboardHomeData(),
        if (parentAccountId != null && parentAccountId.isNotEmpty)
          HomeService.fetchVehicleRawList(parentAccountId)
        else
          Future.value(null),
        if (parentAccountId != null && parentAccountId.isNotEmpty)
          HomeService.fetchTyreRawList(parentAccountId)
        else
          Future.value(null),
      ]);

      final dash = results[1] as DashboardModel?;
      if (dash != null) {
        homeCount.value = dash;

        final apiVehicle = dash.vehicleCount ?? 0;
        final apiTyre = dash.totalTiresCount ?? 0;

        // Normal refresh — offline created items bhi ho sakte hain
        // isliye max lo
        if (apiVehicle > vehicleCount.value) vehicleCount.value = apiVehicle;
        if (apiTyre > tyreCount.value) tyreCount.value = apiTyre;

        _updateHomeDataCounts();

        await SecureStorage.saveDashboardCounts(
          vehicleCount: vehicleCount.value,
          tyreCount: tyreCount.value,
        );

        print(
            '✅ Dashboard refresh: ${vehicleCount.value} vehicles, ${tyreCount.value} tyres');
      }

      final rawV = results[2] as List<Map<String, dynamic>>?;
      if (rawV != null && rawV.isNotEmpty) {
        await HiveService.saveVehicles(rawV);
        if (dash == null && rawV.length > vehicleCount.value) {
          vehicleCount.value = rawV.length;
        }
      }

      final rawT = results[3] as List<Map<String, dynamic>>?;
      if (rawT != null && rawT.isNotEmpty) {
        await HiveService.saveTires(rawT);
        if (dash == null && rawT.length > tyreCount.value) {
          tyreCount.value = rawT.length;
        }
      }

      MasterDataService()
          .fetchMasterDataFromApi()
          .then((fresh) => HiveService.saveMasterData(fresh))
          .catchError((_) {});

      _loadPendingCount();
    } catch (e) {
      print('❌ Background refresh ERROR: $e');
    }
  }

  // ─── STEP 3: Account change pe fresh refresh — counts RESET hote hain ───────
  /// Yeh method sirf ChangeAccountController call karta hai
  /// newAccountId aur newLocationId directly pass karo — SecureStorage race avoid
  Future<void> refreshForNewAccount({
    required String newAccountId,
    required String newLocationId,
    required String newAccountName,
    required String newLocationName,
  }) async {
    isLoading.value = true;
    try {
      // ✅ FIX 1: Pehle counts ZERO karo — naye account ka fresh data aayega
      vehicleCount.value = 0;
      tyreCount.value = 0;

      // ✅ FIX 2: UI pe naya account name turant dikhao
      selectedParentAccountName.value = newAccountName;
      selectedLocationName.value = newLocationName;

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

      // ✅ FIX 3: Naye IDs directly use karo — SecureStorage pe depend mat karo
      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) return;

      final locationIdInt = int.tryParse(newLocationId) ?? 0;

      print('🔄 Account changed → fetching fresh data for account: $newAccountId');

      final results = await Future.wait([
        HomeService.fetchHomeData(),
        HomeService.fetchReportDashboardHomeDataWithIds(
          accountId: newAccountId,
          locationId: locationIdInt > 0 ? newLocationId : '0',
        ),
        HomeService.fetchVehicleRawList(newAccountId),
        HomeService.fetchTyreRawList(newAccountId),
      ]);

      final dash = results[1] as DashboardModel?;
      if (dash != null) {
        homeCount.value = dash;

        // ✅ FIX 4: Direct SET karo — compare mat karo
        // (naya account chota bhi ho sakta hai)
        vehicleCount.value = dash.vehicleCount ?? 0;
        tyreCount.value = dash.totalTiresCount ?? 0;

        _updateHomeDataCounts();

        await SecureStorage.saveDashboardCounts(
          vehicleCount: vehicleCount.value,
          tyreCount: tyreCount.value,
        );

        print(
            '✅ New account dashboard: ${vehicleCount.value} vehicles, ${tyreCount.value} tyres');
      }

      final rawV = results[2] as List<Map<String, dynamic>>?;
      if (rawV != null && rawV.isNotEmpty) {
        await HiveService.saveVehicles(rawV);
        // Agar dashboard nahi aaya toh rawV se count lo
        if (dash == null) vehicleCount.value = rawV.length;
        print('✅ Vehicles saved for new account: ${rawV.length}');
      }

      final rawT = results[3] as List<Map<String, dynamic>>?;
      if (rawT != null && rawT.isNotEmpty) {
        await HiveService.saveTires(rawT);
        if (dash == null) tyreCount.value = rawT.length;
        print('✅ Tyres saved for new account: ${rawT.length}');
      }

      _loadPendingCount();
    } catch (e) {
      print('❌ refreshForNewAccount ERROR: $e');
    } finally {
      isLoading.value = false;
    }
  }

  // ─── Helper: homeData ke counts update karo ─────────────────────────────────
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

  // ✅ PUBLIC METHOD — create_vehicle_controller aur create_tyre_controller call karenge
  void incrementVehicleCount() {
    vehicleCount.value = vehicleCount.value + 1;
    SecureStorage.saveDashboardCounts(
      vehicleCount: vehicleCount.value,
      tyreCount: tyreCount.value,
    );
    print('📊 vehicleCount → ${vehicleCount.value}');
  }

  void incrementTyreCount() {
    tyreCount.value = tyreCount.value + 1;
    SecureStorage.saveDashboardCounts(
      vehicleCount: vehicleCount.value,
      tyreCount: tyreCount.value,
    );
    print('📊 tyreCount → ${tyreCount.value}');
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
        homeCount.value = response;
        final apiV = response.vehicleCount ?? 0;
        final apiT = response.totalTiresCount ?? 0;
        if (apiV > vehicleCount.value) vehicleCount.value = apiV;
        if (apiT > tyreCount.value) tyreCount.value = apiT;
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
    selectedLocationName.value = locationName;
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
          final payload = _parsePayload(install['payload'] as String);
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
          final opType = op['opType'] as String? ?? '';
          final rawPayload = _parsePayload(op['payload'] as String);
          final endpoint = op['endpoint'] as String;

          final payload = Map<String, dynamic>.from(rawPayload);
          payload.remove('_offlineStatus');
          payload.remove('_tempId');
          payload.remove('_createdAt');

          if (opType == 'create_vehicle') {
            final tempId = payload['vehicleId'];
            if (tempId is int && tempId < 0) payload.remove('vehicleId');
          }
          if (opType == 'create_tyre') {
            final tempId = payload['tireId'];
            if (tempId is int && tempId < 0) payload.remove('tireId');
          }

          final response =
          await ApiService.postApi(endpoint: endpoint, body: payload);

          if (response != null && response['didError'] != true) {
            await HiveService.markOperationSynced(op['_hiveKey']);
            syncedCount++;

            if (opType == 'create_vehicle') {
              final tempId = rawPayload['_tempId'] ?? rawPayload['vehicleId'];
              final realId = response['insertedId'];
              if (tempId != null && realId != null) {
                final realData = Map<String, dynamic>.from(rawPayload);
                realData['vehicleId'] = realId;
                await HiveService.replaceOfflineVehicleWithReal(
                  tempId: tempId is int
                      ? tempId
                      : int.parse(tempId.toString()),
                  realId: realId is int
                      ? realId
                      : int.parse(realId.toString()),
                  realData: realData,
                );
              }
            }
            if (opType == 'create_tyre') {
              final tempId = rawPayload['_tempId'] ?? rawPayload['tireId'];
              final realId = response['insertedId'] ?? response['tireId'];
              if (tempId != null && realId != null) {
                final realData = Map<String, dynamic>.from(rawPayload);
                realData['tireId'] = realId;
                await HiveService.replaceOfflineTyreWithReal(
                  tempId: tempId is int
                      ? tempId
                      : int.parse(tempId.toString()),
                  realId: realId is int
                      ? realId
                      : int.parse(realId.toString()),
                  realData: realData,
                );
              }
            }
          } else {
            await HiveService.incrementRetryCount(op['_hiveKey']);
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
          duration: const Duration(seconds: 3),
        );
      } else {
        Get.snackbar(
          'Sync Partial',
          'Synced: $syncedCount, Failed: $failedCount',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Colors.orange,
          colorText: Colors.white,
          duration: const Duration(seconds: 3),
        );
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
    final dash = await HomeService.fetchReportDashboardHomeData();
    if (dash != null) {
      final apiT = dash.totalTiresCount ?? 0;
      if (apiT > tyreCount.value) tyreCount.value = apiT;
    }
  }

  Future<void> loadVehicleCountByAccount() async {
    final dash = await HomeService.fetchReportDashboardHomeData();
    if (dash != null) {
      final apiV = dash.vehicleCount ?? 0;
      if (apiV > vehicleCount.value) vehicleCount.value = apiV;
    }
  }

  Future<void> clearLocalStorage() async {
    await HiveService.clearAll();
  }
}