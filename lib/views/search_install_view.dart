import 'package:emtrack/color/app_color.dart';
import 'package:emtrack/controllers/install_tyre_controller.dart';
import 'package:emtrack/controllers/search_install_tire_controller.dart';
import 'package:emtrack/create_tyre/create_tyre_screen.dart';
import 'package:emtrack/routes/app_pages.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../models/tyre_model.dart';

class SearchInstallView extends StatelessWidget {
  final int vehicleId;
  final String vehicleNumber;
  final String wheelPosition;

  SearchInstallView({super.key})
    : vehicleId = Get.arguments["vehicleId"],
      vehicleNumber = Get.arguments['vehicleNumber'],
      wheelPosition = Get.arguments["wheelPosition"];

  final SearchInstallTireController controller = Get.put(
    SearchInstallTireController(),
  );

  String clean(dynamic val) {
    if (val == null) return '-';
    final d = double.tryParse(val.toString());
    if (d == null) return val.toString();

    // agar .0 hai to hata do
    return d == d.truncateToDouble()
        ? d.toInt().toString()
        : d.toString();
  }
  void _goToInstallView({
    required int tireId,
    required String serialNo,
    required TyreModel tyre, // ✅ ADD — pura tyre object lo
  }) {
    if (Get.isRegistered<InstallTyreController>()) {
      Get.delete<InstallTyreController>(force: true);
    }

    // ✅ inspectionDate TyreModel se lo
    final String inspectionDate = tyre.inspectionDate != null
        ? tyre.inspectionDate!.toIso8601String()
        : '';

    Get.toNamed(
      AppPages.INSTALL_TYRE_VIEW,
      arguments: {
        'vehicleId':      vehicleId,
        'vehicleNumber':  vehicleNumber,
        'wheelPosition':  wheelPosition,
        'tireId':         tireId,
        'serialNo':       serialNo,
        'inspectionDate': inspectionDate, // ✅ Pass karo
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: const Text(
          "Search, Install & Inspect Tire",
          style: TextStyle(color: Colors.white),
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
              if (controller.isLoading.value && controller.allTyres.isEmpty) {
                return const Center(child: CircularProgressIndicator());
              }

              if (controller.visibleTyres.isEmpty) {
                return const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.search_off,
                        size: 80,
                        color: AppColors.primary,
                      ),
                      SizedBox(height: 10),
                      Text(
                        'No Inventory Tyres Found',
                        style: TextStyle(
                          fontSize: 16,
                          color: AppColors.primary,
                        ),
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
                    onTap: () {
                      _goToInstallView(
                        tireId:   tyre.tireId ?? 0,
                        serialNo: tyre.tireSerialNo ?? '',
                        tyre:     tyre, // ✅ ADD
                      );
                    },
                    child: Card(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      child: ListTile(
                        title: Text(
                          tyre.tireSerialNo ?? "-",
                          style: const TextStyle(
                            color: AppColors.buttonDanger,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Size: ${tyre.sizeName ?? '-'}',
                              style: const TextStyle(fontSize: 12),
                            ),
                            Text(
                              'Status: ${tyre.tireStatusName ?? '-'}',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            Text(
                              'Tread Depth: ${clean(tyre.currentTreadDepth)}',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            // Text(
                            //   'Last Inspection: N/A',
                            //   style: const TextStyle(fontSize: 12, color: Colors.grey),
                            // ),
                          ],
                        ),                        trailing: const Icon(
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
          onTap: () {
            Get.to(() => CreateTyreScreen());
          },
          child: Image.asset(
            'assets/images/NewTire.png',
            height: 40,
          ),
        ),

        const SizedBox(width: 10),
      ],
    );
  }
}
