import 'dart:io';
import 'package:emtrack/controllers/inspect_tyre_controller.dart';
import 'package:emtrack/controllers/selected_account_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

class InspectTyreView extends StatelessWidget {
  InspectTyreView({super.key});

  final controller = Get.put(InspectTyreController());
  final selectedCtrl = Get.put(SelectedAccountController());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        backgroundColor: Colors.black,
        title: const Text(
          "Inspect Tire",
          style: TextStyle(color: Colors.white),
        ),
        leading: const BackButton(color: Colors.white),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Obx(() {
            final m = controller.model.value;
            final tire = controller.tire; // ✅ InstalledTire — sahi data yahan hai

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 🔹 INFO CARD
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color.fromARGB(255, 255, 255, 253),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "Selected Parent Account and Location:",
                        style: TextStyle(fontSize: 12),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        "${selectedCtrl.parentAccountName.value} - ${selectedCtrl.locationName.value}",
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      const Divider(),
                      const Text(
                        "Vehicle ID:",
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(tire.vehicleId?.toString() ?? 'N/A'),
                      const Divider(),
                      const Text(
                        "Tire Serial Number:",
                        style: TextStyle(fontSize: 12),
                      ),
                      Text(
                        tire.tireSerialNo ?? '-',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const Divider(),
                      const Text(
                        "Wheel Position:",
                        style: TextStyle(fontSize: 12),
                      ),
                      Text(
                        tire.wheelPosition ?? '-',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const Divider(),
                      const Text(
                        "Last Inspection:",
                        style: TextStyle(fontSize: 12),
                      ),
                      Obx(() => Text(
                        controller.lastInspectionDateStr.value,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      )),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // 🔹 Outside Tread Depth
                _counter32(
                  title: "Outside Tread Depth",
                  value: "${m.outsideTread} /32nds",
                  onMinus: controller.decOutside,
                  onPlus: controller.incOutside,
                ),
                const SizedBox(height: 16),

                // 🔹 Inside Tread Depth
                _counter32(
                  title: "Inside Tread Depth",
                  value: "${m.insideTread} /32nds",
                  onMinus: controller.decInside,
                  onPlus: controller.incInside,
                ),
                const SizedBox(height: 16),

                // 🔹 Average Tread (Readonly)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("Average Tread"),
                    const SizedBox(height: 6),
                    Container(
                      height: 48,
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      alignment: Alignment.centerLeft,
                      decoration: BoxDecoration(
                        color: const Color(0xffF5F5F5),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        m.currentTreadDepth?.toString() ?? '0',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 11),

                _counter(
                  "Air Pressure",
                  "${m.airPressure} PSI",
                  controller.decAir,
                  controller.incAir,
                ),

                const SizedBox(height: 16),

                searchDropdownDialog(
                  hintText: "Wear Condition",
                  controller: controller.wearConditionsId,
                  list: controller.wearConditionsList,
                  context: context,
                  selectedId: controller.selectedWearConditionsId,
                  idList: controller.wearConditionsIdList.toList(),
                ),

                searchDropdownDialog(
                  hintText: "Casing Condition",
                  controller: controller.casingConditionsId,
                  list: controller.casingConditionList,
                  context: context,
                  selectedId: controller.selectedCasingConditionId,
                  idList: controller.casingConditionIdList.toList(),
                ),

                const SizedBox(height: 12),

                _textBox(
                  "List Of Previous Comments",
                  m.comments,
                  enabled: false,
                ),

                const SizedBox(height: 12),

                Row(
                  children: const [
                    Radio(value: true, groupValue: true, onChanged: null),
                    Text("Still Relevant"),
                  ],
                ),

                const SizedBox(height: 12),

                _textBox(
                  "Comments",
                  m.comments,
                  onChanged: (v) =>
                      controller.model.update((m) => m!.comments = v),
                ),

                const SizedBox(height: 16),

                // ─── UPLOAD BUTTON ─────────────────────────────────────────
                _actionCard(
                  "Upload Images",
                  "Upload",
                  Icons.camera_alt,
                      () => _showImageSourceDialog(context, controller),
                ),

                const SizedBox(height: 12),

// ─── UPLOADING INDICATOR ───────────────────────────────────
                Obx(() {
                  if (!controller.isUploadingImages.value) return const SizedBox();
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        SizedBox(
                          height: 16, width: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.red),
                        ),
                        SizedBox(width: 8),
                        Text('Uploading images...', style: TextStyle(color: Colors.grey)),
                      ],
                    ),
                  );
                }),

// ─── SERVER IMAGES (pehle se uploaded) ────────────────────
                Obx(() {
                  if (controller.isLoadingServerImages.value) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Center(
                        child: SizedBox(
                          height: 20, width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.red),
                        ),
                      ),
                    );
                  }
                  if (controller.serverImages.isEmpty) return const SizedBox();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Previously Uploaded',
                        style: TextStyle(fontSize: 13, color: Colors.grey),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 140,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          itemCount: controller.serverImages.length,
                          itemBuilder: (_, i) => Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.network(
                                controller.serverImages[i],
                                width: 160,
                                height: 130,
                                fit: BoxFit.cover,
                                loadingBuilder: (_, child, progress) {
                                  if (progress == null) return child;
                                  return Container(
                                    width: 160, height: 130,
                                    color: Colors.grey.shade100,
                                    child: const Center(
                                      child: SizedBox(
                                        height: 20, width: 20,
                                        child: CircularProgressIndicator(strokeWidth: 2),
                                      ),
                                    ),
                                  );
                                },
                                errorBuilder: (_, __, ___) => Container(
                                  width: 160, height: 130,
                                  color: Colors.grey.shade200,
                                  child: const Icon(Icons.broken_image, color: Colors.grey),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                  );
                }),

// ─── LOCAL IMAGES (abhi pick ki hain) ─────────────────────
                Obx(() {
                  if (controller.localImages.isEmpty) return const SizedBox();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'New Images',
                        style: TextStyle(fontSize: 13, color: Colors.grey),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 160,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          itemCount: controller.localImages.length,
                          itemBuilder: (_, i) => Padding(
                            padding: const EdgeInsets.only(right: 10),
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(5),
                                  decoration: BoxDecoration(
                                    border: Border.all(color: Colors.red, width: 2),
                                    borderRadius: BorderRadius.circular(14),
                                    color: Colors.white,
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: Image.file(
                                      controller.localImages[i],
                                      width: 200,
                                      height: 120,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                ),
                                Positioned(
                                  top: -8,
                                  right: -8,
                                  child: GestureDetector(
                                    onTap: () {
                                      Get.dialog(
                                        AlertDialog(
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                          title: const Text('Confirm remove',
                                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20)),
                                          content: const Text('Are you sure to remove this image?',
                                              style: TextStyle(color: Colors.grey, fontSize: 15)),
                                          actions: [
                                            TextButton(
                                              onPressed: () {
                                                Get.back();
                                                controller.removeLocalImage(i);
                                              },
                                              child: const Text('YES',
                                                  style: TextStyle(color: Colors.blue, fontWeight: FontWeight.bold)),
                                            ),
                                            TextButton(
                                              onPressed: () => Get.back(),
                                              child: const Text('NO',
                                                  style: TextStyle(color: Colors.blue, fontWeight: FontWeight.bold)),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.all(6),
                                      decoration: const BoxDecoration(
                                        color: Colors.red,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(Icons.delete, size: 18, color: Colors.white),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                  );
                }),

                const SizedBox(height: 12),

                if (m.images.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 160,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: m.images.length,
                      itemBuilder: (_, i) {
                        final img = m.images[i];
                        return Padding(
                          padding: const EdgeInsets.only(right: 10),
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(5),
                                decoration: BoxDecoration(
                                  border:
                                  Border.all(color: Colors.red, width: 2),
                                  borderRadius: BorderRadius.circular(14),
                                  color: Colors.white,
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: Image.file(
                                    File(img),
                                    width: 200,
                                    height: 120,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                              Positioned(
                                top: -8,
                                right: -8,
                                child: GestureDetector(
                                  onTap: () {
                                    Get.dialog(
                                      AlertDialog(
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                          BorderRadius.circular(12),
                                        ),
                                        title: const Text(
                                          'Confirm remove',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 20,
                                          ),
                                        ),
                                        content: const Text(
                                          'Are you sure to remove this image?',
                                          style: TextStyle(
                                            color: Colors.grey,
                                            fontSize: 15,
                                          ),
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () {
                                              Get.back();
                                              controller.model.update((m) {
                                                m!.images.removeAt(i);
                                              });
                                            },
                                            child: const Text(
                                              'YES',
                                              style: TextStyle(
                                                color: Colors.blue,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                          TextButton(
                                            onPressed: () => Get.back(),
                                            child: const Text(
                                              'NO',
                                              style: TextStyle(
                                                color: Colors.blue,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: const BoxDecoration(
                                      color: Colors.red,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.delete,
                                      size: 18,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],

                const SizedBox(height: 12),

                _actionCard("Remove Tire", "Remove", Icons.delete, () {
                  Get.toNamed(
                    '/remove-tyre',
                    arguments: {
                      "vehicleId":         tire.vehicleId,
                      "tireId":            tire.tireId,
                      "wheelPosition":     tire.wheelPosition    ?? "",
                      "tireSerialNo":      tire.tireSerialNo     ?? "",
                      "currentHours":      tire.currentHours     ?? 0.0,
                      "currentMiles":      tire.currentMiles     ?? 0.0,
                      "outsideTread":      tire.outsideTread     ?? 0.0,
                      "insideTread":       tire.insideTread      ?? 0.0,
                      "currentTreadDepth": tire.currentTreadDepth ?? 0.0,
                      "currentPressure":   tire.currentPressure  ?? 0.0,
                      "originalTread":     tire.originalTread    ?? 0.0,
                      "removeAt":          tire.removeAt         ?? 0.0,
                    },
                  );
                }),
                const SizedBox(height: 25),

                Padding(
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
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: controller.submit,
                          child: const Text(
                            "Submit",
                            style: TextStyle(color: Colors.white),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextButton(
                        onPressed: () => Get.back(),
                        child: const Text(
                          "Cancel",
                          style: TextStyle(color: Colors.red),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          }),
        ),
      ),
    );
  }

  // ============================================================
  // WIDGETS
  // ============================================================

  Widget _counter(
      String title,
      String value,
      VoidCallback minus,
      VoidCallback plus,
      ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title),
        const SizedBox(height: 6),
        Row(
          children: [
            _redBtn("-", minus),
            Expanded(
              child: Container(
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey),
                ),
                child: Text(value),
              ),
            ),
            _redBtn("+", plus),
          ],
        ),
      ],
    );
  }

  Widget _counter32({
    required String title,
    required String value,
    required VoidCallback onMinus,
    required VoidCallback onPlus,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title),
        const SizedBox(height: 6),
        Row(
          children: [
            _redBtn("-", onMinus),
            Expanded(
              child: Container(
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey),
                ),
                child: Text(value),
              ),
            ),
            _redBtn("+", onPlus),
          ],
        ),
      ],
    );
  }

  Widget _redBtn(String t, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Container(
        width: 48,
        height: 44,
        color: Colors.red,
        alignment: Alignment.center,
        child: Text(
          t,
          style: const TextStyle(color: Colors.white, fontSize: 20),
        ),
      ),
    );
  }

  Widget _textBox(
      String label,
      String value, {
        bool enabled = true,
        Function(String)? onChanged,
      }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label),
        const SizedBox(height: 6),
        TextField(
          enabled: enabled,
          controller: TextEditingController(text: value),
          maxLines: 3,
          onChanged: onChanged,
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
      ],
    );
  }

  Widget _actionCard(
      String title,
      String btn,
      IconData icon,
      VoidCallback onTap,
      ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title),
          OutlinedButton.icon(
            onPressed: onTap,
            icon: Icon(icon, color: Colors.red),
            label: Text(btn),
          ),
        ],
      ),
    );
  }

  Widget searchDropdownDialog({
    required String hintText,
    required TextEditingController controller,
    required List<String> list,
    required BuildContext context,
    RxInt? selectedId,
    List<int>? idList,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: GetBuilder<InspectTyreController>(
        builder: (c) {
          return TextFormField(
            controller: controller,
            readOnly: true,
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              hintText: hintText,
              prefixIcon: const Icon(Icons.search),
            ),
            onTap: () {
              showDialog(
                context: context,
                barrierDismissible: false,
                builder: (ctx) {
                  List<String> filteredList = List.from(list);
                  TextEditingController searchController =
                  TextEditingController();
                  String? selectedValue =
                  controller.text.isEmpty ? null : controller.text;

                  return StatefulBuilder(
                    builder: (context, setState) {
                      return Scaffold(
                        appBar: AppBar(
                          leading: IconButton(
                            icon: const Icon(Icons.arrow_back),
                            onPressed: () => Navigator.pop(context),
                          ),
                          title: Text("Select $hintText"),
                          elevation: 1,
                        ),
                        body: Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(16),
                              child: TextField(
                                controller: searchController,
                                decoration: const InputDecoration(
                                  hintText: "Search...",
                                  prefixIcon: Icon(Icons.search),
                                  border: OutlineInputBorder(),
                                ),
                                onChanged: (value) {
                                  setState(() {
                                    filteredList = value.isEmpty
                                        ? List.from(list)
                                        : list
                                        .where(
                                          (item) => item
                                          .toLowerCase()
                                          .contains(
                                          value.toLowerCase()),
                                    )
                                        .toList();
                                  });
                                },
                              ),
                            ),
                            Expanded(
                              child: filteredList.isEmpty
                                  ? const Center(
                                  child: Text("No data found"))
                                  : ListView.separated(
                                itemCount: filteredList.length,
                                separatorBuilder: (_, __) =>
                                const Divider(height: 1),
                                itemBuilder: (context, index) {
                                  final item = filteredList[index];
                                  final isSelected =
                                      selectedValue == item;
                                  return ListTile(
                                    title: Text(
                                      item,
                                      style: TextStyle(
                                        color: isSelected
                                            ? Colors.red
                                            : Colors.black,
                                      ),
                                    ),
                                    trailing: isSelected
                                        ? const Icon(Icons.check,
                                        color: Colors.red)
                                        : null,
                                    onTap: () {
                                      setState(() {
                                        selectedValue = item;
                                      });
                                    },
                                  );
                                },
                              ),
                            ),
                            Container(
                              height: 56,
                              decoration: const BoxDecoration(
                                border: Border(
                                    top: BorderSide(color: Colors.grey)),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: InkWell(
                                      onTap: () => Navigator.pop(context),
                                      child: const Center(
                                        child: Text(
                                          "Cancel",
                                          style: TextStyle(
                                            color: Colors.red,
                                            fontSize: 16,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  Container(
                                      width: 0.5, color: Colors.grey),
                                  Expanded(
                                    child: InkWell(
                                      onTap: () {
                                        if (selectedValue != null) {
                                          final index =
                                          list.indexOf(selectedValue!);
                                          controller.text = selectedValue!;
                                          if (selectedId != null &&
                                              idList != null &&
                                              index >= 0 &&
                                              index < idList.length) {
                                            selectedId.value = idList[index];
                                          }
                                        }
                                        Navigator.pop(context);
                                      },
                                      child: const Center(
                                        child: Text(
                                          "OK",
                                          style: TextStyle(
                                            color: Colors.red,
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              );
            },
          );
        },
      ),
    );


  }


  void _showImageSourceDialog(BuildContext context, InspectTyreController c) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => Wrap(
        children: [
          ListTile(
            leading: const Icon(Icons.camera_alt, color: Colors.red),
            title: const Text('Take Photo'),
            onTap: () {
              Navigator.pop(context);
              c.pickImage(ImageSource.camera);
            },
          ),
          ListTile(
            leading: const Icon(Icons.photo_library, color: Colors.red),
            title: const Text('Choose from Gallery'),
            onTap: () {
              Navigator.pop(context);
              c.pickImage(ImageSource.gallery);
            },
          ),
          ListTile(
            leading: const Icon(Icons.cancel, color: Colors.grey),
            title: const Text('Cancel'),
            onTap: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }
}