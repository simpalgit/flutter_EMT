import 'dart:io';
import 'package:emtrack/controllers/inspect_tyre_controller.dart';
import 'package:emtrack/controllers/selected_account_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import '../inspection/vehicle_inspe_controller.dart';
import '../utils/local_helper.dart';

class InspectTyreView extends StatelessWidget {
  InspectTyreView({super.key});

  final controller   = Get.put(InspectTyreController());
  final selectedCtrl = Get.put(SelectedAccountController());

  String _clean(dynamic val) {
    if (val == null) return '';
    final d = double.tryParse(val.toString());
    if (d == null) return val.toString();
    return d == d.truncateToDouble() ? d.toInt().toString() : d.toString();
  }

  String _cleanPsi(dynamic val) {
    if (val == null) return '0';
    final d = double.tryParse(val.toString());
    if (d == null) return '0';
    if (d == d.truncateToDouble()) return d.toInt().toString();
    return d.toString()
        .replaceAll(RegExp(r'(\.\d*?)0+$'), r'$1')
        .replaceAll(RegExp(r'\.$'), '');
  }

  String _getVehicleId() {
    try {
      // 1. Agar Vehicle Inspection Flow chal raha hai (Active Controller)
      if (Get.isRegistered<VehicleInspeController>()) {
        final text = Get.find<VehicleInspeController>().vehicleNumberCtrl.text;
        if (text.isNotEmpty) return text;
      }
    } catch (_) {}

    // 2. Agar Search se direct aaye hain (Arguments)
    // Humne 'brandNo' field mein vehicle number pass kiya tha SearchController se
    final vNumFromSearch = controller.tire.brandNo;
    if (vNumFromSearch != null && vNumFromSearch.isNotEmpty) {
      return vNumFromSearch;
    }

    // 3. Fallback: Agar kuch nahi mila toh Vehicle ID
    final vId = controller.tire.vehicleId;
    if (vId != null && vId > 0) return vId.toString();

    return 'N/A';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        backgroundColor: Colors.black,
        title: Text(
          "Inspect ${LocaleHelper.tyreName}",  // ✅
          style: const TextStyle(color: Colors.white),
        ),        leading: const BackButton(color: Colors.white),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Obx(() {
            final m    = controller.model.value;
            final tire = controller.tire;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [

                // ─── INFO CARD ─────────────────────────────────────────────
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color.fromARGB(255, 255, 255, 253),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text("Selected Parent Account and Location:",
                          style: TextStyle(fontSize: 12)),
                      const SizedBox(height: 4),
                      Obx(() => Text(
                        "${selectedCtrl.parentAccountName.value} - ${selectedCtrl.locationName.value}",
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14),
                      )),
                      const Divider(),
                      // Yeh line same rehti hai — method internally fix ho gaya
                      const Text("Vehicle ID:", style: TextStyle(fontWeight: FontWeight.bold)),
                      Text(_getVehicleId()),
                      const Divider(),
                      const Text("Tire Serial Number:",
                          style: TextStyle(fontSize: 12)),
                      Text(tire.tireSerialNo ?? '-',
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      const Divider(),
                      const Text("Wheel Position:",
                          style: TextStyle(fontSize: 12)),
                      Text(tire.wheelPosition ?? '-',
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      const Divider(),
                      const Text("Last Inspection:",
                          style: TextStyle(fontSize: 12)),
                      Obx(() => Text(controller.lastInspectionDateStr.value,
                          style: const TextStyle(fontWeight: FontWeight.bold))),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                _counter32(
                  title: "Outside Tread Depth:",
                  value: "${_clean(m.outsideTread)} ${controller.measurementUnit.value == "Imperial" ? "/32" : "mm"}",                  onMinus: controller.decOutside,
                  onPlus:  controller.incOutside,
                ),
                const SizedBox(height: 16),

                _counter32(
                  title: "Inside Tread Depth:",
                  value: "${_clean(m.insideTread)}  ${controller.measurementUnit.value == "Imperial" ? "/32" : "mm"}",
                  onMinus: controller.decInside,
                  onPlus:  controller.incInside,
                ),
                const SizedBox(height: 16),

                // ─── Average Tread (readonly) ──────────────────────────────
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("Average Tread:"),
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
                        m.averageTread.isNotEmpty
                            ? m.averageTread
                            : _clean(m.currentTreadDepth),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // ─── AIR PRESSURE TYPE TOGGLE ──────────────────────────────
                // ─── AIR PRESSURE TYPE TOGGLE ──────────────────────────────
                const Text("Air Pressure Type:"),
                const SizedBox(height: 8),
                Obx(() => Row(
                  children: [
                    Text(
                      "Cold",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: !controller.isHotPressure.value
                            ? Colors.black
                            : Colors.grey,
                      ),
                    ),
                    const SizedBox(width: 10),
                    GestureDetector(
                      onTap: () => controller.toggleHotCold(), // ✅ FIXED
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        width: 52,
                        height: 28,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          color: controller.isHotPressure.value
                              ? Colors.red
                              : Colors.grey.shade400,
                        ),
                        child: AnimatedAlign(
                          duration: const Duration(milliseconds: 250),
                          alignment: controller.isHotPressure.value
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Container(
                            margin: const EdgeInsets.all(3),
                            width: 22,
                            height: 22,
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      "Hot",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: controller.isHotPressure.value
                            ? Colors.black
                            : Colors.grey,
                      ),
                    ),
                  ],
                )),
                const SizedBox(height: 12),
                // ─── AIR PRESSURE ──────────────────────────────────────────
                Obx(() => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    Text(
                      "Air Pressure:",
                      style: const TextStyle(
                        fontWeight: FontWeight.w400,
                        color: Colors.black,
                      ),
                    ),                    const SizedBox(height: 6),
                    Row(
                      children: [
                        _redBtn("-", controller.decAir),
                        Expanded(
                          child: Container(
                            height: 48,
                            decoration: BoxDecoration(
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                IntrinsicWidth(
                                  child: TextField(
                                    controller: controller.airPressureController,
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    inputFormatters: [
                                      FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                                    ],
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                                    decoration: const InputDecoration(
                                      border: InputBorder.none,
                                      contentPadding: EdgeInsets.zero,
                                      isDense: true,
                                    ),
                                    onChanged: controller.onAirPressureChanged,
                                  ),
                                ),
                                // ✅ Baad mein unit
                                Text(
                                  " ${controller.pressureUnit.value}",
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        _redBtn("+", controller.incAir),
                      ],
                    ),                  ],
                )),                const SizedBox(height: 16),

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
                _textBox("List Of Previous Comments", m.comments,
                    enabled: false),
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
                  controller.model.value.comments,
                  onChanged: (v) => controller.model.update((m) => m!.comments = v),
                ),


                const SizedBox(height: 16),

                // ─── UPLOAD BUTTON ─────────────────────────────────────────
                Obx(() {
                  final count = controller.localImages.length;
                  return Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Text("Upload Images"),
                          ],
                        ),
                        OutlinedButton.icon(
                          onPressed: () =>
                              _showImageSourceDialog(context, controller),
                          icon: const Icon(Icons.camera_alt, color: Colors.red),
                          label: const Text("Upload"),
                        ),
                      ],
                    ),
                  );
                }),

                const SizedBox(height: 12),


                // ─── LOCAL IMAGES ──────────────────────────────────────────
                Obx(() {
                  if (controller.localImages.isEmpty) return const SizedBox();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Images',
                          style: TextStyle(fontSize: 13, color: Colors.grey)),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 250,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          itemCount: controller.localImages.length,
                          itemBuilder: (_, i) => Padding(
                            padding: const EdgeInsets.only(
                              right: 10,
                              top: 12,   // ✅ Upar se space — delete button kat na jaye
                              left: 4,   // ✅ Left se thoda space
                            ),
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                // ─── IMAGE CONTAINER ───────────────────────────────────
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
                                      width: 230,
                                      height: 250, // ✅ 1000 height as requested
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                ),

                                // ─── DELETE BUTTON — fully visible ────────────────────
                                Positioned(
                                  top: -10,
                                  right: -10,
                                  child: GestureDetector(
                                    onTap: () {
                                      Get.dialog(
                                        AlertDialog(
                                          shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(12)),
                                          title: const Text(
                                            'Confirm remove',
                                            style: TextStyle(
                                                fontWeight: FontWeight.bold, fontSize: 20),
                                          ),
                                          content: const Text(
                                            'Are you sure to remove this image?',
                                            style: TextStyle(color: Colors.grey, fontSize: 15),
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () {
                                                Get.back();
                                                controller.removeLocalImage(i);
                                              },
                                              child: const Text('YES',
                                                  style: TextStyle(
                                                      color: Colors.red,
                                                      fontWeight: FontWeight.bold)),
                                            ),
                                            TextButton(
                                              onPressed: () => Get.back(),
                                              child: const Text('NO',
                                                  style: TextStyle(
                                                      color: Colors.red,
                                                      fontWeight: FontWeight.bold)),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                    child: Container(
                                      width: 32,   // ✅ Fixed size — button pura dikhega
                                      height: 32,
                                      decoration: BoxDecoration(
                                        color: Colors.red,
                                        shape: BoxShape.circle,
                                        border: Border.all(color: Colors.white, width: 2), // ✅ White border — image pe contrast
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withOpacity(0.25),
                                            blurRadius: 4,
                                            offset: const Offset(0, 2),
                                          ),
                                        ],
                                      ),
                                      child: const Icon(Icons.delete, size: 16, color: Colors.white),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),                    ],
                  );
                }),

                const SizedBox(height: 12),

                // ─── REMOVE TYRE ───────────────────────────────────────────
                _actionCard("Remove Tire", "Remove", Icons.delete, () {
                  Get.toNamed(
                    '/remove-tyre',
                    arguments: {
                      "vehicleId":         tire.vehicleId,
                      "vehicleNo":         _getVehicleId(),   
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
                        // ✅ Sirf Obx aur Loader condition add ki hai
                        child: Obx(() => ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red,
                            disabledBackgroundColor: Colors.red,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                          ),
                          onPressed: controller.isSubmitting.value ? null : controller.submit,
                          child: controller.isSubmitting.value
                              ? const SizedBox(
                            height: 24,
                            width: 24,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 3,
                            ),
                          )
                              : const Text("Submit",
                              style: TextStyle(color: Colors.white)),
                        )),
                      ),
                      const SizedBox(height: 10),
                      TextButton(
                        onPressed: () => Get.back(),
                        child: const Text("Cancel",
                            style: TextStyle(color: Colors.red)),
                      ),
                    ],
                  ),
                ),              ],
            );
          }),
        ),
      ),
    );
  }

  // ============================================================
  // WIDGETS
  // ============================================================

  Widget _redBtn(String t, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Container(
        width: 56,
        height: 48,
        color: Colors.red,
        alignment: Alignment.center,
        child: Text(t,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.bold)),
      ),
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
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade300)),
                child: Text(value,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w500)),
              ),
            ),
            _redBtn("+", onPlus),
          ],
        ),
      ],
    );
  }

  Widget _textBox(String label, String value,
      {bool enabled = true, Function(String)? onChanged}) {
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
          decoration: InputDecoration(
            border: const OutlineInputBorder(),
            focusedBorder: const OutlineInputBorder(
              borderSide: BorderSide(color: Colors.red, width: 2),
            ),
            focusedErrorBorder: const OutlineInputBorder(
              borderSide: BorderSide(color: Colors.red, width: 2),
            ),
            errorBorder: const OutlineInputBorder(
              borderSide: BorderSide(color: Colors.red, width: 1),
            ),
            enabledBorder: OutlineInputBorder(
              borderSide: BorderSide(color: Colors.grey.shade400),
            ),
          ),
        ),
      ],
    );
  }

  Widget _actionCard(
      String title, String btn, IconData icon, VoidCallback onTap) {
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
              hintText: hintText,
              prefixIcon: const Icon(Icons.search),
              border: const OutlineInputBorder(),
              enabledBorder: OutlineInputBorder(
                borderSide: BorderSide(
                  color: controller.text.isNotEmpty
                      ? Colors.red
                      : Colors.grey.shade400,
                  width: controller.text.isNotEmpty ? 1.5 : 1,
                ),
              ),
              focusedBorder: const OutlineInputBorder(
                borderSide: BorderSide(color: Colors.red, width: 2),
              ),
              focusedErrorBorder: const OutlineInputBorder(
                borderSide: BorderSide(color: Colors.red, width: 2),
              ),
              errorBorder: const OutlineInputBorder(
                borderSide: BorderSide(color: Colors.red, width: 1),
              ),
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
                                  focusedBorder: OutlineInputBorder(
                                    borderSide: BorderSide(
                                        color: Colors.red, width: 2),
                                  ),
                                ),
                                onChanged: (value) {
                                  setState(() {
                                    filteredList = value.isEmpty
                                        ? List.from(list)
                                        : list
                                        .where((item) => item
                                        .toLowerCase()
                                        .contains(
                                        value.toLowerCase()))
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
                                    title: Text(item,
                                        style: TextStyle(
                                            color: isSelected
                                                ? Colors.red
                                                : Colors.black)),
                                    trailing: isSelected
                                        ? const Icon(Icons.check,
                                        color: Colors.red)
                                        : null,
                                    onTap: () => setState(
                                            () => selectedValue = item),
                                  );
                                },
                              ),
                            ),
                            Container(
                              height: 56,
                              decoration: const BoxDecoration(
                                  border: Border(
                                      top: BorderSide(
                                          color: Colors.grey))),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: InkWell(
                                      onTap: () =>
                                          Navigator.pop(context),
                                      child: const Center(
                                          child: Text("Cancel",
                                              style: TextStyle(
                                                  color: Colors.red,
                                                  fontSize: 16))),
                                    ),
                                  ),
                                  Container(
                                      width: 0.5,
                                      color: Colors.grey),
                                  Expanded(
                                    child: InkWell(
                                      onTap: () {
                                        if (selectedValue != null) {
                                          final index = list
                                              .indexOf(selectedValue!);
                                          controller.text =
                                          selectedValue!;
                                          if (selectedId != null &&
                                              idList != null &&
                                              index >= 0 &&
                                              index < idList.length) {
                                            selectedId.value =
                                            idList[index];
                                          }
                                        }
                                        Navigator.pop(context);
                                      },
                                      child: const Center(
                                          child: Text("OK",
                                              style: TextStyle(
                                                  color: Colors.red,
                                                  fontSize: 16,
                                                  fontWeight:
                                                  FontWeight.bold))),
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

  void _showImageSourceDialog(
      BuildContext context, InspectTyreController c) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius:
          BorderRadius.vertical(top: Radius.circular(16))),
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
            leading:
            const Icon(Icons.photo_library, color: Colors.red),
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