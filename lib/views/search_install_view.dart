import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get_core/src/get_main.dart';
import 'package:get/get_instance/src/extension_instance.dart';
import 'package:get/get_navigation/src/extension_navigation.dart';
import 'package:get/get_state_manager/src/rx_flutter/rx_obx_widget.dart';

import '../color/app_color.dart';
import '../controllers/install_tyre_controller.dart';
import '../controllers/search_install_tire_controller.dart';
import '../create_tyre/create_tyre_screen.dart';
import '../models/tyre_model.dart';
import '../routes/app_pages.dart';
import '../utils/local_helper.dart';

class SearchInstallView extends StatefulWidget {
  const SearchInstallView({super.key});

  @override
  State<SearchInstallView> createState() => _SearchInstallViewState();
}

class _SearchInstallViewState extends State<SearchInstallView>
    with RouteAware {
  late final int vehicleId;
  late final String vehicleNumber;
  late final String wheelPosition;
  late final SearchInstallTireController controller;

  @override
  void initState() {
    super.initState();
    vehicleId = Get.arguments["vehicleId"];
    vehicleNumber = Get.arguments['vehicleNumber'];
    wheelPosition = Get.arguments["wheelPosition"];
    controller = Get.put(SearchInstallTireController());
  }

  // ✅ Jab CreateTyreScreen se wapas aao to refresh
  @override
  void didPopNext() {
    controller.fetchInventoryTyres();
  }

  String clean(dynamic val) {
    if (val == null) return '-';
    final d = double.tryParse(val.toString());
    if (d == null) return val.toString();
    return d == d.truncateToDouble()
        ? d.toInt().toString()
        : d.toString();
  }

  void _goToInstallView({
    required int tireId,
    required String serialNo,
    required TyreModel tyre,
  }) {
    if (Get.isRegistered<InstallTyreController>()) {
      Get.delete<InstallTyreController>(force: true);
    }

    final String inspectionDate = tyre.inspectionDate != null
        ? tyre.inspectionDate!.toIso8601String()
        : '';

    Get.toNamed(
      AppPages.INSTALL_TYRE_VIEW,
      arguments: {
        'vehicleId':       vehicleId,
        'vehicleNumber':   vehicleNumber,
        'wheelPosition':   wheelPosition,
        'tireId':          tireId,
        'serialNo':        serialNo,
        'inspectionDate':  inspectionDate,
        // ✅ YE TEEN ADD KARO:
        'outsideTread':    tyre.outsideTread    ?? 0.0,
        'insideTread':     tyre.insideTread     ?? 0.0,
        'currentPressure': tyre.currentPressure ?? 0.0,
      },
    );
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: Text(
          "Search, Install & Inspect ${LocaleHelper.tyreName}",  // ✅
          style: const TextStyle(color: Colors.white),
        ),
        centerTitle: true,
        leading: const BackButton(color: Colors.white),
      ),
      body: Column(
        children: [
          // ─── INFO CARD ───
          Container(
            margin: const EdgeInsets.all(12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: const [
                BoxShadow(color: Colors.black12, blurRadius: 5),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("Vehicle ID:"),
                Text(
                  vehicleNumber,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const Divider(),
                const Text("Wheel Position:", style: TextStyle(fontSize: 12)),
                Text(
                  wheelPosition,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),

          // ─── SEARCH FIELD ───
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: TextFormField(
              onChanged: controller.onSearch,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: "Search Tyre from Inventory",
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                focusedErrorBorder: const OutlineInputBorder(
                  borderSide: BorderSide(color: Colors.red, width: 2),
                ),
                errorBorder: const OutlineInputBorder(
                  borderSide: BorderSide(color: Colors.red, width: 1),
                ),
                focusedBorder: const OutlineInputBorder(
                  borderSide: BorderSide(color: Colors.red, width: 2),
                ),
              ),
            ),
          ),

          const SizedBox(height: 10),

          // ─── TYRE LIST ───
          Expanded(
            child: Obx(() {
              if (controller.isLoading.value &&
                  controller.allTyres.isEmpty) {
                return const Center(child: CircularProgressIndicator(color: Colors.red,));
              }

              if (controller.visibleTyres.isEmpty) {
                return const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.search_off, size: 80, color: AppColors.primary),
                      SizedBox(height: 10),
                      Text(
                        'No Inventory Tyres Found',
                        style: TextStyle(fontSize: 16, color: AppColors.primary),
                      ),
                    ],
                  ),
                );
              }

              return ListView.builder(
                itemCount: controller.visibleTyres.length,
                itemBuilder: (_, i) {
                  final tyre = controller.visibleTyres[i];

                  return GestureDetector(
                    onTap: () => _goToInstallView(
                      tireId: tyre.tireId ?? 0,
                      serialNo: tyre.tireSerialNo ?? '',
                      tyre: tyre,
                    ),
                    child: Card(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      child: ListTile(
                        title: Text(
                          "${tyre.tireSerialNo ?? "-"}/${tyre.brandNo}",
                          style: const TextStyle(
                            color: AppColors.buttonDanger,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Status: ${tyre.tireStatusName ?? '-'}',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            Text(
                              'Size: ${tyre.sizeName ?? '-'}',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),

                            Text(
                              'Tread Depth: ${_getTreadDepth(tyre)}',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),                         ],
                        ),
                        trailing: const Icon(
                          Icons.settings,
                          color: AppColors.buttonDanger,
                          size: 30,
                        ),
                      ),
                    ),
                  );
                },
              );
            }),
          ),
        ],
      ),

      // ─── FAB ───
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: _buildFAB(),
    );
  }

  Widget _buildFAB() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        InkWell(
          onTap: () => Get.to(() => CreateTyreScreen()),
          child: Image.asset('assets/images/NewTire.png', height: 40),
        ),
        const SizedBox(width: 10),
      ],
    );
  }

  String _getTreadDepth(TyreModel tyre) {
    // ✅ Pehle currentTreadDepth check karo
    if (tyre.currentTreadDepth != null && tyre.currentTreadDepth! > 0) {
      return clean(tyre.currentTreadDepth);
    }

    // ✅ Dono available hain to average nikalo
    final outside = tyre.outsideTread;
    final inside = tyre.insideTread;

    if (outside != null && inside != null) {
      final avg = (outside + inside) / 2;
      return avg == avg.truncateToDouble()
          ? avg.toInt().toString()
          : avg.toStringAsFixed(1);
    }

    // ✅ Sirf ek available ho
    if (outside != null) return clean(outside);
    if (inside != null) return clean(inside);

    // ✅ Kuch nahi mila
    return '-';
  }
}