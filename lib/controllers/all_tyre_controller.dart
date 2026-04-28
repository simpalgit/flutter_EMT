import 'package:emtrack/inspection/vehicle_inspe_view.dart';
import 'package:emtrack/routes/app_pages.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../models/tyre_model.dart';
import '../services/tyre_service.dart';
import '../views/tyre_view.dart';

class AllTyreController extends GetxController
    with GetSingleTickerProviderStateMixin {
  final TyreService service = TyreService();

  TabController? tabController;

  final RxBool isLoading = false.obs;

  final RxList<TyreModel> allTyres = <TyreModel>[].obs;

  final RxList<TyreModel> tabFilteredTyres = <TyreModel>[].obs;

  final RxList<TyreModel> visibleTyres = <TyreModel>[].obs;

  final RxString searchText = ''.obs;

  final List<String> tabs = [
    'All',
    'Installed',
    'Inventory',
    'On Hold',
    'Scrap',
    'Repair',
    'Retread',
  ];

  String get currentTab => tabs[tabController?.index ?? 0];

  @override
  void onInit() {
    super.onInit();
    tabController = TabController(length: tabs.length, vsync: this);
    fetchData(tabs[0]);
    tabController!.addListener(() {
      if (!tabController!.indexIsChanging) {
        searchText.value = '';
        _applyTabFilter(tabs[tabController!.index]);
      }
    });
  }

  Future<void> fetchData(String tab) async {
    isLoading.value = true;
    try {
      final String? parentAccountId = await SecureStorage.getParentAccountId();
      if (parentAccountId == null || parentAccountId.isEmpty) {
        Get.snackbar("Error", "Parent account not selected");
        return;
      }

      final tyres = await service.getTyresByAccount(int.parse(parentAccountId));
      print("🟢 API tyres: ${tyres.length}");

      allTyres.assignAll(tyres);

      for (var t in tyres.take(20)) {
        print("TYRE => serial: ${t.tireSerialNo} | vehicleId: ${t.vehicleId} | wheelPos: ${t.wheelPosition} | dispositionId: ${t.dispositionId} | dispositionName: ${t.dispositionName} | dispositionGroupId: ${t.dispositionGroupId}");
      }
      _applyTabFilter(tab);
    } catch (e) {
      print("🔴 fetchData error: $e");
      Get.snackbar(
        "Error",
        "Failed to load tyres. Check your connection.",
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    } finally {
      isLoading.value = false;
    }
  }

  /// Ek tyre installed hai ya nahi — yeh check karta hai
  bool _isInstalled(TyreModel t) {
    final hasVehicle = (t.vehicleId != null && t.vehicleId! > 0);

    // "N/A", "n/a", empty string — yeh sab "not installed" maano
    final pos = t.wheelPosition?.trim() ?? '';
    final hasPosition = pos.isNotEmpty && pos.toLowerCase() != 'n/a';

    return hasVehicle || hasPosition;
  }

  void _applyTabFilter(String tab) {
    List<TyreModel> filtered;

    if (tab.toLowerCase() == 'all') {
      // All tab: saare tyres
      filtered = List<TyreModel>.from(allTyres);
    } else if (tab.toLowerCase() == 'installed') {
      filtered = allTyres.where((t) => _isInstalled(t)).toList();
    } else if (tab.toLowerCase() == 'inventory') {

      final otherStatuses = ['on hold', 'scrap', 'repair', 'retread'];
      filtered = allTyres.where((t) {
        final installed = _isInstalled(t);
        final disposition = (t.dispositionName ?? '').toLowerCase().trim();
        final hasSpecialStatus = otherStatuses.contains(disposition);
        return !installed && !hasSpecialStatus;
      }).toList();
    } else {
      final tabLower = tab.toLowerCase().trim();
      filtered = allTyres.where((t) {
        final disposition = (t.dispositionName ?? '').toLowerCase().trim();
        return disposition == tabLower;
      }).toList();
    }

    tabFilteredTyres.assignAll(filtered);

    if (searchText.value.trim().isEmpty) {
      visibleTyres.assignAll(filtered);
    } else {
      _applySearch(searchText.value);
    }
  }

  void onSearch(String value) {
    searchText.value = value;
    _applySearch(value);
  }

  void _applySearch(String value) {
    if (value.trim().isEmpty) {
      visibleTyres.assignAll(tabFilteredTyres);
      return;
    }

    final query = value.toLowerCase().trim();

    visibleTyres.assignAll(
      tabFilteredTyres.where((t) {
        return (t.tireSerialNo ?? '').toLowerCase().contains(query) ||
            (t.sizeName ?? '').toLowerCase().contains(query) ||
            (t.vehicleNumber ?? '').toLowerCase().contains(query) ||
            (t.manufacturerName ?? '').toLowerCase().contains(query) ||
            (t.brandNo ?? '').toLowerCase().contains(query);
      }).toList(),
    );
  }

  Future<void> refresh() async {
    searchText.value = '';
    await fetchData(tabs[tabController?.index ?? 0]);
  }

  void openBottomSheet(TyreModel tyre) {
    // ✅ Inspect sirf tab dikhao jab tyre kisi vehicle pe install ho
    final bool installed = _isInstalled(tyre);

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
            // ✅ Inspect: sirf installed tyre pe dikhega
            if (installed)
              ListTile(
                title: const Center(
                  child: Text('Inspect', style: TextStyle(color: Colors.red)),
                ),
                onTap: () {
                  Get.back();
                  Get.to(() => VehicleInspeView(), arguments: tyre.vehicleId);
                },
              ),

            ListTile(
              title: const Center(
                child: Text('View', style: TextStyle(color: Colors.red)),
              ),
              onTap: () {
                Get.back();
                Get.to(() => TyreView(), arguments: tyre.tireId);
              },
            ),

            ListTile(
              title: const Center(
                child: Text('Edit', style: TextStyle(color: Colors.red)),
              ),
              onTap: () {
                Get.back();
                Get.toNamed(AppPages.EDIT_TIRE_SCREEN, arguments: tyre.tireId);
              },
            ),

            ListTile(
              title: const Center(
                child: Text('Clone', style: TextStyle(color: Colors.red)),
              ),
              onTap: () {
                Get.back();
                Get.toNamed(AppPages.CREATE_TYRE, arguments: tyre.tireId);
              },
            ),
          ],
        ),
      ),
      isScrollControlled: false,
    );
  }
  @override
  void onClose() {
    tabController?.dispose();
    super.onClose();
  }
}