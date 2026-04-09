import 'package:emtrack/models/role/profile_model.dart';
import 'package:emtrack/models/user_models.dart';
import 'package:emtrack/services/home_service.dart';
import 'package:emtrack/services/master_data_service.dart';
import 'package:emtrack/utils/local_db.dart';
import 'package:emtrack/utils/local_storage_service.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:emtrack/routes/app_pages.dart';
import '../services/auth_service.dart';
import '../services/change_account_service.dart';
import '../utils/secure_storage.dart';

class AuthController extends GetxController {
  final isLoading = false.obs;
  final showPassword = false.obs;
  final user = Rxn<UserModel>();
  final errorMessage = ''.obs;
  final downloadProgress = ''.obs; // Login ke baad download status

  RxString userRole = "".obs;
  RxString userName = "".obs;

  @override
  void onInit() {
    super.onInit();
    loadLocalUser();
  }

  Future<void> loadLocalUser() async {
    userRole.value = await SecureStorage.getUserProfileRole() ?? "";
    userName.value = await SecureStorage.getUserProfileName() ?? "";
  }

  // ════════════════════════════════════════════════════════════════════════════
  // 🔐 LOGIN
  // ════════════════════════════════════════════════════════════════════════════

  Future<UserModel?> login(String username, String password) async {
    try {
      isLoading.value = true;
      errorMessage.value = '';

      final UserModel? loggedUser = await AuthService.login(username, password);

      if (loggedUser == null) {
        errorMessage.value = "Invalid username or password";
        return null;
      }

      await SecureStorage.saveUserName(username);
      await SecureStorage.saveToken("logged_in");

      // ── Step 1: Profile save karo ─────────────────────────────────────────
      await getUserProfile();

      // ── Step 2: Default account + location save karo ─────────────────────
      await _saveDefaultAccountAndLocation();

      // ── Step 3: Initial data download (background, non-blocking) ─────────
      // Home pe navigate karo pehle, phir background mein download
      Get.offAllNamed(AppPages.HOME);

      // Background download — non-blocking
      _initialDataDownload();

      return loggedUser;
    } catch (e) {
      errorMessage.value = "Something went wrong";
      print("Login error: $e");
      return null;
    } finally {
      isLoading.value = false;
    }
  }

  // ════════════════════════════════════════════════════════════════════════════
  // 📥 INITIAL DATA DOWNLOAD — Login ke baad background mein
  // ════════════════════════════════════════════════════════════════════════════

  Future<void> _initialDataDownload() async {
    try {
      final parentAccountId = await SecureStorage.getParentAccountId();
      if (parentAccountId == null || parentAccountId.isEmpty) return;

      print("📥 Initial download starting...");

      // Sab parallel mein download karo
      await Future.wait([
        _downloadMasterData(),
        _downloadVehicles(parentAccountId),
        _downloadTyres(parentAccountId),
        _downloadAccounts(),
      ], eagerError: false); // ek fail ho toh baki continue karo

      print("✅ Initial download complete");
    } catch (e) {
      print("⚠️ Initial download partial error: $e");
      // Error pe crash mat karo — jo mila wo local mein hai
    }
  }

  Future<void> _downloadMasterData() async {
    try {
      final masterService = MasterDataService();
      // fetchMasterData automatically saves to local
      await masterService.fetchMasterData();
      print("✅ MasterData downloaded");
    } catch (e) {
      print("❌ MasterData download error: $e");
    }
  }

  Future<void> _downloadVehicles(String parentAccountId) async {
    try {
      final rawVehicles = await HomeService.fetchVehicleRawList(
        parentAccountId,
      );
      if (rawVehicles != null && rawVehicles.isNotEmpty) {
        await LocalStorageService.saveVehicles(rawVehicles);
        await LocalDatabaseService.saveVehicles(rawVehicles);
        print("✅ Vehicles downloaded: ${rawVehicles.length}");
      }
    } catch (e) {
      print("❌ Vehicles download error: $e");
    }
  }

  Future<void> _downloadTyres(String parentAccountId) async {
    try {
      final rawTyres = await HomeService.fetchTyreRawList(parentAccountId);
      if (rawTyres != null && rawTyres.isNotEmpty) {
        await LocalStorageService.saveTyres(rawTyres);
        await LocalDatabaseService.saveTires(rawTyres);
        print("✅ Tyres downloaded: ${rawTyres.length}");
      }
    } catch (e) {
      print("❌ Tyres download error: $e");
    }
  }

  Future<void> _downloadAccounts() async {
    try {
      final accountService = ChangeAccountService();
      final accounts = await accountService.fetchParentAccounts();
      if (accounts.isNotEmpty) {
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
        print("✅ Accounts downloaded: ${accountMaps.length}");

        // First account ki locations bhi download karo
        final parentAccountId = await SecureStorage.getParentAccountId();
        final parentIdInt = int.tryParse(parentAccountId ?? '');
        if (parentIdInt != null) {
          final locations = await accountService.fetchLocations(parentIdInt);
          if (locations.isNotEmpty) {
            final locationMaps = locations
                .map(
                  (l) => {
                    'locationId': l.locationId,
                    'locationName': l.locationName,
                    'parentAccountId': parentIdInt,
                  },
                )
                .toList();
            await LocalStorageService.saveLocations(locationMaps);
            print("✅ Locations downloaded: ${locationMaps.length}");
          }
        }
      }
    } catch (e) {
      print("❌ Accounts download error: $e");
    }
  }

  // ════════════════════════════════════════════════════════════════════════════
  // 🏢 DEFAULT ACCOUNT + LOCATION
  // ════════════════════════════════════════════════════════════════════════════

  Future<void> _saveDefaultAccountAndLocation() async {
    try {
      final accountService = ChangeAccountService();
      final accounts = await accountService.fetchParentAccounts();
      if (accounts.isEmpty) return;

      final firstAccount = accounts.first;
      await SecureStorage.saveParentAccount(
        id: firstAccount.parentAccountId.toString(),
        name: firstAccount.accountName,
      );
      print("✅ Default account: ${firstAccount.accountName}");

      final locations = await accountService.fetchLocations(
        firstAccount.parentAccountId,
      );
      if (locations.isEmpty) {
        await SecureStorage.saveLocation(id: '0', name: 'All Locations');
        return;
      }

      await SecureStorage.saveLocation(
        id: locations.first.locationId.toString(),
        name: locations.first.locationName,
      );
      print("✅ Default location: ${locations.first.locationName}");
    } catch (e) {
      print("❌ _saveDefaultAccountAndLocation error: $e");
    }
  }

  // ════════════════════════════════════════════════════════════════════════════
  // 👤 PROFILE
  // ════════════════════════════════════════════════════════════════════════════

  Future<UserProfile?> getUserProfile() async {
    try {
      isLoading.value = true;
      final UserProfile? userData = await AuthService.getUserprofile();
      if (userData == null) return null;

      await SecureStorage.saveUserProfileRole(userData.userRole ?? "");
      await SecureStorage.saveUserProfileName(
        "${userData.firstName ?? ""} ${userData.lastName ?? ""}".trim(),
      );

      userRole.value = userData.userRole ?? "";
      userName.value = "${userData.firstName ?? ""} ${userData.lastName ?? ""}"
          .trim();

      return userData;
    } catch (e) {
      errorMessage.value = "Failed to load profile";
      return null;
    } finally {
      isLoading.value = false;
    }
  }

  // ════════════════════════════════════════════════════════════════════════════
  // 🚪 LOGOUT
  // ════════════════════════════════════════════════════════════════════════════

  Future<void> logout() async {
    await SecureStorage.clearToken();
    await SecureStorage.clearCookie();
    await SecureStorage.saveUserProfileRole("");
    await SecureStorage.saveUserProfileName("");
    await SecureStorage.saveParentAccount(id: '', name: '');
    await SecureStorage.saveLocation(id: '', name: '');

    // Local data clear karo logout pe
    await LocalStorageService.clearAll();
    await LocalDatabaseService.clearAll();

    user.value = null;
    Get.offAllNamed(AppPages.LOGIN);
  }
}
