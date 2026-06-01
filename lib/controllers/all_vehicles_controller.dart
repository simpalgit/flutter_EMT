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
import 'package:emtrack/utils/app_logger.dart';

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

  // ✅ RxList — view mein directly pass ho sakte hain, Obx bhi react karega
  final RxList<String> typeList = <String>[].obs;
  final RxList<String> makeList = <String>[].obs;
  final RxList<String> modelList = <String>[].obs;

  StreamSubscription? _connectivitySub;

  @override
  void onInit() {
    super.onInit();
    loadVehicles();
    _connectivitySub = Connectivity().onConnectivityChanged.listen((results) {
      final online = results.any((r) => r != ConnectivityResult.none);
      if (online && isOffline.value) {
        AppLogger.d('AllVehicle: Internet aaya — auto refresh...');
        loadVehicles();
      }
    });
  }

  // ── vehicleList set hone ke baad filter lists populate karo ───────────────
  void _refreshFilterLists() {
    typeList.assignAll(
      vehicleList
          .map((e) => e.typeName ?? '')
          .where((e) => e.isNotEmpty)
          .toSet()
          .toList()
        ..sort(),
    );
    makeList.assignAll(
      vehicleList
          .map((e) => e.manufacturerName ?? '')
          .where((e) => e.isNotEmpty)
          .toSet()
          .toList()
        ..sort(),
    );
    modelList.assignAll(
      vehicleList
          .map((e) => e.modelName ?? '')
          .where((e) => e.isNotEmpty)
          .toSet()
          .toList()
        ..sort(),
    );
  }

  Future<void> loadVehicles() async {
    searchController.clear();
    searchText.value = '';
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

      final String? rawLocationId = await SecureStorage.getLocationId();
      int? locationIdFilter;
      if (rawLocationId != null && rawLocationId.isNotEmpty) {
        final match = RegExp(r'^(\d+)').firstMatch(rawLocationId);
        if (match != null) {
          locationIdFilter = int.tryParse(match.group(1)!);
          if (locationIdFilter == 0) locationIdFilter = null;
        }
      }

      final online = await NetworkHelper.hasInternet();

      if (online) {
        isOffline.value = false;
        final data = await _service.getVehiclesByAccount(
          parentAccountId: parentId,
        );
        AppLogger.d("API vehicles: ${data.length}");

        await OfflineHiveService.saveVehicles(
          data.map((v) => v.toJson()..['parentAccountId'] = parentId).toList(),
        );

        final filtered = (locationIdFilter != null && locationIdFilter > 0)
            ? data.where((v) => v.locationId == locationIdFilter).toList()
            : data;
        AppLogger.d(
          "Filtered vehicles (locationId=$locationIdFilter): ${filtered.length}",
        );

        vehicleList.assignAll(filtered);
        _refreshFilterLists(); // ✅

        _preCacheAllVehicles(data);
      } else {
        isOffline.value = true;
        AppLogger.d("Offline — Hive se vehicles load...");
        final cached = OfflineHiveService.getVehicles(
          parentAccountId: parentId,
        );
        AppLogger.d("Hive vehicles: ${cached.length}");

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

        final filteredOffline =
            (locationIdFilter != null && locationIdFilter > 0)
            ? converted.where((v) => v.locationId == locationIdFilter).toList()
            : converted;

        vehicleList.assignAll(filteredOffline);
        _refreshFilterLists(); // ✅
      }

      if (searchText.value.isNotEmpty) {
        onSearch(searchText.value);
      } else if (isFilterApplied.value) {
        applyFilter();
      } else {
        filteredList.assignAll(vehicleList);
      }
    } catch (e) {
      AppLogger.d("loadVehicles error: $e");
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
        _refreshFilterLists(); // ✅
        isOffline.value = true;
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

  Future<void> _preCacheAllVehicles(List<AccountVehicleModel> vehicles) async {
    AppLogger.d('🔄 Background pre-cache start: ${vehicles.length} vehicles');
    final inspeService = VehicleInspeService();
    final vehicleService = UpdateVehicleService();
    final tyreViewService = TyreViewService();
    final prefs = await SharedPreferences.getInstance();

    for (final v in vehicles) {
      if (v.vehicleId == null) continue;
      try {
        final protectedKey = 'cache_protected_${v.vehicleId}';
        final protectedAt = prefs.getInt(protectedKey);
        if (protectedAt != null) {
          final diff = DateTime.now().millisecondsSinceEpoch - protectedAt;
          if (diff < 300000) {
            AppLogger.d('  🔒 Skipped — cache protected: vehicleId=${v.vehicleId}');
            await Future.delayed(const Duration(milliseconds: 300));
            continue;
          } else {
            await prefs.remove(protectedKey);
          }
        }

        if (!OfflineHiveService.hasInspectionCache(v.vehicleId.toString())) {
          await inspeService.getInspectionRecord(v.vehicleId.toString());
          AppLogger.d('  ✅ Inspection cached: ${v.vehicleId}');
        }
        if (!OfflineHiveService.hasVehicleDetailCache(v.vehicleId!)) {
          await vehicleService.getVehicleById(v.vehicleId!);
          AppLogger.d('  ✅ Vehicle detail cached: ${v.vehicleId}');
        }
        final vehicleTyres = OfflineHiveService.getTyresByVehicle(v.vehicleId!);
        for (final t in vehicleTyres) {
          if (t.tireId <= 0) continue;
          if (!OfflineHiveService.hasTireDetailCache(t.tireId)) {
            await tyreViewService.fetchTyreDetailsById(t.tireId);
            AppLogger.d('  ✅ Tyre detail cached: tireId=${t.tireId}');
            await Future.delayed(const Duration(milliseconds: 200));
          }
        }
        await Future.delayed(const Duration(milliseconds: 300));
      } catch (e) {
        AppLogger.d('  ⚠️ Pre-cache failed for vehicleId=${v.vehicleId}: $e');
      }
    }
    AppLogger.d('✅ Background pre-cache complete');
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

  @override
  void onClose() {
    _connectivitySub?.cancel();
    super.onClose();
  }
}
