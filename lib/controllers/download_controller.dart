import 'dart:convert';
import 'package:emtrack/services/api_constants.dart';
import 'package:emtrack/services/change_account_service.dart';
import 'package:emtrack/services/home_service.dart';
import 'package:emtrack/services/master_data_service.dart';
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

      _update(0.05, 'Setting up account...');
      final existingAccountId  = await SecureStorage.getParentAccountId();
      final existingLocationId = await SecureStorage.getLocationId();
      final hasExistingAccount =
          existingAccountId  != null && existingAccountId.isNotEmpty  && existingAccountId  != '0' &&
          existingLocationId != null && existingLocationId.isNotEmpty && existingLocationId != '0';

      if (!hasExistingAccount) {
        await _setupDefaultAccountAndLocation();
        print('✅ Fresh login: auto account setup done');
      } else {
        print('✅ Existing account $existingAccountId — keeping user selection');
      }
      _update(0.2, 'Account ready ✓');

      _update(0.25, 'Downloading master data...');
      await _verifyMasterData();
      _update(0.5, 'Master data ready ✓');

      _update(0.6, 'Caching dashboard counts...');
      await _cacheDashboardCounts();
      _update(0.85, 'Counts ready ✓');

      _update(0.9, 'Finalising...');
      await _downloadAccountsAndLocations();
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

  Future<void> _verifyMasterData() async {
    try {
      await MasterDataService().fetchMasterDataFromApi();
      print('✅ MasterData verified from API');
    } catch (e) {
      print('⚠️ MasterData: $e');
    }
  }

  Future<void> _setupDefaultAccountAndLocation() async {
    try {
      final svc    = ChangeAccountService();
      final cookie = await SecureStorage.getCookie();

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
        } catch (_) {
          continue;
        }
      }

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

  Future<void> _downloadAccountsAndLocations() async {
    try {
      final svc         = ChangeAccountService();
      final parentIdStr = await SecureStorage.getParentAccountId();
      final parentIdInt = int.tryParse(parentIdStr ?? '');
      // Just verify accounts are accessible — no local saving
      await svc.fetchParentAccounts();
      if (parentIdInt != null) {
        await svc.fetchLocations(parentIdInt);
      }
    } catch (e) {
      print('⚠️ Accounts/Locations verify: $e');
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
        print('✅ Dashboard counts: ${dash.vehicleCount} vehicles, ${dash.totalTiresCount} tyres');
      }
    } catch (e) {
      print('⚠️ Dashboard cache: $e');
    }
  }

  void retry() {
    hasError.value   = false;
    progress.value   = 0.0;
    statusText.value = 'Starting...';
    _startDownload();
  }
}
