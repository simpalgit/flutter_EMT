import 'package:emtrack/routes/app_pages.dart';
import 'package:emtrack/user_management/user_management_list_controller.dart';
import 'package:emtrack/utils/app_dialog.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../l10n/app_localizations.dart';
import 'user_list_model.dart';

class UserManagementListView extends StatelessWidget {
  final c = Get.put(UserManagementListController());

  UserManagementListView({super.key});

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final t = AppLocalizations.of(context)!; // ✅ Localization Instance

    return Scaffold(
      appBar: AppBar(
        title: Text(t.userManagement), // ✅ Localized "USER MANAGEMENT"
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (Get.key.currentState?.canPop() ?? false) {
              Get.back();
            } else if (Navigator.canPop(context)) {
              Navigator.pop(context);
            } else {
              Get.offAllNamed(AppPages.HOME);
            }
          },
        ),
      ),
      body: Column(
        children: [
          /// 🔴 CREATE USER BUTTON
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: w,
              height: 48,
              child: ElevatedButton(
                onPressed: () {
                  // ✅ KEY FIX: .then() se wapas aane par list refresh hogi
                  Get.toNamed(AppPages.USER_MANAGEMENT_VIEW)?.then((_) {
                    c.fetchUsers();
                  });
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
                child: Text(
                  "+ ${t.createUser.toUpperCase()}", // ✅ Localized "+ CREATE USER"
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ),
          ),

          /// 🔍 SEARCH BAR
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              onChanged: c.search,
              cursorColor: Colors.red,
              decoration: InputDecoration(
                hintText: t.searchUser, // ✅ Localized "Search User"
                prefixIcon: const Icon(Icons.search),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Colors.grey),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Colors.red, width: 2.0),
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),

          const SizedBox(height: 12),

          /// 📋 USER LIST
          Expanded(
            child: Obx(() {
              if (c.loading.value) {
                return const Center(child: CircularProgressIndicator(
                  color: Colors.red,
                ));
              }

              if (c.filteredUsers.isEmpty) {
                return Center(
                  child: Text(
                    t.noDataAvailable, // ✅ Localized "No users found" (using generic key)
                    style: const TextStyle(color: Colors.grey, fontSize: 16),
                  ),
                );
              }

              return RefreshIndicator(
                color: Colors.red,
                onRefresh: c.fetchUsers,
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: c.filteredUsers.length,
                  itemBuilder: (context, index) {
                    final user = c.filteredUsers[index];
                    return _userCard(user, t); // ✅ Passed t to card
                  },
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _userCard(UserlListModel user, AppLocalizations t) { // ✅ Parameter t added
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            /// LEFT DATA
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Name ──
                  if (user.firstName != null && user.firstName!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        "${user.firstName ?? ''} ${user.middleName ?? ''} ${user.lastName ?? ''}".trim(),
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                    ),

                  // ── Role ──
                  if (user.userRole != null && user.userRole.toString().isNotEmpty)
                    Text(user.userRole.toString(), style: const TextStyle(fontSize: 12)),

                  // ── Email ──
                  if (user.emailAddress != null && user.emailAddress!.isNotEmpty)
                    Text(user.emailAddress!, style: const TextStyle(fontSize: 12)),

                  // ── Country Code ──
                  if (user.countryCode != null && user.countryCode!.isNotEmpty)
                    Text(user.countryCode!, style: const TextStyle(fontSize: 12)),

                  // ── Updated Date ──
                  if (user.updatedDate != null)
                    Text(user.updatedDate.toString(), style: const TextStyle(fontSize: 12)),

                  // ── Phone ──
                  if (user.phoneNumber != null && user.phoneNumber!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        "${t.phone}: ${user.phoneNumber}", // ✅ Localized "Phone:"
                        style: const TextStyle(color: Colors.grey, fontSize: 12),
                      ),
                    ),
                ],
              ),
            ),

            /// 🗑 DELETE
            IconButton(
              icon: const Icon(Icons.delete, color: Colors.red),
              onPressed: () => AppDialog.showConfirmDialog(
                title: t.deleteUser, // ✅ Localized "Delete User"
                message: t.deleteUserConfirm, // ✅ Localized "Are you sure..."
                onOk: () {
                  Get.find<UserManagementListController>().deleteUser(user);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}