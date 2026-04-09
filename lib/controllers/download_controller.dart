import 'package:emtrack/services/change_account_service.dart';
import 'package:emtrack/services/home_service.dart';
import 'package:emtrack/services/master_data_service.dart';
import 'package:emtrack/utils/hive_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:get/get.dart';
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

  Future<void> _setupDefaultAccountAndLocation() async {
    try {
      final svc      = ChangeAccountService();
      final accounts = await svc.fetchParentAccounts();
      if (accounts.isEmpty) return;

      final first = accounts.first;
      await SecureStorage.saveParentAccount(
        id:   first.parentAccountId.toString(),
        name: first.accountName,
      );

      final locs = await svc.fetchLocations(first.parentAccountId);
      if (locs.isEmpty) {
        await SecureStorage.saveLocation(id: '0', name: 'All Locations');
      } else {
        await SecureStorage.saveLocation(
          id:   locs.first.locationId.toString(),
          name: locs.first.locationName,
        );
      }
    } catch (e) {
      print('⚠️ Account setup: $e');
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
