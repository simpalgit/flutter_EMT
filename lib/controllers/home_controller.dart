import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../models/home_model.dart';
import '../models/statical_model.dart';
import '../services/api_service.dart';
import '../services/home_service.dart';
import '../services/change_account_service.dart';
import '../services/master_data_service.dart';
import '../utils/local_db.dart';
import '../utils/secure_storage.dart';
import '../utils/local_storage_service.dart';

class HomeController extends GetxController {
  var isLoading = false.obs;
  var username = ''.obs;
  RxBool isCreateOpen = false.obs;
  RxBool isUserManagementOpen = false.obs;

  var homeData = Rxn<HomeModel>();
  var homeCount = Rxn<DashboardModel>();

  RxString selectedParentAccountName = ''.obs;
  RxString selectedLocationName = ''.obs;

  RxInt tyreCount = 0.obs;
  RxInt vehicleCount = 0.obs;

  // ✅ Pending badge ke liye
  RxInt pendingCount = 0.obs;

  String get role => homeData.value?.role ?? "";
  String get parentAccount => homeData.value?.parentAccount ?? "";
  String get location => homeData.value?.location ?? "";
  String get imageUrl => homeData.value?.imageUrl ?? "";
  int get totalTyres => homeData.value?.totalTyres ?? 0;
  int get vehicles => homeData.value?.vehicles ?? 0;
  int get unsynced => homeData.value?.unsyncedInspections ?? 0;
  int get synced => homeData.value?.syncedInspections ?? 0;
  String get lastInspection => homeData.value?.lastInspection ?? "—";
  String get appVersion => homeData.value?.appVersion ?? "1.0";

  @override
  void onInit() {
    super.onInit();
    _initWithDelay();
  }

  Future<void> _initWithDelay() async {
    await Future.delayed(const Duration(milliseconds: 500));

    await loadUserName();
    await loadSelectedAccountData();

    // ✅ Pehle local se load — instant UI
    await _loadFromLocal();

    // ✅ Pending count load karo
    await _loadPendingCount();

    final cookie = await SecureStorage.getCookie();
    if (cookie == null || cookie.isEmpty) {
      print("⚠️ No cookie — using local cache only");
      return;
    }

    // ✅ Network se fresh data fetch karo
    await fetchHome();
    await fetchReportDashboardDataHome();
    await loadTyreCountByAccount();
    await loadVehicleCountByAccount();

    // ✅ Fresh data local mein save karo
    await _saveToLocal();

    // ✅ Pending count refresh karo
    await _loadPendingCount();
  }

  // ════════════════════════════════════════════════════════════════════════════
  // 📦 LOCAL LOAD
  // ════════════════════════════════════════════════════════════════════════════

  Future<void> _loadFromLocal() async {
    // SharedPrefs se count dikhao instantly
    final vehicles = await LocalStorageService.getVehicles();
    final tyres = await LocalStorageService.getTyres();
    if (vehicles.isNotEmpty) vehicleCount.value = vehicles.length;
    if (tyres.isNotEmpty) tyreCount.value = tyres.length;

    // Account + Location
    final parentName = await SecureStorage.getParentAccountName();
    final locationName = await SecureStorage.getLocationName();
    if (parentName != null && parentName.isNotEmpty)
      selectedParentAccountName.value = parentName;
    if (locationName != null && locationName.isNotEmpty)
      selectedLocationName.value = locationName;

    print(
      "📦 Local loaded: ${vehicles.length} vehicles, ${tyres.length} tyres",
    );
  }

  // ════════════════════════════════════════════════════════════════════════════
  // 💾 LOCAL SAVE — SharedPrefs + SQLite dono
  // ════════════════════════════════════════════════════════════════════════════

  Future<void> _saveToLocal() async {
    try {
      final parentAccountId = await SecureStorage.getParentAccountId();

      // ── 1. MASTER DATA ───────────────────────────────────────────────────
      try {
        final masterService = MasterDataService();
        final masterRaw = await masterService.fetchMasterData();
        await LocalStorageService.saveMasterData(masterRaw);
        print("✅ MasterData saved to SharedPrefs");
      } catch (e) {
        print("❌ MasterData save error: $e");
      }

      // ── 2. VEHICLES ──────────────────────────────────────────────────────
      if (parentAccountId != null) {
        try {
          final rawVehicles = await HomeService.fetchVehicleRawList(
            parentAccountId,
          );
          if (rawVehicles != null && rawVehicles.isNotEmpty) {
            // SharedPrefs mein save
            await LocalStorageService.saveVehicles(rawVehicles);
            // ✅ SQLite mein bhi save — bade data ke liye reliable
            await LocalDatabaseService.saveVehicles(rawVehicles);
            print("✅ Vehicles saved: ${rawVehicles.length}");
          }
        } catch (e) {
          print("❌ Vehicles save error: $e");
        }
      }

      // ── 3. TYRES ─────────────────────────────────────────────────────────
      if (parentAccountId != null) {
        try {
          final rawTyres = await HomeService.fetchTyreRawList(parentAccountId);
          if (rawTyres != null && rawTyres.isNotEmpty) {
            // SharedPrefs mein save
            await LocalStorageService.saveTyres(rawTyres);
            // ✅ SQLite mein bhi save — search/filter ke liye
            await LocalDatabaseService.saveTires(rawTyres);
            print("✅ Tyres saved: ${rawTyres.length}");
          }
        } catch (e) {
          print("❌ Tyres save error: $e");
        }
      }

      // ── 4. ACCOUNTS ──────────────────────────────────────────────────────
      try {
        final accountService = ChangeAccountService();
        final accounts = await accountService.fetchParentAccounts();
        final accountMaps = accounts
            .map(
              (a) => {
                'parentAccountId': a.parentAccountId,
                'accountName': a.accountName,
                'createdBy': a.createdBy,
              },
            )
            .toList();
        await LocalStorageService.saveAccounts(accountMaps);
        print("✅ Accounts saved: ${accountMaps.length}");
      } catch (e) {
        print("❌ Accounts save error: $e");
      }

      // ── 5. LOCATIONS ─────────────────────────────────────────────────────
      try {
        final parentAccountIdInt = int.tryParse(parentAccountId ?? '');
        if (parentAccountIdInt != null) {
          final accountService = ChangeAccountService();
          final locations = await accountService.fetchLocations(
            parentAccountIdInt,
          );
          final locationMaps = locations
              .map(
                (l) => {
                  'locationId': l.locationId,
                  'locationName': l.locationName,
                  'parentAccountId': parentAccountIdInt,
                },
              )
              .toList();
          await LocalStorageService.saveLocations(locationMaps);
          print("✅ Locations saved: ${locationMaps.length}");
        }
      } catch (e) {
        print("❌ Locations save error: $e");
      }

      // ── VERIFY ───────────────────────────────────────────────────────────
      final v = await LocalStorageService.getVehicles();
      final t = await LocalStorageService.getTyres();
      final a = await LocalStorageService.getAccounts();
      final l = await LocalStorageService.getLocations();
      final m = await LocalStorageService.getMasterData();
      final lastSync = await LocalStorageService.getLastSyncedAt();

      print("─────────────────────────────────");
      print("✅ LOCAL STORAGE SAVED:");
      print("   🚗 Vehicles  : ${v.length}");
      print("   🔵 Tyres     : ${t.length}");
      print("   🏢 Accounts  : ${a.length}");
      print("   📍 Locations : ${l.length}");
      print(
        "   📋 MasterData: ${m != null ? 'Yes (${m.keys.length} keys)' : 'No'}",
      );
      print("   🕐 Last Sync : $lastSync");
      print("─────────────────────────────────");
    } catch (e) {
      print("Save to local error: $e");
    }
  }

  // ════════════════════════════════════════════════════════════════════════════
  // 🔢 PENDING COUNT
  // ════════════════════════════════════════════════════════════════════════════

  Future<void> _loadPendingCount() async {
    final count = await LocalDatabaseService.getTotalPendingCount();
    pendingCount.value = count;
    print("📊 Total pending: $count");
  }

  // ════════════════════════════════════════════════════════════════════════════
  // 👤 LOAD USERNAME
  // ════════════════════════════════════════════════════════════════════════════

  Future<void> loadUserName() async {
    final name = await SecureStorage.getUserProfileName();
    if (name != null && name.isNotEmpty) username.value = name;
  }

  // ════════════════════════════════════════════════════════════════════════════
  // 🏠 FETCH HOME
  // ════════════════════════════════════════════════════════════════════════════

  Future<void> fetchHome() async {
    isLoading.value = true;
    try {
      final response = await HomeService.fetchHomeData();
      if (response != null) {
        homeData.value = response;

        if (response.parentAccount != null &&
            response.parentAccount!.isNotEmpty) {
          selectedParentAccountName.value = response.parentAccount!;
        }
        if (response.location.isNotEmpty) {
          selectedLocationName.value = response.location!;
        }
      }
    } catch (e) {
      print("Home fetch error: $e");
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> fetchReportDashboardDataHome() async {
    isLoading.value = true;
    try {
      final response = await HomeService.fetchReportDashboardHomeData();
      if (response != null) homeCount.value = response;
    } catch (e) {
      print("Dashboard fetch error: $e");
    } finally {
      isLoading.value = false;
    }
  }

  // ── Pull to refresh ──────────────────────────
  Future<void> refreshHome() async {
    await fetchHome();
    await fetchReportDashboardDataHome();
    await loadTyreCountByAccount();
    await loadVehicleCountByAccount();
    await _saveToLocal();
    await _loadPendingCount();
  }

  // ════════════════════════════════════════════════════════════════════════════
  // 🔄 SYNC INSPECTIONS (manual sync button)
  // ════════════════════════════════════════════════════════════════════════════

  Future<void> syncInspections() async {
    isLoading.value = true;

    try {
      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) {
        Get.snackbar(
          "Sync Failed",
          "Session expired. Please login again.",
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
        return;
      }

      // ── 1. Pending installs sync ──────────────
      final pendingInstalls = await LocalDatabaseService.getPendingInstalls();
      print("📤 Pending installs: ${pendingInstalls.length}");

      int syncedCount = 0;
      int failedCount = 0;

      for (final install in pendingInstalls) {
        try {
          final payloadStr = install['payload'] as String;
          final payload = _parsePayload(payloadStr);

          final response = await ApiService.postApi(
            endpoint: '/api/Tire/InstallTire',
            body: payload,
          );

          if (response != null && response['didError'] != true) {
            await LocalDatabaseService.markInstallSynced(install['id'] as int);
            syncedCount++;
            print("✅ Install synced: id=${install['id']}");
          } else {
            failedCount++;
            print("❌ Install sync failed: id=${install['id']}");
          }
        } catch (e) {
          failedCount++;
          print("❌ Install sync error: $e");
        }
      }

      // ── 2. Pending operations sync ────────────
      final pendingOps = await LocalDatabaseService.getPendingOperations();
      print("📤 Pending operations: ${pendingOps.length}");

      for (final op in pendingOps) {
        try {
          final payload = _parsePayload(op['payload'] as String);
          final endpoint = op['endpoint'] as String;

          final response = await ApiService.postApi(
            endpoint: endpoint,
            body: payload,
          );

          if (response != null && response['didError'] != true) {
            await LocalDatabaseService.markOperationSynced(op['id'] as int);
            syncedCount++;
          } else {
            failedCount++;
          }
        } catch (e) {
          failedCount++;
        }
      }

      // ── 3. Server sync ────────────────────────
      final serverSyncSuccess = await HomeService.syncInspections();
      print("📡 Server sync: $serverSyncSuccess");

      // ── 4. Refresh data ───────────────────────
      await fetchHome();
      await fetchReportDashboardDataHome();
      await _saveToLocal();
      await loadTyreCountByAccount();
      await loadVehicleCountByAccount();
      await _loadPendingCount();

      // ── 5. Snackbar ───────────────────────────
      final totalPending = pendingInstalls.length + pendingOps.length;

      if (failedCount == 0) {
        Get.snackbar(
          "Sync Complete",
          totalPending == 0
              ? "All data synced successfully!"
              : "Synced $syncedCount items successfully!",
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Colors.green,
          colorText: Colors.white,
          duration: const Duration(seconds: 3),
        );
      } else {
        Get.snackbar(
          "Sync Partial",
          "Synced: $syncedCount, Failed: $failedCount",
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Colors.orange,
          colorText: Colors.white,
          duration: const Duration(seconds: 3),
        );
      }
    } catch (e) {
      print("🔥 Sync error: $e");
      Get.snackbar(
        "Sync Failed",
        "Something went wrong. Try again.",
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    } finally {
      isLoading.value = false;
    }
  }

  // ════════════════════════════════════════════════════════════════════════════
  // 🔢 TYRE + VEHICLE COUNT
  // ════════════════════════════════════════════════════════════════════════════

  Future<void> loadTyreCountByAccount() async {
    // Pehle local se load — instant
    final local = await LocalStorageService.getTyres();
    if (local.isNotEmpty) tyreCount.value = local.length;

    // Network se fresh count lo
    try {
      final parentAccountId = await SecureStorage.getParentAccountId();
      if (parentAccountId == null) return;
      final count = await HomeService.fetchTyreCountByAccount(parentAccountId);
      if (count > 0) tyreCount.value = count;
    } catch (e) {
      print("Tyre count network error (local already loaded): $e");
    }
  }

  Future<void> loadVehicleCountByAccount() async {
    // Pehle local se load — instant
    final local = await LocalStorageService.getVehicles();
    if (local.isNotEmpty) vehicleCount.value = local.length;

    // Network se fresh count lo
    try {
      final parentAccountId = await SecureStorage.getParentAccountId();
      if (parentAccountId == null) return;
      final count = await HomeService.fetchVehicleCountByAccount(
        parentAccountId,
      );
      if (count > 0) vehicleCount.value = count;
    } catch (e) {
      print("Vehicle count network error (local already loaded): $e");
    }
  }

  // ════════════════════════════════════════════════════════════════════════════
  // 🔧 HELPERS
  // ════════════════════════════════════════════════════════════════════════════

  Map<String, dynamic> _parsePayload(String payloadStr) {
    try {
      return Map<String, dynamic>.from(
        payloadStr.startsWith('{') ? jsonDecode(payloadStr) : {},
      );
    } catch (e) {
      print("Payload parse error: $e");
      return {};
    }
  }

  void openCreateMenu() => isCreateOpen.value = true;
  void closeCreateMenu() => isCreateOpen.value = false;

  void openUserManagementMenu() => isUserManagementOpen.value = true;
  void closeUserManagementMenu() => isUserManagementOpen.value = false;

  Future<void> loadSelectedAccountData() async {
    final parentName = await SecureStorage.getParentAccountName();
    final locationName = await SecureStorage.getLocationName();
    if (parentName != null && parentName.isNotEmpty)
      selectedParentAccountName.value = parentName;
    if (locationName != null && locationName.isNotEmpty)
      selectedLocationName.value = locationName;
  }

  void updateSelectedAccount({
    required String parentAccountName,
    required String locationName,
  }) {
    selectedParentAccountName.value = parentAccountName;
    selectedLocationName.value = locationName;
  }

  // ── LOGOUT ───────────────────────────────────
  Future<void> clearLocalStorage() async {
    await LocalStorageService.clearAll();
    await LocalDatabaseService.clearAll();
    print("🗑️ Local storage cleared");
  }
}
