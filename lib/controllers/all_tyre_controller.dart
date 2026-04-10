import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:emtrack/inspection/vehicle_inspe_view.dart';
import 'package:emtrack/routes/app_pages.dart';
import 'package:emtrack/utils/local_db.dart';
import 'package:emtrack/utils/local_storage_service.dart';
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
  final RxBool isOffline = false.obs;

  final RxList<TyreModel> allTyres = <TyreModel>[].obs;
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

  // Fetch data from network
  Future<void> fetchData(String tab) async {
    isLoading.value = true;
    try {
      final String? parentAccountId = await SecureStorage.getParentAccountId();
      if (parentAccountId == null || parentAccountId.isEmpty) {
        Get.snackbar("Error", "Parent account not selected");
        return;
      }

      //  To local instantly
      await _loadFromLocal(parentAccountId);
      if (allTyres.isNotEmpty) {
        _applyTabFilter(tab);
        isLoading.value = false;
      }

      // Internet check
      final conn = await Connectivity().checkConnectivity();
      if (conn == ConnectivityResult.none) {
        isOffline.value = true;
        print("📴 Offline — showing local tyres: ${allTyres.length}");
        if (allTyres.isEmpty) {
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

      // Fresh data to api
      isLoading.value = true;
      final tyres = await service.getTyresByAccount(int.parse(parentAccountId));
      print("🟢 API tyres: ${tyres.length}");

      // Save in local
      if (tyres.isNotEmpty) {
        final rawList = tyres.map((t) => _tyreToMap(t)).toList();
        await LocalDatabaseService.saveTires(rawList);
        await LocalStorageService.saveTyres(rawList);
      }

      allTyres.assignAll(tyres);
      _applyTabFilter(tab);
    } catch (e) {
      print("🔴 fetchData error: $e");
      // locally error handle
      if (allTyres.isEmpty) {
        final parentAccountId = await SecureStorage.getParentAccountId();
        if (parentAccountId != null) await _loadFromLocal(parentAccountId);
        _applyTabFilter(tab);
      }
    } finally {
      isLoading.value = false;
    }
  }

  // Load from local db
  Future<void> _loadFromLocal(String parentAccountId) async {
    try {
      final parentId = int.tryParse(parentAccountId);
      final rows = await LocalDatabaseService.getAllTires(
        parentAccountId: parentId,
      );

      if (rows.isNotEmpty) {
        final tyres = rows.map((r) => _mapToTyre(r)).toList();
        allTyres.assignAll(tyres);
        print("📦 Local tyres loaded: ${tyres.length}");
      } else {
        final prefs = await LocalStorageService.getTyres();
        if (prefs.isNotEmpty) {
          final tyres = prefs.map((r) => _mapToTyre(r)).toList();
          allTyres.assignAll(tyres);
          print("📦 SharedPrefs tyres loaded: ${tyres.length}");
        }
      }
    } catch (e) {
      print("⚠️ Local load error: $e");
    }
  }

  //  TAB FILTER
  void _applyTabFilter(String tab) {
    if (tab.toLowerCase() == 'all') {
      // All tab: Show all tires regardless of disposition
      visibleTyres.assignAll(allTyres);
      print("All tab: ${visibleTyres.length} tires total");
    } else if (tab.toLowerCase() == 'installed') {
      // Installed tab: Show tires that are mounted on vehicles
      visibleTyres.assignAll(
        allTyres.where((t) {
          // Check if tire has vehicle assigned (installed on vehicle)
          return (t.vehicleId != null && t.vehicleId! > 0) ||
              (t.vehicleNumber != null && t.vehicleNumber!.isNotEmpty) ||
              (t.wheelPosition != null && t.wheelPosition!.isNotEmpty);
        }).toList(),
      );
      print(
        "Installed tab: ${visibleTyres.length} tires installed on vehicles",
      );
    } else {
      // Other tabs: Filter by disposition name
      visibleTyres.assignAll(
        allTyres.where((t) {
          final apiValue = (t.dispositionName ?? '').toLowerCase().trim();
          return apiValue == tab.toLowerCase().trim();
        }).toList(),
      );
      print(
        "${tab} tab: ${visibleTyres.length} tires with disposition '${tab}'",
      );
    }
  }

  //  SEARCH

  void onSearch(String value) {
    searchText.value = value;

    if (value.trim().isEmpty) {
      _applyTabFilter(tabs[tabController!.index]);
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

  // REFRESH
  Future<void> refresh() async {
    await fetchData(tabs[tabController?.index ?? 0]);
  }

  // BOTTOM SHEET
  void openBottomSheet(TyreModel tyre) {
    final currentTab = tabs[tabController?.index ?? 0];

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
            // Show Inspect option only if NOT in "All" tab
            if (currentTab.toLowerCase() != 'all')
              ListTile(
                title: const Center(child: Text('Inspect')),
                onTap: () {
                  Get.back();
                  Get.to(() => VehicleInspeView(), arguments: tyre.vehicleId);
                },
              ),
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
                Get.toNamed(AppPages.CREATE_TYRE, arguments: tyre.tireId);
              },
            ),
          ],
        ),
      ),
    );
  }

  // HELPERS TyreModel Map
  Map<String, dynamic> _tyreToMap(TyreModel t) => {
    'tireId': t.tireId,
    'tireSerialNo': t.tireSerialNo,
    'sizeName': t.sizeName,
    'typeName': t.typeName,
    'manufacturerName': t.manufacturerName,
    'dispositionId': t.dispositionId,
    'dispositionName': t.dispositionName,
    'vehicleNumber': t.vehicleNumber,
    'wheelPosition': t.wheelPosition,
    'currentTreadDepth': t.currentTreadDepth,
    'outsideTread': t.outsideTread,
    'insideTread': t.insideTread,
    'currentPressure': t.currentPressure,
    'currentHours': t.currentHours,
    'currentMiles': t.currentMiles,
    'originalTread': t.originalTread,
    'removeAt': t.removeAt,
    'locationId': t.locationId,
    'parentAccountId': t.parentAccountId,
    'tireStatusName': t.tireStatusName,
    'percentageWorn': t.percentageWorn,
  };

  TyreModel _mapToTyre(Map<String, dynamic> r) => TyreModel(
    tireId: r['tireId'] as int?,
    tireSerialNo: r['tireSerialNo'] as String?,
    sizeName: r['sizeName'] as String?,
    typeName: r['typeName'] as String?,
    manufacturerName: r['manufacturerName'] as String?,
    dispositionId: r['dispositionId'] as int?,
    dispositionName: r['dispositionName'] as String?,
    vehicleNumber: r['vehicleNumber'] as String?,
    wheelPosition: r['wheelPosition'] as String?,
    currentTreadDepth: (r['currentTreadDepth'] as num?)?.toDouble(),
    outsideTread: (r['outsideTread'] as num?)?.toDouble(),
    insideTread: (r['insideTread'] as num?)?.toDouble(),
    currentPressure: (r['currentPressure'] as num?)?.toDouble(),
    currentHours: (r['currentHours'] as num?)?.toDouble(),
    currentMiles: (r['currentMiles'] as num?)?.toDouble(),
    originalTread: (r['originalTread'] as num?)?.toDouble(),
    removeAt: (r['removeAt'] as num?)?.toDouble(),
    locationId: r['locationId'] as int?,
    parentAccountId: r['parentAccountId'] as int?,
    tireStatusName: r['tireStatusName'] as String?,
    percentageWorn: (r['percentageWorn'] as num?)?.toDouble(),
  );

  @override
  void onClose() {
    tabController?.dispose();
    super.onClose();
  }
}
