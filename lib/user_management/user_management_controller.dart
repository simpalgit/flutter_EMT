import 'dart:convert';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;

import '../services/api_constants.dart';

class UserManagementController extends GetxController {

  // ── Form Keys ─────────────────────────────────────────────────────────────────
  final loginFormKey      = GlobalKey<FormState>();
  final personalFormKey   = GlobalKey<FormState>();
  final preferenceFormKey = GlobalKey<FormState>();

  // ── Step ──────────────────────────────────────────────────────────────────────
  final currentStep = 0.obs;
  final int totalSteps = 3;

  // ── Loading ───────────────────────────────────────────────────────────────────
  final isLoading = false.obs;

  // ── Focus Nodes ───────────────────────────────────────────────────────────────
  final firstNameFocus  = FocusNode();
  final middleNameFocus = FocusNode();

  // ── Text Controllers ──────────────────────────────────────────────────────────
  final usernameC   = TextEditingController();
  final passwordC   = TextEditingController();
  final emailC      = TextEditingController(); // Step 1 mein email bhi lo
  final firstNameC  = TextEditingController();
  final middleNameC = TextEditingController();
  final lastNameC   = TextEditingController();
  final phoneC      = TextEditingController();

  // ── Dropdown Values ───────────────────────────────────────────────────────────
  final role         = ''.obs;
  final country      = ''.obs;
  final language     = ''.obs;
  final measurement  = ''.obs;
  final pressureUnit = ''.obs;

  // ── Dropdown Lists ────────────────────────────────────────────────────────────
  RxList<String> roles         = <String>[].obs;
  RxList<String> countries     = <String>[].obs;
  List<String>   languages     = ApiConstants.languages;
  List<String>   measurements  = ApiConstants.measurements;
  List<String>   pressureUnits = ApiConstants.pressureUnits;

  // ── Country code map (name -> code) ───────────────────────────────────────────
  final Map<String, String> _countryCodeMap = {};

  @override
  void onInit() {
    super.onInit();
    _loadRoles();
    _loadCountries();
  }

  // ── Load Roles ────────────────────────────────────────────────────────────────
  Future<void> _loadRoles() async {
    try {
      final cookie = await SecureStorage.getCookie();
      final uri = Uri.parse(
          '${ApiConstants.baseUrl}${ApiConstants.getRoleList}');
      final res = await http.get(uri, headers: {
        'Content-Type': 'application/json',
        'Cookie': cookie ?? '',
      });

      print('📡 GetRoles STATUS: ${res.statusCode}');
      print('📡 GetRoles BODY:   ${res.body}');

      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        // Response list of strings ya list of objects ho sakta hai
        List raw = [];
        if (decoded is List) {
          raw = decoded;
        } else if (decoded['model'] is List) {
          raw = decoded['model'];
        } else if (decoded['data'] is List) {
          raw = decoded['data'];
        }

        roles.value = raw.map<String>((r) {
          if (r is String) return r;
          return r['roleName']?.toString()
              ?? r['name']?.toString()
              ?? r.toString();
        }).where((s) => s.isNotEmpty).toList();

        print('✅ Roles: $roles');
      }
    } catch (e) {
      print('❌ _loadRoles error: $e');
      roles.value = ['Admin', 'Manager', 'User', 'Viewer'];
    }
  }

  // ── Load Countries ────────────────────────────────────────────────────────────
  Future<void> _loadCountries() async {
    try {
      final cookie = await SecureStorage.getCookie();
      final uri = Uri.parse(
          '${ApiConstants.baseUrl}${ApiConstants.getAllCountryName}');
      final res = await http.get(uri, headers: {
        'Content-Type': 'application/json',
        'Cookie': cookie ?? '',
      });

      print('📡 GetCountries STATUS: ${res.statusCode}');

      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        List raw = [];
        if (decoded is List) {
          raw = decoded;
        } else if (decoded['model'] is List) {
          raw = decoded['model'];
        } else if (decoded['data'] is List) {
          raw = decoded['data'];
        }

        _countryCodeMap.clear();
        countries.value = [];
        for (final c in raw) {
          // countryCode = "IN", "US" etc.
          final name = c['countryName']?.toString() ?? c['name']?.toString() ?? '';
          final code = c['countryCode']?.toString()
              ?? c['code']?.toString()
              ?? c['countryId']?.toString()
              ?? '';
          if (name.isNotEmpty) {
            countries.add(name);
            _countryCodeMap[name] = code;
          }
        }
        print('✅ Countries loaded: ${countries.length}');
      }
    } catch (e) {
      print('❌ _loadCountries error: $e');
      countries.value = ['India', 'USA', 'UK', 'Australia'];
      _countryCodeMap.addAll({
        'India': 'IN', 'USA': 'US', 'UK': 'GB', 'Australia': 'AU'
      });
    }
  }

  // ── Navigation ────────────────────────────────────────────────────────────────
  void next() {
    if (currentStep.value < totalSteps - 1) currentStep.value++;
  }

  void previous() {
    if (currentStep.value > 0) currentStep.value--;
  }

  // ── Submit — 4 API calls in sequence ─────────────────────────────────────────
  Future<void> submit() async {
    isLoading.value = true;

    try {
      // ── STEP 1: Create User ──────────────────────────────────────────────────
      final username = usernameC.text.trim();
      final userId   = await _createUser(username);
      if (userId == null) { isLoading.value = false; return; }
      print('✅ User created: $userId');

      // ── STEP 2: Create User Profile ──────────────────────────────────────────
      final profileOk = await _createUserProfile(userId, username);
      if (!profileOk) { isLoading.value = false; return; }
      print('✅ Profile created');

      // ── STEP 3: Assign Role ──────────────────────────────────────────────────
      final roleOk = await _assignRole(username);
      if (!roleOk) { isLoading.value = false; return; }
      print('✅ Role assigned');

      // ── STEP 4: Create Preference (non-critical) ─────────────────────────────
      await _createUserPreference(userId);
      print('✅ Preferences saved');

      isLoading.value = false;
      Get.back();
      Get.snackbar(
        'Success', 'User created successfully',
        backgroundColor: Colors.green, colorText: Colors.white,
      );
    } catch (e) {
      isLoading.value = false;
      print('❌ submit error: $e');
      Get.snackbar(
        'Error', 'Something went wrong. Please try again.',
        backgroundColor: Colors.red, colorText: Colors.white,
      );
    }
  }

  // ── API 1: CreateUser ─────────────────────────────────────────────────────────
  // Postman: { username, password, email }
  Future<String?> _createUser(String username) async {
    try {
      final cookie = await SecureStorage.getCookie();
      final body = {
        "username": username,
        "password": passwordC.text.trim(),
        "email"   : emailC.text.trim(),
      };

      print('📦 CreateUser BODY => $body');

      final res = await http.post(
        Uri.parse('${ApiConstants.baseUrl}${ApiConstants.createUser}'),
        headers: {
          'Content-Type': 'application/json',
          'Cookie': cookie ?? '',
        },
        body: jsonEncode(body),
      );

      print('📡 CreateUser STATUS: ${res.statusCode}');
      print('📡 CreateUser BODY:   ${res.body}');

      if (res.statusCode == 200 || res.statusCode == 201) {
        final decoded = jsonDecode(res.body);
        if (decoded is String) return decoded;
        return decoded['model']?.toString()
            ?? decoded['userId']?.toString()
            ?? decoded['id']?.toString();
      }

      // ✅ 400 error — "errors" array se description nikalo
      try {
        final decoded = jsonDecode(res.body);
        String errorMsg = 'Create user failed';

        if (decoded['errors'] is List && decoded['errors'].isNotEmpty) {
          errorMsg = decoded['errors'][0]['description']?.toString() ?? errorMsg;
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
      print('❌ _createUser error: $e');
      _showError('Network error', 'Could not create user');
      return null;
    }
  }
  // ── API 2: CreateUserProfile ──────────────────────────────────────────────────
  // Postman: { countryCode, firstName, lastName, middleName,
  //            phoneNumber, userId, userRole, updatedDate, emailAddress }
  Future<bool> _createUserProfile(String userId, String username) async {
    try {
      final cookie      = await SecureStorage.getCookie();
      final countryCode = _countryCodeMap[country.value] ?? country.value;

      final body = {
        "userId"      : userId,
        "firstName"   : firstNameC.text.trim(),
        "middleName"  : middleNameC.text.trim(),
        "lastName"    : lastNameC.text.trim(),
        "emailAddress": emailC.text.trim(),
        "phoneNumber" : phoneC.text.trim(),
        "countryCode" : countryCode,
        "userRole"    : role.value,
        "updatedDate" : DateTime.now().toIso8601String(),
      };

      print('📦 CreateUserProfile BODY => $body');

      final res = await http.post(
        Uri.parse('${ApiConstants.baseUrl}${ApiConstants.createUserProfile}'),
        headers: {
          'Content-Type': 'application/json',
          'Cookie': cookie ?? '',
        },
        body: jsonEncode(body),
      );

      print('📡 CreateUserProfile STATUS: ${res.statusCode}');
      print('📡 CreateUserProfile BODY:   ${res.body}');

      if (res.statusCode == 200 || res.statusCode == 201) return true;

      _showError('Create profile failed (${res.statusCode})', res.body);
      return false;
    } catch (e) {
      print('❌ _createUserProfile error: $e');
      _showError('Network error', 'Could not create profile');
      return false;
    }
  }

  // ── API 3: AssignRole ─────────────────────────────────────────────────────────
  // Postman: { roleName, username }   ← userId NAHI, username chahiye!
  Future<bool> _assignRole(String username) async {
    try {
      final cookie = await SecureStorage.getCookie();
      final body = {
        "roleName": role.value,
        "username": username,
      };

      print('📦 AssignRole BODY => $body');

      final res = await http.post(
        Uri.parse('${ApiConstants.baseUrl}${ApiConstants.assignRole}'),
        headers: {
          'Content-Type': 'application/json',
          'Cookie': cookie ?? '',
        },
        body: jsonEncode(body),
      );

      print('📡 AssignRole STATUS: ${res.statusCode}');
      print('📡 AssignRole BODY:   ${res.body}');

      if (res.statusCode == 200 || res.statusCode == 201) return true;

      _showError('Assign role failed (${res.statusCode})', res.body);
      return false;
    } catch (e) {
      print('❌ _assignRole error: $e');
      _showError('Network error', 'Could not assign role');
      return false;
    }
  }

  // ── API 4: CreateUserPreference ───────────────────────────────────────────────
  // Postman: { updatedBy, userId, userLanguage, userMeasurementSystemValue,
  //            userPressureUnit, logoLocation, updatedDate,
  //            lastAccessedAccountId, lastAccessedLocationId,
  //            lastAccessedAccountName, lastAccessedLocationName }
  Future<void> _createUserPreference(String userId) async {
    try {
      final cookie              = await SecureStorage.getCookie();
      final parentAccountId     = await SecureStorage.getParentAccountId();
      final locationId          = await SecureStorage.getLocationId();
      final parentAccountName   = await SecureStorage.getParentAccountName();
      final locationName        = await SecureStorage.getLocationName();

      final body = {
        "userId"                    : userId,
        "userLanguage"              : language.value,
        "userMeasurementSystemValue": measurement.value,
        "userPressureUnit"          : pressureUnit.value,
        "logoLocation"              : "",
        "updatedBy"                 : usernameC.text.trim(),
        "updatedDate"               : DateTime.now().toIso8601String(),
        "lastAccessedAccountId"     : int.tryParse(parentAccountId ?? '0') ?? 0,
        "lastAccessedLocationId"    : int.tryParse(locationId      ?? '0') ?? 0,
        "lastAccessedAccountName"   : parentAccountName ?? "",
        "lastAccessedLocationName"  : locationName      ?? "",
      };

      print('📦 CreateUserPreference BODY => $body');

      final res = await http.post(
        Uri.parse(
            '${ApiConstants.baseUrl}${ApiConstants.createUserPreference}'),
        headers: {
          'Content-Type': 'application/json',
          'Cookie': cookie ?? '',
        },
        body: jsonEncode(body),
      );

      print('📡 CreateUserPreference STATUS: ${res.statusCode}');
      print('📡 CreateUserPreference BODY:   ${res.body}');
      // Non-critical — fail hone par bhi success dikhao
    } catch (e) {
      print('❌ _createUserPreference error (non-critical): $e');
    }
  }

  // ── Helper ────────────────────────────────────────────────────────────────────
  void _showError(String title, String msg) {
    // Server error message extract karo agar ho
    String display = msg;
    try {
      final decoded = jsonDecode(msg);
      display = decoded['errorMessage']?.toString()
          ?? decoded['message']?.toString()
          ?? msg;
    } catch (_) {}

    Get.snackbar(
      title,
      display.length > 100 ? '${display.substring(0, 100)}...' : display,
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