import 'dart:convert';
import 'package:emtrack/models/masterDataMobileModel/master_model.dart';
import 'package:emtrack/services/global_logout_handler.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:emtrack/models/tyre_view_model.dart';
import '../utils/secure_storage.dart';

class TyreViewService {
  final String tyreBaseUrl =
      "https://emtrackotrapi-staging.azurewebsites.net/api/Tire";
  final String masterBaseUrl =
      "https://emtrackotrapi-staging.azurewebsites.net/api/MasterData";

  Future<TyreViewModel> fetchTyreDetailsById(int tireId) async {
    return await _fetchTyreFromApi(tireId);
  }

  Future<TyreViewModel> _fetchTyreFromApi(int tireId) async {
    final url = Uri.parse('$tyreBaseUrl/GetById/$tireId');
    final cookie = await SecureStorage.getCookie();
    if (cookie == null || cookie.isEmpty) {
      throw Exception("Auth cookie not found. Please login again.");
    }
    final response = await http.get(url, headers: {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'Cookie': cookie,
    });
    if (response.statusCode == 200) {
      final jsonMap = json.decode(response.body);
      final model = jsonMap['model'] as Map<String, dynamic>;
      return TyreViewModel.fromJson(model);
    } else if (response.statusCode == 401 || response.statusCode == 403) {
      Get.find<GlobalLogoutHandler>().forceLogout();
      throw Exception("Session expired");
    } else {
      throw Exception("Failed to load tyre. Status: ${response.statusCode}");
    }
  }

  Future<MasterModel> fetchMasterData() async {
    return await _fetchMasterFromApi();
  }

  Future<MasterModel> _fetchMasterFromApi() async {
    final url = Uri.parse('$masterBaseUrl/GetMasterDataMobile');
    final cookie = await SecureStorage.getCookie();
    if (cookie == null || cookie.isEmpty) {
      throw Exception("Auth cookie not found. Please login again.");
    }
    final response = await http.get(url, headers: {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'Cookie': cookie,
    });
    if (response.statusCode == 200) {
      final jsonMap = json.decode(response.body);
      final data = jsonMap['model'] as Map<String, dynamic>;
      return MasterModel.fromJson(data);
    } else if (response.statusCode == 401 || response.statusCode == 403) {
      Get.find<GlobalLogoutHandler>().forceLogout();
      throw Exception("Session expired");
    } else {
      throw Exception("Failed to load master data. Status: ${response.statusCode}");
    }
  }
}
