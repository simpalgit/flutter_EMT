import 'package:flutter/material.dart';
import 'package:emtrack/models/role/profile_model.dart';
import 'package:emtrack/models/user_models.dart';
import 'package:get/get.dart';
import 'package:emtrack/routes/app_pages.dart';
import '../controllers/preferences_controller.dart';
import '../controllers/home_controller.dart';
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

      // ✅ Pehle global parent/location clear karo — pehle user ka stale data saaf
      await SecureStorage.saveParentAccount(id: '', name: '');
      await SecureStorage.saveLocation(id: '', name: '');

      // ✅ Ab naye user ka last location + parent restore karo
      await _restoreLastLocationForUser(username);

      await getUserProfile();
      await _syncUserPreferences();

      // ✅ HomeController ka purana instance delete karo (cached data avoid karne ke liye)
      if (Get.isRegistered<HomeController>()) {
        Get.delete<HomeController>();
      }

      Get.offAllNamed(AppPages.DOWNLOAD);
      await Future.delayed(const Duration(milliseconds: 300));
      LoadingHelper.hideLoading();

      return loggedUser;
    } catch (e) {
      LoadingHelper.hideLoading();
      Get.snackbar('Error', 'Connection problem.', backgroundColor: Colors.orange);
      return null;
    }
  }

  /// ✅ FIXED: User-specific location AND parent account dono restore karo
  /// Cache fresh reload karo taaki multi-user switching pe stale data na aaye
  Future<void> _restoreLastLocationForUser(String username) async {
    // ✅ KEY FIX: SecureStorage cache ko fresh reload karo — jab user switch karta hai
    // toh purana user ka cache memory mein hota hai, fresh load se sahi data milega
    await SecureStorage.loadAll();

    final lastLocId      = await SecureStorage.getLocationIdForUser(username);
    final lastLocName    = await SecureStorage.getLocationNameForUser(username);
    final lastParentId   = await SecureStorage.getParentAccountIdForUser(username);
    final lastParentName = await SecureStorage.getParentAccountNameForUser(username);

    if (lastLocId != null && lastLocId.isNotEmpty) {
      await SecureStorage.saveLocation(id: lastLocId, name: lastLocName ?? '');
      print('✅ Restored last location for $username: $lastLocName (id: $lastLocId)');
    } else {
      print('ℹ️ No saved location found for $username — global location already cleared');
    }

    if (lastParentId != null && lastParentId.isNotEmpty) {
      await SecureStorage.saveParentAccount(id: lastParentId, name: lastParentName ?? '');
      print('✅ Restored last parent account for $username: $lastParentName (id: $lastParentId)');
    } else {
      print('ℹ️ No saved parent account found for $username — global parent already cleared');
    }
  }

  Future<void> _syncUserPreferences() async {
    try {
      final PreferencesController prefCtrl = Get.isRegistered<PreferencesController>()
          ? Get.find<PreferencesController>()
          : Get.put(PreferencesController());
      await prefCtrl.syncFromApi();
    } catch (e) {
      print('⚠️ Sync error: $e');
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

  /// ✅ FIXED: Logout pe global parent + location keys bhi clear karo
  Future<void> logout() async {
    try {
      await SecureStorage.clearToken();
      await SecureStorage.clearUserName();
      await SecureStorage.saveUserProfileRole('');
      await SecureStorage.saveUserProfileName('');

      // ✅ Global shared keys clear karo taaki doosra user stale data na dekhe
      await SecureStorage.saveParentAccount(id: '', name: '');
      await SecureStorage.saveLocation(id: '', name: '');

      user.value = null;
      Get.offAllNamed(AppPages.LOGIN);
    } catch (e) {
      Get.offAllNamed(AppPages.LOGIN);
    }
  }
}