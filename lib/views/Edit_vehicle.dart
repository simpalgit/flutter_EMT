import 'package:emtrack/color/app_color.dart';
import 'package:emtrack/controllers/selected_account_controller.dart';
import 'package:emtrack/controllers/update_vehicle_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../routes/app_pages.dart';
import '../utils/app_dialog.dart';
import '../widgets/vehicle_daigram.dart';

class UpdateVehicleView extends StatelessWidget {
  final vc             = Get.put(UpdateVehicleController());
  final selectedCtrl   = Get.put(SelectedAccountController());

  UpdateVehicleView({super.key});

  InputDecoration _dec({
    required String hint,
    String? errorText,
    Widget? suffixIcon,
    bool hasError = false,
  }) {
    return InputDecoration(
      hintText: hint,
      suffixIcon: suffixIcon,
      errorText: (errorText != null && errorText.isNotEmpty) ? errorText : null,
      errorStyle: const TextStyle(color: Colors.red, fontSize: 12),
      enabledBorder: OutlineInputBorder(
        borderSide: BorderSide(color: hasError ? Colors.red : Colors.grey),
      ),
      focusedBorder: const OutlineInputBorder(
        borderSide: BorderSide(color: Colors.red, width: 2),
      ),
      errorBorder: const OutlineInputBorder(
        borderSide: BorderSide(color: Colors.red),
      ),
      focusedErrorBorder: const OutlineInputBorder(
        borderSide: BorderSide(color: Colors.red, width: 2),
      ),
      disabledBorder: const OutlineInputBorder(
        borderSide: BorderSide(color: Colors.grey),
      ),
      border: const OutlineInputBorder(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Edit Vehicle',
            style: TextStyle(color: AppColors.textWhite, fontSize: 18)),
        centerTitle: true,
        backgroundColor: AppColors.primary,
        iconTheme: IconThemeData(color: AppColors.textWhite),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Parent Account ──────────────────────────────────────────────
            const Text("Selected parent account & Location"),
            Obx(() => Text(
              "${selectedCtrl.parentAccountName.value} - ${selectedCtrl.locationName.value}",
              style: TextStyle(
                  color: AppColors.buttonDanger,
                  fontWeight: FontWeight.bold,
                  fontSize: 12),
            )),

            const SizedBox(height: 12),

            // ── Vehicle ID ──────────────────────────────────────────────────
            _label("Vehicle ID"),
            Obx(() => TextField(
              controller: vc.vehicleNumberCtrl,
              cursorColor: Colors.red,
              decoration: _dec(
                hint: 'Enter Vehicle Number',
                errorText: vc.vehicleNumberError.value,
                hasError: vc.vehicleNumberError.value.isNotEmpty,
              ),
              onChanged: (v) {
                vc.vehicleNumber.value = v;
                vc.clearVehicleNumberError();
              },
            )),

            const SizedBox(height: 12),

            // ── Tracking Method ─────────────────────────────────────────────
            _label("Tracking Method"),
            Obx(() => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  decoration: BoxDecoration(
                    border: Border.all(
                        color: vc.trackingMethodError.value.isNotEmpty
                            ? Colors.red
                            : Colors.grey),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: ListTile(
                    title: Text(vc.trackingMethodText.value),
                    trailing: const Icon(Icons.arrow_drop_down, color: Colors.red),
                    onTap: () => _showTrackingDialog(),
                  ),
                ),
                if (vc.trackingMethodError.value.isNotEmpty)
                  _errText(vc.trackingMethodError.value),
              ],
            )),

            const SizedBox(height: 12),

            // ── Current Hours  (Hours / Both) ───────────────────────────────
            Obx(() {
              final method = vc.trackingMethodText.value;
              if (method != 'Hours' && method != 'Both') return const SizedBox.shrink();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label("Current Hours"),
                  TextField(
                    controller: vc.currentHoursCtrl,
                    cursorColor: Colors.red,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly, // Changed: Block Dots
                    ],
                    decoration: _dec(
                      hint: '0',
                      errorText: vc.currentHoursError.value,
                      hasError: vc.currentHoursError.value.isNotEmpty,
                      suffixIcon: GestureDetector(
                        onTap: () {
                          vc.currentHoursCtrl.clear();
                          vc.currentHours.value = "";
                          vc.currentHoursError.value = "This field is required";
                        },
                        child: const Padding(
                          padding: EdgeInsets.only(right: 8),
                          child: Icon(Icons.close, color: Colors.black, size: 20),
                        ),
                      ),
                    ),
                    onChanged: (v) {
                      vc.currentHours.value = v;
                      vc.currentHoursError.value =
                      v.trim().isEmpty ? "This field is required" : "";
                    },
                  ),
                  const SizedBox(height: 12),
                ],
              );
            }),

            // ── Current KM  (Distance / Both) ──────────────────────────────
            Obx(() {
              final method = vc.trackingMethodText.value;
              if (method != 'Distance' && method != 'Both') return const SizedBox.shrink();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label("Current ${vc.kmMilesLabel.value}"),
                  TextField(
                    controller: vc.currentKmCtrl,
                    cursorColor: Colors.red,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly, // Changed: Block Dots
                    ],
                    decoration: _dec(
                      hint: '0',
                      errorText: vc.currentKmError.value,
                      hasError: vc.currentKmError.value.isNotEmpty,
                      suffixIcon: GestureDetector(
                        onTap: () {
                          vc.currentKmCtrl.clear();
                          vc.currentKm.value = "";
                          vc.currentKmError.value = "This field is required";
                        },
                        child: const Padding(
                          padding: EdgeInsets.only(right: 8),
                          child: Icon(Icons.close, color: Colors.black, size: 20),
                        ),
                      ),
                    ),
                    onChanged: (v) {
                      vc.currentKm.value = v;
                      vc.currentKmError.value =
                      v.trim().isEmpty ? "This field is required" : "";
                    },
                  ),
                  const SizedBox(height: 12),
                ],
              );
            }),

            // ── Manufacturer ────────────────────────────────────────────────
            _label("Manufacturer"),
            Obx(() => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _searchField(
                  context: context,
                  hint: 'Select Manufacturer',
                  controller: vc.manufacturerCtrl,
                  enabled: true,
                  hasError: vc.manufacturerError.value.isNotEmpty,
                  onTap: () => _openDialog(
                    context: context,
                    title: 'Select Manufacturer',
                    selectedValue: vc.selectedManufecturer,
                    items: vc.manufacturerList,
                    onSelect: (item) {
                      vc.selectManufacturer(item);
                      vc.manufacturerCtrl.text = item.toUpperCase();
                      vc.clearManufacturerError();
                    },
                  ),
                ),
                if (vc.manufacturerError.value.isNotEmpty)
                  _errText(vc.manufacturerError.value),
              ],
            )),

            const SizedBox(height: 12),

            // ── Type ────────────────────────────────────────────────────────
            const Text("Type *"),
            Obx(() => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _searchField(
                  context: context,
                  hint: 'Select Type',
                  controller: vc.typeCtrl,
                  enabled: vc.manufacturerId.value != 0,
                  hasError: vc.typeError.value.isNotEmpty,
                  onTap: vc.manufacturerId.value != 0
                      ? () => _openDialog(
                    context: context,
                    title: 'Select Type',
                    selectedValue: vc.selectedType,
                    items: vc.typeList,
                    onSelect: (item) {
                      vc.selectType(item);
                      vc.clearTypeError();
                    },
                  )
                      : null,
                ),
                if (vc.typeError.value.isNotEmpty)
                  _errText(vc.typeError.value),
              ],
            )),

            const SizedBox(height: 12),

            // ── Model
            _label("Model"),
            Obx(() => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _searchField(
                  context: context,
                  hint: 'Select Model',
                  controller: vc.modelCtrl,
                  enabled: true,
                  hasError: vc.modelError.value.isNotEmpty,
                  onTap: () => _openDialog(
                    context: context,
                    title: 'Select Model',
                    selectedValue: vc.selectedModel,
                    items: vc.modelList,
                    onSelect: (item) {
                      vc.selectModel(item);
                      vc.clearModelError();
                    },
                  ),
                ),
                if (vc.modelError.value.isNotEmpty)
                  _errText(vc.modelError.value),
              ],
            )),

            const SizedBox(height: 12),

            // ── Tyre Size ───────────────────────────────────────────────────
            _label("Tyre Size"),
            Obx(() => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _searchField(
                  context: context,
                  hint: 'Select Tyre Size',
                  controller: vc.tyreSizeCtrl,
                  enabled: true,
                  hasError: vc.tyreSizeError.value.isNotEmpty,
                  onTap: () => _openDialog(
                    context: context,
                    title: 'Select Tyre Size',
                    selectedValue: vc.selectedTyreSize,
                    items: vc.tyreSizeList,
                    onSelect: (item) {
                      vc.selectTyreSize(item);
                      vc.clearTyreSizeError();
                    },
                  ),
                ),
                if (vc.tyreSizeError.value.isNotEmpty)
                  _errText(vc.tyreSizeError.value),
              ],
            )),

            const SizedBox(height: 12),

            // ── Removal Tread ───────────────────────────────────────────────
            _label("Removal Tread"),
            Obx(() => TextField(
              controller: vc.removalTreadCtrl,
              cursorColor: Colors.red,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly, // Changed: Block Dots
              ],
              decoration: _dec(
                hint: 'Removal Tread',
                errorText: vc.removalTreadError.value,
                hasError: vc.removalTreadError.value.isNotEmpty,
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(right: 8),
                      child: Text("mm",
                          style: TextStyle(
                              color: Colors.black, fontWeight: FontWeight.bold)),
                    ),
                    GestureDetector(
                      onTap: () {
                        vc.removalTreadCtrl.clear();
                        vc.removalTread.value = "";
                        vc.removalTreadError.value = "This field is required";
                      },
                      child: const Padding(
                        padding: EdgeInsets.only(right: 8),
                        child: Icon(Icons.close, size: 18, color: Colors.black),
                      ),
                    ),
                  ],
                ),
              ),
              onChanged: (v) {
                vc.removalTread.value = v;
                vc.removalTreadError.value =
                v.trim().isEmpty ? "This field is required" : "";
              },
            )),

            const SizedBox(height: 12),

            // ── Comments ────────────────────────────────────────────────────
            const Text("Vehicle Comments"),
            TextField(
              controller: vc.commentsCtrl,
              cursorColor: Colors.red,
              decoration: _dec(hint: 'Comments go here. (Max 200 characters)'),
              maxLines: null,
              onChanged: (v) {
                vc.comments.value = v;
                vc.clearCommentsError();
              },
            ),

            // ── Pressure + Diagram ──────────────────────────────────────────
            Obx(() {
              if (!vc.showPressureSection) return const SizedBox.shrink();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 20),
                  const Text("Vehicle Diagram",
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 20),
                  Obx(() {
                    if (vc.tiresLoading.value) {
                      return const Center(child: CircularProgressIndicator(color: Colors.red,));
                    }
                    return VehicleDiagram(
                      tires: vc.installedTires,
                      vehicleId: vc.vehicleId.value,
                      vehicleNumber: vc.vehicleNumber.value,
                      axleConfig: vc.axleConfigValue,
                    );
                  }),
                  const SizedBox(height: 8),

                  Obx(() => Column(
                    children: List.generate(vc.axlePressures.length, (index) {
                      // Fix: Passing context and logic correctly
                      return _pressureRow(context, "Axel ${index + 1}", index);
                    }),
                  )),
                ],
              );
            }),

            const SizedBox(height: 24),

            // ── Submit ──────────────────────────────────────────────────────
            Obx(() => InkWell(
              onTap: vc.isSubmitting.value ? null : () async => await vc.updateForm(),
              child: Container(
                padding: const EdgeInsets.all(12),
                width: double.infinity,
                decoration: BoxDecoration(
                  color: vc.isSubmitting.value
                      ? Colors.red
                      : Colors.red,
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Center(
                  child: vc.isSubmitting.value
                      ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 2),
                  )
                      : Text('Submit',
                      style: TextStyle(
                          color: AppColors.textWhite,
                          fontWeight: FontWeight.bold)),
                ),
              ),
            )),

            // ── Cancel ──────────────────────────────────────────────────────
            Center(
              child: TextButton(
                onPressed: () => AppDialog.showConfirmDialog(
                  title: 'Cancel Request',
                  message:
                  'Are you sure you want to cancel? You will\n lose unsaved data.',
                  onOk: () {
                    Get.back();
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      Get.offAllNamed(AppPages.HOME);
                    });
                  },
                ),
                child: Text('Cancel',
                    style: TextStyle(color: AppColors.buttonDanger)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pressureRow(BuildContext context, String label, int index) {
    // Fix: Removed inner Obx that caused the "improper use of GetX" error
    final ctrl = vc.getPressureController(index);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 14),
        Text("Recommended Pressure for $label"),
        const SizedBox(height: 4),
        Container(
          height: 55,
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: Row(
            children: [
              // Minus Button
              Expanded(
                flex: 1,
                child: InkWell(
                  onTap: () => vc.decrementPressure(index),
                  child: Container(
                    color: AppColors.buttonDanger,
                    alignment: Alignment.center,
                    child: const Icon(Icons.remove, color: Colors.white, size: 30),
                  ),
                ),
              ),
              // Editable TextField
              Expanded(
                flex: 2,
                child: Center(
                  child: IntrinsicWidth(
                    child: TextField(
                      controller: ctrl,
                      textAlign: TextAlign.left,
                      keyboardType: TextInputType.number,
                      cursorColor: Colors.red,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                      decoration:  InputDecoration(
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                        isDense: true,
                        hintText: '0',
                        suffix: Text(
                          ' ${vc.pressureUnit.value}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      onChanged: (v) {
                        final val = int.tryParse(v) ?? 0;
                        vc.setPressure(index, val);
                      },
                    ),
                  ),
                ),
              ),              Expanded(
                flex: 1,
                child: InkWell(
                  onTap: () => vc.incrementPressure(index),
                  child: Container(
                    color: AppColors.buttonDanger,
                    alignment: Alignment.center,
                    child: const Icon(Icons.add, color: Colors.white, size: 30),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _pBtn(BuildContext context, IconData icon, VoidCallback onTap) =>
      Container(
        width: MediaQuery.of(context).size.width * 0.3,
        decoration: const BoxDecoration(color: Colors.red),
        child: IconButton(
            icon: Icon(icon, color: Colors.white), onPressed: onTap),
      );

  void _showTrackingDialog() {
    Get.defaultDialog(
      title: "Tracking Method",
      titleStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
      titlePadding: const EdgeInsets.only(top: 16, bottom: 8),
      contentPadding: EdgeInsets.zero,
      radius: 12,
      backgroundColor: Colors.white,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Divider(height: 1),
          for (final option in ["Hours", "Distance", "Both"])
            Obx(() => _iosTile(
              text: option,
              selected: vc.trackingMethodText.value == option,
              onTap: () => vc.trackingMethodText.value = option,
            )),
          const Divider(height: 1),
          SizedBox(
            height: 40,
            child: Row(children: [
              Expanded(

                  child: InkWell(
                      onTap: () => Get.back(),
                      child: const Center(
                          child: Text("Cancel",
                              style: TextStyle(color: Colors.red, fontSize: 16))))),
              Container(width: 1, color: Colors.grey.shade300),
              Expanded(
                  child: InkWell(
                      onTap: () {
                        vc.clearTrackingMethodError();
                        Get.back();
                      },
                      child: const Center(
                          child: Text("OK",
                              style: TextStyle(
                                  color: Colors.red,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600))))),
            ]),
          ),
        ],
      ),
    );
  }

  Widget _iosTile(
      {required String text, required bool selected, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(children: [
          Text(text,
              style: TextStyle(
                  fontSize: 16,
                  color: selected ? Colors.red : Colors.black)),
          const Spacer(),
          if (selected) const Icon(Icons.check, color: Colors.red, size: 20),
        ]),
      ),
    );
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 4),
    child: Row(children: [
      Text(text),
      const Text(" *", style: TextStyle(color: Colors.red)),
    ]),
  );

  Widget _errText(String msg) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Text(msg, style: const TextStyle(color: Colors.red, fontSize: 12)),
  );

  Widget _searchField({
    required BuildContext context,
    required String hint,
    required TextEditingController controller,
    required bool enabled,
    required bool hasError,
    required VoidCallback? onTap,
  }) {
    return TextFormField(
      readOnly: true,
      enabled: enabled,
      controller: controller,
      decoration: InputDecoration(
        hintText: hint,
        enabledBorder: OutlineInputBorder(
            borderSide: BorderSide(color: hasError ? Colors.red : Colors.grey)),
        focusedBorder: const OutlineInputBorder(
            borderSide: BorderSide(color: Colors.red, width: 2)),
        errorBorder: const OutlineInputBorder(
            borderSide: BorderSide(color: Colors.red)),
        disabledBorder: const OutlineInputBorder(
            borderSide: BorderSide(color: Colors.grey)),
        border: const OutlineInputBorder(),
        suffixIcon: enabled
            ? IconButton(
            icon: const Icon(Icons.arrow_drop_down, color: Colors.red),
            onPressed: onTap)
            : null,
      ),
      onTap: onTap,
    );
  }

  void _openDialog({
    required BuildContext context,
    required String title,
    required RxString selectedValue,
    required List<String> items,
    required Function(String) onSelect,
  }) {
    final RxList<String> filteredList = items.obs;
    final TextEditingController searchCtrl = TextEditingController();
    String tempSelected = selectedValue.value;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => Scaffold(
          appBar: AppBar(
            title: Text(title),
            backgroundColor: AppColors.primary,
            iconTheme: const IconThemeData(color: Colors.white),
            titleTextStyle: const TextStyle(color: Colors.white, fontSize: 18),
            leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => Get.back()),
          ),
          body: Column(children: [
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
                      borderSide: BorderSide(color: Colors.red, width: 2)),
                  border: OutlineInputBorder(),
                ),
                onChanged: (v) {
                  filteredList.value = items
                      .where((e) => e.toLowerCase().contains(v.toLowerCase()))
                      .toList();
                },
              ),
            ),
            Expanded(
              child: Obx(() {
                if (filteredList.isEmpty)
                  return const Center(child: Text("No data found"));
                return ListView.builder(
                  itemCount: filteredList.length,
                  itemBuilder: (_, index) {
                    final item = filteredList[index];
                    final isSelected = item == tempSelected;
                    return ListTile(
                      title: Text(item,
                          style: TextStyle(
                            color: isSelected ? Colors.red : Colors.black,
                            fontWeight: isSelected
                                ? FontWeight.bold
                                : FontWeight.normal,
                          )),
                      trailing: isSelected
                          ? const Icon(Icons.check, color: Colors.red)
                          : null,
                      onTap: () => setState(() => tempSelected = item),
                    );
                  },
                );
              }),
            ),
            Container(
              height: 56,
              decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: Colors.grey))),
              child: Row(children: [
                Expanded(
                    child: InkWell(
                        onTap: () => Navigator.pop(context),
                        child: const Center(
                            child: Text("Cancel",
                                style: TextStyle(
                                    color: Colors.red, fontSize: 16))))),
                Container(width: 0.5, color: Colors.grey),
                Expanded(
                    child: InkWell(
                        onTap: () {
                          selectedValue.value = tempSelected;
                          onSelect(tempSelected);
                          Get.back();
                        },
                        child: const Center(
                            child: Text("OK",
                                style: TextStyle(
                                    color: Colors.red,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold))))),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}