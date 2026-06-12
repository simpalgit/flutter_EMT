import 'dart:convert';
import 'package:emtrack/user_management/user_management_list_controller.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import '../services/api_constants.dart';
import '../services/role_service.dart';
import 'package:emtrack/utils/app_logger.dart';

class UserManagementController extends GetxController {
  // ── Form Keys ──────────────────────────────────────────────────────────────
  final loginFormKey = GlobalKey<FormState>();
  final personalFormKey = GlobalKey<FormState>();
  final preferenceFormKey = GlobalKey<FormState>();

  // ── Step ───────────────────────────────────────────────────────────────────
  final currentStep = 0.obs;
  final int totalSteps = 3;

  // ── Loading ────────────────────────────────────────────────────────────────
  final isLoading = false.obs;

  // ── Focus Nodes ────────────────────────────────────────────────────────────
  final firstNameFocus = FocusNode();
  final middleNameFocus = FocusNode();

  // ── Text Controllers ───────────────────────────────────────────────────────
  final usernameC = TextEditingController();
  final passwordC = TextEditingController();
  final emailC = TextEditingController();
  final firstNameC = TextEditingController();
  final middleNameC = TextEditingController();
  final lastNameC = TextEditingController();
  final phoneC = TextEditingController();

  // ── Dropdown Values ────────────────────────────────────────────────────────
  final role = ''.obs;
  final country = ''.obs;
  final language = ''.obs;
  final measurement = ''.obs;
  final pressureUnit = ''.obs;

  // ── Dropdown Lists ─────────────────────────────────────────────────────────
  final RxList<String> roles = <String>[].obs;
  final RxList<String> countries = <String>[].obs;

  // ── Preference lists ──────────────────────────────────────────────────────
  final RxList<String> languages = <String>[].obs;
  final RxList<String> measurements = <String>[].obs;
  final RxList<String> pressureUnits = <String>[].obs;

  // ── Country code map ───────────────────────────────────────────────────────
  final Map<String, String> _countryCodeMap = {};

  @override
  void onInit() {
    super.onInit();
    _loadRoles();
    _loadCountries();
    _loadPreferenceLists();
  }

  // ── Load preference lists ──────────────────────────────────────────────────
  void _loadPreferenceLists() {
    languages.assignAll([
      'English (US/Canada)',
      'Español',
      'English(uk/Australia)',
      'Deutsche',
      'Italiano',
      'français',
      '中文',
      'русский',
      'português',
      'polski',
      'serbian',
    ]);
    measurements.assignAll(['Metric', 'Imperial']);
    pressureUnits.assignAll(['PSI', 'KPA', 'BAR']);
  }

  // ── Load Roles from API ────────────────────────────────────────────────────
  Future<void> _loadRoles() async {
    try {
      final cookie = await SecureStorage.getCookie();
      final res = await http.get(
        Uri.parse('${ApiConstants.baseUrl}${ApiConstants.getRoleList}'),
        headers: {'Content-Type': 'application/json', 'Cookie': cookie ?? ''},
      );

      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        List raw = [];
        if (decoded is List)
          raw = decoded;
        else if (decoded['model'] is List)
          raw = decoded['model'];
        else if (decoded['data'] is List)
          raw = decoded['data'];

        final allRoles = raw
            .map<String>((r) {
          if (r is String) return r;
          return r['roleName']?.toString() ??
              r['name']?.toString() ??
              r.toString();
        })
            .where((s) => s.isNotEmpty)
            .toList();

        final currentRole = await SecureStorage.getUserProfileRole() ?? '';
        final allowedRoles = RoleService.assignableRoles(currentRole);
        roles.value = allowedRoles.isNotEmpty
            ? allRoles.where((r) => allowedRoles.contains(r)).toList()
            : allRoles;
      }
    } catch (e) {
      Get.snackbar(
        'Network Error',
        'Please check your network connection',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      final currentRole = await SecureStorage.getUserProfileRole() ?? '';
      final fallbackAll = [
        'EMTADMIN',
        'EMTUSER',
        'EMTAUSER',
        'EMTCADMIN',
        'EMTVO',
        'EMTSUADMIN',
      ];
      final allowedRoles = RoleService.assignableRoles(currentRole);
      roles.value = allowedRoles.isNotEmpty
          ? fallbackAll.where((r) => allowedRoles.contains(r)).toList()
          : fallbackAll;
    }
  }

  // ── Load Countries from API ────────────────────────────────────────────────
  Future<void> _loadCountries() async {
    try {
      final cookie = await SecureStorage.getCookie();
      final res = await http.get(
        Uri.parse('${ApiConstants.baseUrl}${ApiConstants.getAllCountryName}'),
        headers: {'Content-Type': 'application/json', 'Cookie': cookie ?? ''},
      );

      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        List raw = [];
        if (decoded is List)
          raw = decoded;
        else if (decoded['model'] is List)
          raw = decoded['model'];
        else if (decoded['data'] is List)
          raw = decoded['data'];

        _countryCodeMap.clear();
        countries.value = [];
        for (final c in raw) {
          final name =
              c['countryName']?.toString() ?? c['name']?.toString() ?? '';
          final code =
              c['countryCode']?.toString() ??
                  c['code']?.toString() ??
                  c['countryId']?.toString() ??
                  '';
          if (name.isNotEmpty) {
            countries.add(name);
            _countryCodeMap[name] = code;
          }
        }
      }
    } catch (e) {
      Get.snackbar(
        'Network Error',
        'Please check your network connection',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      countries.value = ['India', 'USA', 'UK', 'Australia'];
      _countryCodeMap.addAll({
        'India': 'IN',
        'USA': 'US',
        'UK': 'GB',
        'Australia': 'AU',
      });
    }
  }

  // ── Navigation ─────────────────────────────────────────────────────────────
  void next() {
    if (currentStep.value < totalSteps - 1) currentStep.value++;
  }

  void previous() {
    if (currentStep.value > 0) currentStep.value--;
  }

  // ── Submit ─────────────────────────────────────────────────────────────────
  Future<void> submit() async {
    isLoading.value = true;
    try {
      final username = usernameC.text.trim();

      // Step 1: Create User
      final userId = await _createUser(username);
      if (userId == null) {
        isLoading.value = false;
        return;
      }

      // Step 2: Create Profile
      final profileOk = await _createUserProfile(userId, username);
      if (!profileOk) {
        isLoading.value = false;
        return;
      }

      // Step 3: Assign Role
      final roleOk = await _assignRole(username);
      if (!roleOk) {
        isLoading.value = false;
        return;
      }

      // Step 4: Create Preference (non-critical)
      await _createUserPreference(userId);

      isLoading.value = false;

      Get.back();

      try {
        Get.find<UserManagementListController>().fetchUsers();
      } catch (_) {}

      Get.snackbar(
        'Success',
        'User created successfully',
        backgroundColor: Colors.green,
        colorText: Colors.white,
      );
    } catch (e) {
      isLoading.value = false;
      Get.snackbar(
        'Network Error',
        'Please check your network connection',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    }
  }

  // ── API 1: Create User ─────────────────────────────────────────────────────
  Future<String?> _createUser(String username) async {
    try {
      final cookie = await SecureStorage.getCookie();
      final body = {
        "username": username,
        "password": passwordC.text.trim(),
        "email": emailC.text.trim(),
      };

      final res = await http.post(
        Uri.parse('${ApiConstants.baseUrl}${ApiConstants.createUser}'),
        headers: {'Content-Type': 'application/json', 'Cookie': cookie ?? ''},
        body: jsonEncode(body),
      );

      AppLogger.d('Scale CreateUser STATUS: ${res.statusCode}');
      AppLogger.d('Scale CreateUser BODY:   ${res.body}');

      if (res.statusCode == 200 || res.statusCode == 201) {
        final decoded = jsonDecode(res.body);
        if (decoded is String) return decoded;
        if (decoded['model'] != null) return decoded['model'].toString();
        if (decoded['userId'] != null) return decoded['userId'].toString();
        if (decoded['id'] != null) return decoded['id'].toString();
        if (decoded['message'] != null &&
            decoded['message'].toString().contains('created successfully')) {
          return username;
        }
      }

      try {
        final decoded = jsonDecode(res.body);
        String errorMsg = 'Create user failed';
        if (decoded['errors'] is List && decoded['errors'].isNotEmpty) {
          errorMsg =
              decoded['errors'][0]['description']?.toString() ?? errorMsg;
        } else if (decoded['errorMessage'] != null) {
          errorMsg = decoded['errorMessage'].toString();
        } else if (decoded['message'] != null) {
          errorMsg = decoded['message'].toString();
        }
        Get.snackbar(
          'Error',
          errorMsg,
          backgroundColor: Colors.red,
          colorText: Colors.white,
          duration: const Duration(seconds: 5),
        );
      } catch (_) {
        _showError('Create user failed (${res.statusCode})', res.body);
      }
      return null;
    } catch (e) {
      Get.snackbar(
        'Network Error',
        'Please check your network connection',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return null;
    }
  }

  // ── API 2: Create User Profile ─────────────────────────────────────────────
  Future<bool> _createUserProfile(String userId, String username) async {
    try {
      final cookie = await SecureStorage.getCookie();
      final countryCode = _countryCodeMap[country.value] ?? country.value;

      final body = {
        "userId": userId,
        "firstName": firstNameC.text.trim(),
        "middleName": middleNameC.text.trim(),
        "lastName": lastNameC.text.trim(),
        "emailAddress": emailC.text.trim(),
        "phoneNumber": phoneC.text.trim(),
        "countryCode": countryCode,
        "userRole": role.value,
        "updatedDate": DateTime.now().toIso8601String(),
      };

      final res = await http.post(
        Uri.parse('${ApiConstants.baseUrl}${ApiConstants.createUserProfile}'),
        headers: {'Content-Type': 'application/json', 'Cookie': cookie ?? ''},
        body: jsonEncode(body),
      );

      AppLogger.d('Scale CreateUserProfile STATUS: ${res.statusCode}');
      AppLogger.d('Scale CreateUserProfile BODY:   ${res.body}');

      if (res.statusCode == 200 || res.statusCode == 201) return true;
      _showError('Create profile failed (${res.statusCode})', res.body);
      return false;
    } catch (e) {
      Get.snackbar(
        'Network Error',
        'Please check your network connection',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return false;
    }
  }

  // ── API 3: Assign Role ─────────────────────────────────────────────────────
  Future<bool> _assignRole(String username) async {
    try {
      final cookie = await SecureStorage.getCookie();
      final body = {"roleName": role.value, "username": username};

      final res = await http.post(
        Uri.parse('${ApiConstants.baseUrl}${ApiConstants.assignRole}'),
        headers: {'Content-Type': 'application/json', 'Cookie': cookie ?? ''},
        body: jsonEncode(body),
      );

      AppLogger.d('Scale AssignRole STATUS: ${res.statusCode}');
      AppLogger.d('Scale AssignRole BODY:   ${res.body}');

      if (res.statusCode == 200 || res.statusCode == 201) return true;
      _showError('Assign role failed (${res.statusCode})', res.body);
      return false;
    } catch (e) {
      Get.snackbar(
        'Network Error',
        'Please check your network connection',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return false;
    }
  }

  // ── API 4: Create User Preference ──────────────────────────────────────────
  Future<void> _createUserPreference(String userId) async {
    try {
      final cookie = await SecureStorage.getCookie();
      final parentAccountId = await SecureStorage.getParentAccountId();
      final locationId = await SecureStorage.getLocationId();
      final parentAccountName = await SecureStorage.getParentAccountName();
      final locationName = await SecureStorage.getLocationName();

      final body = {
        "userId": userId,
        "userLanguage": language.value,
        "userMeasurementSystemValue": measurement.value,
        "userPressureUnit": pressureUnit.value,
        "logoLocation": "",
        "updatedBy": usernameC.text.trim(),
        "updatedDate": DateTime.now().toIso8601String(),
        "lastAccessedAccountId": int.tryParse(parentAccountId ?? '0') ?? 0,
        "lastAccessedLocationId": int.tryParse(locationId ?? '0') ?? 0,
        "lastAccessedAccountName": parentAccountName ?? "",
        "lastAccessedLocationName": locationName ?? "",
      };

      final res = await http.post(
        Uri.parse(
          '${ApiConstants.baseUrl}${ApiConstants.createUserPreference}',
        ),
        headers: {'Content-Type': 'application/json', 'Cookie': cookie ?? ''},
        body: jsonEncode(body),
      );

      AppLogger.d('Scale CreateUserPreference STATUS: ${res.statusCode}');
      AppLogger.d('Scale CreateUserPreference BODY:   ${res.body}');
    } catch (e) {
      AppLogger.d('❌ _createUserPreference (non-critical): $e');
    }
  }

  // ── Error Helper ───────────────────────────────────────────────────────────
  void _showError(String title, String msg) {
    String display = msg;
    try {
      final decoded = jsonDecode(msg);
      display =
          decoded['errorMessage']?.toString() ??
              decoded['message']?.toString() ??
              msg;
    } catch (_) {}
    Get.snackbar(
      title,
      display.length > 120 ? '${display.substring(0, 120)}...' : display,
      backgroundColor: Colors.red,
      colorText: Colors.white,
      duration: const Duration(seconds: 4),
    );
  }

  @override
  void onClose() {
    usernameC.dispose();
    passwordC.dispose();
    emailC.dispose();
    firstNameC.dispose();
    middleNameC.dispose();
    lastNameC.dispose();
    phoneC.dispose();
    firstNameFocus.dispose();
    middleNameFocus.dispose();
    super.onClose();
  }
}