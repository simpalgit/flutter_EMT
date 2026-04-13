import 'dart:convert';
import 'dart:developer';
import 'package:emtrack/create_tyre/create_tyre_model.dart';
import 'package:emtrack/services/api_constants.dart';
import 'package:emtrack/utils/hive_service.dart';
import 'package:emtrack/utils/offline_manager.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:http/http.dart' as http;

class CreateTyreService {
  static const String _url = ApiConstants.baseUrl + ApiConstants.createTyre;

  /// Returns: true (online success), false (saved offline), throws on real error
  static Future<bool> saveTyre(CreateTyreModel model) async {
    final online = await OfflineManager.isOnline();
    if (!online) {
      await _saveOffline(model);
      return false; // caller checks false = saved offline
    }
    return await _callApi(model);
  }

  static Future<bool> _callApi(CreateTyreModel model) async {
    try {
      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) {
        throw Exception("Session expired. Please login again.");
      }
      final body = _sanitizeTyreJson(model.toJson());
      body.remove("tireId");
      body.remove("vehicleId");
      body.remove("mountedRimId");
      log(jsonEncode(body));

      final response = await http.post(
        Uri.parse(_url),
        headers: {
          "Content-Type": "application/json",
          "Accept": "application/json",
          "Cookie": cookie,
        },
        body: jsonEncode(body),
      );

      print("STATUS => ${response.statusCode}");
      print("BODY => ${response.body}");

      if (response.statusCode == 200 || response.statusCode == 201) {
        // Also save to Hive so list shows immediately
        try {
          final respJson = jsonDecode(response.body);
          final realId = respJson['insertedId'] ?? respJson['tireId'];
          if (realId != null) {
            final tyreMap = _sanitizeTyreJson(model.toJson());
            tyreMap['tireId'] = realId;
            await HiveService.saveOfflineTyre(Map<String, dynamic>.from(tyreMap));
          }
        } catch (_) {}
        return true;
      }
      if (response.statusCode == 401) {
        await SecureStorage.clearCookie();
        throw Exception("Session expired. Please login again.");
      }
      if (response.statusCode == 400) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map && decoded.isNotEmpty) {
          final firstValue = decoded.values.first;
          if (firstValue is List && firstValue.isNotEmpty) {
            throw Exception(firstValue.first.toString());
          }
        }
        throw Exception("Bad request: ${response.body}");
      }
      throw Exception("API failed: ${response.statusCode}");
    } catch (e) {
      if (e.toString().contains('SocketException') ||
          e.toString().contains('TimeoutException') ||
          e.toString().contains('Connection refused')) {
        print("🌐 Network error — saving offline");
        await _saveOffline(model);
        return false;
      }
      print("ERROR => $e");
      rethrow;
    }
  }

  static Future<void> _saveOffline(CreateTyreModel model) async {
    final payload = _sanitizeTyreJson(model.toJson());
    payload.remove("tireId");
    payload.remove("vehicleId");
    payload.remove("mountedRimId");
    await OfflineManager.saveOfflineTyre(Map<String, dynamic>.from(payload));
    print("📦 Tyre saved offline");
  }

  static Map<String, dynamic> _sanitizeTyreJson(Map<String, dynamic> json) {
    final sanitized = <String, dynamic>{};
    json.forEach((key, value) {
      if (value == null) {
        sanitized[key] =
        key.contains("Id") ||
            key.contains("Miles") ||
            key.contains("Tread") ||
            key.contains("Cost") ||
            key.contains("Adjustment")
            ? 0
            : null;
      } else {
        sanitized[key] = value;
      }
    });
    return sanitized;
  }
}
