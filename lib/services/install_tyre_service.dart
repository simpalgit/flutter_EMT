import 'dart:convert';
import 'package:emtrack/services/api_constants.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:http/http.dart' as http;

class InstallTyreService {
  Future<bool> submitInspection(Map<String, dynamic> data) async {
    return await _callApi(data);
  }

  Future<bool> _callApi(Map<String, dynamic> data) async {
    final cookie = await SecureStorage.getCookie();
    if (cookie == null || cookie.isEmpty) {
      throw Exception("Session expired.");
    }

    if (data.containsKey("inspectionDate") && data["inspectionDate"] is DateTime) {
      data["inspectionDate"] = (data["inspectionDate"] as DateTime).toIso8601String();
    }

    final url = Uri.parse("${ApiConstants.baseUrl}/api/Inspection/InstallTire");
    final headers = {
      "Content-Type": "application/json",
      "Accept":       "application/json",
      "Cookie":       cookie,
    };

    print("📤 FINAL PAYLOAD => ${jsonEncode(data)}");

    final response = await http.put(url, headers: headers, body: jsonEncode(data));

    print("📡 STATUS: ${response.statusCode}");
    print("📥 BODY: ${response.body}");

    if (response.statusCode == 200) {
      final decoded = jsonDecode(response.body);
      if (decoded["didError"] == false) return true;
      throw Exception(decoded["errorMessage"] ?? "Backend error");
    }

    if (response.statusCode == 401) {
      await SecureStorage.clearCookie();
      throw Exception("Session expired.");
    }

    throw Exception("Failed with status ${response.statusCode}");
  }
}
