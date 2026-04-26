import 'dart:convert';
import 'package:emtrack/services/api_constants.dart';
import 'package:emtrack/services/change_account_service.dart';
import 'package:emtrack/services/home_service.dart';
import 'package:emtrack/services/master_data_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import '../routes/app_pages.dart';
import '../services/offline_hive_service.dart';
class DownloadController extends GetxController {
  final progress     = 0.0.obs;
  final statusText   = 'Starting...'.obs;
  final hasError     = false.obs;
  final errorMessage = ''.obs;

  @override
  void onInit() {
    super.onInit();
    _startDownload();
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
        print('✅ Fresh login: auto account setup done');
      }
      _update(0.15, 'Account ready ✓');

      // Step 2 — Master Data download + Hive save
      _update(0.20, 'Downloading master data...');
      await _downloadAndSaveMasterData();
      _update(0.40, 'Master data saved offline ✓');

      // Step 3 — Accounts & Locations save
      _update(0.45, 'Saving accounts & locations offline...');
      await _downloadAndSaveAccountsLocations();
      _update(0.55, 'Accounts ready ✓');

      // Step 4 — Vehicles download + Hive save
      _update(0.58, 'Downloading vehicles...');
      await _downloadAndSaveVehicles();
      _update(0.75, 'Vehicles saved offline ✓');

      // Step 5 — Tyres download + Hive save
      _update(0.78, 'Downloading tyres...');
      await _downloadAndSaveTyres();
      _update(0.90, 'Tyres saved offline ✓');

      // Step 6 — Dashboard counts cache
      _update(0.93, 'Caching dashboard counts...');
      await _cacheDashboardCounts();
      _update(1.0, 'All done! ✓');

      await Future.delayed(const Duration(milliseconds: 500));
      Get.offAllNamed(AppPages.HOME);
    } catch (e) {
      hasError.value     = true;
      errorMessage.value = 'Download failed. Check connection and retry.';
      print('❌ DownloadController: $e');
    }
  }

  void _update(double val, String text) {
    progress.value   = val;
    statusText.value = text;
    print('📥 [${(val * 100).toInt()}%] $text');
  }

  // ─── Master Data ──────────────────────────────────────────
  Future<void> _downloadAndSaveMasterData() async {
    try {
      final svc = MasterDataService();
      final data = await svc.fetchMasterDataFromApi(); // returns Map<String,dynamic>
      await OfflineHiveService.saveMasterData(data);
      print('✅ MasterData downloaded and saved to Hive');
    } catch (e) {
      print('⚠️ MasterData save error: $e');
      // Non-fatal: app chalti rahegi
    }
  }

  // ─── Accounts & Locations ────────────────────────────────
  Future<void> _downloadAndSaveAccountsLocations() async {
    try {
      final svc = ChangeAccountService();
      final cookie = await SecureStorage.getCookie();

      // Accounts
      final accounts = await svc.fetchParentAccounts();
      await OfflineHiveService.saveAccounts(
        accounts.map((a) => {
          'parentAccountId': a.parentAccountId,
          'accountName': a.accountName,
        }).toList(),
      );
      print('✅ Accounts saved: ${accounts.length}');

      // Locations (selected account ki)
      final parentIdStr = await SecureStorage.getParentAccountId();
      final parentId = int.tryParse(parentIdStr ?? '');
      if (parentId != null) {
        final locs = await svc.fetchLocations(parentId);
        await OfflineHiveService.saveLocations(
          locs.map((l) => {
            'locationId': l.locationId,
            'locationName': l.locationName,
            'parentAccountId': parentId,
          }).toList(),
        );
        print('✅ Locations saved: ${locs.length}');
      }
    } catch (e) {
      print('⚠️ Accounts/Locations save error: $e');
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
        print('✅ Vehicles saved to Hive: ${rawList.length}');
      }
    } catch (e) {
      print('⚠️ Vehicles save error: $e');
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
        print('✅ Tyres saved to Hive: ${rawList.length}');
      }
    } catch (e) {
      print('⚠️ Tyres save error: $e');
    }
  }

  // ─── Dashboard counts ─────────────────────────────────────
  Future<void> _cacheDashboardCounts() async {
    try {
      final dash = await HomeService.fetchReportDashboardHomeData();
      if (dash != null) {
        await SecureStorage.saveDashboardCounts(
          vehicleCount: dash.vehicleCount    ?? 0,
          tyreCount:    dash.totalTiresCount ?? 0,
        );
        print('✅ Dashboard counts: ${dash.vehicleCount} vehicles, ${dash.totalTiresCount} tyres');
      }
    } catch (e) {
      print('⚠️ Dashboard cache: $e');
    }
  }

  // ─── Account setup (same as before) ──────────────────────
  Future<void> _setupDefaultAccountAndLocation() async {
    try {
      final svc    = ChangeAccountService();
      final cookie = await SecureStorage.getCookie();

      try {
        final homeResp = await http.get(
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
        print('⚠️ Home API: $e');
      }

      final accounts = await svc.fetchParentAccounts();
      if (accounts.isEmpty) return;

      for (final acc in accounts.take(15)) {
        try {
          final testResp = await http.get(
            Uri.parse('${ApiConstants.baseUrl}/api/Vehicle/GetVehicleByUser/${acc.parentAccountId}/0?timeStamp=0'),
            headers: {'Accept': 'application/json', 'Cookie': cookie ?? ''},
          ).timeout(const Duration(seconds: 5));

          if (testResp.statusCode == 200) {
            final json = jsonDecode(testResp.body);
            if (json['didError'] != true) {
              await _saveAccountAndLocation(svc, acc.parentAccountId.toString(), acc.accountName);
              return;
            }
          }
        } catch (_) { continue; }
      }

      final first = accounts.first;
      await _saveAccountAndLocation(svc, first.parentAccountId.toString(), first.accountName);
    } catch (e) {
      print('⚠️ Account setup error: $e');
    }
  }

  Future<void> _saveAccountAndLocation(ChangeAccountService svc, String accountId, String accountName) async {
    await SecureStorage.saveParentAccount(id: accountId, name: accountName);
    final parentIdInt = int.tryParse(accountId);
    if (parentIdInt == null) return;
    final locs = await svc.fetchLocations(parentIdInt);
    if (locs.isEmpty) {
      await SecureStorage.saveLocation(id: '0', name: 'All Locations');
    } else {
      await SecureStorage.saveLocation(id: locs.first.locationId.toString(), name: locs.first.locationName);
    }
  }

  void retry() {
    hasError.value   = false;
    progress.value   = 0.0;
    statusText.value = 'Starting...';
    _startDownload();
  }
}