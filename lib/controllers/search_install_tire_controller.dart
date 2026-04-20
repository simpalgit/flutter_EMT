import 'package:emtrack/routes/app_pages.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../models/tyre_model.dart';
import '../services/tyre_service.dart';
import '../views/tyre_view.dart';

class SearchInstallTireController extends GetxController {
  final TyreService service = TyreService();

  final RxBool isLoading = false.obs;

  final RxList<TyreModel> allTyres     = <TyreModel>[].obs;
  final RxList<TyreModel> visibleTyres = <TyreModel>[].obs;

  final RxString searchText = ''.obs;

  @override
  void onInit() {
    super.onInit();
    fetchInventoryTyres();
  }

  Future<void> fetchInventoryTyres() async {
    isLoading.value = true;
    try {
      final parentAccountId = await SecureStorage.getParentAccountId();
      if (parentAccountId == null || parentAccountId.isEmpty) {
        Get.snackbar("Error", "Parent account not selected");
        return;
      }

      final tyres = await service.getTyresByAccount(int.parse(parentAccountId));

      // ✅ FIX: Sirf pure inventory tires dikhao
      // TyreModel mein dispositionGroupId aur vehicleId dono available hain
      final inventoryTyres = tyres.where((t) {
        final groupId  = t.dispositionGroupId ?? 0;
        final dispName = (t.dispositionName ?? '').toLowerCase().trim();

        // Primary: dispositionGroupId == 1 (Inventory group)
        // Fallback: dispositionName == 'inventory' (agar groupId null/0 ho)
        final isInventory  = groupId == 1 || dispName == 'inventory';

        // Kisi vehicle pe install nahi hona chahiye
        final notOnVehicle = t.vehicleId == null;

        // "Installed" dispose nahi hona chahiye — double safety
        final notInstalled = dispName != 'installed';

        return isInventory && notOnVehicle && notInstalled;
      }).toList();

      print("✅ API inventory tyres: ${inventoryTyres.length}");

      allTyres.assignAll(inventoryTyres);
      visibleTyres.assignAll(inventoryTyres);
    } catch (e) {
      print("❌ fetchInventoryTyres error: $e");
      Get.snackbar("Error", "Failed to load inventory. Check your connection.",
          backgroundColor: Colors.red, colorText: Colors.white);
    } finally {
      isLoading.value = false;
    }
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
}