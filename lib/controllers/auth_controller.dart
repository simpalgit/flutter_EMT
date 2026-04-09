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

  //  LOGIN

  Future<UserModel?> login(String username, String password) async {
    try {
      isLoading.value    = true;
      errorMessage.value = '';

      final UserModel? loggedUser =
          await AuthService.login(username, password);

      if (loggedUser == null) {
        errorMessage.value = 'Invalid username or password';
        return null;
      }

      await SecureStorage.saveUserName(username);
      await SecureStorage.saveToken('logged_in');

      // Profile save karo
      await getUserProfile();

      // ── DOWNLOAD screen pe bhejo — wahan data fetch hoga, phir HOME ──
      Get.offAllNamed(AppPages.DOWNLOAD);

      return loggedUser;
    } catch (e) {
      errorMessage.value = 'Something went wrong';
      print('Login error: $e');
      return null;
    } finally {
      isLoading.value = false;
    }
  }

  // PROFILE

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

  //  LOGOUT

  Future<void> logout() async {
    await SecureStorage.clearToken();
    await SecureStorage.clearCookie();
    await SecureStorage.clearXsrfToken();
    await SecureStorage.saveUserProfileRole('');
    await SecureStorage.saveUserProfileName('');
    await SecureStorage.saveParentAccount(id: '', name: '');
    await SecureStorage.saveLocation(id: '', name: '');

    // Hive data clear
    await HiveService.clearAll();

    user.value = null;
    Get.offAllNamed(AppPages.LOGIN);
  }
}
