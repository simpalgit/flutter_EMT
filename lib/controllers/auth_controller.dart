import 'package:flutter/material.dart';
import 'package:emtrack/models/role/profile_model.dart';
import 'package:emtrack/models/user_models.dart';
import 'package:get/get.dart';
import 'package:emtrack/routes/app_pages.dart';
import '../services/auth_service.dart';
import '../utils/hive_service.dart';
import '../utils/secure_storage.dart';

class AuthController extends GetxController {
  final isLoading    = false.obs;
  final showPassword = false.obs;
  final user         = Rxn<UserModel>();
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
      isLoading.value    = true;
      errorMessage.value = '';

      // 1. Call API
      final UserModel? loggedUser = await AuthService.login(username, password);

      if (loggedUser == null) {
        isLoading.value = false; // Stop loading if failed
        errorMessage.value = 'Invalid username or password';

        Get.snackbar(
          'Login Failed',
          'Invalid username or password',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Colors.redAccent.withOpacity(0.8),
          colorText: Colors.white,
          margin: const EdgeInsets.all(10),
        );
        return null;
      }

      // 2. Save Basic Credentials
      await SecureStorage.saveUserName(username);
      await SecureStorage.saveToken('logged_in');

      await getUserProfile();

      Get.snackbar(
        'Success',
        'Kindly wait...',
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.blueAccent.withOpacity(0.9),
        colorText: Colors.white,
        icon: const Icon(Icons.sync, color: Colors.white),
        duration: const Duration(seconds: 2),
        showProgressIndicator: true,
        margin: const EdgeInsets.only(top: 20, left: 15, right: 15),
        borderRadius: 10,
        isDismissible: false,
        forwardAnimationCurve: Curves.easeOutBack,
      );

      // 5. Short Delay for UX (Allows user to see the success message)
      await Future.delayed(const Duration(milliseconds: 1500));

      // 6. Navigate to Download Screen
      Get.offAllNamed(AppPages.DOWNLOAD);

      return loggedUser;
    } catch (e) {
      isLoading.value = false;
      errorMessage.value = 'Something went wrong';

      Get.snackbar(
        'Error',
        'Connection problem. Try again.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return null;
    } finally {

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

      // Update Reactive Variables
      userRole.value = userData.userRole ?? '';
      userName.value = '${userData.firstName ?? ''} ${userData.lastName ?? ''}'.trim();

      return userData;
    } catch (e) {
      errorMessage.value = 'Failed to load profile';
      return null;
    }
  }

  // --- LOGOUT LOGIC ---
  Future<void> logout() async {
    try {
      // Clear All Storage
      await SecureStorage.clearToken();
      await SecureStorage.clearCookie();
      await SecureStorage.clearXsrfToken();
      await SecureStorage.saveUserProfileRole('');
      await SecureStorage.saveUserProfileName('');
      await SecureStorage.saveParentAccount(id: '', name: '');
      await SecureStorage.saveLocation(id: '', name: '');

      // Clear Hive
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