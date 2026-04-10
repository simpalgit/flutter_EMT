import 'package:flutter/material.dart';
import 'package:emtrack/models/role/profile_model.dart';
import 'package:emtrack/models/user_models.dart';
import 'package:get/get.dart';
import 'package:emtrack/routes/app_pages.dart';
import '../services/auth_service.dart';
import '../utils/diolog_helper.dart';
import '../utils/hive_service.dart';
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

  // --- LOGIN LOGIC ---
  Future<UserModel?> login(String username, String password) async {
    try {
      LoadingHelper.showLoading();
      errorMessage.value = '';

      final UserModel? loggedUser = await AuthService.login(username, password);

      if (loggedUser == null) {
        LoadingHelper.hideLoading();
        Get.snackbar(
          'Login Failed',
          'Invalid username or password',
          backgroundColor: Colors.redAccent,
          colorText: Colors.white,
        );
        return null;
      }

      await SecureStorage.saveUserName(username);
      await SecureStorage.saveToken('logged_in');
      await getUserProfile();

      Get.offAllNamed(AppPages.DOWNLOAD);

      await Future.delayed(const Duration(milliseconds: 300));
      LoadingHelper.hideLoading();

      return loggedUser;
    } catch (e) {
      LoadingHelper.hideLoading();
      Get.snackbar(
        'Error',
        'Connection problem.',
        backgroundColor: Colors.orange,
      );
      return null;
    }
  }

  // --- PROFILE LOGIC ---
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

  // --- LOGOUT LOGIC ---
  Future<void> logout() async {
    try {
      await SecureStorage.clearToken();
      await SecureStorage.clearCookie();
      await SecureStorage.clearXsrfToken();
      await SecureStorage.saveUserProfileRole('');
      await SecureStorage.saveUserProfileName('');
      await SecureStorage.saveParentAccount(id: '', name: '');
      await SecureStorage.saveLocation(id: '', name: '');

      await HiveService.clearAll();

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