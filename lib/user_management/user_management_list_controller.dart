import 'package:emtrack/user_management/user_list_model.dart';
import 'package:emtrack/user_management/user_management_list_service.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class UserManagementListController extends GetxController {
  final _service = UserManagementListService();

  RxList<UserlListModel> users         = <UserlListModel>[].obs;
  RxList<UserlListModel> filteredUsers = <UserlListModel>[].obs;
  RxBool loading = false.obs;

  @override
  void onInit() {
    super.onInit();
    fetchUsers();
  }

  Future<void> fetchUsers() async {
    try {
      loading.value = true;
      final data = await _service.getUsers();
      print('👥 Users fetched: ${data.length}');
      users.assignAll(data);
      filteredUsers.assignAll(data);
    } catch (e) {
      print('❌ fetchUsers error: $e');
      Get.snackbar(
        "Error",
        "Failed to load users. Please check your network.",
        backgroundColor: Colors.red,  // 🔴 Red background
        colorText: Colors.white,
        icon: const Icon(Icons.wifi_off, color: Colors.white), // 📶 Network icon
        duration: const Duration(seconds: 4),
      );
    } finally {
      loading.value = false;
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
          backgroundColor: Colors.red,  // 🔴 Red background
          colorText: Colors.white,
          icon: const Icon(Icons.wifi_off, color: Colors.white), // 📶 Network icon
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
        backgroundColor: Colors.green, // ✅ Green for success
        colorText: Colors.white,
      );
    } catch (e) {
      debugPrint("Delete error: $e");
      Get.snackbar(
        "Error",
        "Failed to delete user. Please check your network.",
        backgroundColor: Colors.red,  // 🔴 Red background
        colorText: Colors.white,
        icon: const Icon(Icons.wifi_off, color: Colors.white), // 📶 Network icon
        duration: const Duration(seconds: 4),
      );
    }
  }
}