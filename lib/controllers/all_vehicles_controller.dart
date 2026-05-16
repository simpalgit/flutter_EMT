import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:emtrack/inspection/vehicle_inspe_service.dart';
import 'package:emtrack/services/all_vehicles_services.dart';
import 'package:emtrack/services/tyre_view_service.dart';
import 'package:emtrack/services/update_vehicle_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../l10n/app_localizations.dart';
import '../models/all_vehicle_account_model.dart';
import '../services/offline_hive_service.dart';
import '../utils/network_helper.dart';

class AllVehicleController extends GetxController {
  final AllVehicleService _service = AllVehicleService();

  final RxList<AccountVehicleModel> vehicleList = <AccountVehicleModel>[].obs;
  final RxList<AccountVehicleModel> filteredList = <AccountVehicleModel>[].obs;
  final TextEditingController searchController = TextEditingController();
  AppLocalizations get l10n => AppLocalizations.of(Get.context!);

  final RxString searchText = ''.obs;
  final RxBool isFilterApplied = false.obs;
  final RxBool isLoading = false.obs;
  final RxBool isOffline = false.obs;

  final RxString selectedType = ''.obs;
  final RxString selectedMake = ''.obs;
  final RxString selectedModel = ''.obs;
  final RxString tempValue = ''.obs;

  StreamSubscription? _connectivitySub;

  @override
  void onInit() {
    super.onInit();
    loadVehicles();

    // Auto-refresh jab internet aaye
    _connectivitySub = Connectivity().onConnectivityChanged.listen((results) {
      final online = results.any((r) => r != ConnectivityResult.none);
      if (online && isOffline.value) {
        print('AllVehicle: Internet aaya — auto refresh...');
        loadVehicles();
      }
    });
  }

  Future<void> loadVehicles() async {
    searchController.clear(); // UI text clear
    searchText.value = ''; // Logic search clear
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

      // ✅ FIX: Home ke saath same locationId filter lagao
      // Home dashboard bhi locationId se filter karta hai — dono mein same count aaye
      final String? rawLocationId = await SecureStorage.getLocationId();
      int? locationIdFilter;
      if (rawLocationId != null && rawLocationId.isNotEmpty) {
        final match = RegExp(r'^(\d+)').firstMatch(rawLocationId);
        if (match != null) {
          locationIdFilter = int.tryParse(match.group(1)!);
          if (locationIdFilter == 0) locationIdFilter = null; // 0 = no filter
        }
      }

      final online = await NetworkHelper.hasInternet();

      if (online) {
        // ONLINE: API se fetch + Hive mein cache
        isOffline.value = false;
        final data = await _service.getVehiclesByAccount(
          parentAccountId: parentId,
        );
        print("API vehicles: ${data.length}");

        // Hive cache update
        await OfflineHiveService.saveVehicles(
          data.map((v) => v.toJson()..['parentAccountId'] = parentId).toList(),
        );

        // ✅ FIX: LocationId filter lagao — Home ke vehicleCount se match karega
        final filtered = (locationIdFilter != null && locationIdFilter > 0)
            ? data.where((v) => v.locationId == locationIdFilter).toList()
            : data;
        print("Filtered vehicles (locationId=$locationIdFilter): ${filtered.length}");

        vehicleList.assignAll(filtered);

        // ✅ Background mein saare vehicles ki inspection + detail cache karo
        // (full data se — filtered nahi, taaki offline bhi kaam kare)
        _preCacheAllVehicles(data);
      } else {
        // OFFLINE: Hive se load
        isOffline.value = true;
        print("Offline — Hive se vehicles load...");
        final cached = OfflineHiveService.getVehicles(
          parentAccountId: parentId,
        );
        print("Hive vehicles: ${cached.length}");

        final converted = cached
            .map(
              (h) => AccountVehicleModel(
            vehicleId: h.vehicleId,
            vehicleNumber: h.vehicleNumber,
            typeName: h.typeName,
            modelName: h.modelName,
            axleConfig: h.axleConfig,
            manufacturerName: h.manufacturerName,
            tireCount: h.tireCount,
            locationId: h.locationId,
            assetNumber: null,
            currentHours: null,
            currentMiles: null,
            lastRead: null,
            isPendingSync: h.isPendingSync,
          ),
        )
            .toList();

        // ✅ FIX: Offline mein bhi locationId filter
        final filteredOffline = (locationIdFilter != null && locationIdFilter > 0)
            ? converted.where((v) => v.locationId == locationIdFilter).toList()
            : converted;

        vehicleList.assignAll(filteredOffline);

        // Get.snackbar(
        //   cached.isEmpty ? "Offline" : "Offline Mode",
        //   cached.isEmpty
        //       ? "No cached data. Connect to internet first."
        //       : "Showing cached data (${cached.length} vehicles)",
        //   backgroundColor: Colors.orange.shade700,
        //   colorText: Colors.white,
        //   duration: const Duration(seconds: 2),
        // );
      }

      // Filter/search maintain karo
      if (searchText.value.isNotEmpty) {
        onSearch(searchText.value);
      } else if (isFilterApplied.value) {
        applyFilter();
      } else {
        filteredList.assignAll(vehicleList);
      }
    } catch (e) {
      print("loadVehicles error: $e");
      await _loadFromHiveFallback();
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _loadFromHiveFallback() async {
    try {
      final String? storedParentId = await SecureStorage.getParentAccountId();
      if (storedParentId == null) return;
      final int? parentId = int.tryParse(storedParentId);
      if (parentId == null) return;

      final cached = OfflineHiveService.getVehicles(parentAccountId: parentId);
      if (cached.isNotEmpty) {
        final converted = cached
            .map(
              (h) => AccountVehicleModel(
            vehicleId: h.vehicleId,
            vehicleNumber: h.vehicleNumber,
            typeName: h.typeName,
            modelName: h.modelName,
            axleConfig: h.axleConfig,
            manufacturerName: h.manufacturerName,
            tireCount: h.tireCount,
            locationId: h.locationId,
            assetNumber: null,
            currentHours: null,
            currentMiles: null,
            lastRead: null,
            isPendingSync: h.isPendingSync,
          ),
        )
            .toList();
        vehicleList.assignAll(converted);
        filteredList.assignAll(converted);
        isOffline.value = true;
        // Get.snackbar("Offline Mode", "Showing cached data",
        //     backgroundColor: Colors.orange.shade700, colorText: Colors.white);
      } else {
        Get.snackbar(
          'Error',
          'Failed to load vehicles. Check your connection.',
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
      }
    } catch (_) {}
  }

  Future<void> refreshVehicles() async => await loadVehicles();

  /// Background mein saare vehicles ki inspection + detail cache karo
  /// Taaki offline mein bhi View + Inspect kaam kare
  Future<void> _preCacheAllVehicles(List<AccountVehicleModel> vehicles) async {
    print('🔄 Background pre-cache start: ${vehicles.length} vehicles');
    final inspeService = VehicleInspeService();
    final vehicleService = UpdateVehicleService();
    final tyreViewService = TyreViewService();
    final prefs = await SharedPreferences.getInstance(); // ← ADD

    for (final v in vehicles) {
      if (v.vehicleId == null) continue;
      try {
        // ✅ CHECK: Kya yeh vehicle recently submit hua hai?
        // Agar haan toh 5 minute tak cache overwrite mat karo
        final protectedKey = 'cache_protected_${v.vehicleId}';
        final protectedAt = prefs.getInt(protectedKey);
        if (protectedAt != null) {
          final diff = DateTime.now().millisecondsSinceEpoch - protectedAt;
          if (diff < 300000) {
            // 5 minute = 300000ms
            print('  🔒 Skipped — cache protected: vehicleId=${v.vehicleId}');
            await Future.delayed(const Duration(milliseconds: 300));
            continue; // ← Is vehicle ko skip karo
          } else {
            // 5 min baad protection hatao
            await prefs.remove(protectedKey);
          }
        }

        // 1. Inspection cache
        if (!OfflineHiveService.hasInspectionCache(v.vehicleId.toString())) {
          await inspeService.getInspectionRecord(v.vehicleId.toString());
          print('  ✅ Inspection cached: ${v.vehicleId}');
        }
        // 2. Vehicle detail cache
        if (!OfflineHiveService.hasVehicleDetailCache(v.vehicleId!)) {
          await vehicleService.getVehicleById(v.vehicleId!);
          print('  ✅ Vehicle detail cached: ${v.vehicleId}');
        }
        // 3. Tyre detail cache
        final vehicleTyres = OfflineHiveService.getTyresByVehicle(v.vehicleId!);
        for (final t in vehicleTyres) {
          if (t.tireId <= 0) continue;
          if (!OfflineHiveService.hasTireDetailCache(t.tireId)) {
            await tyreViewService.fetchTyreDetailsById(t.tireId);
            print('  ✅ Tyre detail cached: tireId=${t.tireId}');
            await Future.delayed(const Duration(milliseconds: 200));
          }
        }

        await Future.delayed(const Duration(milliseconds: 300));
      } catch (e) {
        print('  ⚠️ Pre-cache failed for vehicleId=${v.vehicleId}: $e');
      }
    }
    print('✅ Background pre-cache complete');
  }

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
          TextButton(onPressed: () => Get.back(), child: Text(l10n.cancel)),
          ElevatedButton(
            onPressed: () {
              selectedValue.value = tempValue.value;
              Get.back();
            },
            child: Text(l10n.ok),
          ),
        ],
      ),
    );
  }

  @override
  void onClose() {
    _connectivitySub?.cancel();
    super.onClose();
  }
}