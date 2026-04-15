import 'package:emtrack/edit_tyre/edit_tyre_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class Step4View extends StatelessWidget {
  Step4View({super.key});

  final EditTyreController c = Get.find<EditTyreController>();
  final FocusNode _focusNode = FocusNode();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Text("Tire Costs", style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        SizedBox(height: 11),

        /// A
        Row(children: [Text("Purchase Cost (a)")]),
        _tf(
          hintText: "0",
          controller: c.purchaseCost,
          focusNode: _focusNode,
          clearIcon: true,
          onChanged: (_) => c.calculateNetCost(),
        ),

        /// B
        Row(children: [Text("Casing Value (B)")]),
        _tf(
          hintText: "0",
          controller: c.casingValue,
          onChanged: (_) => c.calculateNetCost(),
        ),

        Row(children: [Text("Fill Type")]),

        /// Fill Type → DIALOG
        _dropdownTF(
          hintText: "Fill Type",
          controller: c.fillTypeId,
          onTap: () {
            _fillTypeDialog(
              context: context,
              title: "Select Fill Type",
              list: c.fillTypeList.toList(),
              controller: c.fillTypeId,
              selectedId: c.selectedFillTypeId,
              idList: c.fillTypeIdList.toList(),
            );
          },
        ),

        /// C
        Row(children: [Text("Fill Cost (C)")]),
        _tf(
          hintText: "0",
          controller: c.fillCost,
          onChanged: (_) => c.calculateNetCost(),
        ),

        /// Disabled fields
        Row(children: [Text("Repair Cost")]),
        _tf(
          hintText: "Repair Cost",
          controller: c.repairCost,
          enabled: false,
        ),
        Row(children: [Text("Repairs Cost (D)")]),
        _tf(
          hintText: "Repairs Cost (D)",
          controller: c.repairCost,
          enabled: false,
        ),
        Row(children: [Text("Number of Retreads")]),
        _tf(
          hintText: "Number of Retreads",
          value: c.numberOfRetreadsVal.value,
          enabled: false,
        ),
        Row(children: [Text("Retread Cost (E)")]),
        _tf(
          hintText: "Retread Cost (E)",
          controller: c.retreadCost,
          enabled: false,
        ),

        /// F
        Row(children: [Text("Warranty Adjustment (F)")]),
        _tf(
          hintText: "Warranty Adjustment (F)",
          controller: c.warrantyAdjustment,
          onChanged: (_) => c.calculateNetCost(),
        ),

        /// G
        Row(children: [Text("Cost Adjustment (G)")]),
        _tf(
          hintText: "Cost Adjustment (G)",
          controller: c.costAdjustment,
          onChanged: (_) => c.calculateNetCost(),
        ),

        /// H
        Row(children: [Text("Sold Amount (H)")]),
        _tf(
          hintText: "Sold Amount (H)",
          controller: c.soldAmount,
          onChanged: (_) => c.calculateNetCost(),
        ),

        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text("Net Cost"),
            Text(
              "Net Cost = a - b + c + d + e + f - g - h",
              style: TextStyle(
                color: Colors.grey,
                fontStyle: FontStyle.italic,
                fontSize: 15,
              ),
            ),
          ],
        ),

        /// Net Cost
        _tf(
          hintText: "Net Cost",
          controller: c.netCost,
          enabled: false,
        ),

        const SizedBox(height: 24),

        _primaryBtn("Submit", () async {
          if (c.formKey.currentState!.validate()) {
            await c.updateTyre();
          }
        }),
        const SizedBox(height: 12),
        _outlineBtn("Previous", c.previousStep),
        const SizedBox(height: 12),
        _outlineBtn("Cancel", c.cancelDialog),
      ],
    );
  }

  // ================= COMMON TEXTFIELD — same as Create =================

  Widget _tf({
    String? hintText,
    TextEditingController? controller,
    dynamic value,
    bool enabled = true,
    bool clearIcon = false,
    TextInputType keyboardType = TextInputType.text,
    FocusNode? focusNode,
    String? Function(String?)? validator,
    Function(String value)? onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        controller: controller,
        initialValue: controller == null ? value?.toString() : null,
        enabled: enabled,
        keyboardType: TextInputType.number,
        focusNode: focusNode,
        validator: validator,
        onChanged: onChanged,
        decoration: InputDecoration(
          border: const OutlineInputBorder(),
          focusedBorder: const OutlineInputBorder(
            borderSide: BorderSide(color: Colors.grey, width: 2),
          ),
          hintText: hintText,
          suffixIcon: clearIcon && controller != null
              ? IntrinsicWidth(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Padding(
                  padding:
                  EdgeInsetsGeometry.only(right: 25, left: 10),
                  child: Text(
                    "INR",
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.black,
                    ),
                  ),
                ),
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: controller,
                  builder: (context, value, _) {
                    if (value.text.trim().isEmpty) {
                      return const SizedBox.shrink();
                    }
                    return IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        controller.clear();
                        onChanged?.call('');
                        focusNode?.requestFocus();
                      },
                    );
                  },
                ),
              ],
            ),
          )
              : Padding(
            padding: const EdgeInsets.only(top: 10.0),
            child: Text(
              "INR",
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: enabled == true && clearIcon == false
                    ? Colors.black
                    : Colors.grey,
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ================= DROPDOWN =================

  Widget _dropdownTF({
    required String hintText,
    required TextEditingController controller,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        controller: controller,
        readOnly: true,
        onTap: onTap,
        decoration: InputDecoration(
          border: const OutlineInputBorder(),
          hintText: hintText,
          suffixIcon: const Icon(Icons.arrow_drop_down),
        ),
      ),
    );
  }

  // ================= FILL TYPE DIALOG — same clean white style as Create =================

  void _fillTypeDialog({
    required BuildContext context,
    required String title,
    required List<String> list,
    required TextEditingController controller,
    RxInt? selectedId,
    List<int>? idList,
  }) {
    final uniqueList = list.toSet().toList();
    String? tempSelected =
    controller.text.isEmpty ? null : controller.text;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              contentPadding: EdgeInsets.zero,
              titlePadding: const EdgeInsets.symmetric(vertical: 20),
              title: Text(
                title,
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
                        itemCount: uniqueList.length,
                        itemBuilder: (context, index) {
                          final item = uniqueList[index];
                          final isSelected = tempSelected == item;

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
                                mainAxisAlignment:
                                MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    item,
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
                    // CANCEL
                    Expanded(
                      child: TextButton(
                        onPressed: () => Navigator.pop(context),
                        style: TextButton.styleFrom(
                          padding:
                          const EdgeInsets.symmetric(vertical: 16),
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
                    Container(
                        width: 1,
                        height: 50,
                        color: Colors.grey.shade300),
                    // OK
                    Expanded(
                      child: TextButton(
                        onPressed: () {
                          if (tempSelected != null) {
                            controller.text = tempSelected!;

                            // Update selectedId for backend
                            if (selectedId != null && idList != null) {
                              final idxInOriginal =
                              list.indexOf(tempSelected!);
                              if (idxInOriginal != -1 &&
                                  idxInOriginal < idList.length) {
                                selectedId.value = idList[idxInOriginal];
                              }
                            }
                          }
                          Navigator.pop(context);
                        },
                        style: TextButton.styleFrom(
                          padding:
                          const EdgeInsets.symmetric(vertical: 16),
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
        );
      },
    );
  }

  // ================= BUTTONS =================

  Widget _primaryBtn(String text, VoidCallback onTap) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton(
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.red,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: Text(
          text,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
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
            borderRadius: BorderRadius.circular(10),
          ),
          side: const BorderSide(color: Colors.grey),
        ),
        child: Text(
          text,
          style: const TextStyle(
            color: Colors.red,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  String? _required(String? v) {
    if (v == null || v.trim().isEmpty) return "This field is required";
    if (num.tryParse(v) == null) return "Only numeric values are allowed";
    return null;
  }
}