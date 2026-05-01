import 'package:emtrack/services/api_constants.dart';
import 'package:emtrack/services/api_service.dart';
import 'package:flutter/cupertino.dart';
import 'user_list_model.dart';

class UserManagementListService {
  Future<List<UserlListModel>> getUsers() async {
    try {
      final response = await ApiService.getApi(
        endpoint: ApiConstants.getAllUserList,
      );

      List raw = [];
      if (response is List) {
        raw = response;
      } else if (response['model'] is List) {
        raw = response['model'];
      } else if (response['data'] is List) {
        raw = response['data'];
      }

      if (raw.isNotEmpty) {
        return raw.map((e) => UserlListModel.fromJson(e)).toList();
      }
      return [];
    } catch (e) {
      debugPrint("Error fetching users: $e");
      throw Exception("Failed to load users");
    }
  }
  Future<void> deleteUser(String username) async {
    try {
      final response = await ApiService.deleteApi(
        endpoint: ApiConstants.deleteUser,
        body: {
          "username": username,

        },
      );

      final message = response["message"];
      if (message == null || message.toString().trim().isEmpty) {
        throw Exception(response["errorMessage"] ?? "Delete Failed");
      }
    } catch (e) {
      debugPrint("Error deleting user: $e");
      rethrow;
    }
  }
}