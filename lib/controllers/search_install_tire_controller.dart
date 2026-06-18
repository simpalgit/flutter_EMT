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

  final RxBool isLoading = false.obs;
  final RxBool isOffline = false.obs;

  final RxList<TyreModel> allTyres = <TyreModel>[].obs;
  final RxList<TyreModel> visibleTyres = <TyreModel>[].obs;

  final RxString searchText = ''.obs;

  StreamSubscription? _connectivitySub;

  @override
  void onInit() {
    super.onInit();
    fetchInventoryTyres();

    _connectivitySub = Connectivity().onConnectivityChanged.listen((results) {
      final online = results.any((r) => r != ConnectivityResult.none);
      if (online && isOffline.value) {
        fetchInventoryTyres();
      }
    });
  }

  TyreModel _hiveToTyreModel(dynamic h) {
    final double rawOutside = h.outsideTread ?? 0.0;
    final double rawMiddle = h.middleTread ?? h.currentTreadDepth ?? 0.0;
    final double rawInside = h.insideTread ?? 0.0;

    final double bestSingle = rawMiddle > 0
        ? rawMiddle
        : (rawOutside > 0 ? rawOutside : rawInside);

    final double resolvedOutside = rawOutside > 0 ? rawOutside : bestSingle;
    final double resolvedInside = rawInside > 0 ? rawInside : bestSingle;
    final double resolvedMiddle = rawMiddle > 0 ? rawMiddle : bestSingle;

    final double resolvedCtd = resolvedMiddle > 0
        ? resolvedMiddle
        : (resolvedOutside + resolvedInside) / 2;

    return TyreModel(
      tireId: h.tireId,
      tireSerialNo: h.serialNumber,
      brandNo: h.brandNo,
      sizeName: h.tireSizeName,
      typeName: h.tireTypeName ?? h.typeName,
      tireStatusName: (h.tireStatusName != null && h.tireStatusName!.isNotEmpty)
          ? h.tireStatusName
          : (h.dispositionName != null && h.dispositionName!.isNotEmpty)
          ? h.dispositionName
          : 'Inventory',
      vehicleId: h.vehicleId,
      vehicleNumber: null,
      wheelPosition: h.wheelPosition,
      dispositionId: h.dispositionId,
      dispositionName: h.dispositionName,
      dispositionGroupId: h.dispositionGroupId,
      manufacturerName: h.manufacturerName,
      currentTreadDepth: resolvedCtd,
      outsideTread: resolvedOutside,
      middleTread: resolvedMiddle,
      insideTread: resolvedInside,
      currentPressure: h.currentPressure,
      percentageWorn: h.percentageWorn,
      originalTread: h.originalTread,
      currentHours: h.currentHours,
      currentMiles: h.currentMiles,
      inspectionDate: null,
    );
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
        isOffline.value = false;
        final tyres = await service.getTyresByAccount(accId);

        await OfflineHiveService.saveTyres(
          tyres
              .map(
                (t) => {
                  'tireId': t.tireId ?? 0,
                  'parentAccountId': accId,
                  'locationId': 0,
                  'serialNumber': t.tireSerialNo,
                  'manufacturerName': t.manufacturerName,
                  'tireSizeName': t.sizeName,
                  'tireTypeName': t.typeName,
                  'dispositionId': t.dispositionId,
                  'dispositionName': t.dispositionName,
                  'dispositionGroupId': t.dispositionGroupId,
                  'vehicleId': t.vehicleId,
                  'wheelPosition': t.wheelPosition,
                  'typeName': t.typeName,
                  'outsideTread': t.outsideTread,
                  'middleTread': t.middleTread,
                  'insideTread': t.insideTread,
                  'currentPressure': t.currentPressure,
                  'currentTreadDepth': t.currentTreadDepth,
                  'brandNo': t.brandNo,
                  'tireStatusName': t.tireStatusName,
                  'percentageWorn': t.percentageWorn,
                  'originalTread': t.originalTread,
                  'currentHours': t.currentHours,
                  'currentMiles': t.currentMiles,
                },
              )
              .toList(),
        );

        inventoryTyres = tyres.where((t) {
          final dispId = t.dispositionId ?? 0;
          final dispName = (t.dispositionName ?? '').toLowerCase().trim();
          if (dispId == 7 || dispName == 'installed') return false;
          if (t.vehicleId != null && t.vehicleId! > 0) return false;
          if (dispId != 8) return false;
          return true;
        }).toList();

        final hiveTyresAll = OfflineHiveService.getAllTyres(
          parentAccountId: accId,
        );
        final hiveMap = {for (final h in hiveTyresAll) h.tireId: h};
        inventoryTyres = inventoryTyres.where((t) {
          if (t.tireId == null) return true;
          final h = hiveMap[t.tireId];
          if (h == null) return true;

          final hDispId = h.dispositionId ?? 0;
          final hVehId = h.vehicleId;
          if (hVehId != null && hVehId > 0 && hDispId == 7) {
            return false;
          }
          if (hDispId != 0 && hDispId != 8 && hDispId != 7) {
            return false;
          }
          return true;
        }).toList();

        final cached = OfflineHiveService.getAllTyres(parentAccountId: accId);
        final pendingTyres = cached.where((h) {
          if (h.isPendingSync != true) return false;
          final dispId = h.dispositionId ?? 0;
          final dispName = (h.dispositionName ?? '').toLowerCase().trim();
          if (dispId == 7 || dispName == 'installed') return false;
          if (h.vehicleId != null && h.vehicleId! > 0) return false;
          if (dispId != 8 && dispId != 0) return false;
          return true;
        }).toList();

        if (pendingTyres.isNotEmpty) {
          final pendingConverted = pendingTyres.map(_hiveToTyreModel).toList();
          final existingIds = inventoryTyres.map((t) => t.tireId).toSet();
          final newPending = pendingConverted
              .where((t) => !existingIds.contains(t.tireId))
              .toList();
          inventoryTyres = [...inventoryTyres, ...newPending];
        }
      } else {
        isOffline.value = true;

        final cached = OfflineHiveService.getInventoryTyres(
          parentAccountId: accId,
        );
        inventoryTyres = cached.map(_hiveToTyreModel).toList();
      }

      allTyres.assignAll(inventoryTyres);
      visibleTyres.assignAll(inventoryTyres);

      if (searchText.value.isNotEmpty) {
        onSearch(searchText.value);
      }
    } catch (e) {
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

      final cached = OfflineHiveService.getInventoryTyres(
        parentAccountId: accId,
      );
      if (cached.isNotEmpty) {
        final converted = cached.map(_hiveToTyreModel).toList();
        allTyres.assignAll(converted);
        visibleTyres.assignAll(converted);
        isOffline.value = true;
      } else {
        Get.snackbar(
          "Error",
          "Failed to load inventory. Check your connection.",
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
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
              onTap: () {
                Get.back();
                Get.to(() => TyreView(), arguments: tyre.tireId);
              },
            ),
            ListTile(
              title: const Center(child: Text('Edit')),
              onTap: () {
                Get.back();
                Get.toNamed(AppPages.EDIT_TIRE_SCREEN, arguments: tyre.tireId);
              },
            ),
            ListTile(
              title: const Center(child: Text('Clone')),
              onTap: () {
                Get.back();
                Get.toNamed(AppPages.CREATE_TYRE);
              },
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
