import 'dart:convert';
import 'package:emtrack/services/api_constants.dart';
import 'package:emtrack/services/global_logout_handler.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import '../models/change_account_model.dart';

class ChangeAccountService {
  Future<List<ParentAccountModel>> fetchParentAccounts() async {
    try {
      final cookie = await SecureStorage.getCookie();

      if (cookie == null || cookie.isEmpty) {
        return [];
      }

      final res = await http.get(
        Uri.parse('${ApiConstants.baseUrl}/api/ParentAccount/GetAccountList/0?timeStamp=0'),
        headers: {"Accept": "application/json", "Cookie": cookie},
      );

      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        final List list = decoded['model'] ?? [];
        return list.map((e) => ParentAccountModel.fromJson(e)).toList();
      }

      if (res.statusCode == 401 || res.statusCode == 403) {
        if (Get.isRegistered<GlobalLogoutHandler>()) {
          Get.find<GlobalLogoutHandler>().forceLogout();
        }
        return [];
      }

      return [];
    } catch (e) {
      print("❌ fetchParentAccounts error => $e");
      return [];
    }
  }

  Future<List<LocationModel>> fetchLocations(int parentAccountId) async {
    try {
      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) return [];

      final res = await http.get(
        Uri.parse('${ApiConstants.baseUrl}/api/Location/GetLocationList/$parentAccountId'),
        headers: {"Accept": "application/json", "Cookie": cookie},
      );

      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        final List list = decoded['model'] ?? [];
        return list.map((e) => LocationModel.fromJson(e)).toList();
      }

      if (res.statusCode == 401 || res.statusCode == 403) {
        if (Get.isRegistered<GlobalLogoutHandler>()) {
          Get.find<GlobalLogoutHandler>().forceLogout();
        }
        return [];
      }

      return [];
    } catch (e) {
      print("❌ fetchLocations error => $e");
      return [];
    }
  }

  Future<String?> fetchLocationCurrency(int locationId) async {
    try {
      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) return null;

      final res = await http.get(
        Uri.parse('${ApiConstants.baseUrl}/api/Location/GetLocationById/$locationId'),
        headers: {"Accept": "application/json", "Cookie": cookie},
      );

      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        final model = decoded['model'];
        if (model != null && model['currency'] != null) {
          return model['currency'].toString();
        }
      }
      return null;
    } catch (e) {
      print("❌ fetchLocationCurrency error => $e");
      return null;
    }
  }
}