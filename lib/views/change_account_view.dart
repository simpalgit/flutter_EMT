import 'package:emtrack/color/app_color.dart';
import 'package:emtrack/controllers/change_account_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class ChangeAccountView extends StatelessWidget {
  ChangeAccountView({super.key});

  final ctrl = Get.put(ChangeAccountController());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text("Change Account/Location", style: TextStyle(color: Colors.white)),
      ),
      body: Obx(() {
        if (ctrl.isLoading.value) {
          return const Center(child: CircularProgressIndicator(
            color: Colors.red,
          ));
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text("Change your parent account and location", style: TextStyle(fontSize: 16)),
              const SizedBox(height: 20),
              Row(
                children: [
                  _roundCheckbox("Own", ctrl.ownSelected),
                  const SizedBox(width: 50),
                  _roundCheckbox("Shared", ctrl.sharedSelected),
                ],
              ),
              const SizedBox(height: 20),
              const Text("Parent Account"),
              const SizedBox(height: 6),
              InkWell(
                onTap: _openParentAccountDialog,
                child: _fakeDropdown(ctrl.selectedAccount.value?.accountName ?? "Select Parent Account"),
              ),
              const SizedBox(height: 16),
              const Text("Location"),
              const SizedBox(height: 6),
              InkWell(
                onTap: ctrl.selectedAccount.value == null ? null : _openLocationDialog,
                child: _fakeDropdown(ctrl.selectedLocation.value?.locationName ?? "Select Location"),
              ),
              const SizedBox(height: 30),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.buttonDanger,
                    padding: const EdgeInsets.all(14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: ctrl.submit,
                  child: const Text("Select", style: TextStyle(fontSize: 18, color: Colors.white)),
                ),
              ),
              Center(
                child: TextButton(
                  onPressed: Get.back,
                  child: const Text("Cancel", style: TextStyle(color: Colors.red, fontSize: 16)),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }

  Widget _fakeDropdown(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Expanded(child: Text(text, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16))),
          const Icon(Icons.arrow_drop_down),
        ],
      ),
    );
  }

  Widget _roundCheckbox(String label, RxBool value) {
    return Obx(() => InkWell(
      onTap: () => value.value = !value.value,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Checkbox(
            value: value.value,
            shape: const CircleBorder(),
            activeColor: Colors.black,
            onChanged: (v) => value.value = v!,
          ),
          Text(label, style: const TextStyle(fontSize: 16)),
        ],
      ),
    ));
  }

  // --- UPDATED DIALOGS WITH LIVE DATA ---

  void _openParentAccountDialog() {
    ctrl.accountSearchQuery.value = ""; // Reset search
    Get.dialog(
      Scaffold(
        appBar: AppBar(
          backgroundColor: AppColors.primary,
          title: const Text("Select Parent Account", style: TextStyle(color: Colors.white)),
          leading: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white), onPressed: Get.back),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                cursorColor: Colors.red,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: "Search account",
                  border: OutlineInputBorder(),
                  focusedBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: Colors.red, width: 2),
                  ),
                ),
                onChanged: (v) => ctrl.accountSearchQuery.value = v,
              ),
            ),
            Expanded(
              child: Obx(() {
                // Live filter based on accountSearchQuery
                final list = ctrl.accounts.where((e) =>
                    e.accountName.toLowerCase().contains(ctrl.accountSearchQuery.value.toLowerCase())
                ).toList();

                if (list.isEmpty) return const Center(child: Text("No accounts found"));

                return ListView.builder(
                  itemCount: list.length,
                  itemBuilder: (_, i) => ListTile(
                    title: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [Text(list[i].accountName), const Divider()],
                    ),
                    onTap: () {
                      ctrl.onAccountChanged(list[i]);
                      Get.back();
                    },
                  ),
                );
              }),
            ),
          ],
        ),
      ),
      barrierDismissible: false,
    );
  }

  void _openLocationDialog() {
    ctrl.locationSearchQuery.value = "";
    Get.dialog(
      Scaffold(
        appBar: AppBar(
          backgroundColor: AppColors.primary,
          title: const Text("Select Location", style: TextStyle(color: Colors.white)),
          leading: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white), onPressed: Get.back),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                cursorColor: Colors.red,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: "Search location",
                  border: OutlineInputBorder(),
                  focusedBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: Colors.red, width: 2),
                  ),
                ),
                onChanged: (v) => ctrl.locationSearchQuery.value = v,
              ),

            ),
            Expanded(
              child: Obx(() {
                final list = ctrl.locations.where((e) =>
                    e.locationName.toLowerCase().contains(ctrl.locationSearchQuery.value.toLowerCase())
                ).toList();

                if (list.isEmpty) return const Center(child: Text("No locations found"));

                return ListView.builder(
                  itemCount: list.length,
                  itemBuilder: (_, i) => ListTile(
                    title: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [Text(list[i].locationName), const Divider()],
                    ),
                    onTap: () {
                      ctrl.selectedLocation.value = list[i];
                      Get.back();
                    },
                  ),
                );
              }),
            ),
          ],
        ),
      ),
      barrierDismissible: false,
    );
  }
}