import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:emtrack/routes/app_pages.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../models/tyre_model.dart';
import '../services/tyre_service.dart';
import '../services/offline_hive_service.dart';
import '../utils/network_helper.dart';
import '../views/tyre_view.dart';

class SearchInstallTireController extends GetxController {
  final TyreService service = TyreService();

  final RxBool isLoading   = false.obs;
  final RxBool isOffline   = false.obs;

  final RxList<TyreModel> allTyres     = <TyreModel>[].obs;
  final RxList<TyreModel> visibleTyres = <TyreModel>[].obs;

  final RxString searchText = ''.obs;

  StreamSubscription? _connectivitySub;

  @override
  void onInit() {
    super.onInit();
    fetchInventoryTyres();

    // Auto-refresh jab internet aaye
    _connectivitySub = Connectivity().onConnectivityChanged.listen((results) {
      final online = results.any((r) => r != ConnectivityResult.none);
      if (online && isOffline.value) {
        print('SearchInstall: Internet aaya — auto refresh...');
        fetchInventoryTyres();
      }
    });
  }

  Future<void> fetchInventoryTyres() async {
    isLoading.value = true;
    try {
      final parentAccountId = await SecureStorage.getParentAccountId();
      if (parentAccountId == null || parentAccountId.isEmpty) {
        Get.snackbar("Error", "Parent account not selected");
        return;
      }
      final int accId = int.parse(parentAccountId);
      final online = await NetworkHelper.hasInternet();

      List<TyreModel> inventoryTyres;

      if (online) {
        // ONLINE: API se fetch + Hive mein cache
        isOffline.value = false;
        final tyres = await service.getTyresByAccount(accId);

        // Hive cache update (saare tyres save karo)
        await OfflineHiveService.saveTyres(
          tyres.map((t) => {
            'tireId':            t.tireId ?? 0,
            'parentAccountId':   accId,
            'locationId':        0,
            'serialNumber':      t.tireSerialNo,
            'manufacturerName':  t.manufacturerName,
            'tireSizeName':      t.sizeName,
            'tireTypeName':      t.typeName,
            'dispositionId':     t.dispositionId,
            'dispositionName':   t.dispositionName,
            'dispositionGroupId':t.dispositionGroupId,
            'vehicleId':         t.vehicleId,
            'wheelPosition':     t.wheelPosition,
            'typeName':          t.typeName,
            'outsideTread':      t.outsideTread,
            'insideTread':       t.insideTread,
            'currentPressure':   t.currentPressure,
            'currentTreadDepth': t.currentTreadDepth,
            'brandNo':           t.brandNo,
            'tireStatusName':    t.tireStatusName,
            'percentageWorn':    t.percentageWorn,
            'originalTread':     t.originalTread,
            // ✅ YEH DO ADD KARO
            'currentHours':      t.currentHours,
            'currentMiles':      t.currentMiles,
          }).toList(),
        );
        // Inventory filter apply karo
        inventoryTyres = tyres.where((t) {
          final groupId  = t.dispositionGroupId ?? 0;
          final dispId   = t.dispositionId ?? 0;
          final dispName = (t.dispositionName ?? '').toLowerCase().trim();
          final isInventory = groupId == 1 || dispId == 8 || dispName == 'inventory';
          final notInstalled = dispName != 'installed' && dispId != 7;
          return isInventory && notInstalled;
        }).toList();

        print("API inventory tyres: ${inventoryTyres.length}");

        // ✅ FIX: Offline pending tyres bhi inventory mein add karo (jab online ho tab bhi)
        // Ye woh tyres hain jo offline create hue the aur abhi sync nahi hue
        final cached = OfflineHiveService.getAllTyres(parentAccountId: accId);
        final pendingTyres = cached.where((h) => h.isPendingSync == true).toList();
        if (pendingTyres.isNotEmpty) {
          print("Pending offline tyres: ${pendingTyres.length}");
          final pendingConverted = pendingTyres.map((h) => TyreModel(
            tireId:            h.tireId,
            tireSerialNo:      h.serialNumber,
            brandNo:           h.brandNo,
            sizeName:          h.tireSizeName,
            typeName:          h.tireTypeName ?? h.typeName,
            tireStatusName:    h.tireStatusName,
            vehicleId:         h.vehicleId,
            vehicleNumber:     null,
            wheelPosition:     h.wheelPosition,
            dispositionId:     h.dispositionId,
            dispositionName:   h.dispositionName,
            dispositionGroupId:h.dispositionGroupId,
            manufacturerName:  h.manufacturerName,
            currentTreadDepth: h.currentTreadDepth,
            outsideTread:      h.outsideTread,
            insideTread:       h.insideTread,
            currentPressure:   h.currentPressure,
            percentageWorn:    h.percentageWorn,
            originalTread:     h.originalTread,
            inspectionDate:    null,
          )).toList();
          // Duplicate avoid karo (tireId ke basis pe)
          final existingIds = inventoryTyres.map((t) => t.tireId).toSet();
          final newPending = pendingConverted.where((t) => !existingIds.contains(t.tireId)).toList();
          inventoryTyres = [...inventoryTyres, ...newPending];
          print("Total inventory tyres (with pending): ${inventoryTyres.length}");
        }
      } else {
        // OFFLINE: Hive se load
        isOffline.value = true;
        print("SearchInstall: Offline — Hive se load...");

        final cached = OfflineHiveService.getInventoryTyres(parentAccountId: accId);
        print("Hive inventory tyres: ${cached.length}");

// ✅ NAYA — currentHours, currentMiles, currentTreadDepth bhi add karo
        inventoryTyres = cached.map((h) => TyreModel(
          tireId:            h.tireId,
          tireSerialNo:      h.serialNumber,
          brandNo:           h.brandNo,
          sizeName:          h.tireSizeName,
          typeName:          h.tireTypeName ?? h.typeName,
          tireStatusName:    (h.tireStatusName != null && h.tireStatusName!.isNotEmpty)
              ? h.tireStatusName
              : (h.dispositionName != null && h.dispositionName!.isNotEmpty)
              ? h.dispositionName
              : 'Inventory',
          vehicleId:         h.vehicleId,
          vehicleNumber:     null,
          wheelPosition:     h.wheelPosition,
          dispositionId:     h.dispositionId,
          dispositionName:   h.dispositionName,
          dispositionGroupId:h.dispositionGroupId,
          manufacturerName:  h.manufacturerName,
          currentTreadDepth: h.currentTreadDepth,
          outsideTread:      h.outsideTread,
          insideTread:       h.insideTread,
          currentPressure:   h.currentPressure,
          percentageWorn:    h.percentageWorn,
          originalTread:     h.originalTread,
          // ✅ YEH DO ADD KARO
          currentHours:      h.currentHours,
          currentMiles:      h.currentMiles,
          inspectionDate:    null,
        )).toList();
        // Get.snackbar(
        //   cached.isEmpty ? "Offline" : "Offline Mode",
        //   cached.isEmpty
        //       ? "No cached data. Connect to internet first."
        //       : "Showing cached data (${cached.length} inventory tyres)",
        //   backgroundColor: Colors.orange.shade700,
        //   colorText: Colors.white,
        //   duration: const Duration(seconds: 2),
        // );
      }

      allTyres.assignAll(inventoryTyres);
      visibleTyres.assignAll(inventoryTyres);

      // Search maintain karo
      if (searchText.value.isNotEmpty) {
        onSearch(searchText.value);
      }
    } catch (e) {
      print("fetchInventoryTyres error: $e");
      await _loadFromHiveFallback();
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _loadFromHiveFallback() async {
    try {
      final parentAccountId = await SecureStorage.getParentAccountId();
      if (parentAccountId == null) return;
      final int accId = int.parse(parentAccountId);

      final cached = OfflineHiveService.getInventoryTyres(parentAccountId: accId);
      if (cached.isNotEmpty) {
        final converted = cached.map((h) => TyreModel(
          tireId:            h.tireId,
          tireSerialNo:      h.serialNumber,
          brandNo:           h.brandNo,            // ✅ FIX: brandNo
          sizeName:          h.tireSizeName,        // ✅ FIX: tireSizeName → sizeName
          typeName:          h.tireTypeName ?? h.typeName,
          tireStatusName:    (h.tireStatusName != null && h.tireStatusName!.isNotEmpty)
              ? h.tireStatusName
              : (h.dispositionName != null && h.dispositionName!.isNotEmpty)
              ? h.dispositionName
              : 'Inventory',
          vehicleId:         h.vehicleId,
          vehicleNumber:     null,
          wheelPosition:     h.wheelPosition,
          dispositionId:     h.dispositionId,
          dispositionName:   h.dispositionName,
          dispositionGroupId:h.dispositionGroupId,
          manufacturerName:  h.manufacturerName,
          currentTreadDepth: h.currentTreadDepth,
          outsideTread:      h.outsideTread,
          insideTread:       h.insideTread,
          currentPressure:   h.currentPressure,
          percentageWorn:    h.percentageWorn,
          originalTread:     h.originalTread,
          currentHours:      h.currentHours,
          currentMiles:      h.currentMiles,
          inspectionDate:    null,
        )).toList();
        allTyres.assignAll(converted);
        visibleTyres.assignAll(converted);
        isOffline.value = true;

      } else {
        Get.snackbar("Error", "Failed to load inventory. Check your connection.",
            backgroundColor: Colors.red, colorText: Colors.white);
      }
    } catch (_) {}
  }

  void onSearch(String value) {
    searchText.value = value;
    if (value.trim().isEmpty) {
      visibleTyres.assignAll(allTyres);
      return;
    }
    final query = value.toLowerCase();
    visibleTyres.assignAll(
      allTyres.where((t) {
        return (t.tireSerialNo ?? '').toLowerCase().contains(query) ||
            (t.sizeName ?? '').toLowerCase().contains(query) ||
            (t.vehicleNumber ?? '').toLowerCase().contains(query) ||
            (t.manufacturerName ?? '').toLowerCase().contains(query);
      }).toList(),
    );
  }

  void openBottomSheet(TyreModel tyre) {
    Get.bottomSheet(
      Container(
        padding: const EdgeInsets.all(20),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: const Center(child: Text('View')),
              onTap: () { Get.back(); Get.to(() => TyreView(), arguments: tyre.tireId); },
            ),
            ListTile(
              title: const Center(child: Text('Edit')),
              onTap: () { Get.back(); Get.toNamed(AppPages.EDIT_TIRE_SCREEN, arguments: tyre.tireId); },
            ),
            ListTile(
              title: const Center(child: Text('Clone')),
              onTap: () { Get.back(); Get.toNamed(AppPages.CREATE_TYRE); },
            ),
          ],
        ),
      ),
    );
  }

  @override
  void onClose() {
    _connectivitySub?.cancel();
    super.onClose();
  }
}