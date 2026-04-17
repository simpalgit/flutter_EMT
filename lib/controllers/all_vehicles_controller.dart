import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:emtrack/services/all_vehicles_services.dart';
import 'package:emtrack/utils/local_db.dart';
import 'package:emtrack/utils/local_storage_service.dart';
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
  final RxBool isOffline = false.obs;

  final RxString selectedType = ''.obs;
  final RxString selectedMake = ''.obs;
  final RxString selectedModel = ''.obs;
  final RxString tempValue = ''.obs;

  @override
  void onInit() {
    super.onInit();
    loadVehicles();
  }

  // Before Locally
  Future<void> loadVehicles() async {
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

      // Load instant data to local
      await _loadFromLocal(parentId);
      filteredList.assignAll(vehicleList);
      print("⚡ Instant local load: ${vehicleList.length} vehicles");

      // Internet check
      final conn = await Connectivity().checkConnectivity();
      if (conn == ConnectivityResult.none) {
        isOffline.value = true;
        print("📴 Offline — showing cached: ${vehicleList.length}");
        return;
      }

      isOffline.value = false;

      //  Background api call
      isLoading.value = true;
      final data = await _service.getVehiclesByAccount(
        parentAccountId: parentId,
      );
      print("✅ API vehicles: ${data.length}");

      if (data.isNotEmpty) {
        // Local save
        final rawList = data.map((v) => _vehicleToMap(v, parentId)).toList();
        await LocalDatabaseService.saveVehicles(rawList);
        await LocalStorageService.saveVehicles(rawList);

        //  UI update
        vehicleList.assignAll(data);
        // ✅ Deduplicate by vehicleId — API se bhi duplicates aa sakte hain
        final seen = <int>{};
        vehicleList.removeWhere((v) => !seen.add(v.vehicleId ?? 0));

        // Search/filter apply
        if (searchText.value.isNotEmpty) {
          onSearch(searchText.value);
        } else if (isFilterApplied.value) {
          applyFilter();
        } else {
          filteredList.assignAll(data);
        }

        print("🔄 UI refreshed with API data: ${data.length}");
      }
    } catch (e) {
      print("🔥 loadVehicles error: $e");
      // Error
    } finally {
      isLoading.value = false;
    }
  }

  // Local DB
  Future<void> _loadFromLocal(int parentId) async {
    try {
      final rows = await LocalDatabaseService.getVehicles(
        parentAccountId: parentId,
      );

      if (rows.isNotEmpty) {
        final vehicles = rows.map((r) {
          if (r['data'] != null) {
            try {
              final map =
              jsonDecode(r['data'] as String) as Map<String, dynamic>;
              return AccountVehicleModel.fromJson(map);
            } catch (_) {}
          }
          return AccountVehicleModel(
            vehicleId: r['vehicleId'] as int? ?? 0,
            vehicleNumber: r['vehicleNumber'] as String? ?? '',
          );
        }).toList();

        vehicleList.assignAll(vehicles);
        // ✅ Deduplicate by vehicleId — same ID wale duplicates hatao
        final seen = <int>{};
        vehicleList.removeWhere((v) => !seen.add(v.vehicleId ?? 0));
        print("📦 SQLite vehicles: ${vehicleList.length}");
        return;
      }

      // SharedPrefs fallback
      final prefs = await LocalStorageService.getVehicles();
      if (prefs.isNotEmpty) {
        final vehicles = prefs
            .map((r) {
          try {
            return AccountVehicleModel.fromJson(r);
          } catch (_) {
            return AccountVehicleModel(vehicleId: 0, vehicleNumber: '');
          }
        })
            .where((v) => v.vehicleId != 0)
            .toList();

        vehicleList.assignAll(vehicles);
        // ✅ Deduplicate by vehicleId
        final seen = <int>{};
        vehicleList.removeWhere((v) => !seen.add(v.vehicleId ?? 0));
        print("📦 SharedPrefs vehicles: ${vehicleList.length}");
      }
    } catch (e) {
      print("⚠️ Local vehicle load error: $e");
    }
  }

  // REFRESH (pull to refresh)

  Future<void> refreshVehicles() async => await loadVehicles();

  // SEARCH
  void onSearch(String value) {
    searchText.value = value.toLowerCase();
    isFilterApplied.value = value.isNotEmpty;

    filteredList.assignAll(
      vehicleList.where((v) {
        return v.vehicleId.toString().contains(searchText.value) ||
            (v.vehicleNumber ?? '').toLowerCase().contains(searchText.value) ||
            (v.manufacturerName ?? '').toLowerCase().contains(
              searchText.value,
            ) ||
            (v.modelName ?? '').toLowerCase().contains(searchText.value) ||
            (v.axleConfig ?? '').toLowerCase().contains(searchText.value) ||
            (v.typeName ?? '').toLowerCase().contains(searchText.value);
      }).toList(),
    );
  }

  // FILTER
  void applyFilter() {
    isFilterApplied.value = true;
    filteredList.assignAll(
      vehicleList.where((v) {
        final typeMatch =
            selectedType.value.isEmpty ||
                (v.typeName ?? '') == selectedType.value;
        final makeMatch =
            selectedMake.value.isEmpty ||
                (v.manufacturerName ?? '') == selectedMake.value;
        final modelMatch =
            selectedModel.value.isEmpty ||
                (v.modelName ?? '') == selectedModel.value;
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

  //  SELECTION DIALOG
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

  // 📋 FILTER LISTS

  List<String> get typeList => vehicleList
      .map((e) => e.typeName ?? '')
      .where((e) => e.isNotEmpty)
      .toSet()
      .toList();
  List<String> get makeList => vehicleList
      .map((e) => e.manufacturerName ?? '')
      .where((e) => e.isNotEmpty)
      .toSet()
      .toList();
  List<String> get modelList => vehicleList
      .map((e) => e.modelName ?? '')
      .where((e) => e.isNotEmpty)
      .toSet()
      .toList();

  //  HELPERS
  Map<String, dynamic> _vehicleToMap(AccountVehicleModel v, int parentId) => {
    'vehicleId': v.vehicleId,
    'vehicleNumber': v.vehicleNumber ?? '',
    'vehicleType': v.typeName ?? '',
    'locationId': v.locationId,
    'parentAccountId': parentId,
    'data': jsonEncode(v.toJson()),
  };
}