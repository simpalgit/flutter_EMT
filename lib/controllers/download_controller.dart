import 'dart:async';
import 'dart:convert';
import 'package:emtrack/inspection/vehicle_inspe_service.dart';
import 'package:emtrack/services/api_constants.dart';
import 'package:emtrack/services/change_account_service.dart';
import 'package:emtrack/services/home_service.dart';
import 'package:emtrack/services/master_data_service.dart';
import 'package:emtrack/services/tyre_view_service.dart';
import 'package:emtrack/services/update_vehicle_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import '../routes/app_pages.dart';
import '../services/offline_hive_service.dart';
import 'package:emtrack/utils/app_logger.dart';

class DownloadController extends GetxController {
  final progress     = 0.0.obs;
  final statusText   = 'Starting...'.obs;
  final hasError     = false.obs;
  final errorMessage = ''.obs;

  // ✅ Shared HTTP client — har request pe naya client nahi banana
  final _client = http.Client();

  @override
  void onInit() {
    super.onInit();
    _startDownload();
  }

  @override
  void onClose() {
    _client.close();
    super.onClose();
  }

  Future<void> _startDownload() async {
    try {
      hasError.value = false;

      // Step 1 — Account setup
      _update(0.05, 'Setting up account...');
      final existingAccountId  = await SecureStorage.getParentAccountId();
      final existingLocationId = await SecureStorage.getLocationId();
      final hasExistingAccount =
          existingAccountId  != null && existingAccountId.isNotEmpty  && existingAccountId  != '0' &&
              existingLocationId != null && existingLocationId.isNotEmpty && existingLocationId != '0';

      if (!hasExistingAccount) {
        await _setupDefaultAccountAndLocation();
        AppLogger.d('✅ Fresh login: auto account setup done');
      }
      _update(0.15, 'Account ready ✓');

      // Step 2, 3, 4, 5 — Sab PARALLEL chalao
      // Master data + Accounts/Locations + Vehicles + Tyres ek saath
      _update(0.18, 'Downloading all data...');
      await Future.wait([
        _downloadAndSaveMasterData(),
        _downloadAndSaveAccountsLocations(),
        _downloadAndSaveVehicles(),
        _downloadAndSaveTyres(),
      ]);
      _update(0.72, 'Data downloaded ✓');

      // Step 6 — Dashboard counts (fast, single API)
      _update(0.74, 'Caching dashboard...');
      await _cacheDashboardCounts();
      _update(0.78, 'Dashboard ready ✓');

      // Step 7 — Pre-cache details (optimized parallel)
      _update(0.80, 'Caching details...');
      await _preCacheAllDetails();
      _update(1.0, 'All done! ✓');

      await Future.delayed(const Duration(milliseconds: 400));
      Get.offAllNamed(AppPages.HOME);
    } catch (e) {
      hasError.value     = true;
      errorMessage.value = 'Download failed. Check connection and retry.';
      AppLogger.d('❌ DownloadController: $e');
    }
  }

  void _update(double val, String text) {
    progress.value   = val;
    statusText.value = text;
    AppLogger.d('📥 [${(val * 100).toInt()}%] $text');
  }

  // ─── Master Data ──────────────────────────────────────────
  Future<void> _downloadAndSaveMasterData() async {
    try {
      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) return;

      // ✅ Single API call — dono kaam ek saath
      final url = Uri.parse('${ApiConstants.baseUrl}/api/MasterData/GetMasterDataMobile');
      final resp = await _client.get(url, headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Cookie': cookie,
      }).timeout(const Duration(seconds: 15));

      if (resp.statusCode == 200) {
        // JSON cache karo (full response — fallback ke liye)
        await OfflineHiveService.saveMasterDataJson(resp.body);

        // Hive structured save — sirf 'model' part pass karo
        try {
          final decoded = jsonDecode(resp.body);
          if (decoded is Map<String, dynamic>) {
            // ✅ BUG FIX: decoded['model'] chahiye, decoded nahi
            // decoded = {didError: false, model: {vehicleManufacturers: [...]}}
            // saveMasterData(decoded) = sabkuch null
            // saveMasterData(decoded['model']) = sahi data ✅
            final modelData = decoded['model'];
            if (modelData is Map<String, dynamic> && modelData.isNotEmpty) {
              await OfflineHiveService.saveMasterData(modelData);
              AppLogger.d('✅ MasterData structured save: ${modelData.keys.length} fields');
            }
          }
        } catch (e) {
          AppLogger.d('⚠️ MasterData structured save failed: $e');
        }

        AppLogger.d('✅ MasterData downloaded and cached');
      }
    } catch (e) {
      AppLogger.d('⚠️ MasterData error: $e');
      // Fallback — service se try karo
      try {
        final svc = MasterDataService();
        final data = await svc.fetchMasterDataFromApi();
        await OfflineHiveService.saveMasterData(data);
      } catch (_) {}
    }
  }

  // ─── Accounts & Locations ────────────────────────────────
  Future<void> _downloadAndSaveAccountsLocations() async {
    try {
      final svc = ChangeAccountService();

      // ✅ Accounts + Locations PARALLEL
      final parentIdStr = await SecureStorage.getParentAccountId();
      final parentId    = int.tryParse(parentIdStr ?? '');

      await Future.wait([
        // Accounts
        svc.fetchParentAccounts().then((accounts) async {
          await OfflineHiveService.saveAccounts(
            accounts.map((a) => {
              'parentAccountId': a.parentAccountId,
              'accountName': a.accountName,
            }).toList(),
          );
          AppLogger.d('✅ Accounts saved: ${accounts.length}');
        }).catchError((e) => AppLogger.d('⚠️ Accounts: $e')),

        // Locations
        if (parentId != null)
          svc.fetchLocations(parentId).then((locs) async {
            await OfflineHiveService.saveLocations(
              locs.map((l) => {
                'locationId': l.locationId,
                'locationName': l.locationName,
                'parentAccountId': parentId,
              }).toList(),
            );
            AppLogger.d('✅ Locations saved: ${locs.length}');
          }).catchError((e) => AppLogger.d('⚠️ Locations: $e')),
      ]);
    } catch (e) {
      AppLogger.d('⚠️ Accounts/Locations error: $e');
    }
  }

  // ─── Vehicles ────────────────────────────────────────────
  Future<void> _downloadAndSaveVehicles() async {
    try {
      final parentIdStr = await SecureStorage.getParentAccountId();
      if (parentIdStr == null || parentIdStr.isEmpty || parentIdStr == '0') return;

      final rawList = await HomeService.fetchVehicleRawList(parentIdStr);
      if (rawList != null && rawList.isNotEmpty) {
        await OfflineHiveService.saveVehicles(rawList);
        AppLogger.d('✅ Vehicles saved: ${rawList.length}');
      }
    } catch (e) {
      AppLogger.d('⚠️ Vehicles error: $e');
    }
  }

  // ─── Tyres ───────────────────────────────────────────────
  Future<void> _downloadAndSaveTyres() async {
    try {
      final parentIdStr = await SecureStorage.getParentAccountId();
      if (parentIdStr == null || parentIdStr.isEmpty || parentIdStr == '0') return;

      final rawList = await HomeService.fetchTyreRawList(parentIdStr);
      if (rawList != null && rawList.isNotEmpty) {
        await OfflineHiveService.saveTyres(rawList);
        AppLogger.d('✅ Tyres saved: ${rawList.length}');
      }
    } catch (e) {
      AppLogger.d('⚠️ Tyres error: $e');
    }
  }

  // ─── Pre-Cache Details — SUPER FAST VERSION ──────────────
  Future<void> _preCacheAllDetails() async {
    try {
      final parentIdStr = await SecureStorage.getParentAccountId();
      if (parentIdStr == null || parentIdStr.isEmpty || parentIdStr == '0') return;
      final parentId = int.tryParse(parentIdStr);
      if (parentId == null) return;

      final inspeService    = VehicleInspeService();
      final vehicleService  = UpdateVehicleService();
      final tyreViewService = TyreViewService();

      final vehicles = OfflineHiveService.getVehicles(parentAccountId: parentId);
      final tyres    = OfflineHiveService.getAllTyres(parentAccountId: parentId);

      // ✅ Already cached items filter out — skip karo
      final vehiclesToCache = vehicles
          .where((v) => v.vehicleId > 0 &&
          (!OfflineHiveService.hasVehicleDetailCache(v.vehicleId) ||
              !OfflineHiveService.hasInspectionCache(v.vehicleId.toString())))
          .toList();

      final tyresToCache = tyres
          .where((t) => t.tireId > 0 &&
          !OfflineHiveService.hasTireDetailCache(t.tireId))
          .toList();

      final total = vehiclesToCache.length + tyresToCache.length;

      AppLogger.d('📥 Pre-cache: ${vehiclesToCache.length} vehicles, ${tyresToCache.length} tyres to cache (${vehicles.length - vehiclesToCache.length} + ${tyres.length - tyresToCache.length} already cached)');

      if (total == 0) {
        AppLogger.d('✅ All already cached — skipping');
        return;
      }

      // ✅ Progress tracking
      int done = 0;
      const baseProgress  = 0.80;
      const rangeProgress = 0.18;

      void tick() {
        done++;
        final pct = baseProgress + (done / total) * rangeProgress;
        _update(pct.clamp(0.80, 0.97), 'Caching ($done/$total)...');
      }

      // ✅ CONCURRENCY = 10 — 5 se double, much faster
      const concurrency = 10;

      // ✅ Semaphore — max N parallel requests at once
      Future<void> runWithConcurrency<T>(
          List<T> items,
          Future<void> Function(T) task,
          ) async {
        final semaphore = <Future>[];
        for (final item in items) {
          final f = task(item).catchError((_) {}).whenComplete(tick);
          semaphore.add(f);
          if (semaphore.length >= concurrency) {
            await Future.wait(semaphore);
            semaphore.clear();
          }
        }
        if (semaphore.isNotEmpty) await Future.wait(semaphore);
      }

      // ✅ Vehicles + Tyres DONO ek saath chalao (true parallel)
      await Future.wait([

        // ── Vehicles cache ────────────────────────────────────
        runWithConcurrency(vehiclesToCache, (v) async {
          final needsVehicle = !OfflineHiveService.hasVehicleDetailCache(v.vehicleId);
          final needsInspect = !OfflineHiveService.hasInspectionCache(v.vehicleId.toString());

          // ✅ Vehicle detail + Inspection record PARALLEL
          await Future.wait([
            if (needsVehicle)
              vehicleService.getVehicleById(v.vehicleId)
                  .timeout(const Duration(seconds: 8))
                  .catchError((_) async {}),
            if (needsInspect)
              inspeService.getInspectionRecord(v.vehicleId.toString())
                  .timeout(const Duration(seconds: 8))
                  .catchError((_) async {}),
          ]);
        }),

        // ── Tyres cache ───────────────────────────────────────
        runWithConcurrency(tyresToCache, (t) async {
          await tyreViewService.fetchTyreDetailsById(t.tireId)
              .timeout(const Duration(seconds: 8))
              .catchError((_) async {});
        }),

      ]);

      AppLogger.d('✅ Pre-cache complete ($done/$total cached)');
    } catch (e) {
      AppLogger.d('⚠️ _preCacheAllDetails error: $e');
    }
  }

  // ─── Dashboard counts ─────────────────────────────────────
  Future<void> _cacheDashboardCounts() async {
    try {
      final dash = await HomeService.fetchReportDashboardHomeData()
          .timeout(const Duration(seconds: 10));
      if (dash != null) {
        await SecureStorage.saveDashboardCounts(
          vehicleCount: dash.vehicleCount    ?? 0,
          tyreCount:    dash.totalTiresCount ?? 0,
        );
        AppLogger.d('✅ Dashboard counts: ${dash.vehicleCount} vehicles, ${dash.totalTiresCount} tyres');
      }
    } catch (e) {
      AppLogger.d('⚠️ Dashboard cache: $e');
    }
  }

  // ─── Account setup ────────────────────────────────────────
  Future<void> _setupDefaultAccountAndLocation() async {
    try {
      final svc    = ChangeAccountService();
      final cookie = await SecureStorage.getCookie();

      try {
        final homeResp = await _client.get(
          Uri.parse('${ApiConstants.baseUrl}/api/Home'),
          headers: {'Accept': 'application/json', 'Cookie': cookie ?? ''},
        ).timeout(const Duration(seconds: 8));

        if (homeResp.statusCode == 200) {
          final decoded = jsonDecode(homeResp.body);
          if (decoded is Map<String, dynamic>) {
            final payload = decoded['data'] ?? decoded['model'] ?? decoded;
            if (payload is Map<String, dynamic>) {
              final accountId   = payload['parentAccountId']?.toString();
              final accountName = (payload['parentAccount'] ?? payload['accountName'] ?? '').toString();
              if (accountId != null && accountId.isNotEmpty && accountId != '0') {
                await _saveAccountAndLocation(svc, accountId, accountName);
                return;
              }
            }
          }
        }
      } catch (e) {
        AppLogger.d('⚠️ Home API: $e');
      }

      final accounts = await svc.fetchParentAccounts();
      if (accounts.isEmpty) return;

      // ✅ Parallel check — 5 accounts ek saath test karo
      bool found = false;
      final chunks = <List>[];
      for (var i = 0; i < accounts.length && i < 15; i += 5) {
        chunks.add(accounts.sublist(i, (i + 5).clamp(0, accounts.length)));
      }

      for (final chunk in chunks) {
        if (found) break;
        final results = await Future.wait(
          chunk.map((acc) async {
            try {
              final resp = await _client.get(
                Uri.parse('${ApiConstants.baseUrl}/api/Vehicle/GetVehicleByUser/${acc.parentAccountId}/0?timeStamp=0'),
                headers: {'Accept': 'application/json', 'Cookie': cookie ?? ''},
              ).timeout(const Duration(seconds: 5));
              if (resp.statusCode == 200) {
                final json = jsonDecode(resp.body);
                if (json['didError'] != true) return acc;
              }
            } catch (_) {}
            return null;
          }),
        );

        final validAcc = results.firstWhere((r) => r != null, orElse: () => null);
        if (validAcc != null) {
          found = true;
          await _saveAccountAndLocation(svc, validAcc.parentAccountId.toString(), validAcc.accountName);
          return;
        }
      }

      final first = accounts.first;
      await _saveAccountAndLocation(svc, first.parentAccountId.toString(), first.accountName);
    } catch (e) {
      AppLogger.d('⚠️ Account setup error: $e');
    }
  }

  Future<void> _saveAccountAndLocation(
      ChangeAccountService svc, String accountId, String accountName) async {
    await SecureStorage.saveParentAccount(id: accountId, name: accountName);
    final parentIdInt = int.tryParse(accountId);
    if (parentIdInt == null) return;
    final locs = await svc.fetchLocations(parentIdInt);
    if (locs.isEmpty) {
      await SecureStorage.saveLocation(id: '0', name: 'All Locations');
    } else {
      final firstLoc = locs.first;
      await SecureStorage.saveLocation(
          id: firstLoc.locationId.toString(), name: firstLoc.locationName);
      String currency = firstLoc.currency ?? '';
      if (currency.isEmpty) {
        final fetched = await svc.fetchLocationCurrency(firstLoc.locationId);
        currency = fetched ?? '';
      }
      if (currency.isNotEmpty) {
        await SecureStorage.saveCurrency(currency);
      }
      await svc.fetchAndSaveNoOfTreadDepthReadings(firstLoc.locationId);
    }
  }

  void retry() {
    hasError.value   = false;
    progress.value   = 0.0;
    statusText.value = 'Starting...';
    _startDownload();
  }
}