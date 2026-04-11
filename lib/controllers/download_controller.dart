import 'dart:convert';
import 'package:emtrack/services/api_constants.dart';
import 'package:emtrack/services/change_account_service.dart';
import 'package:emtrack/services/home_service.dart';
import 'package:emtrack/services/master_data_service.dart';
import 'package:emtrack/utils/hive_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import '../routes/app_pages.dart';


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

      //  Default account + location
      _update(0.05, 'Setting up account...');
      await _setupDefaultAccountAndLocation();
      _update(0.2, 'Account ready ✓');

      //  Master data
      _update(0.25, 'Downloading master data...');
      await _downloadMasterData();
      _update(0.4, 'Master data ready ✓');

      //  Vehicles
      _update(0.45, 'Downloading vehicles...');
      final parentAccountId = await SecureStorage.getParentAccountId();
      if (parentAccountId != null && parentAccountId.isNotEmpty) {
        await _downloadVehicles(parentAccountId);
      }
      _update(0.6, 'Vehicles ready ✓');

      // Tyres
      _update(0.65, 'Downloading tyres...');
      if (parentAccountId != null && parentAccountId.isNotEmpty) {
        await _downloadTyres(parentAccountId);
      }
      _update(0.8, 'Tyres ready ✓');

      //  Step  Accounts + Locations cache
      _update(0.85, 'Finalising...');
      await _downloadAccountsAndLocations();

      // ✅ Dashboard count cache — taaki home screen pe koi jump na ho
      await _cacheDashboardCounts();

      _update(1.0, 'All done! ✓');

      //  Navigate to HOME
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

  Future<void> _downloadMasterData() async {
    try {
      final svc  = MasterDataService();
      final data = await svc.fetchMasterDataFromApi();
      await HiveService.saveMasterData(data);
    } catch (e) {
      print('⚠️ MasterData: $e');
    }
  }

  Future<void> _downloadVehicles(String parentAccountId) async {
    try {
      final list = await HomeService.fetchVehicleRawList(parentAccountId);
      if (list != null && list.isNotEmpty) {
        await HiveService.saveVehicles(list);
        print('✅ Vehicles: ${list.length}');
      }
    } catch (e) {
      print('⚠️ Vehicles: $e');
    }
  }

  Future<void> _downloadTyres(String parentAccountId) async {
    try {
      final list = await HomeService.fetchTyreRawList(parentAccountId);
      if (list != null && list.isNotEmpty) {
        await HiveService.saveTires(list);
        print('✅ Tyres: ${list.length}');
      }
    } catch (e) {
      print('⚠️ Tyres: $e');
    }
  }

  // ── Account + Location Setup ──────────────────────────────────────────────
  // ✅ FIX: User ka assigned account dhundho — 3 step priority:
  //   1. /api/Home API se account ID lo (user ka actual account)
  //   2. Accounts list mein se pehla wala jo vehicle API pe 200 de
  //   3. Last resort: accounts.first
  Future<void> _setupDefaultAccountAndLocation() async {
    try {
      final svc    = ChangeAccountService();
      final cookie = await SecureStorage.getCookie();

      // ── Step 1: /api/Home se user ka assigned account lo ─────────────────
      print('🔍 Fetching user account from Home API...');
      try {
        final homeResp = await http.get(
          Uri.parse('${ApiConstants.baseUrl}/api/Home'),
          headers: {'Accept': 'application/json', 'Cookie': cookie ?? ''},
        ).timeout(const Duration(seconds: 8));

        print('🏠 Home API status: ${homeResp.statusCode}');

        if (homeResp.statusCode == 200) {
          final decoded = jsonDecode(homeResp.body);
          if (decoded is Map<String, dynamic>) {
            final payload = decoded['data'] ?? decoded['model'] ?? decoded;
            if (payload is Map<String, dynamic>) {
              final accountId   = payload['parentAccountId']?.toString();
              final accountName = (payload['parentAccount'] ?? payload['accountName'] ?? '').toString();
              if (accountId != null && accountId.isNotEmpty && accountId != '0' && accountId != 'null') {
                print('🏠✅ Home API account: $accountName ($accountId)');
                await _saveAccountAndLocation(svc, accountId, accountName);
                return;
              }
            }
          }
        }
      } catch (e) {
        print('⚠️ Home API failed: $e — trying accounts list');
      }

      // ── Step 2: Accounts list mein se working account dhundho ────────────
      print('🔍 Searching working account from list...');
      final accounts = await svc.fetchParentAccounts();
      print('📋 Total accounts: ${accounts.length}');

      if (accounts.isEmpty) {
        print('⚠️ No accounts found');
        return;
      }

      for (final acc in accounts.take(15)) {
        try {
          final testResp = await http.get(
            Uri.parse('${ApiConstants.baseUrl}/api/Vehicle/GetVehicleByUser/${acc.parentAccountId}/0?timeStamp=0'),
            headers: {'Accept': 'application/json', 'Cookie': cookie ?? ''},
          ).timeout(const Duration(seconds: 5));

          if (testResp.statusCode == 200) {
            final json = jsonDecode(testResp.body);
            if (json['didError'] != true) {
              print('✅ Working account found: ${acc.accountName} (${acc.parentAccountId})');
              await _saveAccountAndLocation(svc, acc.parentAccountId.toString(), acc.accountName);
              return;
            }
          }
          print('⚠️ Account ${acc.parentAccountId} → ${testResp.statusCode} — skip');
        } catch (_) {
          continue;
        }
      }

      // ── Step 3: Last resort ───────────────────────────────────────────────
      final first = accounts.first;
      print('⚠️ Fallback to: ${first.accountName}');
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
    print('📍 Locations for $accountId: ${locs.length}');
    if (locs.isEmpty) {
      await SecureStorage.saveLocation(id: '0', name: 'All Locations');
    } else {
      await SecureStorage.saveLocation(id: locs.first.locationId.toString(), name: locs.first.locationName);
    }
  }


  Future<void> _cacheDashboardCounts() async {
    try {
      final dash = await HomeService.fetchReportDashboardHomeData();
      if (dash != null) {
        await SecureStorage.saveDashboardCounts(
          vehicleCount: dash.vehicleCount    ?? 0,
          tyreCount:    dash.totalTiresCount ?? 0,
        );
        print('✅ Dashboard counts cached: ${dash.vehicleCount} vehicles, ${dash.totalTiresCount} tyres');
      }
    } catch (e) {
      print('⚠️ Dashboard cache: $e');
    }
  }

  Future<void> _downloadAccountsAndLocations() async {
    try {
      final svc            = ChangeAccountService();
      final parentIdStr    = await SecureStorage.getParentAccountId();
      final parentIdInt    = int.tryParse(parentIdStr ?? '');
      final accounts       = await svc.fetchParentAccounts();

      if (accounts.isNotEmpty) {
        await HiveService.saveAccounts(accounts.map((a) => {
          'parentAccountId': a.parentAccountId,
          'accountName':     a.accountName,
          'createdBy':       a.createdBy,
        }).toList());
      }

      if (parentIdInt != null) {
        final locs = await svc.fetchLocations(parentIdInt);
        if (locs.isNotEmpty) {
          await HiveService.saveLocations(locs.map((l) => {
            'locationId':      l.locationId,
            'locationName':    l.locationName,
            'parentAccountId': parentIdInt,
          }).toList());
        }
      }
    } catch (e) {
      print('⚠️ Accounts/Locations: $e');
    }
  }

  void retry() {
    hasError.value   = false;
    progress.value   = 0.0;
    statusText.value = 'Starting...';
    _startDownload();
  }
}