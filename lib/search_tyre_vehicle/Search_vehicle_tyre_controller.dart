import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:emtrack/inspection/vehicle_inspe_controller.dart';
import 'package:emtrack/inspection/vehicle_inspe_view.dart';
import 'package:emtrack/views/inspect_tyre_view.dart';
import 'package:emtrack/inspection/vehicle_inspe_model.dart';
import 'package:emtrack/search_tyre_vehicle/vehicle_item_model.dart';
import 'package:emtrack/search_tyre_vehicle/tire_item_model.dart';
import 'package:emtrack/search_tyre_vehicle/search_api_service.dart';
import 'package:emtrack/services/offline_hive_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class SearchVehicleTyreController extends GetxController {
  final SearchApi api = SearchApi();

  static Future<bool> _isOnline() async {
    final results = await Connectivity().checkConnectivity();
    return results.any((r) => r != ConnectivityResult.none);
  }

  RxInt selectedTab = 0.obs;
  RxString searchText = ''.obs;

  RxList<VehicleItem> vehicles    = <VehicleItem>[].obs;
  RxList<TireItem> tyres          = <TireItem>[].obs;
  RxList<VehicleItem> recentVehicles = <VehicleItem>[].obs;
  RxList<TireItem> recentTyres    = <TireItem>[].obs;
  RxList<dynamic> visibleList     = <dynamic>[].obs;

  RxBool isLoading = false.obs;

  bool _isNavigating = false;

  @override
  void onInit() {
    super.onInit();
    loadData();
    loadRecentFromStorage();
  }

  Future<void> loadData() async {
    try {
      isLoading.value = true;
      final String? accountIdStr = await SecureStorage.getParentAccountId();
      if (accountIdStr == null || accountIdStr.isEmpty) return;

      final int? accountId = int.tryParse(accountIdStr);
      if (accountId == null) return;

      final online = await _isOnline();

      if (online) {
        // ── ONLINE: API se fetch ─────────────────────────
        try {
          vehicles.value = await api.fetchVehicles(accountId);
          tyres.value    = await api.fetchTyres(accountId);
          print("✅ Vehicles loaded: ${vehicles.length}");
          print("✅ Tyres loaded: ${tyres.length}");
        } catch (e) {
          print("⚠️ Online fetch failed, falling back to Hive: $e");
          _loadFromHive(accountId);
        }
      } else {
        // ── OFFLINE: Hive se load ────────────────────────
        print("🔌 Offline — Hive se vehicles/tyres load kar rahe hain...");
        _loadFromHive(accountId);
        Get.snackbar(
          'Offline Mode',
          'Showing cached data',
          backgroundColor: Colors.orange.shade700,
          colorText: Colors.white,
          duration: const Duration(seconds: 2),
        );
      }

      updateVisibleList();
    } catch (e) {
      print("❌ loadData Error: $e");
    } finally {
      isLoading.value = false;
    }
  }

  /// Hive cache se vehicles + tyres load karo
  void _loadFromHive(int accountId) {
    // Vehicles
    final hiveVehicles = OfflineHiveService.getVehicles(parentAccountId: accountId);
    vehicles.value = hiveVehicles.map((h) => VehicleItem(
      vehicleId:    h.vehicleId,
      vehicleNumber: h.vehicleNumber,
      parentAccountId: accountId,
      manufacturer: h.manufacturerName,
      typeName:     h.typeName,
      modelName:    h.modelName,
      tireSize:     null,
      mileageType:  null,
      currentHours: null,
      currentMiles: null,
    )).toList();
    print("📦 Hive vehicles: ${vehicles.length}");

    // Tyres
    final hiveTyres = OfflineHiveService.getAllTyres(parentAccountId: accountId);
    tyres.value = hiveTyres.map((h) => TireItem(
      tireId:            h.tireId,
      tireSerialNo:      h.serialNumber ?? '',
      manufacturerName:  h.manufacturerName ?? '',
      sizeName:          h.tireSizeName ?? '',
      typeName:          h.tireTypeName ?? h.typeName ?? '',
      currentHours:      h.currentHours ?? 0.0,
      currentMiles:      h.currentMiles ?? 0.0,
      currentTreadDepth: h.currentTreadDepth ?? 0.0,
      percentageWorn:    0.0,
      wheelPosition:     h.wheelPosition ?? '',
      dispositionName:   h.dispositionName ?? '',
      vehicleNumber:     '',
      vehicleId:         h.vehicleId,
      outsideTread:      h.outsideTread,
      insideTread:       h.insideTread,
      currentPressure:   h.currentPressure,
      wearConditionId:   h.wearConditionId,   // ✅
      casingConditionId: h.casingConditionId, // ✅
    )).toList();      print("📦 Hive tyres: ${tyres.length}");
  }

  Future<void> loadRecentFromStorage() async {
    try {
      final savedVehiclesStr = await SecureStorage.getVehicle();
      if (savedVehiclesStr != null && savedVehiclesStr.isNotEmpty) {
        final List decoded = jsonDecode(savedVehiclesStr);
        recentVehicles.value = decoded.map((e) => VehicleItem.fromJson(e)).toList();
      }

      final savedTyresStr = await SecureStorage.getTyre();
      if (savedTyresStr != null && savedTyresStr.isNotEmpty) {
        final List decoded = jsonDecode(savedTyresStr);
        recentTyres.value = decoded.map((e) => TireItem.fromJson(e)).toList();
      }
    } catch (e) {
      print("⚠️ loadRecentFromStorage error: $e");
    }
  }

  Future<void> _saveRecentVehicles() async {
    final list = recentVehicles.map((e) => e.toJson()).toList();
    await SecureStorage.saveVehicle(jsonEncode(list));
  }

  Future<void> _saveRecentTyres() async {
    final list = recentTyres.map((e) => e.toJson()).toList();
    await SecureStorage.saveTyre(jsonEncode(list));
  }

  void switchTab(int index) {
    selectedTab.value = index;
    searchText.value  = '';
    updateVisibleList();
  }

  void onSearch(String value) {
    searchText.value = value;
    updateVisibleList();
  }

  void updateVisibleList() {
    final query = searchText.value.toLowerCase().trim();

    if (selectedTab.value == 0) {
      // ✅ Vehicle search — vehicleNumber, manufacturer, typeName, modelName se
      if (query.isEmpty) {
        visibleList.value = List.from(vehicles);
      } else {
        visibleList.value = vehicles.where((v) {
          return (v.vehicleNumber ?? '').toLowerCase().contains(query) ||
              (v.manufacturer  ?? '').toLowerCase().contains(query) ||
              (v.typeName      ?? '').toLowerCase().contains(query) ||
              (v.modelName     ?? '').toLowerCase().contains(query);
        }).toList();
      }
    } else {
      // ✅ Tyre search — tireSerialNo se
      if (query.isEmpty) {
        visibleList.value = List.from(tyres);
      } else {
        visibleList.value = tyres.where((t) {
          return (t.tireSerialNo ?? '').toLowerCase().contains(query);
        }).toList();
      }
    }

    print("🔍 Search '$query' → ${visibleList.length} results");
  }

  void selectItem(dynamic item) {
    if (selectedTab.value == 0) {
      final vehicle = item as VehicleItem;

      if (!recentVehicles.any((e) => e.vehicleId == vehicle.vehicleId)) {
        recentVehicles.add(vehicle);
        _saveRecentVehicles();
      }

      if (!_isNavigating) {
        _isNavigating = true;
        Get.back();

        // ✅ Controller force delete karo
        if (Get.isRegistered<VehicleInspeController>()) {
          Get.delete<VehicleInspeController>(force: true);
        }

        Get.to(
              () => VehicleInspeView(),
          arguments: vehicle.vehicleId,
        )?.then((_) => _isNavigating = false);
      }
    } else {
      final tyre = item as TireItem;

      if (!recentTyres.any((e) => e.tireId == tyre.tireId)) {
        recentTyres.add(tyre);
        _saveRecentTyres();
      }

      if (!_isNavigating) {
        _isNavigating = true;

        // ✅ FIX Bug 1 & 2: Hive se fresh data lo taaki pichli inspect ke updated
        // outsideTread/insideTread/currentPressure reflect ho
        InstalledTire passingData;
        final hiveT = (tyre.tireId != null && tyre.tireId! > 0)
            ? OfflineHiveService.getTyreById(tyre.tireId!)
            : null;

        if (hiveT != null) {
          // Fresh values Hive se
          passingData = InstalledTire(
            tireId:            hiveT.tireId,
            tireSerialNo:      hiveT.serialNumber ?? tyre.tireSerialNo,
            wheelPosition:     hiveT.wheelPosition ?? tyre.wheelPosition,
            currentHours:      hiveT.currentHours ?? tyre.currentHours,
            currentMiles:      hiveT.currentMiles ?? tyre.currentMiles,
            currentTreadDepth: hiveT.currentTreadDepth ?? tyre.currentTreadDepth,
            percentageWorn:    tyre.percentageWorn,
            vehicleId:         hiveT.vehicleId ?? tyre.vehicleId ?? 0,
            brandNo:           tyre.vehicleNumber,
            inspectionDate:    tyre.inspectionDate,
            outsideTread:      hiveT.outsideTread ?? tyre.outsideTread ?? 0.0,
            insideTread:       hiveT.insideTread  ?? tyre.insideTread  ?? 0.0,
            currentPressure:   hiveT.currentPressure ?? tyre.currentPressure ?? 0.0,
            originalTread:     hiveT.originalTread ?? tyre.originalTread ?? 0.0,
            removeAt:          hiveT.removeAt ?? tyre.removeAt ?? 0.0,
            wearConditionId:   hiveT.wearConditionId   ?? tyre.wearConditionId,
            casingConditionId: hiveT.casingConditionId ?? tyre.casingConditionId,
          );
          print('📦 SearchTyre → InspectTyre: Hive se fresh data loaded for tireId=${hiveT.tireId}');
        } else {
          // Fallback: TireItem se (pehle wala behavior)
          passingData = InstalledTire(
            tireId:            tyre.tireId,
            tireSerialNo:      tyre.tireSerialNo,
            wheelPosition:     tyre.wheelPosition,
            currentHours:      tyre.currentHours,
            currentMiles:      tyre.currentMiles,
            currentTreadDepth: tyre.currentTreadDepth,
            percentageWorn:    tyre.percentageWorn,
            vehicleId:         tyre.vehicleId ?? 0,
            brandNo:           tyre.vehicleNumber,
            inspectionDate:    tyre.inspectionDate,
            outsideTread:      tyre.outsideTread ?? 0.0,
            insideTread:       tyre.insideTread ?? 0.0,
            currentPressure:   tyre.currentPressure ?? 0.0,
            originalTread:     tyre.originalTread ?? 0.0,
            removeAt:          tyre.removeAt ?? 0.0,
            wearConditionId:   tyre.wearConditionId,
            casingConditionId: tyre.casingConditionId,
          );
        }

        Get.back();
        Get.to(() => InspectTyreView(), arguments: passingData)
            ?.then((_) {
          _isNavigating = false;
          // ✅ FIX Bug 2: Inspect se wapas aane ke baad Hive se fresh list reload karo
          // Taaki visibleList mein updated tread/pressure values dikhein
          loadData();
        });
      }
    }    }

  void removeRecentVehicle(VehicleItem item) {
    recentVehicles.removeWhere((e) => e.vehicleId == item.vehicleId);
    _saveRecentVehicles();
  }

  void removeRecentTyre(TireItem item) {
    recentTyres.removeWhere((e) => e.tireId == item.tireId);
    _saveRecentTyres();
  }

  void clearSearch() {
    searchText.value = '';
    updateVisibleList();
  }
}