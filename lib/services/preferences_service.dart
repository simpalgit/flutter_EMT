import 'dart:convert';
import 'package:emtrack/services/global_logout_handler.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;

import 'package:emtrack/models/preferences_model.dart';
import 'package:emtrack/models/country/country_response.dart';
import 'package:emtrack/services/api_constants.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:emtrack/utils/app_logger.dart';

class PreferencesService {
  // ─── URLs ───────────────────────────────────────────────
  static const String _updatePrefUrl =
      ApiConstants.baseUrl + ApiConstants.updatePreferences;

  static const String _getCountriesUrl =
      ApiConstants.baseUrl + ApiConstants.getAllCountryName;

  // GET  /api/UserPreferences/GetUserPreferencesById/:userId
  static const String _getPrefByUserIdBase =
      '${ApiConstants.baseUrl}/api/UserPreferences/GetUserPreferencesById/';

  // ─── GET PREFERENCES FROM API ────────────────────────────
  /// Login ke baad call karo — server se user ki saved preferences laao.
  /// Returns null agar koi preference record nahi mila (naya user).
  Future<PreferencesModel?> fetchPreferences(String userId) async {
    final cookie = await SecureStorage.getCookie();
    if (cookie == null || cookie.isEmpty) {
      throw Exception('Auth cookie missing. Please login again.');
    }

    final url = Uri.parse('$_getPrefByUserIdBase$userId');
    AppLogger.d('📡 GET PREFERENCES => $url');

    final response = await http.get(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Cookie': cookie,
      },
    );

    AppLogger.d('📡 PREF GET STATUS => ${response.statusCode}');
    AppLogger.d('📡 PREF GET BODY   => ${response.body}');

    if (response.statusCode == 401 || response.statusCode == 403) {
      AppLogger.d('🔐 SESSION EXPIRED — forcing logout');
      Get.find<GlobalLogoutHandler>().forceLogout();
      return null;
    }

    if (response.statusCode == 404) {
      // Naya user — koi record nahi, defaults use karo
      return null;
    }

    if (response.statusCode == 200) {
      final json = jsonDecode(response.body);
      // API response format: { "model": { ...prefs... } }  OR direct object
      final data = json['model'] ?? json;
      if (data == null) return null;
      return PreferencesModel.fromJson(data as Map<String, dynamic>);
    }

    throw Exception(
      'Preferences GET failed (${response.statusCode}) => ${response.body}',
    );
  }

  // ─── UPDATE PREFERENCES ──────────────────────────────────
  Future<bool> updatePreferences(PreferencesModel model) async {
    final cookie = await SecureStorage.getCookie();
    final username = await SecureStorage.getUserName();

    if (cookie == null || cookie.isEmpty) {
      throw Exception('Auth cookie missing. Please login again.');
    }
    if (username == null || username.isEmpty) {
      throw Exception('UpdatedBy missing. Please login again.');
    }

    final body = {
      'UserId': username,
      'UpdatedBy': username,
      'UserLanguage': model.language,
      'UserMeasurementSystemValue': model.measurementSystem,
      'UserPressureUnit': model.pressureUnit,
    };

    AppLogger.d('📤 UPDATE PREF REQUEST => $body');

    final response = await http.put(
      Uri.parse(_updatePrefUrl),
      headers: {'Content-Type': 'application/json', 'Cookie': cookie},
      body: jsonEncode(body),
    );

    AppLogger.d('📡 UPDATE PREF STATUS => ${response.statusCode}');
    AppLogger.d('📡 UPDATE PREF BODY   => ${response.body}');

    if (response.statusCode == 200 || response.statusCode == 201) {
      return true;
    }
    throw Exception(
      'Preferences Update failed (${response.statusCode}) => ${response.body}',
    );
  }

  // ─── GET COUNTRIES ───────────────────────────────────────
  Future<CountryResponse> getCountries() async {
    final cookie = await SecureStorage.getCookie();
    if (cookie == null || cookie.isEmpty) {
      throw Exception('Auth cookie missing');
    }

    final response = await http.get(
      Uri.parse(_getCountriesUrl),
      headers: {'Content-Type': 'application/json', 'Cookie': cookie},
    );

    if (response.statusCode == 401 || response.statusCode == 403) {
      AppLogger.d('🔐 SESSION EXPIRED');
      Get.find<GlobalLogoutHandler>().forceLogout();
      return getCountries();
    }

    if (response.statusCode == 200) {
      return CountryResponse.fromJson(jsonDecode(response.body));
    }
    throw Exception(
      'Country API failed (${response.statusCode}) => ${response.body}',
    );
  }
}