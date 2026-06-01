import 'dart:convert';
import 'dart:io'; // ✅ FIX: SocketException check ke liye
import 'package:emtrack/services/api_constants.dart';
import 'package:emtrack/services/auth_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:get/get.dart';
import 'package:emtrack/routes/app_pages.dart';
import 'package:emtrack/utils/app_logger.dart';

class ApiService {

  // ─── SILENT LOGIN HELPER ───
  static Future<bool> _attemptSilentLogin() async {
    final user = await SecureStorage.getUserName();
    final pass = await SecureStorage.getPassword();
    if (user != null && pass != null) {
      AppLogger.d("🔄 Session Expired. Attempting Silent Login...");
      try {
        final result = await AuthService.login(user, pass);
        return result != null;
      } catch (e) {
        AppLogger.d("⚠️ Silent login attempt failed: $e");
        return false;
      }
    }
    return false;
  }

  // ✅ FIX (MAIN LOGOUT BUG):
  // Offline ya network error ke waqt "session expired" treat nahi karna chahiye.
  // Pehle check karo ki error network ki wajah se hai ya sach mein 401.
  static bool _isNetworkError(dynamic e) {
    return e is SocketException ||
        e is HttpException ||
        e.toString().contains('Connection refused') ||
        e.toString().contains('Network is unreachable') ||
        e.toString().contains('Failed host lookup') ||
        e.toString().contains('TimeoutException');
  }

  // ─── POST API ───
  static Future<dynamic> postApi({
    required String endpoint,
    required Map<String, dynamic> body,
  }) async {
    final url = Uri.parse(ApiConstants.baseUrl + endpoint);
    var cookie = await SecureStorage.getCookie();

    http.Response response;

    try {
      response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          if (cookie != null && cookie.isNotEmpty) 'Cookie': cookie,
        },
        body: jsonEncode(body),
      ).timeout(const Duration(seconds: 20));
    } catch (e) {
      // ✅ FIX: Network error pe LOGOUT NAHI karna — sirf exception throw karo
      // Caller (jaise offline-aware service) is exception ko catch karke offline
      // queue mein save karega. Logout sirf sach mein 401 pe hona chahiye.
      if (_isNetworkError(e)) {
        AppLogger.d("📡 postApi: Network error (offline?) — $e");
        throw Exception("Network unavailable: $e");
      }
      rethrow;
    }

    // ✅ FIX: 401/403 sirf tab logout karo jab sach mein session expire hua ho
    // Offline ya network error pe ye code kabhi execute nahi hoga (upar catch ho gaya)
    if (response.statusCode == 401 || response.statusCode == 403) {
      final success = await _attemptSilentLogin();
      if (success) {
        cookie = await SecureStorage.getCookie();
        try {
          response = await http.post(
            url,
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              if (cookie != null && cookie.isNotEmpty) 'Cookie': cookie,
            },
            body: jsonEncode(body),
          ).timeout(const Duration(seconds: 20));
        } catch (e) {
          if (_isNetworkError(e)) throw Exception("Network unavailable: $e");
          rethrow;
        }
      } else {
        // ✅ Sirf tab logout karo jab silent login genuinely fail ho
        // (user ka password change hua ya account lock hua)
        AppLogger.d("❌ Silent login failed — genuine session expiry. Logging out.");
        Get.offAllNamed(AppPages.LOGIN);
        throw Exception("Session Expired");
      }
    }

    if (response.body.isEmpty) return {};
    return jsonDecode(response.body);
  }

  // ─── GET API ───
  static Future<dynamic> getApi({
    required String endpoint,
    Map<String, String>? queryParams,
  }) async {
    final uri = Uri.parse(ApiConstants.baseUrl + endpoint)
        .replace(queryParameters: queryParams);
    var cookie = await SecureStorage.getCookie();

    http.Response response;

    try {
      response = await http.get(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          if (cookie != null && cookie.isNotEmpty) 'Cookie': cookie,
        },
      ).timeout(const Duration(seconds: 20));
    } catch (e) {
      // ✅ FIX: Network error pe logout nahi — exception throw karo
      if (_isNetworkError(e)) {
        AppLogger.d("📡 getApi: Network error (offline?) — $e");
        throw Exception("Network unavailable: $e");
      }
      rethrow;
    }

    if (response.statusCode == 401 || response.statusCode == 403) {
      final success = await _attemptSilentLogin();
      if (success) {
        cookie = await SecureStorage.getCookie();
        try {
          response = await http.get(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              if (cookie != null && cookie.isNotEmpty) 'Cookie': cookie,
            },
          ).timeout(const Duration(seconds: 20));
        } catch (e) {
          if (_isNetworkError(e)) throw Exception("Network unavailable: $e");
          rethrow;
        }
      } else {
        AppLogger.d("❌ Silent login failed — genuine session expiry. Logging out.");
        Get.offAllNamed(AppPages.LOGIN);
        throw Exception("Session Expired");
      }
    }

    if (response.body.isEmpty) return {};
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
      final streamedResponse = await request.send()
          .timeout(const Duration(seconds: 20));
      return await http.Response.fromStream(streamedResponse);
    }

    http.Response response;
    try {
      response = await _send();
    } catch (e) {
      // ✅ FIX: Network error pe logout nahi
      if (_isNetworkError(e)) {
        AppLogger.d("📡 deleteApi: Network error (offline?) — $e");
        throw Exception("Network unavailable: $e");
      }
      rethrow;
    }

    if (response.statusCode == 401 || response.statusCode == 403) {
      final success = await _attemptSilentLogin();
      if (success) {
        cookie = await SecureStorage.getCookie();
        try {
          response = await _send();
        } catch (e) {
          if (_isNetworkError(e)) throw Exception("Network unavailable: $e");
          rethrow;
        }
      } else {
        AppLogger.d("❌ Silent login failed — genuine session expiry. Logging out.");
        Get.offAllNamed(AppPages.LOGIN);
        throw Exception("Session Expired");
      }
    }

    if (response.body.isEmpty) return {};
    return jsonDecode(response.body);
  }
}