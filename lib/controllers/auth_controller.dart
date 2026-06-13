import 'package:emtrack/utils/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:emtrack/models/role/profile_model.dart';
import 'package:emtrack/models/user_models.dart';
import 'package:get/get.dart';
import 'package:emtrack/routes/app_pages.dart';
import '../controllers/preferences_controller.dart';
import '../controllers/home_controller.dart';
import '../services/auth_service.dart';
import '../services/change_account_service.dart';
import '../utils/diolog_helper.dart';
import '../utils/secure_storage.dart';
import '../utils/session_guard.dart';
import 'package:emtrack/utils/app_logger.dart';

class AuthController extends GetxController {
  final isLoading = false.obs;
  final showPassword = false.obs;
  final user = Rxn<UserModel>();
  final errorMessage = ''.obs;

  RxString userRole = ''.obs;
  RxString userName = ''.obs;

  @override
  void onInit() {
    super.onInit();
    loadLocalUser();
  }

  Future<void> loadLocalUser() async {
    userRole.value = await SecureStorage.getUserProfileRole() ?? '';
    userName.value = await SecureStorage.getUserProfileName() ?? '';
  }

  Future<UserModel?> login(String username, String password) async {
    try {
      LoadingHelper.showLoading();
      errorMessage.value = '';

      final UserModel? loggedUser = await AuthService.login(username, password);

      if (loggedUser == null) {
        LoadingHelper.hideLoading();
        Get.snackbar('Login Failed', 'Invalid username or password',
            backgroundColor: Colors.redAccent, colorText: Colors.white);
        return null;
      }

      await SecureStorage.saveUserName(username);


      await SecureStorage.saveToken(loggedUser.token ?? 'session_active');

      await SecureStorage.saveParentAccount(id: '', name: '');
      await SecureStorage.saveLocation(id: '', name: '');

      await _restoreLastLocationForUser(username);

      // ✅ FIX: Login ke baad noOfTreadDepthReadings refresh karo
      // Ye ensure karta hai ki web portal pe set ki gayi tread depth settings
      // edit tyre aur tyre view mein instantly reflect hon
      await _refreshTreadDepthSettings();

      await getUserProfile();
      await _syncUserPreferences();

      if (Get.isRegistered<HomeController>()) {
        Get.delete<HomeController>();
      }

      SessionGuard.resetValidationTimer();

      Get.offAllNamed(AppPages.DOWNLOAD);
      await Future.delayed(const Duration(milliseconds: 300));
      LoadingHelper.hideLoading();

      return loggedUser;
    } catch (e) {
      LoadingHelper.hideLoading();
      Get.snackbar('Error', 'Connection problem.',
          backgroundColor: Colors.orange);
      AppSnackbar.error(
        '$errorMessage',
        title: 'Error',
      );
      return null;
    }
  }

  Future<void> _restoreLastLocationForUser(String username) async {
    await SecureStorage.loadAll();

    final lastLocId = await SecureStorage.getLocationIdForUser(username);
    final lastLocName = await SecureStorage.getLocationNameForUser(username);
    final lastParentId =
    await SecureStorage.getParentAccountIdForUser(username);
    final lastParentName =
    await SecureStorage.getParentAccountNameForUser(username);

    if (lastLocId != null && lastLocId.isNotEmpty) {
      await SecureStorage.saveLocation(
          id: lastLocId, name: lastLocName ?? '');
      AppLogger.d(
          '✅ Restored last location for $username: $lastLocName (id: $lastLocId)');
    } else {
      AppLogger.d(
          'ℹ️ No saved location found for $username — global location already cleared');
    }

    if (lastParentId != null && lastParentId.isNotEmpty) {
      await SecureStorage.saveParentAccount(
          id: lastParentId, name: lastParentName ?? '');
      AppLogger.d(
          '✅ Restored last parent account for $username: $lastParentName (id: $lastParentId)');
    } else {
      AppLogger.d(
          'ℹ️ No saved parent account found for $username — global parent already cleared');
    }
  }

  Future<void> _syncUserPreferences() async {
    try {
      final PreferencesController prefCtrl =
      Get.isRegistered<PreferencesController>()
          ? Get.find<PreferencesController>()
          : Get.put(PreferencesController());
      await prefCtrl.syncFromApi();
    } catch (e) {
      AppLogger.d('⚠️ Sync error: $e');
    }
  }

  Future<UserProfile?> getUserProfile() async {
    try {
      final UserProfile? userData = await AuthService.getUserprofile();
      if (userData == null) return null;

      await SecureStorage.saveUserProfileRole(userData.userRole ?? '');
      await SecureStorage.saveUserProfileName(
          '${userData.firstName ?? ''} ${userData.lastName ?? ''}'.trim());

      userRole.value = userData.userRole ?? '';
      userName.value =
          '${userData.firstName ?? ''} ${userData.lastName ?? ''}'.trim();

      return userData;
    } catch (e) {
      errorMessage.value = 'Failed to load profile';
      return null;
    }
  }

  // ✅ FIX: Login ke baad location ke hisaab se noOfTreadDepthReadings refresh karo
  // Taki web portal se change kiya hua setting immediately edit tyre & tyre view mein dikhe
  Future<void> _refreshTreadDepthSettings() async {
    try {
      final locationId = await SecureStorage.getLocationId();
      if (locationId != null && locationId.isNotEmpty) {
        final id = int.tryParse(locationId);
        if (id != null && id > 0) {
          final svc = ChangeAccountService();
          await svc.fetchAndSaveNoOfTreadDepthReadings(id);
          AppLogger.d('✅ noOfTreadDepthReadings refreshed on login (locationId: $id)');
        }
      }
    } catch (e) {
      AppLogger.d('⚠️ _refreshTreadDepthSettings error (non-fatal): $e');
      // Non-fatal: jo pehle SecureStorage mein save tha wahi use hoga
    }
  }

  Future<void> logout() async {
    user.value = null;
    await SessionGuard.manualLogout();
  }
}