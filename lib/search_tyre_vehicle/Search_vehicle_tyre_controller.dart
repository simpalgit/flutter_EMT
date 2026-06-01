import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:emtrack/controllers/inspect_tyre_controller.dart';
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
import 'package:emtrack/utils/app_logger.dart';

class SearchVehicleTyreController extends GetxController {
  final SearchApi api = SearchApi();

  static Future<bool> _isOnline() async {
    final results = await Connectivity().checkConnectivity();
    return results.any((r) => r != ConnectivityResult.none);
  }

  RxInt selectedTab = 0.obs;
  RxString searchText = ''.obs;

  RxList<VehicleItem> vehicles = <VehicleItem>[].obs;
  RxList<TireItem> tyres = <TireItem>[].obs;
  RxList<VehicleItem> recentVehicles = <VehicleItem>[].obs;
  RxList<TireItem> recentTyres = <TireItem>[].obs;
  RxList<dynamic> visibleList = <dynamic>[].obs;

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
        try {
          vehicles.value = await api.fetchVehicles(accountId);

          final remoteTyres = await api.fetchTyres(accountId);

          // ✅ FIX: API se aaye tyres ko Hive ke saath cross-check karo
          // Agar Hive mein tyre removed hai (vehicleId=null/0 ya dispositionId!=7)
          // toh API result ko override karo — offline remove sync nahi hua hoga abhi
          final hiveTyres = OfflineHiveService.getAllTyres(parentAccountId: accountId);
          final hiveMap = {for (final h in hiveTyres) h.tireId: h};

          tyres.value = remoteTyres.where((t) {
            if (t.vehicleId == null || t.vehicleId == 0) return false;

            // ✅ KEY FIX: Hive mein check karo — agar offline remove pending hai
            // toh is tyre ko "installed" mein mat dikhao
            final hive = hiveMap[t.tireId];
            if (hive != null) {
              final hiveVehicleId = hive.vehicleId;
              final hiveDispId = hive.dispositionId ?? 0;
              // Hive mein vehicleId null/0 hai ya disposition 7 (installed) nahi hai
              // matlab offline remove hua hai jo abhi sync nahi hua
              if ((hiveVehicleId == null || hiveVehicleId == 0) && hiveDispId != 7) {
                AppLogger.d('🚫 SearchFilter: tireId=${t.tireId} API mein installed dikhta hai lekin Hive mein removed — skip');
                return false;
              }
            }

            return true;
          }).toList();

          AppLogger.d("✅ Vehicles loaded: ${vehicles.length}");
          AppLogger.d("✅ Installed Tyres loaded (Online, Hive-filtered): ${tyres.length}");
        } catch (e) {
          AppLogger.d("⚠️ Online fetch failed, falling back to Hive: $e");
          _loadFromHive(accountId);
        }
      } else {
        AppLogger.d("🔌 Offline — Hive se vehicles/tyres load kar rahe hain...");
        _loadFromHive(accountId);
      }

      updateVisibleList();
    } catch (e) {
      AppLogger.d("❌ loadData Error: $e");
    } finally {
      isLoading.value = false;
    }
  }

  void _loadFromHive(int accountId) {
    final hiveVehicles = OfflineHiveService.getVehicles(
      parentAccountId: accountId,
    );
    vehicles.value = hiveVehicles
        .map(
          (h) => VehicleItem(
        vehicleId: h.vehicleId,
        vehicleNumber: h.vehicleNumber,
        parentAccountId: accountId,
        manufacturer: h.manufacturerName,
        typeName: h.typeName,
        modelName: h.modelName,
        tireSize: null,
        mileageType: null,
        currentHours: null,
        currentMiles: null,
      ),
    )
        .toList();
    AppLogger.d("📦 Hive vehicles: ${vehicles.length}");

    final hiveTyres = OfflineHiveService.getAllTyres(
      parentAccountId: accountId,
    );

    // ✅ FIX: '!= 0' to support temporary negative vehicle bindings
    final installedHiveTyres = hiveTyres.where(
          (h) => h.vehicleId != null && h.vehicleId != 0,
    );

    tyres.value = installedHiveTyres
        .map(
          (h) => TireItem(
        tireId: h.tireId,
        tireSerialNo: h.serialNumber ?? '',
        manufacturerName: h.manufacturerName ?? '',
        sizeName: h.tireSizeName ?? '',
        typeName: h.tireTypeName ?? h.typeName ?? '',
        currentHours: h.currentHours ?? 0.0,
        currentMiles: h.currentMiles ?? 0.0,
        currentTreadDepth: h.currentTreadDepth ?? 0.0,
        percentageWorn: 0.0,
        wheelPosition: h.wheelPosition ?? '',
        dispositionName: h.dispositionName ?? '',
        vehicleNumber: '',
        vehicleId: h.vehicleId,
        outsideTread: h.outsideTread,
        middleTread: h.middleTread,
        insideTread: h.insideTread,
        currentPressure: h.currentPressure,
        wearConditionId: h.wearConditionId,
        casingConditionId: h.casingConditionId,
        comments: h.comments,
      ),
    )
        .toList();

    AppLogger.d("📦 Hive installed tyres: ${tyres.length}");
  }

  Future<void> loadRecentFromStorage() async {
    try {
      final savedVehiclesStr = await SecureStorage.getVehicle();
      if (savedVehiclesStr != null && savedVehiclesStr.isNotEmpty) {
        final List decoded = jsonDecode(savedVehiclesStr);
        recentVehicles.value = decoded
            .map((e) => VehicleItem.fromJson(e))
            .toList();
      }

      final savedTyresStr = await SecureStorage.getTyre();
      if (savedTyresStr != null && savedTyresStr.isNotEmpty) {
        final List decoded = jsonDecode(savedTyresStr);

        final List<TireItem> totalRecent = decoded
            .map((e) => TireItem.fromJson(e))
            .toList();

        // ✅ FIX: Recent list mein saved tyres ko Hive se validate karo
        // Agar Hive mein tyre remove ho chuka hai (vehicleId=null/0) toh recent se bhi hatao
        recentTyres.value = totalRecent.where((t) {
          if (t.vehicleId == null || t.vehicleId == 0) return false;

          // Hive mein current state check karo
          if (t.tireId != null && t.tireId! != 0) {
            final hive = OfflineHiveService.getTyreById(t.tireId!);
            if (hive != null) {
              final hiveVehicleId = hive.vehicleId;
              final hiveDispId = hive.dispositionId ?? 0;
              // Removed tyre ko recent list se filter out karo
              if ((hiveVehicleId == null || hiveVehicleId == 0) && hiveDispId != 7) {
                AppLogger.d('🚫 RecentFilter: tireId=${t.tireId} Hive mein removed — recent list se hataya');
                return false;
              }
            }
          }

          return true;
        }).toList();

        // ✅ FIX: Filtered list ko SecureStorage mein bhi update karo (stale entries clean karo)
        if (recentTyres.length != totalRecent.length) {
          await _saveRecentTyres();
        }
      }
    } catch (e) {
      AppLogger.d("⚠️ loadRecentFromStorage error: $e");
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
    searchText.value = '';
    updateVisibleList();
  }

  void onSearch(String value) {
    searchText.value = value;
    updateVisibleList();
  }

  void updateVisibleList() {
    final query = searchText.value.toLowerCase().trim();

    if (selectedTab.value == 0) {
      if (query.isEmpty) {
        visibleList.value = List.from(vehicles);
      } else {
        visibleList.value = vehicles.where((v) {
          return (v.vehicleNumber ?? '').toLowerCase().contains(query) ||
              (v.manufacturer ?? '').toLowerCase().contains(query) ||
              (v.typeName ?? '').toLowerCase().contains(query) ||
              (v.modelName ?? '').toLowerCase().contains(query);
        }).toList();
      }
    } else {
      if (query.isEmpty) {
        visibleList.value = List.from(tyres);
      } else {
        visibleList.value = tyres.where((t) {
          return (t.tireSerialNo ?? '').toLowerCase().contains(query);
        }).toList();
      }
    }

    AppLogger.d("🔍 Search '$query' → ${visibleList.length} results");
  }

  Future<void> selectItem(dynamic item) async {
    if (selectedTab.value == 0) {
      // ─── VEHICLE TAB ───────────────────────────────────────────────────────
      final vehicle = item as VehicleItem;

      if (!recentVehicles.any((e) => e.vehicleId == vehicle.vehicleId)) {
        recentVehicles.add(vehicle);
        _saveRecentVehicles();
      }

      if (!_isNavigating) {
        _isNavigating = true;
        Get.back();

        if (Get.isRegistered<VehicleInspeController>()) {
          Get.delete<VehicleInspeController>(force: true);
        }

        Get.to(
              () => VehicleInspeView(),
          arguments: vehicle.vehicleId,
        )?.then((_) => _isNavigating = false);
      }
    } else {
      // ─── TYRE TAB ─────────────────────────────────────────────────────────
      final tyre = item as TireItem;

      if (!_isNavigating) {
        _isNavigating = true;

        // ✅ BUG 2 FIX: Hive se LATEST data fetch karo (sync ke baad fresh values milein)
        // Pehle fresh Hive data lo, phir InspectTyreController delete karke naya banao
        final freshHiveT = (tyre.tireId != null && tyre.tireId! != 0)
            ? OfflineHiveService.getTyreById(tyre.tireId!)
            : null;

        // ✅ BUG 2 FIX: vehicleId resolve — freshHiveT se pehle, phir tyre se
        int resolvedVehicleId =
        (freshHiveT?.vehicleId != null && freshHiveT!.vehicleId! != 0)
            ? freshHiveT.vehicleId!
            : (tyre.vehicleId != null && tyre.vehicleId! != 0)
            ? tyre.vehicleId!
            : 0;

        String resolvedVehicleNumber = tyre.vehicleNumber ?? '';

        // ✅ vehicleNumber empty hai toh InspectionCache se resolve karo
        if (resolvedVehicleNumber.isEmpty && resolvedVehicleId != 0) {
          try {
            final cached = OfflineHiveService.getInspectionCache(
              resolvedVehicleId.toString(),
            );
            if (cached != null) {
              final jsonMap = jsonDecode(cached) as Map<String, dynamic>;
              final model = jsonMap['model'] as Map<String, dynamic>?;
              resolvedVehicleNumber =
                  model?['vehicleNumber']?.toString() ?? '';
            }
          } catch (e) {
            AppLogger.d('⚠️ vehicleNumber resolve error: $e');
          }
        }

        // ✅ BUG 2 FIX: InstalledTire mein freshHiveT ki latest values use karo
        InstalledTire passingData;
        if (freshHiveT != null) {
          passingData = InstalledTire(
            tireId: freshHiveT.tireId,
            tireSerialNo: freshHiveT.serialNumber ?? tyre.tireSerialNo,
            wheelPosition: freshHiveT.wheelPosition ?? tyre.wheelPosition,
            currentHours: freshHiveT.currentHours ?? tyre.currentHours,
            currentMiles: freshHiveT.currentMiles ?? tyre.currentMiles,
            currentTreadDepth:
            freshHiveT.currentTreadDepth ?? tyre.currentTreadDepth,
            percentageWorn: tyre.percentageWorn,
            vehicleId: resolvedVehicleId,
            brandNo: resolvedVehicleNumber,
            inspectionDate: tyre.inspectionDate,
            outsideTread: freshHiveT.outsideTread ?? tyre.outsideTread ?? 0.0,
            middleTread: freshHiveT.middleTread ?? tyre.middleTread ?? 0.0,
            insideTread: freshHiveT.insideTread ?? tyre.insideTread ?? 0.0,
            currentPressure:
            freshHiveT.currentPressure ?? tyre.currentPressure ?? 0.0,
            originalTread:
            freshHiveT.originalTread ?? tyre.originalTread ?? 0.0,
            removeAt: freshHiveT.removeAt ?? tyre.removeAt ?? 0.0,
            wearConditionId:
            freshHiveT.wearConditionId ?? tyre.wearConditionId,
            casingConditionId:
            freshHiveT.casingConditionId ?? tyre.casingConditionId,
            comments: freshHiveT.comments ?? tyre.comments,
            isFromSearch: true,
          );
        } else {
          passingData = InstalledTire(
            tireId: tyre.tireId,
            tireSerialNo: tyre.tireSerialNo,
            wheelPosition: tyre.wheelPosition,
            currentHours: tyre.currentHours,
            currentMiles: tyre.currentMiles,
            currentTreadDepth: tyre.currentTreadDepth,
            percentageWorn: tyre.percentageWorn,
            vehicleId: resolvedVehicleId,
            brandNo: resolvedVehicleNumber,
            inspectionDate: tyre.inspectionDate,
            outsideTread: tyre.outsideTread ?? 0.0,
            middleTread: tyre.middleTread ?? 0.0,
            insideTread: tyre.insideTread ?? 0.0,
            currentPressure: tyre.currentPressure ?? 0.0,
            originalTread: tyre.originalTread ?? 0.0,
            removeAt: tyre.removeAt ?? 0.0,
            wearConditionId: tyre.wearConditionId,
            casingConditionId: tyre.casingConditionId,
            comments: tyre.comments,
            isFromSearch: true,
          );
        }

        // ✅ BUG 2 FIX: Recent mein bhi latest data save karo (stale search result nahi)
        final tireToSave = freshHiveT != null
            ? TireItem(
          tireId: freshHiveT.tireId,
          tireSerialNo: freshHiveT.serialNumber ?? tyre.tireSerialNo,
          manufacturerName: tyre.manufacturerName,
          sizeName: tyre.sizeName,
          typeName: tyre.typeName,
          currentHours: freshHiveT.currentHours ?? tyre.currentHours,
          currentMiles: freshHiveT.currentMiles ?? tyre.currentMiles,
          currentTreadDepth:
          freshHiveT.currentTreadDepth ?? tyre.currentTreadDepth,
          percentageWorn: tyre.percentageWorn,
          wheelPosition: freshHiveT.wheelPosition ?? tyre.wheelPosition,
          dispositionName: tyre.dispositionName,
          vehicleNumber: resolvedVehicleNumber,
          vehicleId: resolvedVehicleId,
          outsideTread: freshHiveT.outsideTread ?? tyre.outsideTread,
          middleTread: freshHiveT.middleTread ?? tyre.middleTread,
          insideTread: freshHiveT.insideTread ?? tyre.insideTread,
          currentPressure:
          freshHiveT.currentPressure ?? tyre.currentPressure,
          originalTread: freshHiveT.originalTread ?? tyre.originalTread,
          removeAt: freshHiveT.removeAt ?? tyre.removeAt,
          wearConditionId:
          freshHiveT.wearConditionId ?? tyre.wearConditionId,
          casingConditionId:
          freshHiveT.casingConditionId ?? tyre.casingConditionId,
          comments: freshHiveT.comments ?? tyre.comments,
          inspectionDate: tyre.inspectionDate,
        )
            : tyre;

        if (!recentTyres.any((e) => e.tireId == tyre.tireId)) {
          recentTyres.add(tireToSave);
          _saveRecentTyres();
        }
        if (Get.isRegistered<InspectTyreController>()) {
          Get.delete<InspectTyreController>(force: true);
        }

        Get.back();
        Get.to(() => InspectTyreView(), arguments: passingData)?.then((_) {
          _isNavigating = false;
          loadData();
        });
      }
    }
  }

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