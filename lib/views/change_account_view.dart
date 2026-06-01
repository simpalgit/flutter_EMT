import 'package:emtrack/color/app_color.dart';
import 'package:emtrack/controllers/change_account_controller.dart';
import 'package:emtrack/widgets/app_widgets.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../l10n/app_localizations.dart'; // ✅ Added localization import

class ChangeAccountView extends StatelessWidget {
  ChangeAccountView({super.key});

  final ctrl = Get.put(ChangeAccountController());

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!; // ✅ Added localization instance

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(t.changeLocationAccount, style: const TextStyle(color: Colors.white)), // ✅ Localized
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
              // ✅ Offline banner — Hive cache se data load ho raha hai
              if (ctrl.isOffline.value)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade100,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.orange.shade300),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.wifi_off, size: 16, color: Colors.orange.shade700),
                      const SizedBox(width: 8),
                      Text(
                        'Offline — showing cached data',
                        style: TextStyle(fontSize: 12, color: Colors.orange.shade700),
                      ),
                    ],
                  ),
                ),
              Text(t.selectedParentAccountLocation, style: const TextStyle(fontSize: 16)), // ✅ Localized
              const SizedBox(height: 20),
              Row(
                children: [
                  _roundCheckbox(t.own, ctrl.ownSelected), // ✅ Localized
                  const SizedBox(width: 50),
                  _roundCheckbox(t.shared, ctrl.sharedSelected), // ✅ Localized
                ],
              ),
              const SizedBox(height: 20),
              Text(t.parentAccount), // ✅ Localized
              const SizedBox(height: 6),
              InkWell(
                onTap: () => _openParentAccountDialog(t), // ✅ Passed t
                child: _fakeDropdown(ctrl.selectedAccount.value?.accountName ?? "${t.selectPrefix}${t.parentAccount}"), // ✅ Localized
              ),
              const SizedBox(height: 16),
              Text(t.location), // ✅ Localized
              const SizedBox(height: 6),
              InkWell(
                onTap: ctrl.selectedAccount.value == null ? null : () => _openLocationDialog(t), // ✅ Passed t
                child: _fakeDropdown(ctrl.selectedLocation.value?.locationName ?? "${t.selectPrefix}${t.location}"), // ✅ Localized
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
                  child: Text(t.select, style: const TextStyle(fontSize: 18, color: Colors.white)), // ✅ Localized
                ),
              ),
              Center(
                child: TextButton(
                  onPressed: Get.back,
                  child: Text(t.cancel, style: const TextStyle(color: Colors.red, fontSize: 16)), // ✅ Localized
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
            activeColor: Colors.red,
            onChanged: (v) => value.value = v!,
          ),
          Text(label, style: const TextStyle(fontSize: 16)),
        ],
      ),
    ));
  }

  // --- UPDATED DIALOGS WITH LIVE DATA ---

  void _openParentAccountDialog(AppLocalizations t) { // ✅ Added t
    ctrl.accountSearchQuery.value = ""; // Reset search
    Get.dialog(
      Scaffold(
        appBar: AppBar(
          backgroundColor: AppColors.primary,
          title: Text("${t.selectPrefix}${t.parentAccount}", style: const TextStyle(color: Colors.white)), // ✅ Localized
          leading: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white), onPressed: Get.back),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                cursorColor: Colors.red,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: t.searchAccount, // ✅ Localized
                  border: const OutlineInputBorder(),
                  focusedBorder: const OutlineInputBorder(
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

                if (list.isEmpty) return Center(child: Text(t.noAccountsFound)); // ✅ Localized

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

  void _openLocationDialog(AppLocalizations t) { // ✅ Added t
    ctrl.locationSearchQuery.value = "";
    Get.dialog(
      Scaffold(
        appBar: AppBar(
          backgroundColor: AppColors.primary,
          title: Text("${t.selectPrefix}${t.location}", style: const TextStyle(color: Colors.white)), // ✅ Localized
          leading: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white), onPressed: Get.back),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                cursorColor: Colors.red,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: t.searchLocation, // ✅ Localized
                  border: const OutlineInputBorder(),
                  focusedBorder: const OutlineInputBorder(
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

                if (list.isEmpty) return Center(child: Text(t.noLocationsFound)); // ✅ Localized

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