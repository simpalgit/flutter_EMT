import 'package:emtrack/controllers/install_tyre_controller.dart';
import 'package:emtrack/controllers/selected_account_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../utils/local_helper.dart';
import '../utils/reusable_dialog.dart';
import '../l10n/app_localizations.dart'; // ✅ Added localization import

class InstallTyreView extends StatelessWidget {
  InstallTyreView({super.key});

  final controller = Get.find<InstallTyreController>();
  final selectedCtrl = Get.put(SelectedAccountController());

  String _clean(dynamic val) {
    if (val == null) return '';
    final d = double.tryParse(val.toString());
    if (d == null) return val.toString();
    return d == d.truncateToDouble() ? d.toInt().toString() : d.toString();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!; // ✅ Localization Instance added

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        backgroundColor: Colors.black,
        title: Text(
          "${t.install} ${LocaleHelper.tyreName(context)}", // ✅ Localized "Install [Tyre Name]"
          style: const TextStyle(color: Colors.white),
        ),
        leading: const BackButton(color: Colors.white),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Obx(() {
            final m = controller.model.value;
            final tyreData = controller.tyreList.isNotEmpty
                ? controller.tyreList.first
                : null;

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
                      Text(
                        "${t.selectedAccountLocation}:", // ✅ Localized
                        style: const TextStyle(fontSize: 12),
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
                      Text("${t.vehicleId}:"), // ✅ Localized
                      Text(
                        "${controller.vehicleNumber}",
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const Divider(),
                      Text(
                        t.tyreSerialNumber, // ✅ Localized
                        style: const TextStyle(fontSize: 12),
                      ),
                      Text(
                        tyreData?.tireSerialNo ?? m.tireSerialNo ?? '-',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      // if ((tyreData?.manufacturerName ?? '').isNotEmpty) ...[
                      //   const Divider(),
                      //   Text(
                      //     "${t.manufacturer}:", // ✅ Localized
                      //     style: const TextStyle(fontSize: 12),
                      //   ),
                      //   Text(
                      //     tyreData!.manufacturerName!,
                      //     style: const TextStyle(fontWeight: FontWeight.bold),
                      //   ),
                      // ],
                      // if ((tyreData?.sizeName ?? '').isNotEmpty) ...[
                      //   const Divider(),
                      //   Text("${t.tyreSize}:", style: const TextStyle(fontSize: 12)), // ✅ Localized
                      //   Text(
                      //     tyreData!.sizeName!,
                      //     style: const TextStyle(fontWeight: FontWeight.bold),
                      //   ),
                      // ],
                      // if ((tyreData?.typeName ?? '').isNotEmpty) ...[
                      //   const Divider(),
                      //   Text("${t.tyreType}:", style: const TextStyle(fontSize: 12)), // ✅ Localized
                      //   Text(
                      //     tyreData!.typeName!,
                      //     style: const TextStyle(fontWeight: FontWeight.bold),
                      //   ),
                      // ],
                      const Divider(),
                      Text(
                        "${t.wheelPosition}:", // ✅ Localized
                        style: const TextStyle(fontSize: 12),
                      ),
                      Text(
                        "${m.wheelPosition}",
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const Divider(),
                      Text(
                        "${t.lastInspection}:", // ✅ Localized
                        style: const TextStyle(fontSize: 12),
                      ),
                      Obx(
                            () => Text(
                          controller.lastInspectionDateStr.value,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // 🔹 Outside Tread Depth — ✅ _clean() use kiya
                // Outside Tread Depth
                _counter32(
                  title: "${t.outside} ${t.treadDepth}", // ✅ Localized
                  value:
                  "${_clean(m.outsideTread)} ${controller.measurementUnit.value == "Imperial" ? "/32" : "mm"}",
                  onMinus: controller.decOutside,
                  onPlus: controller.incOutside,
                ),

                const SizedBox(height: 16),

                // 🔹 Middle Tread Depth — NEW
                _counter32(
                  title: "Middle ${t.treadDepth}",
                  value:
                  "${_clean(m.middleTread)} ${controller.measurementUnit.value == "Imperial" ? "/32" : "mm"}",
                  onMinus: controller.decMiddle,
                  onPlus: controller.incMiddle,
                ),

                const SizedBox(height: 16),

                // Inside Tread Depth
                _counter32(
                  title: "${t.inside} ${t.treadDepth}", // ✅ Localized
                  value:
                  "${_clean(m.insideTread)} ${controller.measurementUnit.value == "Imperial" ? "/32" : "mm"}",
                  onMinus: controller.decInside,
                  onPlus: controller.incInside,
                ),

                const SizedBox(height: 16),

                // 🔹 Average Tread (Readonly) — ✅ _clean() use kiya
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t.averageTread), // ✅ Localized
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
                        _clean(m.currentTreadDepth),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 11),

                // 🔹 Air Pressure counter call update
                _counter(
                  t.airPressure, // ✅ Localized
                  "${t.airPressure} (${controller.pressureUnit.value}):",
                  controller.decAir,
                  controller.incAir,
                  controller.airPressureController,
                  controller.onAirPressureChanged,
                ),

                const SizedBox(height: 16),

                searchDropdownDialog(
                  hintText: t.wearCondition, // ✅ Localized
                  controller: controller.wearConditionsId,
                  nameList: controller.wearConditionsList,
                  idList: controller.wearConditionsIdList,
                  selectedId: controller.selectedWearConditionsId,
                  context: context,
                  t: t,
                ),
                searchDropdownDialog(
                  hintText: t.casingCondition, // ✅ Localized
                  controller: controller.casingConditionsId,
                  nameList: controller.casingConditionList,
                  idList: controller.casingConditionIdList,
                  selectedId: controller.selectedCasingConditionId,
                  context: context,
                  t: t, // ✅ Pass localization instance
                ),

                const SizedBox(height: 12),

                _textBox(
                  t.listOfPreviousComments, // ✅ Localized
                  controller.previousCommentController,
                  enabled: false,
                ),

                const SizedBox(height: 12),

                Row(
                  children: [
                    RadioTheme(
                      data: RadioThemeData(
                        fillColor: WidgetStateProperty.resolveWith<Color>((states) {
                          if (states.contains(WidgetState.selected)) {
                            return Colors.red; // Selected (Inner)
                          }
                          return Colors.black; // Unselected (Outer)
                        }),
                      ),
                      child: RadioGroup<bool>(
                        groupValue: true,
                        onChanged: (value) {},
                        child: const Radio<bool>(value: true),
                      ),
                    ),
                    Text(t.stillRelevant),
                  ],
                ),

                const SizedBox(height: 12),

                _textBox(
                  t.commentsLabel, // ✅ Localized
                  controller.commentsController,
                  onChanged: (v) =>
                      controller.model.update((m) => m!.comments = v),
                ),

                const SizedBox(height: 16),
                const SizedBox(height: 12),
                const SizedBox(height: 25),

                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: MediaQuery.of(context).size.width - 32,
                        height: 54,
                        child: Obx(
                              () => ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red,
                              disabledBackgroundColor: Colors.red.withValues(alpha:
                                0.6,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: controller.isSubmitting.value
                                ? null
                                : controller.submit,
                            child: controller.isSubmitting.value
                                ? const SizedBox(
                              height: 24,
                              width: 24,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 3,
                              ),
                            )
                                : Text(
                              t.install, // ✅ Localized
                              style: const TextStyle(color: Colors.white),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextButton(
                        onPressed: () {
                          DialogHelper.showConfirm(
                            title: t.cancelRequestTitle, // ✅ Localized
                            message: t.cancelRequestMessage, // ✅ Localized
                            onConfirm: () {
                              Get.back(closeOverlays: true);
                              Future.delayed(const Duration(milliseconds: 200), () => Get.back());
                            },
                          );
                        },
                        child: Text(
                          t.cancel, // ✅ Localized
                          style: const TextStyle(color: Colors.red),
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

  Widget searchDropdownDialog({
    required String hintText,
    required TextEditingController controller,
    required List<String> nameList,
    required List<int> idList,
    required RxInt selectedId,
    required BuildContext context,
    required AppLocalizations t, // ✅ Parameter for localized strings
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        controller: controller,
        readOnly: true,
        decoration: InputDecoration(
          hintText: hintText,
          prefixIcon: const Icon(Icons.search),

          // Normal Border jab khali ho
          border: const OutlineInputBorder(),

          // Jab value select ho jaye toh border red dikhane ke liye
          enabledBorder: OutlineInputBorder(
            borderSide: BorderSide(
              color: controller.text.isNotEmpty
                  ? Colors.red
                  : Colors.grey.shade400,
              width: controller.text.isNotEmpty ? 1.5 : 1,
            ),
          ),

          // Jab click karein ya focus ho
          focusedBorder: const OutlineInputBorder(
            borderSide: BorderSide(color: Colors.red, width: 2),
          ),

          // Error states (Safety ke liye)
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
            builder: (_) {
              List<String> filteredList = List.from(nameList);
              TextEditingController searchController = TextEditingController();

              String? tempSelectedName = controller.text.isEmpty
                  ? null
                  : controller.text;

              int? tempSelectedId = selectedId.value == 0
                  ? null
                  : selectedId.value;

              return StatefulBuilder(
                builder: (context, setState) {
                  return Scaffold(
                    appBar: AppBar(
                      title: Text("${t.selectPrefix} $hintText"), // ✅ Localized "Select [Hint]"
                      automaticallyImplyLeading: false,
                    ),
                    body: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: TextField(
                            controller: searchController,
                            decoration: InputDecoration(
                              hintText: "${t.searchHint}...", // ✅ Localized
                              prefixIcon: const Icon(Icons.search),
                              border: const OutlineInputBorder(),
                            ),
                            onChanged: (value) {
                              setState(() {
                                filteredList = nameList
                                    .where(
                                      (item) => item.toLowerCase().contains(
                                    value.toLowerCase(),
                                  ),
                                )
                                    .toList();
                              });
                            },
                          ),
                        ),
                        Expanded(
                          child: filteredList.isEmpty
                              ? Center(child: Text(t.noDataAvailable)) // ✅ Localized
                              : ListView.builder(
                            itemCount: filteredList.length,
                            itemBuilder: (context, index) {
                              final item = filteredList[index];
                              final originalIndex = nameList.indexOf(
                                item,
                              );
                              final isSelected = tempSelectedName == item;

                              return ListTile(
                                title: Text(
                                  item,
                                  style: TextStyle(
                                    fontSize: 16,
                                    color: isSelected
                                        ? Colors.red
                                        : Colors.black,
                                    fontWeight: isSelected
                                        ? FontWeight.w600
                                        : FontWeight.normal,
                                  ),
                                ),
                                trailing: isSelected
                                    ? const Icon(
                                  Icons.check,
                                  color: Colors.red,
                                )
                                    : null,
                                onTap: () {
                                  setState(() {
                                    tempSelectedName = item;
                                    tempSelectedId =
                                    idList[originalIndex];
                                  });
                                },
                              );
                            },
                          ),
                        ),
                        Container(
                          height: 60,
                          decoration: const BoxDecoration(
                            border: Border(top: BorderSide(color: Colors.grey)),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: InkWell(
                                  onTap: () => Navigator.pop(context),
                                  child: Center(
                                    child: Text(
                                      t.cancel, // ✅ Localized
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
                                    if (tempSelectedName != null &&
                                        tempSelectedId != null) {
                                      controller.text = tempSelectedName!;
                                      selectedId.value = tempSelectedId!;
                                    }
                                    Navigator.pop(context);
                                  },
                                  child: Center(
                                    child: Text(
                                      t.okBtn, // ✅ Localized
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Colors.red,
                                        fontSize: 16,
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
      ),
    );
  }

  Widget _counter(
      String title,
      String label,
      VoidCallback minus,
      VoidCallback plus,
      TextEditingController textCtrl,
      Function(String) onChanged,
      ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label),
        const SizedBox(height: 6),
        Row(
          children: [
            _redBtn("-", minus),
            Expanded(
              child: Container(
                height: 44,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey),
                ),
                child: Obx(
                      () => Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // ✅ Pehle value, phir unit
                      IntrinsicWidth(
                        child: TextField(
                          controller: textCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          textAlign: TextAlign.center,
                          onChanged: onChanged,
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.zero,
                            isDense: true,
                          ),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      // ✅ Unit baad mein
                      Text(
                        ' ${controller.pressureUnit.value}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                ),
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
                // ✅ "0 mm" ki jagah "0 mm" dikhao — value as-is
                child: Text(
                  value,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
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
      TextEditingController controller, {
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
          controller: controller,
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
}