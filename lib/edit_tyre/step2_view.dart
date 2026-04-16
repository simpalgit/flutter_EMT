import 'package:emtrack/edit_tyre/edit_tyre_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class Step2View extends StatefulWidget {
  const Step2View({super.key});

  @override
  State<Step2View> createState() => _Step2ViewState();
}

class _Step2ViewState extends State<Step2View> {
  final EditTyreController c = Get.find<EditTyreController>();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Text("Description", style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        SizedBox(height: 20),
        Row(
          children: [
            Text("Manufacture "),
            Text("*", style: TextStyle(color: Colors.red)),
          ],
        ),
        _searchDropdownDialog(
          hintText: "Manufacturer",
          controller: c.manufacturerId,
          list: c.manufacturerList,
          context: context,
          selectedId: c.selectedManufacturerId,
          idList: c.manufacturerIdList.toList(),
          onChanged: (id, name) {
            // ✅ FIX: Filter sizes when manufacturer changes
            c.filterTireSizesByManufacturer(id);
            c.sizeId.clear();
            c.selectedSizeId.value = 0;
            c.typeId.clear();
            c.selectedTypeId.value = 0;
          },
        ),

        Row(
          children: [
            Text("Tire Size"),
            Text("*", style: TextStyle(color: Colors.red)),
          ],
        ),
        _searchDropdownDialog(
          hintText: "Tyre Size",
          controller: c.sizeId,
          list: c.tireSizeList,
          context: context,
          selectedId: c.selectedSizeId,
          idList: c.tireSizeIdList.toList(),
          onChanged: (id, name) {
            // ✅ FIX: Load types when size changes
            c.getTireTypes(id);
            c.typeId.clear();
            c.selectedTypeId.value = 0;
          },
        ),
        Row(children: [Text("Star Rating")]),
        // _dropdownTF(
        //   hintText: "Star Rating",
        //   controller: c.starRatingId,
        //   onTap: () => _starDialog(context),
        //   validator: _required,
        // ),
        starRatingField(context),

        Row(
          children: [
            Text("Type "),
            Text("*", style: TextStyle(color: Colors.red)),
          ],
        ),

        _searchDropdownDialog(
          hintText: "Type",
          controller: c.typeId,
          list: c.typeList,
          context: context,
          selectedId: c.selectedTypeId, // 🔥 RxInt update
          idList: c.typeIdList.toList(),

          // validator: _required,
        ),

        Row(children: [Text("Ind. Code")]),
        _searchDropdownDialog(
          hintText: "Ind. Code",
          controller: c.indCodeId,
          list: c.indCodeList,
          context: context,

          // validator: _required,
          selectedId: c.selectedIndCodeId, // 🔥 RxInt update
          idList: c.indCodeIdList.toList(),
        ),
        Row(children: [Text("Compound")]),
        _searchDropdownDialog(
          hintText: "Compound",
          controller: c.compoundId,
          list: c.compoundList,
          context: context,
          //validator: _required,
          selectedId: c.selectedCompoundId, // 🔥 RxInt update
          idList: c.compoundIdList.toList(),
        ),
        Row(children: [Text("Load Rating")]),
        _searchDropdownDialog(
          hintText: "Load Rating",
          controller: c.loadRatingId,
          list: c.loadRatingList,
          context: context,
          //validator: _required,
          selectedId: c.selectedLoadRatingId, // 🔥 RxInt update
          idList: c.loadRatingIdList.toList(),
        ),
        Row(children: [Text("Speed Rating")]),
        _searchDropdownDialog(
          hintText: "Speed Rating",
          controller: c.speedRatingId,
          list: c.speedRatingList,
          context: context,
          //validator: _required,
          selectedId: c.selectedSpeedRatingId, // 🔥 RxInt update
          idList: c.speedRatingIdList.toList(),
        ),

        const SizedBox(height: 24),

        _primaryBtn("Next", () {
          if (c.formKey.currentState!.validate()) {
            c.nextStep();
          }
        }),
        const SizedBox(height: 12),
        _outlineBtn("Previous", c.previousStep),
        const SizedBox(height: 12),
        _outlineBtn("Cancel", c.cancelDialog),
      ],
    );
  }

  // SEARCHABLE DROPDOWN → DIALOG BOX
  /*
  Widget _searchDropdownDialog({
    required String hintText,
    required TextEditingController controller,
    required List<String> list,
    required BuildContext context,
    //String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: GetBuilder<EditTyreController>(
        builder: (c) {
          return TextFormField(
            controller: controller,
            readOnly: true,
            //validator: validator,
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              hintText: hintText,
              prefixIcon: const Icon(Icons.search),
            ),
            onTap: () {
              c.checkStarEnable();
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
                          title: Text("Select $hintText"),
                          elevation: 1,
                        ),

                        body: Column(
                          children: [
                            /// 🔍 SEARCH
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

                            /// 📜 LIST (SCROLLABLE)
                            Expanded(
                              child: filteredList.isEmpty
                                  ? const Center(child: Text("No data found"))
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
                                          onTap: () {
                                            setState(() {
                                              selectedValue = item;
                                            });
                                          },
                                        );
                                      },
                                    ),
                            ),

                            /// 🔹 BOTTOM ACTIONS (iOS STYLE)
                            Container(
                              height: 56,
                              decoration: const BoxDecoration(
                                border: Border(
                                  top: BorderSide(color: Colors.grey),
                                ),
                              ),
                              child: Row(
                                children: [
                                  /// ❌ CANCEL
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

                                  Container(width: 0.5, color: Colors.grey),

                                  /// ✅ OK
                                  Expanded(
                                    child: InkWell(
                                      onTap: () {
                                        if (selectedValue != null) {
                                          // controller.text = selectedValue!;
                                          final index = list.indexOf(
                                            selectedValue!,
                                          );
                                          controller.text = selectedValue!;
                                          c.typeId.text = c.typeIdList[index]
                                              .toString(); // ✅ ID SAFE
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
*/
  Widget _searchDropdownDialog({
    required String hintText,
    required TextEditingController controller,
    required List<String> list,
    required BuildContext context,
    RxInt? selectedId, // 🔥 Pass RxInt to update
    List<int>? idList, // 🔥 Corresponding IDs for each item
    void Function(int id, String name)? onChanged, // ✅ cascade callback
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: GetBuilder<EditTyreController>(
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
              c.checkStarEnable();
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
                          title: Text("Select $hintText"),
                          elevation: 1,
                        ),
                        body: Column(
                          children: [
                            /// 🔍 SEARCH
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

                            /// 📜 LIST
                            Expanded(
                              child: filteredList.isEmpty
                                  ? const Center(child: Text("No data found"))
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
                                          onTap: () {
                                            setState(() {
                                              selectedValue = item;
                                            });
                                          },
                                        );
                                      },
                                    ),
                            ),

                            /// 🔹 BOTTOM ACTIONS
                            Container(
                              height: 56,
                              decoration: const BoxDecoration(
                                border: Border(
                                  top: BorderSide(color: Colors.grey),
                                ),
                              ),
                              child: Row(
                                children: [
                                  /// ❌ CANCEL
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

                                  Container(width: 0.5, color: Colors.grey),

                                  /// ✅ OK
                                  Expanded(
                                    child: InkWell(
                                      onTap: () {
                                        if (selectedValue != null) {
                                          final index = list.indexOf(
                                            selectedValue!,
                                          );
                                          controller.text = selectedValue!;

                                          // ✅ Update selectedId correctly
                                          if (selectedId != null &&
                                              idList != null &&
                                              index >= 0 &&
                                              index < idList.length) {
                                            selectedId.value = idList[index];
                                            // ✅ Trigger cascade callback
                                            if (onChanged != null) {
                                              onChanged(
                                                idList[index],
                                                selectedValue!,
                                              );
                                            }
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

  // ── Star Rating Field — create_tyre jaisi same UI, hamesha enabled ──
  Widget starRatingField(BuildContext context) {
    return Obx(() {
      final currentVal = c.starRating.value;
      final List<String> starOptions = ["**", "***", "****", "*/**", "***/****"];
      String displayText = (currentVal > 0 && currentVal <= 5)
          ? starOptions[currentVal - 1]
          : "Select";

      return InkWell(
        onTap: () => _starDialog(context), // disabled check hataya — hamesha tappable
        child: InputDecorator(
          decoration: InputDecoration(
            filled: true,
            fillColor: Colors.white,
            suffixIcon: const Icon(Icons.arrow_drop_down, color: Colors.black),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
          ),
          child: Text(
            displayText,
            style: TextStyle(
              color: currentVal == 0 ? Colors.grey : Colors.black,
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
        ),
      );
    });
  }

  // ── Star Dialog — create_tyre jaisi same dialog UI ──
  void _starDialog(BuildContext context) {
    final List<String> starOptions = ["**", "***", "****", "*/**", "***/****"];
    int tempIndex = (c.starRating.value > 0 ? c.starRating.value - 1 : -1);

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            contentPadding: EdgeInsets.zero,
            titlePadding: const EdgeInsets.symmetric(vertical: 20),
            title: const Text(
              "Star Rating",
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Divider(height: 1),
                SizedBox(
                  width: double.maxFinite,
                  height: 280,
                  child: ListView.builder(
                    itemCount: starOptions.length,
                    itemBuilder: (context, index) {
                      final item = starOptions[index];
                      final isSelected = tempIndex == index;
                      return InkWell(
                        onTap: () =>
                            setDialogState(() => tempIndex = index),
                        child: Container(
                          color: isSelected
                              ? Colors.grey.withOpacity(0.15)
                              : Colors.transparent,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 16,
                          ),
                          child: Text(
                            item,
                            style: TextStyle(
                              fontSize: 18,
                              color: isSelected ? Colors.red : Colors.black,
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const Divider(height: 1),
              ],
            ),
            actions: [
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text(
                        "Cancel",
                        style: TextStyle(
                          color: Colors.red,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  Container(
                      width: 1, height: 40, color: Colors.grey.shade300),
                  Expanded(
                    child: TextButton(
                      onPressed: () {
                        if (tempIndex != -1) c.setStarRating(tempIndex + 1);
                        Navigator.pop(ctx);
                      },
                      child: const Text(
                        "OK",
                        style: TextStyle(
                          color: Colors.red,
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
    );
  }

  // ===================================================================
  Widget _dropdownTF({
    required String hintText,
    required TextEditingController controller,
    required VoidCallback onTap,
    //String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        controller: controller,
        readOnly: true,
        //validator: validator,
        onTap: onTap,
        decoration: InputDecoration(
          border: OutlineInputBorder(),
          hintText: hintText,
          suffixIcon: const Icon(Icons.arrow_drop_down),
        ),
      ),
    );
  }

  // ===================================================================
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
}
