import 'dart:convert';
import 'package:emtrack/services/api_constants.dart';
import 'package:emtrack/services/global_logout_handler.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;

class MasterDataService {
  Future<Map<String, dynamic>> fetchMasterData() async {
    return await fetchMasterDataFromApi();
  }

  Future<Map<String, dynamic>> fetchMasterDataFromApi() async {
    final url = Uri.parse(
      '${ApiConstants.baseUrl}/api/MasterData/GetMasterDataMobile',
    );
    final cookie = await SecureStorage.getCookie();

    final response = await http.get(url, headers: {
      'Content-Type': 'application/json',
      if (cookie != null) 'Cookie': cookie,
    });

    print('📡 MasterData STATUS: ${response.statusCode}');

    if (response.statusCode == 200) {
      final json = jsonDecode(response.body);
      if (json['didError'] == true) {
        throw Exception(json['errorMessage'] ?? 'Unknown server error');
      }
      return json['model'] as Map<String, dynamic>;
    }

    if (response.statusCode == 401 || response.statusCode == 403) {
      Get.find<GlobalLogoutHandler>().forceLogout();
      throw Exception('Session expired');
    }

    throw Exception('Master data failed (${response.statusCode})');
  }

  // ─── Language List: API se language file content fetch karo ───
  // API: GET /api/MasterData/GetLanguageFileContent/:languageCode
  // Abhi available languages ki list return karta hai (ApiConstants se)
  Future<List<String>> fetchLanguageList() async {
    try {
      // Language list ke liye server pe dedicated list endpoint nahi hai,
      // isiliye ApiConstants mein defined supported languages return karte hain.
      // Agar future mein API available ho to yahan replace kar sakte hain.
      print('📡 LanguageList: returning from ApiConstants');
      return List<String>.from(ApiConstants.languages);
    } catch (e) {
      print('⚠️ fetchLanguageList error: $e');
      // Fallback: default language
      return ['English'];
    }
  }

  // ─── Measurement Systems: ApiConstants se fetch ───
  Future<List<String>> fetchMeasurementSystems() async {
    try {
      print('📡 MeasurementSystems: returning from ApiConstants');
      return List<String>.from(ApiConstants.measurements);
    } catch (e) {
      print('⚠️ fetchMeasurementSystems error: $e');
      return ['Metric', 'Imperial'];
    }
  }

  // ─── Pressure Units: ApiConstants se fetch ───
  Future<List<String>> fetchPressureUnits() async {
    try {
      print('📡 PressureUnits: returning from ApiConstants');
      return List<String>.from(ApiConstants.pressureUnits);
    } catch (e) {
      print('⚠️ fetchPressureUnits error: $e');
      return ['PSI', 'KPA', 'BAR'];
    }
  }
}