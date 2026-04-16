import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'edit_tyre_controller.dart';

class Step1View extends StatefulWidget {
  const Step1View({super.key});

  @override
  State<Step1View> createState() => _Step1ViewState();
}

class _Step1ViewState extends State<Step1View> {
  late final EditTyreController c;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    c = Get.find<EditTyreController>();
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  String _month(int m) => const [
    "Jan", "Feb", "Mar", "Apr", "May", "Jun",
    "Jul", "Aug", "Sep", "Oct", "Nov", "Dec",
  ][m - 1];

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      return Stack(
        children: [
          SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 15),
                const Text(
                  "Identification Details",
                  style: TextStyle(
                    fontSize: 20,
                    color: Colors.red,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),

                // ── Tire Serial Number ──
                Row(
                  children: [
                    const Text("Tire Serial Number "),
                    const Text("*", style: TextStyle(color: Colors.red)),
                  ],
                ),
                _tf(
                  label: "Enter Tire Serial Number",
                  controller: c.tireSerialNo,
                ),

                const Row(children: [Text("Enter Brand Number ")]),
                _tf(label: "Enter Brand No.", controller: c.brandNo),

                Row(
                  children: [
                    const Text("Register Date "),
                    const Text("*", style: TextStyle(color: Colors.red)),
                  ],
                ),
                _tf(
                  label: "Registered Date",
                  controller: c.registeredDate,
                  onTap: () => pickDate(context),
                ),

                const Row(children: [Text("Evaluation Number ")]),
                _tf(
                  label: "Enter Evaluation Number",
                  controller: c.evaluationNo,
                ),

                const Row(children: [Text("Lot Number ")]),
                _tf(label: "Enter Lot Number", controller: c.lotNo),

                const Row(children: [Text("Purchase Order Number")]),
                _tf(
                  label: "Enter Purchase Order Number",
                  controller: c.poNo,
                ),

                Row(
                  children: [
                    const Text("Disposition "),
                    const Text("*", style: TextStyle(color: Colors.red)),
                  ],
                ),
                _tf(
                  label: "Enter Disposition",
                  value: c.dispositionText.value,
                  enabled: false,
                ),

                const Row(
                  children: [
                    Text("Status ", style: TextStyle(fontWeight: FontWeight.bold)),
                  ],
                ),
                _dropdownTFStatus(
                  label: "Tire Status",
                  controller: c.tireStatusId,
                  items: c.statusList,
                  ids: c.statusIdList.toList(),
                ),

                const Row(children: [Text("Tracking Method ")]),

                // ✅ Obx wrap — same as Create pattern
                Obx(() {
                  return _dropdownTFTracking(
                    label: "Tracking Method",
                    currentValue: c.trackingMethodText.value,
                    items: const ["Hours", "Distance", "Both"],
                  );
                }),

                Row(
                  children: [
                    const Text("Current Hours "),
                    const Text("*", style: TextStyle(color: Colors.red)),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: TextFormField(
                    controller: c.currentHours,
                    focusNode: _focusNode,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(
                          RegExp(r'^-?\d*\.?\d{0,1}')),
                    ],
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return "Enter Valid Details";
                      }
                      if (!RegExp(r'^-?\d+(\.\d{1,2})?$').hasMatch(value)) {
                        return "Enter valid number";
                      }
                      return null;
                    },
                    decoration: InputDecoration(
                      border: const OutlineInputBorder(),
                      hintText: "Enter Current Hours",
                      focusedBorder: const OutlineInputBorder(
                        borderSide: BorderSide(color: Colors.grey, width: 2),
                      ),
                      suffixIcon: ValueListenableBuilder<TextEditingValue>(
                        valueListenable: c.currentHours,
                        builder: (context, value, _) {
                          if (value.text.isEmpty) return const SizedBox.shrink();
                          return IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: () {
                              c.currentHours.clear();

                              c.formKey.currentState?.validate();
                              FocusScope.of(context).requestFocus(_focusNode);
                            },
                          );
                        },
                      ),                    ),
                  ),
                ),

                const SizedBox(height: 24),
                _primaryBtn("Next", () => c.nextStep()),
                const SizedBox(height: 12),
                _outlineBtn("Cancel", c.cancelDialog),
                const SizedBox(height: 40),
              ],
            ),
          ),

          if (c.isPageLoading.value)
            Positioned.fill(
              child: Container(
                color: Colors.white.withOpacity(0.5),
                child: const Center(
                  child: CircularProgressIndicator(color: Colors.red),
                ),
              ),
            ),
        ],
      );
    });
  }

  // ── Common TextField Widget ──
  Widget _tf({
    required String label,
    TextEditingController? controller,
    dynamic value,
    bool enabled = true,
    String? Function(String?)? validator,
    VoidCallback? onTap,
  }) {
    final TextEditingController effectiveController =
        controller ?? TextEditingController(text: value?.toString() ?? "");
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        controller: effectiveController,
        enabled: enabled,
        readOnly: onTap != null,
        onTap: onTap,
        validator: validator,
        decoration: InputDecoration(
          border: const OutlineInputBorder(),
          hintText: label,
          focusedBorder: const OutlineInputBorder(
            borderSide: BorderSide(color: Colors.grey, width: 2),
          ),
        ),
      ),
    );
  }

  // ── Tracking Method Dropdown — same as Create ──
  Widget _dropdownTFTracking({
    required String label,
    required String currentValue,
    required List<String> items,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: GestureDetector(
        onTap: () async {
          final res = await _showTrackingDialog(
            label: label,
            items: items,
            currentValue: currentValue,
          );
          if (res != null) {
            c.trackingMethodText.value = res;
            c.selectedTrackingMethod.value = res;
          }
        },
        child: AbsorbPointer(
          child: TextFormField(
            key: ValueKey(currentValue),
            initialValue: currentValue,
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              hintText: label,
              focusedBorder: const OutlineInputBorder(
                borderSide: BorderSide(color: Colors.grey, width: 2),
              ),
              suffixIcon: const Icon(Icons.arrow_drop_down, color: Colors.red),
            ),
          ),
        ),
      ),
    );
  }

  // ── Tracking Dialog — same as Create ──
  Future<String?> _showTrackingDialog({
    required String label,
    required List<String> items,
    required String currentValue,
  }) async {
    String tempSelected = currentValue;

    return await Get.dialog<String>(
      StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            contentPadding: EdgeInsets.zero,
            titlePadding: const EdgeInsets.symmetric(vertical: 20),
            title: Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 20,
                color: Colors.black,
              ),
            ),
            content: SizedBox(
              width: double.maxFinite,
              height: 300,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Divider(height: 1, thickness: 1),
                  Expanded(
                    child: ListView.builder(
                      shrinkWrap: true,
                      physics: const BouncingScrollPhysics(),
                      itemCount: items.length,
                      itemBuilder: (context, index) {
                        final item = items[index];
                        final isSelected = item == tempSelected;

                        return InkWell(
                          onTap: () {
                            setDialogState(() {
                              tempSelected = item;
                            });
                          },
                          child: Container(
                            color: isSelected
                                ? Colors.grey.withOpacity(0.15)
                                : Colors.transparent,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 16,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  item,
                                  style: TextStyle(
                                    fontSize: 16,
                                    color: isSelected
                                        ? Colors.red
                                        : Colors.black87,
                                    fontWeight: isSelected
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                  ),
                                ),
                                if (isSelected)
                                  const Icon(
                                    Icons.check,
                                    color: Colors.red,
                                    size: 20,
                                  ),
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
                      onPressed: () => Get.back(),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      child: const Text(
                        "Cancel",
                        style: TextStyle(
                          color: Colors.red,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  Container(width: 1, height: 50, color: Colors.grey.shade300),
                  Expanded(
                    child: TextButton(
                      onPressed: () => Get.back(result: tempSelected),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      child: const Text(
                        "OK",
                        style: TextStyle(
                          color: Colors.red,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
      barrierDismissible: false,
    );
  }

  // ── Status Dropdown — same pattern as Create ──
  Widget _dropdownTFStatus({
    required String label,
    TextEditingController? controller,
    required List<String> items,
    required List<int> ids,
  }) {
    final TextEditingController ec =
        controller ?? TextEditingController();

    // Initialize from existing selected value
    if (c.selectedstatus.value != 0 && ec.text.isEmpty) {
      final index = ids.indexOf(c.selectedstatus.value);
      if (index != -1) ec.text = items[index];
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: GestureDetector(
        onTap: () async {
          await _showStatusDialog(
            label: label,
            items: items,
            ids: ids,
            selectedId: c.selectedstatus,
            textController: ec,
          );
        },
        child: AbsorbPointer(
          child: TextFormField(
            controller: ec,
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              hintText: label,
              suffixIcon:
              const Icon(Icons.arrow_drop_down, color: Colors.red),
            ),
          ),
        ),
      ),
    );
  }

  // ── Status Dialog — same white clean style as Create ──
  Future<void> _showStatusDialog({
    required String label,
    required List<String> items,
    required List<int> ids,
    required RxInt selectedId,
    required TextEditingController textController,
  }) async {
    int tempSelected = selectedId.value;

    await Get.dialog(
      StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            contentPadding: EdgeInsets.zero,
            titlePadding: const EdgeInsets.symmetric(vertical: 20),
            title: Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 20,
                color: Colors.black,
              ),
            ),
            content: SizedBox(
              width: double.maxFinite,
              height: 300,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Divider(height: 1, thickness: 1),
                  Expanded(
                    child: ListView.builder(
                      shrinkWrap: true,
                      physics: const BouncingScrollPhysics(),
                      itemCount: items.length,
                      itemBuilder: (context, index) {
                        final isSelected = ids[index] == tempSelected;

                        return InkWell(
                          onTap: () => setDialogState(
                                  () => tempSelected = ids[index]),
                          child: Container(
                            color: isSelected
                                ? Colors.grey.withOpacity(0.15)
                                : Colors.transparent,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 16,
                            ),
                            child: Row(
                              mainAxisAlignment:
                              MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  items[index],
                                  style: TextStyle(
                                    fontSize: 16,
                                    color: isSelected
                                        ? Colors.red
                                        : Colors.black87,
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
                      onPressed: () => Get.back(),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      child: const Text(
                        "Cancel",
                        style: TextStyle(
                          color: Colors.red,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  Container(width: 1, height: 50, color: Colors.grey.shade300),
                  Expanded(
                    child: TextButton(
                      onPressed: () {
                        selectedId.value = tempSelected;
                        final idx = ids.indexOf(tempSelected);
                        if (idx != -1) textController.text = items[idx];
                        Get.back();
                      },
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      child: const Text(
                        "OK",
                        style: TextStyle(
                          color: Colors.red,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
      barrierDismissible: false,
    );
  }

  // ── Date Picker — same as Create ──
  Future<void> pickDate(BuildContext context) async {
    DateTime initialDate = DateTime.now();

    if (c.registeredDate.text.isNotEmpty) {
      try {
        var parts = c.registeredDate.text.split('-');
        initialDate = DateTime(
          int.parse(parts[2]),
          int.parse(parts[1]),
          int.parse(parts[0]),
        );
      } catch (e) {
        initialDate = DateTime.now();
      }
    }

    final result = await showCustomDarkDatePicker(context, initialDate);

    if (result != null) {
      if (result.year == 1900) {
        c.registeredDate.clear();
        c.registeredDateApi = null;
      } else {
        c.registeredDate.text =
        "${result.day.toString().padLeft(2, '0')}-"
            "${result.month.toString().padLeft(2, '0')}-"
            "${result.year}";
        c.registeredDateApi = result.toIso8601String();
      }
    }
  }

  Future<DateTime?> showCustomDarkDatePicker(
      BuildContext context, DateTime initialDate) async {
    DateTime selectedDate = initialDate;

    return await showDialog<DateTime>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => Dialog(
          backgroundColor: const Color(0xFF1E1E1E),
          shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // --- HEADER (RED) ---
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: const BoxDecoration(
                  color: Color(0xFFB71C1C),
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(4),
                    topRight: Radius.circular(4),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "${selectedDate.year}",
                      style: const TextStyle(
                          color: Colors.white70, fontSize: 16),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      "${_getDayName(selectedDate.weekday)}, ${selectedDate.day} ${_getMonthName(selectedDate.month)}",
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 30,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),

              // --- CALENDAR (RED ACCENTS) ---
              Theme(
                data: ThemeData.dark().copyWith(
                  colorScheme: const ColorScheme.dark(
                    surface: Color(0xFF1E1E1E),
                    onSurface: Colors.white,
                    primary: Color(0xFFD32F2F),
                  ),
                  dividerColor: Colors.transparent,
                ),
                child: SizedBox(
                  height: 320,
                  child: CalendarDatePicker(
                    initialDate: selectedDate,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                    onDateChanged: (d) =>
                        setState(() => selectedDate = d),
                  ),
                ),
              ),

              // --- ACTION BUTTONS ---
              Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: 10, vertical: 5),
                child: Row(
                  children: [
                    TextButton(
                      onPressed: () =>
                          Navigator.pop(context, DateTime(1900)),
                      child: const Text(
                        "CLEAR",
                        style: TextStyle(
                          color: Color(0xFFEF5350),
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text(
                        "CANCEL",
                        style: TextStyle(
                          color: Color(0xFFEF5350),
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () =>
                          Navigator.pop(context, selectedDate),
                      child: const Text(
                        "SET",
                        style: TextStyle(
                          color: Color(0xFFEF5350),
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _getDayName(int day) =>
      ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"][day - 1];
  String _getMonthName(int month) => [
    "Jan", "Feb", "Mar", "Apr", "May", "Jun",
    "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"
  ][month - 1];

  // ── Buttons ──
  Widget _primaryBtn(String text, VoidCallback onTap) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton(
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.red,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10)),
        ),
        child: Text(
          text,
          style: const TextStyle(
              fontWeight: FontWeight.bold, color: Colors.white),
        ),
      ),
    );
  }

  Widget _outlineBtn(String text, VoidCallback onTap) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10)),
          side: const BorderSide(color: Colors.grey),
        ),
        child: Text(
          text,
          style: const TextStyle(
              color: Colors.red, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}
