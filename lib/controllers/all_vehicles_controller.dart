import 'package:emtrack/services/all_vehicles_services.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../models/all_vehicle_account_model.dart';

class AllVehicleController extends GetxController {
  final AllVehicleService _service = AllVehicleService();

  final RxList<AccountVehicleModel> vehicleList = <AccountVehicleModel>[].obs;
  final RxList<AccountVehicleModel> filteredList = <AccountVehicleModel>[].obs;

  final RxString searchText = ''.obs;
  final RxBool isFilterApplied = false.obs;
  final RxBool isLoading = false.obs;

  final RxString selectedType = ''.obs;
  final RxString selectedMake = ''.obs;
  final RxString selectedModel = ''.obs;
  final RxString tempValue = ''.obs;




  @override
  void onInit() {
    super.onInit();
    loadVehicles();
  }

  Future<void> loadVehicles() async {
    isLoading.value = true;
    try {
      final String? storedParentId = await SecureStorage.getParentAccountId();
      if (storedParentId == null || storedParentId.isEmpty) {
        Get.snackbar('Error', 'Parent Account not selected');
        return;
      }

      final int? parentId = int.tryParse(storedParentId);
      if (parentId == null) {
        Get.snackbar('Error', 'Invalid Parent Account ID');
        return;
      }

      final data = await _service.getVehiclesByAccount(
        parentAccountId: parentId,
      );
      print("✅ API vehicles: ${data.length}");

      vehicleList.assignAll(data);

      if (searchText.value.isNotEmpty) {
        onSearch(searchText.value);
      } else if (isFilterApplied.value) {
        applyFilter();
      } else {
        filteredList.assignAll(data);
      }
    } catch (e) {
      print("🔥 loadVehicles error: $e");
      Get.snackbar('Error', 'Failed to load vehicles. Check your connection.',
          backgroundColor: Colors.red, colorText: Colors.white);
    } finally {
      isLoading.value = false;
    }
  }

  /// Pull-to-refresh: force API se fresh data lo
  Future<void> refreshVehicles() async {
    isLoading.value = true;
    try {
      final String? storedParentId = await SecureStorage.getParentAccountId();
      if (storedParentId == null || storedParentId.isEmpty) return;
      final int? parentId = int.tryParse(storedParentId);
      if (parentId == null) return;
      final data = await _service.getVehiclesByAccount(
        parentAccountId: parentId,
        forceRefresh: true,
      );
      vehicleList.assignAll(data);
      filteredList.assignAll(data);
    } catch (e) {
      print("🔥 refreshVehicles error: \$e");
    } finally {
      isLoading.value = false;
    }
  }

  void onSearch(String value) {
    searchText.value = value.toLowerCase();
    isFilterApplied.value = value.isNotEmpty;
    filteredList.assignAll(
      vehicleList.where((v) {
        return v.vehicleId.toString().contains(searchText.value) ||
            (v.vehicleNumber ?? '').toLowerCase().contains(searchText.value) ||
            (v.manufacturerName ?? '').toLowerCase().contains(searchText.value) ||
            (v.modelName ?? '').toLowerCase().contains(searchText.value) ||
            (v.axleConfig ?? '').toLowerCase().contains(searchText.value) ||
            (v.typeName ?? '').toLowerCase().contains(searchText.value);
      }).toList(),
    );
  }

  void applyFilter() {
    isFilterApplied.value = true;
    filteredList.assignAll(
      vehicleList.where((v) {
        final typeMatch = selectedType.value.isEmpty || (v.typeName ?? '') == selectedType.value;
        final makeMatch = selectedMake.value.isEmpty || (v.manufacturerName ?? '') == selectedMake.value;
        final modelMatch = selectedModel.value.isEmpty || (v.modelName ?? '') == selectedModel.value;
        return typeMatch && makeMatch && modelMatch;
      }).toList(),
    );
  }

  void clearFilter() {
    selectedType.value = '';
    selectedMake.value = '';
    selectedModel.value = '';
    isFilterApplied.value = false;
    filteredList.assignAll(vehicleList);
  }

  void openSelectionDialog({
    required String title,
    required List<String> items,
    required RxString selectedValue,
  }) {
    tempValue.value = selectedValue.value;
    showDialog(
      context: Get.context!,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          height: 250,
          child: Obx(
                () => ListView(
              children: items
                  .map(
                    (e) => RadioListTile<String>(
                  title: Text(e),
                  value: e,
                  groupValue: tempValue.value,
                  onChanged: (val) => tempValue.value = val ?? '',
                ),
              )
                  .toList(),
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              selectedValue.value = tempValue.value;
              Get.back();
            },
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  List<String> get typeList =>
      vehicleList.map((e) => e.typeName ?? '').where((e) => e.isNotEmpty).toSet().toList();
  List<String> get makeList =>
      vehicleList.map((e) => e.manufacturerName ?? '').where((e) => e.isNotEmpty).toSet().toList();
  List<String> get modelList =>
      vehicleList.map((e) => e.modelName ?? '').where((e) => e.isNotEmpty).toSet().toList();
}
