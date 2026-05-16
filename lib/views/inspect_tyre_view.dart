import 'dart:io';
import 'package:emtrack/controllers/inspect_tyre_controller.dart';
import 'package:emtrack/controllers/selected_account_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import '../inspection/vehicle_inspe_controller.dart';
import '../l10n/app_localizations.dart';
import '../utils/local_helper.dart';
import '../utils/reusable_dialog.dart';

class InspectTyreView extends StatelessWidget {
  InspectTyreView({super.key});

  final controller = Get.put(InspectTyreController());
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
    return d
        .toString()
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
    final t = AppLocalizations.of(context)!; // ✅ Added localization instance

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        backgroundColor: Colors.black,
        title: Text(
          "${t.inspect} ${LocaleHelper.tyreName(context)}", // ✅ Localized
          style: const TextStyle(color: Colors.white),
        ),
        leading: const BackButton(color: Colors.white),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Obx(() {
            final m = controller.model.value;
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
                      Text(
                        t.selectedParentAccountLocation, // ✅ Localized
                        style: const TextStyle(fontSize: 12),
                      ),
                      const SizedBox(height: 4),
                      Obx(
                            () => Text(
                          "${selectedCtrl.parentAccountName.value} - ${selectedCtrl.locationName.value}",
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      const Divider(),
                      // Yeh line same rehti hai — method internally fix ho gaya
                      Text(
                        "${t.vehicleId}:",
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ), // ✅ Localized
                      Text(_getVehicleId()),
                      const Divider(),
                      Text(
                        t.tyreSerialNumber, // ✅ Localized
                        style: const TextStyle(fontSize: 12),
                      ),
                      Text(
                        tire.tireSerialNo ?? '-',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const Divider(),
                      Text(
                        t.wheelPosition, // ✅ Localized
                        style: const TextStyle(fontSize: 12),
                      ),
                      Text(
                        tire.wheelPosition ?? '-',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const Divider(),
                      Text(
                        t.lastInspection, // ✅ Localized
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

                _counter32(
                  title: "${t.outside} ${t.treadDepth}:", // ✅ Localized
                  value:
                  "${_clean(m.outsideTread)} ${controller.measurementUnit.value == "Imperial" ? "/32" : "mm"}",
                  onMinus: controller.decOutside,
                  onPlus: controller.incOutside,
                ),
                // const SizedBox(height: 16),
                //
                // // 🔹 Middle Tread Depth — NEW
                // _counter32(
                //   title: "Middle ${t.treadDepth}:",
                //   value:
                //   "${_clean(m.middleTread)} ${controller.measurementUnit.value == "Imperial" ? "/32" : "mm"}",
                //   onMinus: controller.decMiddle,
                //   onPlus: controller.incMiddle,
                // ),
                const SizedBox(height: 16),

                _counter32(
                  title: "${t.inside} ${t.treadDepth}:", // ✅ Localized
                  value:
                  "${_clean(m.insideTread)}  ${controller.measurementUnit.value == "Imperial" ? "/32" : "mm"}",
                  onMinus: controller.decInside,
                  onPlus: controller.incInside,
                ),
                const SizedBox(height: 16),

                // ─── Average Tread (readonly) ──────────────────────────────
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("${t.averageTread}:"), // ✅ Localized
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
                Text("${t.airPressureType}:"), // ✅ Localized
                const SizedBox(height: 8),
                Obx(
                      () => Row(
                    children: [
                      Text(
                        t.cold, // ✅ Localized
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
                        t.hot, // ✅ Localized
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: controller.isHotPressure.value
                              ? Colors.black
                              : Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // ─── AIR PRESSURE ──────────────────────────────────────────
                Obx(
                      () => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,

                    children: [
                      Text(
                        "${t.airPressure}:", // ✅ Localized
                        style: const TextStyle(
                          fontWeight: FontWeight.w400,
                          color: Colors.black,
                        ),
                      ),
                      const SizedBox(height: 6),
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
                                      controller:
                                      controller.airPressureController,
                                      keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                      inputFormatters: [
                                        FilteringTextInputFormatter.allow(
                                          RegExp(r'^\d*\.?\d*'),
                                        ),
                                      ],
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w500,
                                      ),
                                      decoration: const InputDecoration(
                                        border: InputBorder.none,
                                        contentPadding: EdgeInsets.zero,
                                        isDense: true,
                                      ),
                                      onChanged:
                                      controller.onAirPressureChanged,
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
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                searchDropdownDialog(
                  hintText: t.wearCondition, // ✅ Localized
                  controller: controller.wearConditionsId,
                  list: controller.wearConditionsList,
                  context: context,
                  selectedId: controller.selectedWearConditionsId,
                  idList: controller.wearConditionsIdList.toList(),
                  t: t, // Pass t
                ),

                searchDropdownDialog(
                  hintText: t.casingCondition, // ✅ Localized
                  controller: controller.casingConditionsId,
                  list: controller.casingConditionList,
                  context: context,
                  selectedId: controller.selectedCasingConditionId,
                  idList: controller.casingConditionIdList.toList(),
                  t: t, // Pass t
                ),

                const SizedBox(height: 12),

                // Previous comments (readonly):
                _textBox(
                  t.listOfPreviousComments,
                  controller.previousCommentsCtrl, // ✅
                  enabled: false,
                ),

                const SizedBox(height: 12),

                Row(
                  children: [
                    const Radio(value: true, groupValue: true, onChanged: null),
                    Text(t.stillRelevant), // ✅ Localized
                  ],
                ),
                const SizedBox(height: 12),

                // Editable comments:
                _textBox(
                  t.commentsLabel,
                  controller.commentCtrl, // ✅
                  onChanged: (v) =>
                      controller.model.update((m) => m!.comments = v),
                ),

                const SizedBox(height: 16),

                // ─── UPLOAD BUTTON ─────────────────────────────────────────
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(t.uploadImages), // ✅ Localized
                      OutlinedButton.icon(
                        onPressed: () => _showImageSourceDialog(
                          context,
                          controller,
                          t,
                        ), // Pass t
                        icon: const Icon(Icons.camera_alt, color: Colors.red),
                        label: Text(t.upload), // ✅ Localized
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // ─── LOCAL IMAGES ──────────────────────────────────────────
                Obx(() {
                  if (controller.localImages.isEmpty) return const SizedBox();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.images, // ✅ Localized
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.grey,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 250,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          itemCount: controller.localImages.length,
                          itemBuilder: (_, i) => Padding(
                            padding: const EdgeInsets.only(
                              right: 10,
                              top:
                              12, // ✅ Upar se space — delete button kat na jaye
                              left: 4, // ✅ Left se thoda space
                            ),
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                // ─── IMAGE CONTAINER ───────────────────────────────────
                                Container(
                                  padding: const EdgeInsets.all(5),
                                  decoration: BoxDecoration(
                                    border: Border.all(
                                      color: Colors.red,
                                      width: 2,
                                    ),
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
                                      DialogHelper.showConfirm(
                                        title: t.confirmRemove, // ✅ Localized
                                        message: t
                                            .areYouSureRemoveImage, // ✅ Localized
                                        confirmText:
                                        t.yes, // Assuming these exist
                                        cancelText: t.no,
                                        onConfirm: () {
                                          controller.removeLocalImage(i);
                                        },
                                      );
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.all(6),
                                      decoration: const BoxDecoration(
                                        color: Colors.red,
                                        shape: BoxShape.circle,
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black26,
                                            blurRadius: 4,
                                          ),
                                        ],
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
                          ),
                        ),
                      ),
                    ],
                  );
                }),

                const SizedBox(height: 12),

                // ─── REMOVE TYRE ───────────────────────────────────────────
                _actionCard(t.removeTire, t.remove, Icons.delete, () {
                  // ✅ Localized
                  Get.toNamed(
                    '/remove-tyre',
                    arguments: {
                      "vehicleId": tire.vehicleId,
                      "vehicleNo": _getVehicleId(),
                      "tireId": tire.tireId,
                      "wheelPosition": tire.wheelPosition ?? "",
                      "tireSerialNo": tire.tireSerialNo ?? "",
                      "currentHours": tire.currentHours ?? 0.0,
                      "currentMiles": tire.currentMiles ?? 0.0,
                      "outsideTread": tire.outsideTread ?? 0.0,
                      "insideTread": tire.insideTread ?? 0.0,
                      "currentTreadDepth": tire.currentTreadDepth ?? 0.0,
                      "currentPressure": tire.currentPressure ?? 0.0,
                      "originalTread": tire.originalTread ?? 0.0,
                      "removeAt": tire.removeAt ?? 0.0,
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
                        child: Obx(
                              () => ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red,
                              disabledBackgroundColor: Colors.red,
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
                              t.submit, // ✅ Localized
                              style: const TextStyle(color: Colors.white),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextButton(
                        onPressed: () {
                          DialogHelper.showConfirm(
                            title: t.cancelRequestTitle,
                            message: t.cancelRequestMessage,
                            onConfirm: () {
                              // 1. Dialog ko band karega
                              Get.back();

                              // 2. Turant Current Screen (UpdateVehicleView) ko band karke
                              // Previous Screen par le jayega
                              Get.back();
                            },
                          );
                        },
                        child: Text(
                          t.cancel,
                          style: const TextStyle(color: Colors.red),
                        ),
                      ),                    ],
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

  Widget _redBtn(String t, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Container(
        width: 56,
        height: 48,
        color: Colors.red,
        alignment: Alignment.center,
        child: Text(
          t,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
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
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Text(
                  value,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
            _redBtn("+", onPlus),
          ],
        ),
      ],
    );
  }

  Widget _textBox(
      String label,
      TextEditingController ctrl, {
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
          controller: ctrl,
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
    required AppLocalizations t, // ✅ Added t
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
                  String? selectedValue = controller.text.isEmpty
                      ? null
                      : controller.text;

                  return StatefulBuilder(
                    builder: (context, setState) {
                      return Scaffold(
                        appBar: AppBar(
                          leading: IconButton(
                            icon: const Icon(Icons.arrow_back),
                            onPressed: () => Navigator.pop(context),
                          ),
                          title: Text(
                            "${t.selectPrefix}$hintText",
                          ), // ✅ Localized
                          elevation: 1,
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
                                  focusedBorder: const OutlineInputBorder(
                                    borderSide: BorderSide(
                                      color: Colors.red,
                                      width: 2,
                                    ),
                                  ),
                                ),
                                onChanged: (value) {
                                  setState(() {
                                    filteredList = value.isEmpty
                                        ? List.from(list)
                                        : list
                                        .where(
                                          (item) =>
                                          item.toLowerCase().contains(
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
                                  ? Center(
                                child: Text(t.noDataAvailable),
                              ) // ✅ Localized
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
                                        ? const Icon(
                                      Icons.check,
                                      color: Colors.red,
                                    )
                                        : null,
                                    onTap: () => setState(
                                          () => selectedValue = item,
                                    ),
                                  );
                                },
                              ),
                            ),
                            Container(
                              height: 56,
                              decoration: const BoxDecoration(
                                border: Border(
                                  top: BorderSide(color: Colors.grey),
                                ),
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
                                        if (selectedValue != null) {
                                          final index = list.indexOf(
                                            selectedValue!,
                                          );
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

  void _showImageSourceDialog(
      BuildContext context,
      InspectTyreController c,
      AppLocalizations t,
      ) {
    // ✅ Get.bottomSheet use kar rahe hain consistent look ke liye
    Get.bottomSheet(
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      Container(
        padding: const EdgeInsets.all(16),
        child: Wrap(
          children: [
            ListTile(
              // ✅ Text ko center kiya gaya hai niche wale design ki tarah
              title: Center(
                child: Text(
                  t.takePhoto,
                  style: const TextStyle(color: Colors.black),
                ),
              ),
              onTap: () {
                Get.back(); // Navigator.pop ki jagah Get.back()
                c.pickImage(ImageSource.camera);
              },
            ),
            ListTile(
              title: Center(
                child: Text(
                  t.chooseFromGallery,
                  style: const TextStyle(color: Colors.black),
                ),
              ),
              onTap: () {
                Get.back();
                c.pickImage(ImageSource.gallery);
              },
            ),
            ListTile(
              title: Center(
                child: Text(
                  t.cancel,
                  style: const TextStyle(color: Colors.black),
                ),
              ),
              onTap: () => Get.back(),
            ),
          ],
        ),
      ),
    );
  }}
