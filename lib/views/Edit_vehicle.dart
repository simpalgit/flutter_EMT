import 'package:emtrack/color/app_color.dart';
import 'package:emtrack/controllers/all_vehicles_controller.dart';
import 'package:emtrack/controllers/selected_account_controller.dart';
import 'package:emtrack/controllers/update_vehicle_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../routes/app_pages.dart';
import '../utils/app_dialog.dart';
import '../widgets/vehicle_daigram.dart';

class UpdateVehicleView extends StatelessWidget {
  final vc = Get.put(UpdateVehicleController());
  final allVehicleController = Get.isRegistered<AllVehicleController>();
  final selectedCtrl = Get.put(SelectedAccountController());

  UpdateVehicleView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Edit Vehicle',
          style: TextStyle(color: AppColors.textWhite, fontSize: 18),
        ),
        centerTitle: true,
        backgroundColor: AppColors.primary,
        iconTheme: IconThemeData(color: AppColors.textWhite),
      ),
      body: SingleChildScrollView(
        scrollDirection: Axis.vertical,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Selected parent account & Location"),
            Obx(
                  () => Text(
                "${selectedCtrl.parentAccountName.value} - ${selectedCtrl.locationName.value}",
                style: TextStyle(
                  color: AppColors.buttonDanger,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),

            const SizedBox(height: 12),

            label("Vehicle ID"),
            Obx(
                  () => TextField(
                controller: vc.vehicleNumberCtrl,
                decoration: InputDecoration(
                  hintText: 'Enter Vehicle Number',
                  border: OutlineInputBorder(
                    borderSide: BorderSide(
                      color: vc.vehicleNumberError.value.isNotEmpty
                          ? Colors.red
                          : Colors.grey,
                    ),
                  ),
                  errorText: vc.vehicleNumberError.value.isNotEmpty
                      ? vc.vehicleNumberError.value
                      : null,
                ),
                onChanged: (v) {
                  vc.vehicleNumber.value = v;
                  vc.clearVehicleNumberError();
                },
              ),
            ),

            const SizedBox(height: 12),

            label("Tracking Method"),
            Obx(
                  () => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: vc.trackingMethodError.value.isNotEmpty
                            ? Colors.red
                            : Colors.grey,
                      ),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: ListTile(
                      title: Text(vc.trackingMethodText.value),
                      trailing: const Icon(Icons.arrow_drop_down),
                      onTap: () {
                        Get.defaultDialog(
                          title: "Tracking Method",
                          titleStyle: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                          titlePadding: const EdgeInsets.only(
                            top: 16,
                            bottom: 8,
                          ),
                          contentPadding: EdgeInsets.zero,
                          radius: 12,
                          backgroundColor: Colors.white,
                          content: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Divider(height: 1),
                              Obx(
                                    () => _iosOptionTile(
                                  text: "Hours",
                                  selected:
                                  vc.trackingMethodText.value == "Hours",
                                  onTap: () =>
                                  vc.trackingMethodText.value = "Hours",
                                ),
                              ),
                              Obx(
                                    () => _iosOptionTile(
                                  text: "Distance",
                                  selected:
                                  vc.trackingMethodText.value == "Distance",
                                  onTap: () =>
                                  vc.trackingMethodText.value = "Distance",
                                ),
                              ),
                              Obx(
                                    () => _iosOptionTile(
                                  text: "Both",
                                  selected:
                                  vc.trackingMethodText.value == "Both",
                                  onTap: () =>
                                  vc.trackingMethodText.value = "Both",
                                ),
                              ),
                              const Divider(height: 1),
                              SizedBox(
                                height: 40,
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: InkWell(
                                        onTap: () => Get.back(),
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
                                        width: 1,
                                        color: Colors.grey.shade300),
                                    Expanded(
                                      child: InkWell(
                                        onTap: () {
                                          vc.clearTrackingMethodError();
                                          Get.back();
                                        },
                                        child: const Center(
                                          child: Text(
                                            "OK",
                                            style: TextStyle(
                                              color: Colors.red,
                                              fontSize: 16,
                                              fontWeight: FontWeight.w600,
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
                    ),
                  ),
                  if (vc.trackingMethodError.value.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Text(
                        vc.trackingMethodError.value,
                        style:
                        const TextStyle(color: Colors.red, fontSize: 12),
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            label("Current Hours"),
            Obx(
                  () => TextField(
                controller: vc.setremoveZero(vc.currentHours),
                decoration: InputDecoration(
                  hintText: '0',
                  border: OutlineInputBorder(
                    borderSide: BorderSide(
                      color: vc.currentHoursError.value.isNotEmpty
                          ? Colors.red
                          : Colors.grey,
                    ),
                  ),
                  errorText: vc.currentHoursError.value.isNotEmpty
                      ? vc.currentHoursError.value
                      : null,
                  errorStyle: const TextStyle(color: Colors.red, fontSize: 12),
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
                keyboardType: TextInputType.number,
                onChanged: (v) {
                  vc.currentHours.value = v;
                  if (v.trim().isEmpty) {
                    vc.currentHoursError.value = "This field is required";
                  } else {
                    vc.currentHoursError.value = "";
                  }
                },
              ),
            ),

            /// MANUFACTURER
            label("Manufacturer"),
            Obx(
                  () => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  searchableDialogField(
                    context: context,
                    title: 'Select Manufacturer',
                    controller: vc.manufacturerCtrl,
                    items: vc.manufacturerList,
                    enabled: true,
                    onTap: () {
                      _openFullScreenDialog(
                        selectedValue: vc.selectedManufecturer,
                        context: context,
                        title: 'Select Manufacturer',
                        items: vc.manufacturerList,
                        onSelect: (item) {
                          vc.selectManufacturer(item);
                          vc.manufacturerCtrl.text = item.toUpperCase();
                          vc.clearManufacturerError();
                        },
                      );
                    },
                  ),
                  if (vc.manufacturerError.value.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Text(
                        vc.manufacturerError.value,
                        style:
                        const TextStyle(color: Colors.red, fontSize: 12),
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            /// TYPE (DEPENDENT)
            const Text("Type *"),
            Obx(
                  () => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  searchableDialogField(
                    context: context,
                    title: 'Select Type',
                    controller: vc.typeCtrl,
                    items: vc.typeList,
                    enabled: vc.manufacturerId.value != 0,
                    onTap: vc.manufacturerId.value != 0
                        ? () {
                      _openFullScreenDialog(
                        selectedValue: vc.selectedType,
                        context: context,
                        title: 'Select Type',
                        items: vc.typeList,
                        onSelect: (item) {
                          vc.selectType(item);
                          vc.clearTypeError();
                        },
                      );
                    }
                        : null,
                  ),
                  if (vc.typeError.value.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Text(
                        vc.typeError.value,
                        style:
                        const TextStyle(color: Colors.red, fontSize: 12),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            /// MODEL
            label("Model"),
            Obx(
                  () => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  searchableDialogField(
                    context: context,
                    title: 'Select Model',
                    controller: vc.modelCtrl,
                    items: vc.modelList,
                    enabled: true,
                    onTap: () {
                      _openFullScreenDialog(
                        selectedValue: vc.selectedModel,
                        context: context,
                        title: 'Select Model',
                        items: vc.modelList,
                        onSelect: (item) {
                          vc.selectModel(item);
                          vc.clearModelError();
                        },
                      );
                    },
                  ),
                  if (vc.modelError.value.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Text(
                        vc.modelError.value,
                        style:
                        const TextStyle(color: Colors.red, fontSize: 12),
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            /// TYRE SIZE
            label("Tyre Size"),
            Obx(
                  () => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  searchableDialogField(
                    context: context,
                    title: 'Select Tyre Size',
                    controller: vc.tyreSizeCtrl,
                    items: vc.tyreSizeList,
                    enabled: true,
                    onTap: () {
                      _openFullScreenDialog(
                        selectedValue: vc.selectedTyreSize,
                        context: context,
                        title: 'Select Tyre Size',
                        items: vc.tyreSizeList,
                        onSelect: (item) {
                          vc.selectTyreSize(item);
                          vc.clearTyreSizeError();
                        },
                      );
                    },
                  ),
                  if (vc.tyreSizeError.value.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Text(
                        vc.tyreSizeError.value,
                        style:
                        const TextStyle(color: Colors.red, fontSize: 12),
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            /// REMOVAL TREAD
            label("Removal Tread"),
            Obx(
                  () => TextField(
                controller: vc.setremoveZero(vc.removalTreadCtrl),
                decoration: InputDecoration(
                  hintText: 'Removal Tread',
                  border: OutlineInputBorder(
                    borderSide: BorderSide(
                      color: vc.removalTreadError.value.isNotEmpty
                          ? Colors.red
                          : Colors.grey,
                    ),
                  ),
                  errorText: vc.removalTreadError.value.isNotEmpty
                      ? vc.removalTreadError.value
                      : null,
                  errorStyle: const TextStyle(color: Colors.red, fontSize: 12),
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Text(
                          "mm",
                          style: TextStyle(
                            color: Colors.black,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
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
                keyboardType: TextInputType.number,
                onChanged: (v) {
                  vc.removalTread.value = v;
                  if (v.trim().isEmpty) {
                    vc.removalTreadError.value = "This field is required";
                  } else {
                    vc.removalTreadError.value = "";
                  }
                },
              ),
            ),

            const SizedBox(height: 12),

            /// COMMENTS
            const Text("Vehicle Comments"),
            Obx(
                  () => TextField(
                controller: vc.commentsCtrl,
                decoration: InputDecoration(
                  hintText: ' Comments go here. (Max 200 characters)',
                  border: OutlineInputBorder(
                    borderSide: BorderSide(
                      color: vc.commentsError.value.isNotEmpty
                          ? Colors.red
                          : Colors.grey,
                    ),
                  ),
                ),
                maxLines: null,
                onChanged: (v) {
                  vc.comments.value = v;
                  vc.clearCommentsError();
                },
              ),
            ),

            // ✅ PRESSURE + DIAGRAM SECTION — Dynamic axle count
            Obx(() {
              if (!vc.showPressureSection) return const SizedBox.shrink();

              return Obx(() {
                // ✅ Tires load hone ke baad axleCount update hoga
                final int axleCount = vc.axleCount;

                // ✅ Pressure RxInt list — axle count ke hisaab se
                final List<RxInt> axlePressures = [
                  vc.axel1Pressure,
                  vc.axel2Pressure,
                  vc.axel3Pressure,
                  vc.axel4Pressure,
                  vc.axel5Pressure,
                  vc.axel6Pressure,
                ];

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 20),
                    const Text(
                      "Vehicle Diagram",
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 20),

                    // ✅ REAL DIAGRAM — actual installed tires + correct axleConfig
                    Obx(() {
                      if (vc.tiresLoading.value) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      return VehicleDiagram(
                        tires: vc.installedTires,
                        vehicleId: vc.vehicleId.value,
                        vehicleNumber: vc.vehicleNumber.value,
                        // ✅ "22" = 1 axle, "222" = 2 axles, "2222" = 3 axles
                        axleConfig: vc.axleConfigValue,
                      );
                    }),

                    const SizedBox(height: 8),

                    // ✅ Dynamic pressure rows — axleCount ke hisaab se
                    Column(
                      children: List.generate(axleCount, (index) {
                        final axleNo = index + 1;
                        final pressure = index < axlePressures.length
                            ? axlePressures[index]
                            : RxInt(0);

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 14),
                            Text("Recommended Pressure for Axel $axleNo"),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                // ➖ MINUS
                                Container(
                                  width:
                                  MediaQuery.of(context).size.width * 0.3,
                                  decoration:
                                  const BoxDecoration(color: Colors.red),
                                  child: IconButton(
                                    icon: const Icon(Icons.remove,
                                        color: Colors.white),
                                    onPressed: () {
                                      if (pressure.value > 0) pressure.value--;
                                    },
                                  ),
                                ),

                                // PSI VALUE
                                Obx(
                                      () => Container(
                                    width: MediaQuery.of(context).size.width *
                                        0.3,
                                    color: Colors.white,
                                    child: Padding(
                                      padding: const EdgeInsets.all(16.0),
                                      child: Text(
                                        "${pressure.value} PSI",
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                  ),
                                ),

                                // ➕ PLUS
                                Container(
                                  width:
                                  MediaQuery.of(context).size.width * 0.3,
                                  decoration:
                                  const BoxDecoration(color: Colors.red),
                                  child: IconButton(
                                    icon: const Icon(Icons.add,
                                        color: Colors.white),
                                    onPressed: () {
                                      pressure.value++;
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ],
                        );
                      }),
                    ),
                  ],
                );
              });
            }),

            const SizedBox(height: 24),

            /// SUBMIT
            InkWell(
              onTap: () async {
                print("🆔 VEHICLE ID BEFORE UPDATE => ${vc.vehicleId}");
                await vc.updateForm();
              },
              child: Container(
                padding: const EdgeInsets.all(12),
                width: double.infinity,
                decoration: BoxDecoration(
                  color: AppColors.buttonDanger,
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Center(
                  child: Text(
                    'Submit',
                    style: TextStyle(
                      color: AppColors.textWhite,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),

            Center(
              child: TextButton(
                onPressed: () => AppDialog.showConfirmDialog(
                  title: 'Cancel Request',
                  message:
                  'Are you sure you want to cancel? You will \n lose unsaved data.',
                  onOk: () {
                    Get.back();
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      Get.offAllNamed(AppPages.HOME);
                    });
                  },
                ),
                child: Text(
                  'Cancel',
                  style: TextStyle(color: AppColors.buttonDanger),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _iosOptionTile({
    required String text,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            Text(
              text,
              style: TextStyle(
                fontSize: 16,
                color: selected ? Colors.red : Colors.black,
              ),
            ),
            const Spacer(),
            if (selected) const Icon(Icons.check, color: Colors.red, size: 20),
          ],
        ),
      ),
    );
  }

  Widget label(String text) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 4),
    child: Row(
      children: [
        Text(text),
        const Text(" *", style: TextStyle(color: Colors.red)),
      ],
    ),
  );

  Widget searchableDialogField({
    required BuildContext context,
    required String title,
    required TextEditingController controller,
    required List<String> items,
    required bool enabled,
    required VoidCallback? onTap,
  }) {
    return TextFormField(
      readOnly: true,
      enabled: enabled,
      controller: controller,
      decoration: InputDecoration(
        hintText: title,
        border: const OutlineInputBorder(),
        suffixIcon: enabled
            ? IconButton(
          icon: const Icon(Icons.arrow_drop_down),
          onPressed: onTap,
        )
            : null,
      ),
    );
  }

  void _openFullScreenDialog({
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
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return Scaffold(
              appBar: AppBar(
                title: Text(title),
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => Get.back(),
                ),
              ),
              body: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: TextField(
                      controller: searchCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Search...',
                        prefixIcon: Icon(Icons.search),
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (v) {
                        filteredList.value = items
                            .where(
                              (e) =>
                              e.toLowerCase().contains(v.toLowerCase()),
                        )
                            .toList();
                      },
                    ),
                  ),
                  Expanded(
                    child: Obx(() {
                      if (filteredList.isEmpty) {
                        return const Center(child: Text("No data found"));
                      }
                      return ListView.builder(
                        itemCount: filteredList.length,
                        itemBuilder: (_, index) {
                          final item = filteredList[index];
                          final isSelected = item == tempSelected;
                          return ListTile(
                            trailing: isSelected
                                ? const Icon(Icons.check, color: Colors.red)
                                : null,
                            title: Text(
                              item,
                              style: TextStyle(
                                color:
                                isSelected ? Colors.red : Colors.black,
                                fontWeight: isSelected
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                              ),
                            ),
                            onTap: () {
                              setState(() {
                                tempSelected = item;
                              });
                            },
                          );
                        },
                      );
                    }),
                  ),
                  Container(
                    height: 56,
                    decoration: const BoxDecoration(
                      border: Border(top: BorderSide(color: Colors.grey)),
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
                                    color: Colors.red, fontSize: 16),
                              ),
                            ),
                          ),
                        ),
                        Container(width: 0.5, color: Colors.grey),
                        Expanded(
                          child: InkWell(
                            onTap: () {
                              selectedValue.value = tempSelected;
                              onSelect(tempSelected);
                              Get.back();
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
  }
}