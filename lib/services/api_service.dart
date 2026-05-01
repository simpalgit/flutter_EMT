import 'dart:convert';
import 'package:emtrack/services/api_constants.dart';
import 'package:emtrack/services/auth_service.dart'; // AuthService import karein
import 'package:emtrack/utils/secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:get/get.dart';
import 'package:emtrack/routes/app_pages.dart';

class ApiService {
  // ─── SILENT LOGIN HELPER ───a
  // Ye function check karega ki agar 401 aaya hai toh saved pass se login kar le
  static Future<bool> _attemptSilentLogin() async {
    final user = await SecureStorage.getUserName();
    final pass = await SecureStorage.getPassword();
    if (user != null && pass != null) {
      print("🔄 Session Expired. Attempting Silent Login...");
      final result = await AuthService.login(user, pass);
      return result != null; // Agar login ho gaya toh true
    }
    return false;
  }

  // ─── POST API ───
  static Future<dynamic> postApi({
    required String endpoint,
    required Map<String, dynamic> body,
  }) async {
    final url = Uri.parse(ApiConstants.baseUrl + endpoint);
    var cookie = await SecureStorage.getCookie();

    var response = await http.post(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (cookie != null && cookie.isNotEmpty) 'Cookie': cookie,
      },
      body: jsonEncode(body),
    );

    // ✅ FIX: 401 aane par ek baar silent login try karo
    if (response.statusCode == 401 || response.statusCode == 403) {
      final success = await _attemptSilentLogin();
      if (success) {
        // Naya cookie lein aur request fir se try karein
        cookie = await SecureStorage.getCookie();
        response = await http.post(
          url,
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            if (cookie != null && cookie.isNotEmpty) 'Cookie': cookie,
          },
          body: jsonEncode(body),
        );
      } else {
        Get.offAllNamed(AppPages.LOGIN); // Agar silent login bhi fail ho jaye
        throw Exception("Session Expired");
      }
    }

    return jsonDecode(response.body);
  }

  // ─── GET API ───
  static Future<dynamic> getApi({
    required String endpoint,
    Map<String, String>? queryParams,
  }) async {
    final uri = Uri.parse(
      ApiConstants.baseUrl + endpoint,
    ).replace(queryParameters: queryParams);
    var cookie = await SecureStorage.getCookie();

    var response = await http.get(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (cookie != null && cookie.isNotEmpty) 'Cookie': cookie,
      },
    );

    // ✅ FIX: 401 aane par silent retry
    if (response.statusCode == 401 || response.statusCode == 403) {
      final success = await _attemptSilentLogin();
      if (success) {
        cookie = await SecureStorage.getCookie();
        response = await http.get(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            if (cookie != null && cookie.isNotEmpty) 'Cookie': cookie,
          },
        );
      } else {
        Get.offAllNamed(AppPages.LOGIN);
        throw Exception("Session Expired");
      }
    }

    return jsonDecode(response.body);
  }

  // ─── DELETE API ───
  static Future<dynamic> deleteApi({
    required String endpoint,
    Map<String, dynamic>? body,
  }) async {
    final url = Uri.parse(ApiConstants.baseUrl + endpoint);
    var cookie = await SecureStorage.getCookie();

    Future<http.Response> _send() async {
      final request = http.Request('DELETE', url);
      request.headers.addAll({
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (cookie != null && cookie.isNotEmpty) 'Cookie': cookie,
      });
      if (body != null) request.body = jsonEncode(body);
      final streamedResponse = await request.send();
      return await http.Response.fromStream(streamedResponse);
    }

    var response = await _send();

    if (response.statusCode == 401 || response.statusCode == 403) {
      final success = await _attemptSilentLogin();
      if (success) {
        cookie = await SecureStorage.getCookie();
        response = await _send();
      } else {
        Get.offAllNamed(AppPages.LOGIN);
        throw Exception("Session Expired");
      }
    }

    if (response.body.isEmpty) return {};
    return jsonDecode(response.body);
  }
}
