import 'package:emtrack/color/app_color.dart';
import 'package:emtrack/controllers/all_vehicles_controller.dart';
import 'package:emtrack/inspection/vehicle_inspe_view.dart';
import 'package:emtrack/views/create_vehicle_view.dart';
import 'package:emtrack/views/Edit_vehicle.dart';
import 'package:emtrack/views/vehicle_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';

class AllVehicleListView extends StatelessWidget {
  AllVehicleListView({super.key});

  final controller = Get.put(AllVehicleController());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('All Vehicles'), centerTitle: true),
      body: Column(
        children: [
          // 🔍 SEARCH BAR
          Padding(
            padding: const EdgeInsets.all(12),
            child: GestureDetector(
              onTap: () => _openFilterBottomSheet(),
              child: AbsorbPointer(
                child: TextField(
                  onChanged: controller.onSearch,
                  decoration: InputDecoration(
                    hintText: 'Filter Vehicles',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.filter_alt),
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
            ),
          ),

          // 📋 LIST
          Expanded(
            child: Obx(() {
              // 🔴 NO DATA CASE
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
            child: SvgPicture.asset(
              'assets/svgImage/CreateVehicle.svg',
              height: 46,
              fit: BoxFit.contain,
            ),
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

  // =========================================================
  // ✅ FIX: Tire count properly get karo
  // Priority: tireCount field > axleConfig calculation > 'N/A'
  // =========================================================
  String _getTireCount(dynamic vehicle) {
    // Priority 1: Direct tireCount field available hai aur > 0 hai
    if (vehicle.tireCount != null && vehicle.tireCount > 0) {
      return vehicle.tireCount.toString();
    }

    // Priority 2: axleConfig se calculate karo
    final count = calculateTireCount(vehicle.axleConfig);
    if (count > 0) return count.toString();

    // Priority 3: Kuch nahi mila — N/A dikhao, 0 nahi
    return 'N/A';
  }

  // 🚘 VEHICLE CARD
  Widget _vehicleCard(vehicle) {
    return GestureDetector(
      onTap: () => _openActionBottomSheet(vehicle),
      child: Card(
        color: Colors.red.shade50.withValues(alpha: 0.8),
        elevation: 4,
        margin: const EdgeInsets.all(10),
        shape: RoundedRectangleBorder(
          side: const BorderSide(
            color: Colors.red,
            width: 1,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    mainAxisAlignment: MainAxisAlignment.start,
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
                      Row(
                        children: [
                          Text("Make: ${vehicle.manufacturerName ?? ''} "),
                        ],
                      ),
                      Row(
                        children: [
                          const Text("Model: "),
                          Text(
                            vehicle.modelName ?? "",
                            style: TextStyle(
                              color: AppColors.primary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          const Text("Axel: "),
                          Text(
                            formatAxleConfig(vehicle.axleConfig),
                            style: TextStyle(
                              color: AppColors.primary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Text("Tires: "),
                          // ✅ FIX: _getTireCount() helper use karo
                          Text(
                            _getTireCount(vehicle),
                            style: TextStyle(
                              color: AppColors.primary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  Image.network(
                    Uri.encodeFull(vehicle.assetNumber ?? ""),
                    height: 40,
                    fit: BoxFit.fill,
                    errorBuilder: (context, error, stackTrace) {
                      return _buildVehicleImage();
                    },
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return const SizedBox(
                        height: 40,
                        width: 40,
                        child: Center(
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      );
                    },
                  ),
                ],
              ),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  vehicle.typeName ?? "",
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String formatAxleConfig(String? value) {
    if (value == null || value.isEmpty) return '';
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

            /// 🔽 TYPE DROPDOWN
            Obx(
                  () => Column(
                mainAxisAlignment: MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Type:"),
                  const SizedBox(height: 11),
                  DropdownButtonFormField<String>(
                    value: controller.selectedType.value.isEmpty
                        ? null
                        : controller.selectedType.value,
                    decoration: const InputDecoration(
                      labelText: 'Type',
                      border: OutlineInputBorder(),
                    ),
                    items: ['LOADER', 'ATEST2']
                        .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                        .toList(),
                    onChanged: (value) {
                      controller.selectedType.value = value ?? '';
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            /// 🔽 MAKE DROPDOWN
            Obx(
                  () => Column(
                mainAxisAlignment: MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Make:"),
                  const SizedBox(height: 11),
                  DropdownButtonFormField<String>(
                    value: controller.selectedMake.value.isEmpty
                        ? null
                        : controller.selectedMake.value,
                    decoration: const InputDecoration(
                      labelText: 'Make',
                      border: OutlineInputBorder(),
                    ),
                    items: ['Volvo', 'ATEST1']
                        .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                        .toList(),
                    onChanged: (value) {
                      controller.selectedMake.value = value ?? '';
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            /// 🔽 MODEL DROPDOWN
            Obx(
                  () => Column(
                mainAxisAlignment: MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Model:"),
                  const SizedBox(height: 11),
                  DropdownButtonFormField<String>(
                    value: controller.selectedModel.value.isEmpty
                        ? null
                        : controller.selectedModel.value,
                    decoration: const InputDecoration(
                      labelText: 'Model',
                      border: OutlineInputBorder(),
                    ),
                    items: ['L150H', 'other']
                        .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                        .toList(),
                    onChanged: (value) {
                      controller.selectedModel.value = value ?? '';
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            InkWell(
              onTap: () {
                controller.applyFilter();
                Get.back();
              },
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  color: AppColors.buttonDanger,
                ),
                child: const Center(
                  child: Text(
                    'Apply Filters',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 8),

            /// ❌ CANCEL
            Center(
              child: SizedBox(
                width: 120,
                height: 45,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Colors.red, width: 2),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onPressed: () {
                    controller.clearFilter();
                    Get.back();
                  },
                  child: const Text(
                    'Cancel',
                    style: TextStyle(
                      color: Colors.red,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
    );
  }
}