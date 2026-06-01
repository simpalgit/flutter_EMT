import 'dart:convert';
import 'package:emtrack/services/api_service.dart';
import 'package:http/http.dart' as http;
import 'package:emtrack/utils/secure_storage.dart';
import 'package:emtrack/models/user_models.dart';
import 'package:emtrack/services/api_constants.dart';

import '../models/role/profile_model.dart';
import 'package:emtrack/utils/app_logger.dart';

class AuthService {
  // ******** LOGIN FUNCTION ********
// ******** UPDATED LOGIN (Silent support) ********
  static Future<UserModel?> login(String username, String password) async {
    final url = Uri.parse(ApiConstants.baseUrl + ApiConstants.login);

    final response = await http.post(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      body: jsonEncode({"username": username, "password": password}),
    );

    // Agar unauthorized hai, toh purana cookie clear karein par navigate na karein
    if (response.statusCode == 401 || response.statusCode == 403) {
      await SecureStorage.clearCookie();
      return null;
    }

    final rawCookie = response.headers['set-cookie'];
    if (rawCookie != null) {
      String authCookie = rawCookie.split(';').first;
      await SecureStorage.saveCookie(authCookie);
      AppLogger.d("🍪 CLEAN COOKIE REFRESHED 👉 $authCookie");
    }

    if (response.statusCode < 200 || response.statusCode >= 300) return null;

    final json = jsonDecode(response.body);
    if (json['message'] != null && json['message'].toString().toLowerCase().contains('access granted')) {
      return UserModel.fromJson(json);
    }
    return null;
  }
  // ******** LOGOUT FUNCTION ********
  static Future<bool> logout() async {
    final url = Uri.parse(ApiConstants.baseUrl + ApiConstants.logout);
    final cookie = await SecureStorage.getCookie();
    // final xsrfToken = await SecureStorage.getXsrfToken();

    final response = await http.post(
      url,
      headers: {if (cookie != null) 'Cookie': cookie},
    );

    await SecureStorage.clearCookie();

    AppLogger.d("LOGOUT STATUS 👉 ${response.statusCode}");
    AppLogger.d("LOGOUT BODY 👉 ${response.body}");

    return response.statusCode == 200;
  }

  static Future<UserProfile?> getUserprofile() async {
    final response = await ApiService.getApi(
      endpoint: ApiConstants.getUserProfile,
    );

    final json = response;

    if (json['model'] != null) {
      UserProfile user = UserProfile.fromJson(json['model']);

      return user;
    }

    return null;
  }
}
