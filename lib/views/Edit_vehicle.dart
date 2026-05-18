import 'package:emtrack/color/app_color.dart';
import 'package:emtrack/controllers/selected_account_controller.dart';
import 'package:emtrack/controllers/update_vehicle_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../l10n/app_localizations.dart';
import '../routes/app_pages.dart';
import '../utils/app_dialog.dart';
import '../widgets/vehicle_daigram.dart';

class UpdateVehicleView extends StatelessWidget {
  final vc = Get.put(UpdateVehicleController());
  final selectedCtrl = Get.put(SelectedAccountController());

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
    final t = AppLocalizations.of(context)!; // ✅ Added localization instance

    return Scaffold(
      appBar: AppBar(
        title: Text(
          t.editVehicle, // ✅ Localized
          style: TextStyle(color: AppColors.textWhite, fontSize: 18),
        ),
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
            Text(t.selectedParentAccountLocation), // ✅ Localized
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

            // ── Vehicle ID ──────────────────────────────────────────────────
            _label(t.vehicleId), // ✅ Localized
            Obx(
              () => TextField(
                controller: vc.vehicleNumberCtrl,
                cursorColor: Colors.red,
                decoration: _dec(
                  hint: '${t.enterPrefix}${t.vehicleNumber}', // ✅ Localized
                  errorText: vc.vehicleNumberError.value,
                  hasError: vc.vehicleNumberError.value.isNotEmpty,
                ),
                onChanged: (v) {
                  vc.vehicleNumber.value = v;
                  vc.clearVehicleNumberError();
                },
              ),
            ),

            const SizedBox(height: 12),

            // ── Tracking Method ─────────────────────────────────────────────
            _label(t.trackingMethod), // ✅ Localized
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
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: ListTile(
                      // Helper to translate internal strings "Hours", "Distance", "Both"
                      title: Text(
                        _getTrackingMethodLabel(t, vc.trackingMethodText.value),
                      ),
                      trailing: const Icon(
                        Icons.arrow_drop_down,
                        color: Colors.red,
                      ),
                      onTap: () => _showTrackingDialog(t), // ✅ Passed t
                    ),
                  ),
                  if (vc.trackingMethodError.value.isNotEmpty)
                    _errText(vc.trackingMethodError.value),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // ── Current Hours  (Hours / Both) ───────────────────────────────
            Obx(() {
              final method = vc.trackingMethodText.value;
              if (method != 'Hours' && method != 'Both')
                return const SizedBox.shrink();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label(t.currentHours), // ✅ Localized
                  TextField(
                    controller: vc.currentHoursCtrl,
                    cursorColor: Colors.red,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: _dec(
                      hint: '0',
                      errorText: vc.currentHoursError.value,
                      hasError: vc.currentHoursError.value.isNotEmpty,
                      suffixIcon: GestureDetector(
                        onTap: () {
                          vc.currentHoursCtrl.clear();
                          vc.currentHours.value = "";
                          vc.currentHoursError.value =
                              t.requiredField; // ✅ Localized
                        },
                        child: const Padding(
                          padding: EdgeInsets.only(right: 8),
                          child: Icon(
                            Icons.close,
                            color: Colors.black,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                    onChanged: (v) {
                      vc.currentHours.value = v;
                      vc.currentHoursError.value = v.trim().isEmpty
                          ? t.requiredField
                          : "";
                    },
                  ),
                  const SizedBox(height: 12),
                ],
              );
            }),

            // ── Current KM  (Distance / Both) ──────────────────────────────
            Obx(() {
              final method = vc.trackingMethodText.value;
              if (method != 'Distance' && method != 'Both')
                return const SizedBox.shrink();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label(
                    "${t.currentDistance} ${vc.kmMilesLabel.value}",
                  ), // ✅ Localized
                  TextField(
                    controller: vc.currentKmCtrl,
                    cursorColor: Colors.red,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: _dec(
                      hint: '0',
                      errorText: vc.currentKmError.value,
                      hasError: vc.currentKmError.value.isNotEmpty,
                      suffixIcon: GestureDetector(
                        onTap: () {
                          vc.currentKmCtrl.clear();
                          vc.currentKm.value = "";
                          vc.currentKmError.value =
                              t.requiredField; // ✅ Localized
                        },
                        child: const Padding(
                          padding: EdgeInsets.only(right: 8),
                          child: Icon(
                            Icons.close,
                            color: Colors.black,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                    onChanged: (v) {
                      vc.currentKm.value = v;
                      vc.currentKmError.value = v.trim().isEmpty
                          ? t.requiredField
                          : "";
                    },
                  ),
                  const SizedBox(height: 12),
                ],
              );
            }),

            // ── Manufacturer ────────────────────────────────────────────────
            _label(t.manufacturer), // ✅ Localized
            Obx(
              () => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _searchField(
                    context: context,
                    hint: '${t.selectPrefix}${t.manufacturer}', // ✅ Localized
                    controller: vc.manufacturerCtrl,
                    enabled: true,
                    hasError: vc.manufacturerError.value.isNotEmpty,
                    onTap: () => _openDialog(
                      context: context,
                      title: '${t.selectPrefix}${t.manufacturer}',
                      selectedValue: vc.manufacturer, // ✅ Use vc.manufacturer
                      items: vc.manufacturerList,
                      onSelect: (item) {
                        vc.selectManufacturer(item);
                        vc.manufacturerCtrl.text = item.toUpperCase();
                        vc.clearManufacturerError();
                      },
                      t: t, // Pass t to dialog
                    ),
                  ),
                  if (vc.manufacturerError.value.isNotEmpty)
                    _errText(vc.manufacturerError.value),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // ── Type ────────────────────────────────────────────────────────
            _label(t.vehicleType), // ✅ Localized
            Obx(
              () => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _searchField(
                    context: context,
                    hint: '${t.selectPrefix}${t.vehicleType}', // ✅ Localized
                    controller: vc.typeCtrl,
                    enabled: vc.manufacturerId.value != 0,
                    hasError: vc.typeError.value.isNotEmpty,
                    onTap: vc.manufacturerId.value != 0
                        ? () => _openDialog(
                            context: context,
                            title: '${t.selectPrefix}${t.vehicleType}',
                            selectedValue: vc.type, // ✅ Use vc.type
                            items: vc.typeList,
                            onSelect: (item) {
                              vc.selectType(item);
                              vc.clearTypeError();
                            },
                            t: t,
                          )
                        : null,
                  ),
                  if (vc.typeError.value.isNotEmpty)
                    _errText(vc.typeError.value),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // ── Model
            _label(t.model), // ✅ Localized
            Obx(
              () => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _searchField(
                    context: context,
                    hint: '${t.selectPrefix}${t.model}', // ✅ Localized
                    controller: vc.modelCtrl,
                    enabled: true,
                    hasError: vc.modelError.value.isNotEmpty,
                    onTap: () => _openDialog(
                      context: context,
                      title: '${t.selectPrefix}${t.model}',
                      selectedValue: vc.model, // ✅ Use vc.model
                      items: vc.modelList,
                      onSelect: (item) {
                        vc.selectModel(item);
                        vc.clearModelError();
                      },
                      t: t,
                    ),
                  ),
                  if (vc.modelError.value.isNotEmpty)
                    _errText(vc.modelError.value),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // ── Tyre Size ───────────────────────────────────────────────────
            _label(t.tyreSize), // ✅ Localized
            Obx(
              () => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _searchField(
                    context: context,
                    hint: '${t.selectPrefix}${t.tyreSize}', // ✅ Localized
                    controller: vc.tyreSizeCtrl,
                    enabled: true,
                    hasError: vc.tyreSizeError.value.isNotEmpty,
                    onTap: () => _openDialog(
                      context: context,
                      title: '${t.selectPrefix}${t.tyreSize}',
                      selectedValue: vc.tyreSize, // ✅ Use vc.tyreSize
                      items: vc.tyreSizeList,
                      onSelect: (item) {
                        vc.selectTyreSize(item);
                        vc.clearTyreSizeError();
                      },
                      t: t,
                    ),
                  ),
                  if (vc.tyreSizeError.value.isNotEmpty)
                    _errText(vc.tyreSizeError.value),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // ── Removal Tread ───────────────────────────────────────────────
            _label(t.removalTread), // ✅ Localized
            Obx(
              () => TextField(
                controller: vc.removalTreadCtrl,
                cursorColor: Colors.red,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: _dec(
                  hint: t.removalTread,
                  errorText: vc.removalTreadError.value,
                  hasError: vc.removalTreadError.value.isNotEmpty,
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(right: 8),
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
                          vc.removalTreadError.value =
                              t.requiredField; // ✅ Localized
                        },
                        child: const Padding(
                          padding: EdgeInsets.only(right: 8),
                          child: Icon(
                            Icons.close,
                            size: 18,
                            color: Colors.black,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                onChanged: (v) {
                  vc.removalTread.value = v;
                  vc.removalTreadError.value = v.trim().isEmpty
                      ? t.requiredField
                      : "";
                },
              ),
            ),

            const SizedBox(height: 12),

            // ── Comments ────────────────────────────────────────────────────
            _label(t.vehicleComments), // ✅ Localized
            TextField(
              controller: vc.commentsCtrl,
              cursorColor: Colors.red,
              decoration: _dec(hint: t.commentsHint), // ✅ Localized hint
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
                  Text(
                    t.vehicleDiagram, // ✅ Localized
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 20),
                  IgnorePointer(
                    child: Obx(() {
                      return VehicleDiagram(
                        key: ValueKey(
                          'diagram_${vc.axleConfigValue}_${vc.vehicleId.value}',
                        ),
                        tires: vc.installedTires,
                        vehicleId: vc.vehicleId.value,
                        vehicleNumber: vc.vehicleNumber.value,
                        axleConfig: vc.axleConfigValue,
                      );
                    }),
                  ),                  const SizedBox(height: 8),

                  Obx(
                    () => Column(
                      children: List.generate(vc.axlePressures.length, (index) {
                        return _pressureRow(
                          context,
                          "${t.axleLabel} ${index + 1}",
                          index,
                          t,
                        ); // ✅ Localized
                      }),
                    ),
                  ),
                ],
              );
            }),

            const SizedBox(height: 24),

            // ── Submit ──────────────────────────────────────────────────────
            Obx(
              () => InkWell(
                onTap: vc.isSubmitting.value
                    ? null
                    : () async => await vc.updateForm(t), // ✅ Pass t
                child: Container(
                  padding: const EdgeInsets.all(12),
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.red,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Center(
                    child: vc.isSubmitting.value
                        ? const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              ),
                              SizedBox(width: 10),
                            ],
                          )
                        : Text(
                            t.submit, // ✅ Localized
                            style: TextStyle(
                              color: AppColors.textWhite,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
              ),
            ),
            // ── Cancel ──────────────────────────────────────────────────────
            Center(
              child: TextButton(
                onPressed: () => AppDialog.showConfirmDialog(
                  title: t.cancelRequestTitle, // ✅ Localized
                  message: t.cancelRequestMessage, // ✅ Localized
                  okText: t.cancelRequestYes, // ✅ Localized
                  onOk: () {
                    Get.back();
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      Get.offAllNamed(AppPages.HOME);
                    });
                  },
                ),
                child: Text(
                  t.cancel, // ✅ Localized
                  style: TextStyle(color: AppColors.buttonDanger),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ✅ Localized tracking method helper
  String _getTrackingMethodLabel(AppLocalizations t, String internalValue) {
    if (internalValue == "Hours") return t.trackingMethodHours;
    if (internalValue == "Distance") return t.trackingMethodDistance;
    if (internalValue == "Both") return t.trackingMethodBoth;
    return internalValue;
  }

  Widget _pressureRow(
      BuildContext context,
      String label,
      int index,
      AppLocalizations t,
      ) {
    final ctrl = vc.getPressureController(index);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 14),
        Text(t.recommendedPressureFor(label)),
        const SizedBox(height: 4),
        Container(
          height: 55,
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: Row(
            children: [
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
              Expanded(
                flex: 2,
                child: Center(
                  // ✅ Obx ensures UI reflects the value set in loadVehicleForEdit
                  child: Obx(() {
                    // Link it to a reactive variable
                    final dummy = vc.axlePressures.length;
                    return IntrinsicWidth(
                      child: TextField(
                        controller: ctrl,
                        textAlign: TextAlign.left,
                        keyboardType: TextInputType.number,
                        cursorColor: Colors.red,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.zero,
                          isDense: true,
                          suffix: Text(
                            ' ${vc.pressureUnit.value}',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                        ),
                        onChanged: (v) {
                          final val = int.tryParse(v) ?? 0;
                          vc.setPressure(index, val);
                        },
                      ),
                    );
                  }),
                ),
              ),
              Expanded(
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
  void _showTrackingDialog(AppLocalizations t) {
    Get.defaultDialog(
      title: t.trackingMethodTitle, // ✅ Localized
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
            Obx(
              () => _iosTile(
                text: _getTrackingMethodLabel(t, option), // ✅ Localized
                selected: vc.trackingMethodText.value == option,
                onTap: () => vc.trackingMethodText.value = option,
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
                    child: Center(
                      child: Text(
                        t.cancel, // ✅ Localized
                        style: const TextStyle(color: Colors.red, fontSize: 16),
                      ),
                    ),
                  ),
                ),
                Container(width: 1, color: Colors.grey.shade300),
                Expanded(
                  child: InkWell(
                    onTap: () {
                      vc.clearTrackingMethodError();
                      Get.back();
                    },
                    child: Center(
                      child: Text(
                        t.okBtn, // ✅ Localized
                        style: const TextStyle(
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
  }

  Widget _iosTile({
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

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 4),
    child: Row(
      children: [
        Text(text),
        const Text(" *", style: TextStyle(color: Colors.red)),
      ],
    ),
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
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: AbsorbPointer(
        child: TextFormField(
          readOnly: true,
          enabled: enabled,
          controller: controller,
          decoration: InputDecoration(
            hintText: hint,
            enabledBorder: OutlineInputBorder(
              borderSide: BorderSide(
                color: hasError ? Colors.red : Colors.grey,
              ),
            ),
            focusedBorder: const OutlineInputBorder(
              borderSide: BorderSide(color: Colors.red, width: 2),
            ),
            errorBorder: const OutlineInputBorder(
              borderSide: BorderSide(color: Colors.red),
            ),
            disabledBorder: const OutlineInputBorder(
              borderSide: BorderSide(color: Colors.grey),
            ),
            border: const OutlineInputBorder(),
            suffixIcon: enabled
                ? const Icon(Icons.arrow_drop_down, color: Colors.red)
                : const Icon(Icons.arrow_drop_down, color: Colors.grey),
          ),
        ),
      ),
    );
  }

  void _openDialog({
    required BuildContext context,
    required String title,
    required RxString selectedValue,
    required List<String> items,
    required Function(String) onSelect,
    required AppLocalizations t,
  }) {
    final RxList<String> filteredList = items.obs;
    final TextEditingController searchCtrl = TextEditingController();
    final ScrollController scrollCtrl = ScrollController();

    // ✅ FIX: selectedValue (UPPERCASE) ko list ke actual item se match karo
    // vc.manufacturerCtrl.text ya selectedValue dono UPPERCASE ho sakte hain
    // lekin list mein mixed case hai — isliye case-insensitive match karo
    final String matchedInitial = items.firstWhere(
      (item) => item.toUpperCase() == selectedValue.value.toUpperCase(),
      orElse: () => selectedValue.value,
    );
    final RxString tempSelected = matchedInitial.obs;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => Scaffold(
        appBar: AppBar(
          title: Text(title),
          backgroundColor: AppColors.primary,
          iconTheme: const IconThemeData(color: Colors.white),
          titleTextStyle: const TextStyle(color: Colors.white, fontSize: 18),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.of(dialogContext).pop(),
          ),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                controller: searchCtrl,
                cursorColor: Colors.red,
                decoration: InputDecoration(
                  hintText: '${t.searchHint}...',
                  prefixIcon: const Icon(Icons.search, color: Colors.red),
                  enabledBorder: const OutlineInputBorder(
                    borderSide: BorderSide(color: Colors.grey),
                  ),
                  focusedBorder: const OutlineInputBorder(
                    borderSide: BorderSide(color: Colors.red, width: 2),
                  ),
                  border: const OutlineInputBorder(),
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
                if (filteredList.isEmpty) {
                  return Center(child: Text(t.noDataAvailable));
                }

                // ✅ FIX: filteredList mein bhi case-insensitive match karo scroll ke liye
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  final selectedIndex = filteredList.indexWhere(
                    (item) =>
                        item.toUpperCase() == tempSelected.value.toUpperCase(),
                  );
                  if (selectedIndex != -1 && scrollCtrl.hasClients) {
                    scrollCtrl.jumpTo(selectedIndex * 56.0);
                  }
                });

                return ListView.builder(
                  controller: scrollCtrl,
                  itemCount: filteredList.length,
                  itemBuilder: (_, index) {
                    final item = filteredList[index];
                    return Obx(() {
                      // ✅ FIX: isSelected bhi case-insensitive check karo
                      final isSelected =
                          item.toUpperCase() ==
                          tempSelected.value.toUpperCase();
                      return ListTile(
                        tileColor: isSelected
                            ? Colors.red.withOpacity(0.08)
                            : Colors.transparent,
                        title: Text(
                          item,
                          style: TextStyle(
                            color: isSelected ? Colors.red : Colors.black,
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
            Container(
              height: 56,
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: Colors.grey)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => Navigator.of(dialogContext).pop(),
                      child: Center(
                        child: Text(
                          t.cancel,
                          style: const TextStyle(
                            color: Colors.red,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Container(width: 0.5, color: Colors.grey),
                  Expanded(
                    child: InkWell(
                      onTap: () {
                        if (tempSelected.value.isNotEmpty) {
                          selectedValue.value = tempSelected.value;
                          onSelect(tempSelected.value);
                          Navigator.of(dialogContext).pop();
                        }
                      },
                      child: Center(
                        child: Text(
                          t.okBtn,
                          style: const TextStyle(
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
      ),
    );
  }
}
