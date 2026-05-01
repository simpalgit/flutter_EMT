import 'package:emtrack/color/app_color.dart';
import 'package:emtrack/controllers/all_vehicles_controller.dart';
import 'package:emtrack/inspection/vehicle_inspe_view.dart';
import 'package:emtrack/views/create_vehicle_view.dart';
import 'package:emtrack/views/Edit_vehicle.dart';
import 'package:emtrack/views/vehicle_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';

import '../utils/local_helper.dart';

class AllVehicleListView extends StatelessWidget {
  AllVehicleListView({super.key});

  final controller = Get.put(AllVehicleController());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('All Vehicles'), centerTitle: true),
      body: Column(
        children: [
          // 🔍 SEARCH BARR
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              onChanged: (value) => controller.onSearch(value),
              decoration: InputDecoration(
                hintText: 'Search Vehicles...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.filter_alt, color: Colors.red),
                  onPressed: () => _openFilterBottomSheet(),
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                focusedBorder: const OutlineInputBorder(
                  borderSide: BorderSide(color: Colors.red, width: 2),
                ),
              ),
            ),
          ),
          // 📋 LIST
          Expanded(
            child: Obx(() {
              if (controller.filteredList.isEmpty &&
                  controller.isFilterApplied.value) {
                return const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.search_off, size: 50, color: Colors.red),
                      SizedBox(height: 8),
                      Text('No data available'),
                    ],
                  ),
                );
              }
              return RefreshIndicator(
                onRefresh: () async => controller.refreshVehicles(),
                child: ListView.builder(
                  itemCount: controller.filteredList.length,
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemBuilder: (context, index) {
                    final vehicle = controller.filteredList[index];
                    return _vehicleCard(vehicle);
                  },
                ),
              );
            }),
          ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: Material(
        color: Colors.transparent,
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () => Get.to(() => CreateVehicleView()),
          borderRadius: BorderRadius.circular(24),
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          child: Padding(
            padding: const EdgeInsets.all(5),
              child:SvgPicture.asset(
                'assets/svgImage/CreateVehicle.svg',
                height: 47,
              )
          ),
        ),
      ),
    );
  }

  Widget _buildVehicleImage() {
    return Image.asset(
      'assets/images/IMG_Default.png',
      height: 70,
      width: 70,
      fit: BoxFit.contain,
    );
  }

  String _getTireCount(dynamic vehicle) {
    if (vehicle.tireCount != null && vehicle.tireCount > 0) {
      return vehicle.tireCount.toString();
    }

    final count = calculateTireCount(vehicle.axleConfig);
    if (count > 0) return count.toString();

    return '0';
  }

  // 🚘 VEHICLE CARD
  Widget _vehicleCard(vehicle) {
    return GestureDetector(
      onTap: () => _openActionBottomSheet(vehicle),
      child: Card(
        color: Colors.red.shade50.withValues(alpha: 0.8),
        elevation: 4,
        margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: Colors.red, width: 1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ─── LEFT: Vehicle Info ───
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '#${vehicle.vehicleNumber ?? ''}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.red,
                        fontSize: 20,
                      ),
                    ),
                    const SizedBox(height: 4),

                    // Make:
                    RichText(
                      text: TextSpan(
                        style: const TextStyle(color: Colors.black, fontSize: 14),
                        children: [
                          const TextSpan(text: "Make: "),
                          TextSpan(
                            text: vehicle.manufacturerName ?? '',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),

                    // Model:
                    RichText(
                      text: TextSpan(
                        style: const TextStyle(color: Colors.black, fontSize: 14),
                        children: [
                          const TextSpan(text: "Model: "),
                          TextSpan(
                            text: vehicle.modelName ?? '',
                            style: TextStyle(
                              color: AppColors.primary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Axel:
                    RichText(
                      text: TextSpan(
                        style: const TextStyle(color: Colors.black, fontSize: 14),
                        children: [
                          const TextSpan(text: "Axel: "),
                          TextSpan(
                            text: '${formatAxleConfig(vehicle.axleConfig)} Axel ${_getTireCount(vehicle)} ${LocaleHelper.tyreName}',
                            style: TextStyle(
                              color: AppColors.primary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // ─── RIGHT: Image + Type ───
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Image.network(
                    Uri.encodeFull(vehicle.assetNumber ?? ""),
                    height: 60,
                    width: 80,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) {
                      return _buildVehicleImage();
                    },
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return const SizedBox(
                        height: 60,
                        width: 80,
                        child: Center(
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 4),
                  Text(
                    vehicle.typeName ?? "",
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String formatAxleConfig(String? value) {
    if (value == null || value.isEmpty) return '';


    if (RegExp(r'^\d+$').hasMatch(value.trim())) {
      return value.trim().length.toString();
      // "22"   → "2"
      // "24"   → "2"
      // "222"  → "3"
      // "2222" → "4"
    }

    String result = value.replaceAll(RegExp(r'\s*\(.*?\)'), '');
    result = result.replaceAll('Axles', 'Axle');
    return result.trim();
  }
  int calculateTireCount(String? axleConfig) {
    if (axleConfig == null || axleConfig.isEmpty) return 0;

    final config = axleConfig;

    final RegExp regex = RegExp(r'(\d+)\s*Tires?');
    final match = regex.firstMatch(config);

    if (match != null) {
      return int.tryParse(match.group(1) ?? '0') ?? 0;
    }

    final axleMatch = RegExp(r'(\d+)\s*Axle').firstMatch(config);
    if (axleMatch != null) {
      final axleCount = int.tryParse(axleMatch.group(1) ?? '0') ?? 0;
      return axleCount * 2;
    }

    return 0;
  }

  // CARD ACTION BOTTOM SHEET
  void _openActionBottomSheet(dynamic vehicle) {
    Get.bottomSheet(
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: Center(
              child: InkWell(
                onTap: () {
                  Get.to(
                        () => VehicleInspeView(),
                    arguments: vehicle.vehicleId,
                  );
                },
                child: const Text('Inspect', style: TextStyle(color: Colors.red)),
              ),
            ),
          ),
          const Divider(),
          ListTile(
            title: Center(
              child: InkWell(
                onTap: () {
                  Get.to(() => VehicleView(), arguments: vehicle.vehicleId);
                },
                child: const Text('View', style: TextStyle(color: Colors.red)),
              ),
            ),
          ),
          const Divider(),
          ListTile(
            onTap: () {
              Get.to(() => UpdateVehicleView(), arguments: vehicle.vehicleId);
            },
            title: const Center(
              child: Text('Edit', style: TextStyle(color: Colors.red)),
            ),
          ),
        ],
      ),
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
    );
  }

  void _openFilterBottomSheet() {
    Get.bottomSheet(
      Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Filters',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),

            /// 🔽 TYPE DROPDOWN (Dynamic)
            _buildFilterLabel("Type:"),
            Obx(() => DropdownButtonFormField<String>(
              initialValue: controller.selectedType.value.isEmpty ? null : controller.selectedType.value,
              decoration: const InputDecoration(border: OutlineInputBorder(), contentPadding: EdgeInsets.symmetric(horizontal: 10)),
              items: controller.typeList.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
              onChanged: (value) => controller.selectedType.value = value ?? '',
            )),

            const SizedBox(height: 12),

            /// 🔽 MAKE DROPDOWN (Dynamic)
            _buildFilterLabel("Make:"),
            Obx(() => DropdownButtonFormField<String>(
              initialValue: controller.selectedMake.value.isEmpty ? null : controller.selectedMake.value,
              decoration: const InputDecoration(border: OutlineInputBorder(), contentPadding: EdgeInsets.symmetric(horizontal: 10)),
              items: controller.makeList.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
              onChanged: (value) => controller.selectedMake.value = value ?? '',
            )),

            const SizedBox(height: 12),

            /// 🔽 MODEL DROPDOWN (Dynamic)
            _buildFilterLabel("Model:"),
            Obx(() => DropdownButtonFormField<String>(
              initialValue: controller.selectedModel.value.isEmpty ? null : controller.selectedModel.value,
              decoration: const InputDecoration(border: OutlineInputBorder(), contentPadding: EdgeInsets.symmetric(horizontal: 10)),
              items: controller.modelList.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
              onChanged: (value) => controller.selectedModel.value = value ?? '',
            )),

            const SizedBox(height: 24),

            /// 🚀 APPLY BUTTON
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                minimumSize: const Size(double.infinity, 45),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () {
                controller.applyFilter();
                Get.back();
              },
              child: const Text('Apply Filters', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),

            const SizedBox(height: 8),

            /// ❌ CLEAR/CANCEL BUTTON
            Center(
              child: TextButton(
                onPressed: () {
                  controller.clearFilter();
                  Get.back();
                },
                child: const Text('Clear All Filters', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    );
  }

  Widget _buildFilterLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Text(text, style: const TextStyle(fontWeight: FontWeight.w500)),
    );
  }}