import 'package:emtrack/color/app_color.dart';
import 'package:emtrack/controllers/all_vehicles_controller.dart';
import 'package:emtrack/inspection/vehicle_inspe_view.dart';
import 'package:emtrack/views/create_vehicle_view.dart';
import 'package:emtrack/views/Edit_vehicle.dart';
import 'package:emtrack/views/vehicle_view.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class AllVehicleListView extends StatelessWidget {
  AllVehicleListView({super.key});

  final controller = Get.isRegistered<AllVehicleController>()
      ? Get.find<AllVehicleController>()
      : Get.put(AllVehicleController());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('All Vehicles'),
        centerTitle: true,
        actions: [
          Obx(() => controller.isLoading.value
              ? const Padding(
            padding: EdgeInsets.all(14),
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            ),
          )
              : const SizedBox.shrink()),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              onChanged: controller.onSearch,
              decoration: InputDecoration(
                hintText: 'Filter Vehicles',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.filter_alt),
                  onPressed: () => _openFilterBottomSheet(context),
                ),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
          Expanded(
            child: Obx(() {
              if (controller.filteredList.isEmpty && controller.isLoading.value) {
                return const Center(child: CircularProgressIndicator());
              }
              if (controller.filteredList.isEmpty) {
                return const Center(child: Text('No data available'));
              }
              return RefreshIndicator(
                onRefresh: controller.refreshVehicles,
                child: ListView.builder(
                  itemCount: controller.filteredList.length,
                  itemBuilder: (context, index) =>
                      _vehicleCard(controller.filteredList[index]),
                ),
              );
            }),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => Get.to(() => CreateVehicleView()),
        backgroundColor: Colors.red,
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }

  Widget _vehicleCard(dynamic vehicle) {
    return GestureDetector(
      onTap: () => _openActionBottomSheet(vehicle),
      child: Card(
        color: Colors.red.shade50.withOpacity(0.8),
        elevation: 4,
        margin: const EdgeInsets.all(10),
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: Colors.red, width: 1),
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
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '#${vehicle.vehicleNumber ?? ''}',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.red,
                            fontSize: 20),
                      ),
                      Text("Make: ${vehicle.manufacturerName ?? '--'}"),
                      Text("Model: ${vehicle.modelName ?? '--'}",
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      Text(
                          "Axel: ${formatAxleConfig(vehicle.axleConfig ?? '')}"),
                    ],
                  ),
                  Image.network(
                    Uri.encodeFull(vehicle.assetNumber ?? ""),
                    height: 40,
                    errorBuilder: (c, e, s) => Image.asset(
                        'assets/images/IMG_Default.png',
                        height: 40),
                  ),
                ],
              ),
              Align(
                alignment: Alignment.centerRight,
                child: Text(vehicle.typeName ?? "--",
                    style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String formatAxleConfig(String value) {
    if (value.isEmpty) return '--';
    return value
        .replaceAll(RegExp(r'\s*\(.*?\)'), '')
        .replaceAll('Axles', 'Axle')
        .trim();
  }

  void _openActionBottomSheet(dynamic vehicle) {
    Get.bottomSheet(
      Container(
        color: Colors.white,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
                title: const Center(child: Text('Inspect')),
                onTap: () => Get.to(() => VehicleInspeView(),
                    arguments: vehicle.vehicleId)),
            const Divider(),
            ListTile(
                title: const Center(child: Text('View')),
                onTap: () =>
                    Get.to(() => VehicleView(), arguments: vehicle.vehicleId)),
            const Divider(),
            ListTile(
                title: const Center(child: Text('Edit',style: TextStyle(color: Colors.red),)),
                onTap: () => Get.to(() => UpdateVehicleView(),
                    arguments: vehicle.vehicleId)),
          ],
        ),
      ),
    );
  }

  void _openFilterBottomSheet(BuildContext context) {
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

            Obx(() => DropdownButtonFormField<String>(
              initialValue: controller.selectedType.value.isEmpty
                  ? null
                  : controller.selectedType.value,
              decoration: const InputDecoration(
                labelText: 'Type',
                border: OutlineInputBorder(),
              ),
              items: controller.typeList
                  .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                  .toList(),
              onChanged: (value) =>
              controller.selectedType.value = value ?? '',
            )),

            const SizedBox(height: 12),

            Obx(() => DropdownButtonFormField<String>(
              initialValue: controller.selectedMake.value.isEmpty
                  ? null
                  : controller.selectedMake.value,
              decoration: const InputDecoration(
                labelText: 'Make',
                border: OutlineInputBorder(),
              ),
              items: controller.makeList
                  .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                  .toList(),
              onChanged: (value) =>
              controller.selectedMake.value = value ?? '',
            )),

            const SizedBox(height: 12),

            Obx(() => DropdownButtonFormField<String>(
              value: controller.selectedModel.value.isEmpty
                  ? null
                  : controller.selectedModel.value,
              decoration: const InputDecoration(
                labelText: 'Model',
                border: OutlineInputBorder(),
              ),
              items: controller.modelList
                  .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                  .toList(),
              onChanged: (value) =>
              controller.selectedModel.value = value ?? '',
            )),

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
                        color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),

            Center(
              child: TextButton(
                onPressed: () {
                  controller.clearFilter();
                  Get.back();
                },
                child: const Text(
                  'Cancel',
                  style: TextStyle(
                      color: AppColors.buttonDanger,
                      fontWeight: FontWeight.bold),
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