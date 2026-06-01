import 'package:emtrack/models/grand_parent_account_model/assign_grand_parent_model.dart';
import 'package:emtrack/services/api_constants.dart';
import 'package:emtrack/services/api_service.dart';
import 'package:emtrack/services/grand_parent_account_service/grand_parent_account_service.dart';
import 'package:emtrack/user_management/user_list_model.dart';
import 'package:emtrack/user_management/user_management_list_service.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:emtrack/utils/app_logger.dart';

class UserManagementListController extends GetxController {
  final _service = UserManagementListService();
  final _grandparentService = GrandparentAccountService();

  RxList<UserlListModel> users         = <UserlListModel>[].obs;
  RxList<UserlListModel> filteredUsers = <UserlListModel>[].obs;
  RxBool loading = false.obs;

  // Grandparent accounts for assign dialog
  RxList<Map<String, dynamic>> grandparentAccounts = <Map<String, dynamic>>[].obs;
  RxBool grandparentLoading = false.obs;

  @override
  void onInit() {
    super.onInit();
    fetchUsers();
    fetchGrandparentAccounts();
  }

  Future<void> fetchUsers() async {
    try {
      loading.value = true;
      final data = await _service.getUsers();
      AppLogger.d('👥 Users fetched: ${data.length}');
      users.assignAll(data);
      filteredUsers.assignAll(data);
    } catch (e) {
      AppLogger.d('❌ fetchUsers error: $e');
      Get.snackbar(
        "Error",
        "Failed to load users. Please check your network.",
        backgroundColor: Colors.red,
        colorText: Colors.white,
        icon: const Icon(Icons.wifi_off, color: Colors.white),
        duration: const Duration(seconds: 4),
      );
    } finally {
      loading.value = false;
    }
  }

  Future<void> fetchGrandparentAccounts() async {
    try {
      grandparentLoading.value = true;
      final response = await ApiService.getApi(
        endpoint: ApiConstants.getGrandparentAccountList,
      );
      if (response['model'] != null && response['model'].length > 0) {
        final List data = response['model'];
        grandparentAccounts.value = data.map<Map<String, dynamic>>((item) {
          return {
            "id": item["grandParentAccountId"],
            "name": item["grandParentAccountName"],
          };
        }).toList();
      }
    } catch (e) {
      AppLogger.d('❌ fetchGrandparentAccounts error: $e');
    } finally {
      grandparentLoading.value = false;
    }
  }

  void search(String value) {
    if (value.trim().isEmpty) {
      filteredUsers.assignAll(users);
      return;
    }
    final query = value.toLowerCase();
    filteredUsers.assignAll(
      users.where((u) {
        final first  = (u.firstName ?? '').toLowerCase();
        final last   = (u.lastName  ?? '').toLowerCase();
        final userId = (u.userId    ?? '').toLowerCase();
        return first.contains(query) ||
            last.contains(query)  ||
            userId.contains(query);
      }),
    );
  }

  Future<void> deleteUser(UserlListModel user) async {
    try {
      final username = user.userId;
      if (username == null || username.isEmpty) {
        Get.snackbar(
          "Error",
          "Invalid user ID. Please check your network.",
          backgroundColor: Colors.red,
          colorText: Colors.white,
          icon: const Icon(Icons.wifi_off, color: Colors.white),
          duration: const Duration(seconds: 4),
        );
        return;
      }

      await _service.deleteUser(username);

      users.remove(user);
      filteredUsers.remove(user);

      Get.snackbar(
        "Deleted",
        "User deleted successfully",
        backgroundColor: Colors.green,
        colorText: Colors.white,
      );
    } catch (e) {
      debugPrint("Delete error: $e");
      Get.snackbar(
        "Error",
        "Failed to delete user. Please check your network.",
        backgroundColor: Colors.red,
        colorText: Colors.white,
        icon: const Icon(Icons.wifi_off, color: Colors.white),
        duration: const Duration(seconds: 4),
      );
    }
  }

  /// Assign grandparent account to a specific user
  /// [user] - the user to assign grandparent to
  /// [grandparentId] - selected grandparent account id
  Future<void> assignGrandparentToUser(UserlListModel user, int grandparentId) async {
    try {
      final model = AssignGrandparentModel(
        userId: grandparentId,         // API uses userId field as grandparentAccountId
        parentAccountId: grandparentId,
        grandparentAccountId: grandparentId,
      );

      // Call the existing assign API
      final success = await _grandparentService.assignGrandparent(model);

      if (success) {
        // Update local list — set grandParentAccountId so icon disappears
        final idx = users.indexWhere((u) => u.userId == user.userId);
        if (idx != -1) {
          final updated = UserlListModel(
            userId: user.userId,
            firstName: user.firstName,
            middleName: user.middleName,
            lastName: user.lastName,
            userRole: user.userRole,
            updatedDate: user.updatedDate,
            phoneNumber: user.phoneNumber,
            countryCode: user.countryCode,
            emailAddress: user.emailAddress,
            grandParentAccountId: grandparentId, // ✅ assigned now
            isDeleted: user.isDeleted,
          );
          users[idx] = updated;
        }

        final fidx = filteredUsers.indexWhere((u) => u.userId == user.userId);
        if (fidx != -1) {
          final updated = UserlListModel(
            userId: user.userId,
            firstName: user.firstName,
            middleName: user.middleName,
            lastName: user.lastName,
            userRole: user.userRole,
            updatedDate: user.updatedDate,
            phoneNumber: user.phoneNumber,
            countryCode: user.countryCode,
            emailAddress: user.emailAddress,
            grandParentAccountId: grandparentId,
            isDeleted: user.isDeleted,
          );
          filteredUsers[fidx] = updated;
        }

        Get.snackbar(
          "Success",
          "Grandparent account assigned successfully!",
          backgroundColor: Colors.green,
          colorText: Colors.white,
          duration: const Duration(seconds: 2),
        );
      } else {
        Get.snackbar(
          "Failed",
          "Could not assign account. Please check your network.",
          backgroundColor: Colors.red,
          colorText: Colors.white,
          icon: const Icon(Icons.wifi_off, color: Colors.white),
          duration: const Duration(seconds: 4),
        );
      }
    } catch (e) {
      AppLogger.d("Assign grandparent error: $e");
      Get.snackbar(
        "Error",
        "Failed to assign grandparent. Please check your network.",
        backgroundColor: Colors.red,
        colorText: Colors.white,
        icon: const Icon(Icons.wifi_off, color: Colors.white),
        duration: const Duration(seconds: 4),
      );
    }
  }
}