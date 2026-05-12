import 'package:flutter/material.dart';
import 'package:emtrack/models/role/profile_model.dart';
import 'package:emtrack/models/user_models.dart';
import 'package:get/get.dart';
import 'package:emtrack/routes/app_pages.dart';
import '../controllers/preferences_controller.dart';
import '../services/auth_service.dart';
import '../utils/diolog_helper.dart';
import '../utils/secure_storage.dart';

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

  // ─── LOGIN ────────────────────────────────────────────────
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
      await SecureStorage.savePassword(password);
      await SecureStorage.saveToken(loggedUser.token ?? 'session_active');

      // ✅ Is user ki last saved location restore karo
      await _restoreLastLocationForUser(username);

      await getUserProfile();
      await _syncUserPreferences();

      Get.offAllNamed(AppPages.DOWNLOAD);
      await Future.delayed(const Duration(milliseconds: 300));
      LoadingHelper.hideLoading();

      return loggedUser;
    } catch (e) {
      LoadingHelper.hideLoading();
      Get.snackbar('Error', 'Connection problem.',
          backgroundColor: Colors.orange);
      return null;
    }
  }

  Future<void> _restoreLastLocationForUser(String username) async {
    final lastLocId   = await SecureStorage.getLocationIdForUser(username);
    final lastLocName = await SecureStorage.getLocationNameForUser(username);

    if (lastLocId != null && lastLocId.isNotEmpty) {
      // Is user ki last location current active location bana do
      await SecureStorage.saveLocation(id: lastLocId, name: lastLocName ?? '');
      print('✅ Restored last location for $username: $lastLocName ($lastLocId)');
    }
    // Agar koi saved location nahi → DownloadController apna default setup karega
  }
  // ─── Sync preferences from API after login ───────────────
  /// API se saved preferences fetch karo aur Hive mein store karo.
  /// Fail ho toh silent — Hive mein jo pehle se pada hai woh use hoga.
  Future<void> _syncUserPreferences() async {
    try {
      // PreferencesController already registered hai (GetX binding ya lazy),
      // agar nahi hai toh abhi create karo
      final PreferencesController prefCtrl =
      Get.isRegistered<PreferencesController>()
          ? Get.find<PreferencesController>()
          : Get.put(PreferencesController());

      await prefCtrl.syncFromApi();
    } catch (e) {
      // Preferences sync fail — app chalta rahega Hive defaults ke saath
      print('⚠️ _syncUserPreferences error (non-fatal): $e');
    }
  }

  // ─── GET USER PROFILE ────────────────────────────────────
  Future<UserProfile?> getUserProfile() async {
    try {
      final UserProfile? userData = await AuthService.getUserprofile();
      if (userData == null) return null;

      await SecureStorage.saveUserProfileRole(userData.userRole ?? '');
      await SecureStorage.saveUserProfileName(
        '${userData.firstName ?? ''} ${userData.lastName ?? ''}'.trim(),
      );

      userRole.value = userData.userRole ?? '';
      userName.value =
          '${userData.firstName ?? ''} ${userData.lastName ?? ''}'.trim();

      return userData;
    } catch (e) {
      errorMessage.value = 'Failed to load profile';
      return null;
    }
  }

  // ─── LOGOUT ───────────────────────────────────────────────
  Future<void> logout() async {
    try {
      await SecureStorage.clearToken();
      await SecureStorage.clearCookie();
      await SecureStorage.clearXsrfToken();
      await SecureStorage.clearUserName();
      await SecureStorage.clearPassword();
      await SecureStorage.saveUserProfileRole('');
      await SecureStorage.saveUserProfileName('');
      await SecureStorage.clearPreferences();
      // await SecureStorage.clearLocation();
      user.value = null;

      Get.snackbar(
        'Logged Out',
        'Session closed.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.grey[800],
        colorText: Colors.white,
      );

      Get.offAllNamed(AppPages.LOGIN);
    } catch (e) {
      Get.offAllNamed(AppPages.LOGIN);
    }
  }
}