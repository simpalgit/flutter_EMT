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

  /// ✅ Yeh method public hai — koi bhi bahar se call kar sakta hai
  Future<void> fetchUsers() async {
    try {
      loading.value = true;
      final data = await _service.getUsers();
      print('👥 Users fetched: ${data.length}');
      users.assignAll(data);
      filteredUsers.assignAll(data);
    } catch (e) {
      print('❌ fetchUsers error: $e');
      Get.snackbar("Error", "Failed to load users: $e");
    } finally {
      loading.value = false;
    }
  }

  /// ✅ Search — firstName ya lastName se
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

  /// ✅ Delete user
  Future<void> deleteUser(UserlListModel user) async {
    try {
      final username = user.userId;
      if (username == null || username.isEmpty) {
        Get.snackbar("Error", "Invalid user ID");
        return;
      }

      await _service.deleteUser(username);

      users.remove(user);
      filteredUsers.remove(user);

      Get.snackbar(
        "Deleted",
        "User deleted successfully",
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    } catch (e) {
      debugPrint("Delete error: $e");
      Get.snackbar("Error", "Failed to delete user");
    }
  }
}