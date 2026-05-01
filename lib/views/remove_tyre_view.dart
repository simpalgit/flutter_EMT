import 'package:emtrack/controllers/remove_tyre_controller.dart';
import 'package:emtrack/models/masterDataMobileModel/Tire_remove_reason_model.dart';
import 'package:emtrack/models/masterDataMobileModel/tire_desposition_model.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class RemoveTyreView extends StatelessWidget {
  RemoveTyreView({super.key});

  final controller = Get.put(RemoveTyreController());

  InputDecoration _dec({String? hint, Widget? prefix, Widget? suffix}) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: prefix,
      suffixIcon: suffix,
      border: const OutlineInputBorder(
          borderSide: BorderSide(color: Colors.grey)),
      enabledBorder: const OutlineInputBorder(
          borderSide: BorderSide(color: Colors.grey)),
      focusedBorder: const OutlineInputBorder(
        borderSide: BorderSide(color: Colors.red, width: 2),
      ),
      errorBorder: const OutlineInputBorder(
          borderSide: BorderSide(color: Colors.orange)),
      focusedErrorBorder: const OutlineInputBorder(
        borderSide: BorderSide(color: Colors.red, width: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: const Text("Remove Tyre",
            style: TextStyle(color: Colors.white)),
        leading: const BackButton(color: Colors.white),
        centerTitle: true,
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: MediaQuery.of(context).size.width - 32,
              height: 54,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: controller.submit,
                child: const Text("Submit",
                    style: TextStyle(color: Colors.white)),
              ),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => Get.back(),
              child: const Text("Cancel",
                  style: TextStyle(color: Colors.red)),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Obx(() {
            final m = controller.model.value;

            final selectedDisp = controller.dispositions
                .firstWhereOrNull(
                    (d) => d.dispositionId == m.dispositionId);
            final dispText = selectedDisp?.dispositionName ?? '';

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [

                // 🔹 Disposition
                const Text("Update Disposition *"),
                const SizedBox(height: 6),
                TextFormField(
                  readOnly: true,
                  controller: TextEditingController(text: dispText),
                  decoration: _dec(
                    hint: "Select Disposition",
                    suffix: const Icon(Icons.arrow_drop_down,
                        color: Colors.red),
                  ),
                  onTap: () => _showDispositionDialog(context),
                ),

                const SizedBox(height: 16),

                // 🔹 Removal Reason — full-screen dialog
                const Text("Removal Reason"),
                const SizedBox(height: 6),
                Obx(() => TextFormField(
                  readOnly: true,
                  controller: TextEditingController(
                    text: controller.selectedReason.value?.reasonName ?? '',
                  ),
                  decoration: _dec(
                    hint: "Select Tyre Removal Reason",
                    suffix: const Icon(Icons.arrow_drop_down,
                        color: Colors.red),
                  ),
                  onTap: () => _openReasonDialog(context),
                )),

                const SizedBox(height: 16),

                // 🔹 Comments
                const Text("Comments"),
                const SizedBox(height: 6),
                TextField(
                  maxLength: 200,
                  maxLines: 3,
                  onChanged: (v) =>
                      controller.model.update((m) => m!.comments = v),
                  decoration: _dec(
                      hint: "Comments go here. (Max 200 characters)"),
                ),

                const SizedBox(height: 120),
              ],
            );
          }),
        ),
      ),
    );
  }

  // ── Full-screen Reason Dialog ───────────────────────────────────────────────
  void _openReasonDialog(BuildContext context) {
    final RxList<TireRemovalReason> filteredList =
        <TireRemovalReason>[...controller.reasons].obs;
    final TextEditingController searchCtrl = TextEditingController();
    final Rxn<TireRemovalReason> tempSelected =
    Rxn(controller.selectedReason.value);

    Get.dialog(
      Scaffold(
        appBar: AppBar(
          title: const Text(
            "Select Removal Reason",
            style: TextStyle(color: Colors.white),
          ),
          backgroundColor: Colors.black,
          automaticallyImplyLeading: false,
        ),
        body: Column(
          children: [

            // 🔍 Search bar
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                controller: searchCtrl,
                cursorColor: Colors.red,
                decoration: const InputDecoration(
                  hintText: 'Search...',
                  prefixIcon: Icon(Icons.search, color: Colors.red),
                  enabledBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: Colors.grey)),
                  focusedBorder: OutlineInputBorder(
                      borderSide:
                      BorderSide(color: Colors.red, width: 2)),
                  border: OutlineInputBorder(),
                ),
                onChanged: (v) {
                  filteredList.value = controller.reasons
                      .where((r) => r.reasonName
                      .toLowerCase()
                      .contains(v.toLowerCase()))
                      .toList();
                },
              ),
            ),

            // 📋 List
            Expanded(
              child: Obx(() {
                if (filteredList.isEmpty) {
                  return const Center(child: Text("No reasons found"));
                }
                return ListView.builder(
                  itemCount: filteredList.length,
                  itemBuilder: (_, index) {
                    final item = filteredList[index];
                    return Obx(() {
                      final isSelected =
                          item.reasonId == tempSelected.value?.reasonId;
                      return ListTile(
                        title: Text(
                          item.reasonName,
                          style: TextStyle(
                            color:
                            isSelected ? Colors.red : Colors.black,
                            fontWeight: isSelected
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ),
                        trailing: isSelected
                            ? const Icon(Icons.check, color: Colors.red)
                            : null,
                        onTap: () => tempSelected.value = item,
                      );
                    });
                  },
                );
              }),
            ),

            // ── Cancel / OK ─────────────────────────────────────────────
            Container(
              decoration: BoxDecoration(
                border: Border(
                    top: BorderSide(color: Colors.grey.shade300)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Get.back(),
                      style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                              vertical: 16)),
                      child: const Text('Cancel',
                          style: TextStyle(
                              color: Colors.red, fontSize: 16)),
                    ),
                  ),
                  Container(
                      width: 1,
                      height: 50,
                      color: Colors.grey.shade300),
                  Expanded(
                    child: TextButton(
                      onPressed: () {
                        if (tempSelected.value != null) {
                          controller.selectReason(tempSelected.value!);
                        }
                        Get.back();
                      },
                      style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                              vertical: 16)),
                      child: const Text('OK',
                          style: TextStyle(
                              color: Colors.red,
                              fontWeight: FontWeight.bold,
                              fontSize: 16)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      barrierDismissible: false,
    );
  }

  // ── Disposition Dialog ──────────────────────────────────────────────────────
  void _showDispositionDialog(BuildContext context) {
    final list = controller.dispositions;
    TireDisposition? tempSelected = controller.dispositions
        .firstWhereOrNull((d) =>
    d.dispositionId == controller.model.value.dispositionId);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
            contentPadding: EdgeInsets.zero,
            titlePadding: const EdgeInsets.symmetric(vertical: 20),
            title: const Text(
              "Select Disposition",
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 20,
                  color: Colors.black),
            ),
            content: SizedBox(
              width: double.maxFinite,
              height: 350,
              child: Column(
                children: [
                  const Divider(height: 1, thickness: 1),
                  Expanded(
                    child: list.isEmpty
                        ? const Center(child: Text("No data found"))
                        : ListView.builder(
                      itemCount: list.length,
                      itemBuilder: (context, index) {
                        final item = list[index];
                        final isSelected =
                            tempSelected?.dispositionId ==
                                item.dispositionId;
                        return InkWell(
                          onTap: () => setDialogState(
                                  () => tempSelected = item),
                          child: Container(
                            color: isSelected
                                ? Colors.grey.withOpacity(0.15)
                                : Colors.transparent,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 24, vertical: 16),
                            child: Row(
                              mainAxisAlignment:
                              MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  item.dispositionName,
                                  style: TextStyle(
                                    fontSize: 16,
                                    color: isSelected
                                        ? Colors.red
                                        : Colors.black,
                                    fontWeight: isSelected
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                  ),
                                ),
                                if (isSelected)
                                  const Icon(Icons.check,
                                      color: Colors.red, size: 20),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const Divider(height: 1, thickness: 1),
                ],
              ),
            ),
            actionsPadding: EdgeInsets.zero,
            actions: [
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(context),
                      style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                              vertical: 16)),
                      child: const Text("Cancel",
                          style: TextStyle(
                              color: Colors.red,
                              fontSize: 16,
                              fontWeight: FontWeight.bold)),
                    ),
                  ),
                  Container(
                      width: 1,
                      height: 50,
                      color: Colors.grey.shade300),
                  Expanded(
                    child: TextButton(
                      onPressed: () {
                        if (tempSelected != null) {
                          controller.selectDisposition(tempSelected!);
                        }
                        Navigator.pop(context);
                      },
                      style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                              vertical: 16)),
                      child: const Text("OK",
                          style: TextStyle(
                              color: Colors.red,
                              fontSize: 16,
                              fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}