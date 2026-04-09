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

  // ════════════════════════════════════════════════════════════════════════════
  // 📡 LOAD — Local pehle, phir network
  // ════════════════════════════════════════════════════════════════════════════

  Future<void> loadVehicles() async {
    isLoading.value = true;

    // Clear lists first to prevent count display issues
    vehicleList.clear();
    filteredList.clear();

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

      // ── STEP 1: Local se load karo instantly ─────────────────────────────
      await _loadFromLocal(parentId);
      if (vehicleList.isNotEmpty) {
        filteredList.assignAll(vehicleList);
        isLoading.value = false; // UI instantly
      }

      // ── STEP 2: Internet check ────────────────────────────────────────────
      final conn = await Connectivity().checkConnectivity();
      if (conn == ConnectivityResult.none) {
        isOffline.value = true;
        print("📴 Offline — vehicles from local: ${vehicleList.length}");
        if (vehicleList.isEmpty) {
          Get.snackbar(
            "Offline",
            "No internet. Showing cached data.",
            backgroundColor: Colors.orange,
            colorText: Colors.white,
            snackPosition: SnackPosition.BOTTOM,
          );
        }
        return;
      }

      isOffline.value = false;

      // ── STEP 3: API se fresh data lo ─────────────────────────────────────
      isLoading.value = true;
      final data = await _service.getVehiclesByAccount(
        parentAccountId: parentId,
      );
      print("✅ API vehicles: ${data.length}");

      // ── STEP 4: Local mein save karo ─────────────────────────────────────
      if (data.isNotEmpty) {
        final rawList = data.map((v) => _vehicleToMap(v, parentId)).toList();
        await LocalDatabaseService.saveVehicles(rawList);
        await LocalStorageService.saveVehicles(rawList);
      }

      // Update lists together to prevent count mismatch
      vehicleList.assignAll(data);
      filteredList.assignAll(data);
    } catch (e) {
      print("🔥 loadVehicles error: $e");
      // Error pe local se dikhao
      if (vehicleList.isEmpty) {
        final storedParentId = await SecureStorage.getParentAccountId();
        final parentId = int.tryParse(storedParentId ?? '');
        if (parentId != null) await _loadFromLocal(parentId);
        filteredList.assignAll(vehicleList);
      }
    } finally {
      isLoading.value = false;
    }
  }

  // ── Local DB se load ─────────────────────────────────────────────────────
  Future<void> _loadFromLocal(int parentId) async {
    try {
      // SQLite se try karo
      final rows = await LocalDatabaseService.getVehicles(
        parentAccountId: parentId,
      );

      if (rows.isNotEmpty) {
        final vehicles = rows.map((r) {
          // data column mein poora JSON save hai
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
        print("📦 SQLite vehicles: ${vehicles.length}");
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
        print("📦 SharedPrefs vehicles: ${vehicles.length}");
      }
    } catch (e) {
      print("⚠️ Local vehicle load error: $e");
    }
  }

  // ════════════════════════════════════════════════════════════════════════════
  // 🔄 REFRESH
  // ════════════════════════════════════════════════════════════════════════════

  Future<void> refreshVehicles() async => await loadVehicles();

  // ════════════════════════════════════════════════════════════════════════════
  // 🔍 SEARCH
  // ════════════════════════════════════════════════════════════════════════════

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

  // ════════════════════════════════════════════════════════════════════════════
  // 🎯 FILTER
  // ════════════════════════════════════════════════════════════════════════════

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

  // ════════════════════════════════════════════════════════════════════════════
  // 📌 SELECTION DIALOG
  // ════════════════════════════════════════════════════════════════════════════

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

  // ════════════════════════════════════════════════════════════════════════════
  // 📋 FILTER LISTS
  // ════════════════════════════════════════════════════════════════════════════

  List<String> get typeList =>
      vehicleList.map((e) => e.typeName ?? '').toSet().toList();
  List<String> get makeList =>
      vehicleList.map((e) => e.manufacturerName ?? '').toSet().toList();
  List<String> get modelList =>
      vehicleList.map((e) => e.modelName ?? '').toSet().toList();

  // ════════════════════════════════════════════════════════════════════════════
  // 🔧 HELPERS
  // ════════════════════════════════════════════════════════════════════════════

  Map<String, dynamic> _vehicleToMap(AccountVehicleModel v, int parentId) => {
    'vehicleId': v.vehicleId,
    'vehicleNumber': v.vehicleNumber ?? '',
    'vehicleType': v.typeName ?? '',
    'locationId': v.locationId,
    'parentAccountId': parentId,
    'data': jsonEncode(v.toJson()),
  };
}
