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

  // Fetch data from network
  Future<void> fetchData(String tab) async {
    isLoading.value = true;
    try {
      final String? parentAccountId = await SecureStorage.getParentAccountId();
      if (parentAccountId == null || parentAccountId.isEmpty) {
        Get.snackbar("Error", "Parent account not selected");
        return;
      }

      // Load locally instantly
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

  // ✅ FIXED TAB FILTER
  void _applyTabFilter(String tab) {
    final String selectedTab = tab.toLowerCase().trim();

    if (selectedTab == 'all') {
      // All tyres dikhao
      visibleTyres.assignAll(allTyres);
    } else if (selectedTab == 'installed') {
      // ✅ Sirf wahi tyre jinka dispositionName ya tireStatusName 'installed' ho
      visibleTyres.assignAll(
        allTyres.where((t) {
          final String disposition =
          (t.dispositionName ?? '').toLowerCase().trim();
          final String status =
          (t.tireStatusName ?? '').toLowerCase().trim();

          // Debug ke liye — baad mein hata sakte ho
          print(
              "🔍 Tyre: ${t.tireSerialNo} | disposition: $disposition | status: $status");

          return disposition.contains('install') ||
              status.contains('install');
        }).toList(),
      );
    } else if (selectedTab == 'on hold') {
      // "On Hold" tab ke liye space wala match
      visibleTyres.assignAll(
        allTyres.where((t) {
          final String disposition =
          (t.dispositionName ?? '').toLowerCase().trim();
          return disposition == 'on hold' || disposition.contains('hold');
        }).toList(),
      );
    } else {
      // Inventory, Scrap, Repair, Retread — dispositionName se exact match
      visibleTyres.assignAll(
        allTyres.where((t) {
          final String tyreDisposition =
          (t.dispositionName ?? '').toLowerCase().trim();

          // Naye tyre jinka dispositionName empty ho, unhe Inventory mein dikhao
          if (selectedTab == 'inventory' && tyreDisposition.isEmpty) {
            return true;
          }

          return tyreDisposition == selectedTab;
        }).toList(),
      );
    }

    visibleTyres.refresh();
  }

  // SEARCH
  void onSearch(String value) {
    searchText.value = value;
    if (value.trim().isEmpty) {
      _applyTabFilter(tabs[tabController!.index]);
      return;
    }

    final query = value.toLowerCase().trim();
    visibleTyres.assignAll(
      allTyres.where((t) {
        return (t.tireSerialNo ?? '').toLowerCase().contains(query) ||
            (t.brandNo ?? '').toLowerCase().contains(query) ||
            (t.vehicleNumber ?? '').toLowerCase().contains(query);
      }).toList(),
    );
    visibleTyres.refresh();
  }

  // REFRESH
  Future<void> refresh() async {
    await fetchData(tabs[tabController?.index ?? 0]);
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

  Map<String, dynamic> _tyreToMap(TyreModel t) => {
    'tireId': t.tireId,
    'tireSerialNo': t.tireSerialNo,
    'vehicleId': t.vehicleId,
    'vehicleNumber': t.vehicleNumber,
    'locationId': t.locationId,
    'locationName': t.locationName,
    'parentAccountId': t.parentAccountId,
    'brandNo': t.brandNo,
    'typeId': t.typeId,
    'sizeId': t.sizeId,
    'sizeName': t.sizeName,
    'typeName': t.typeName,
    'manufacturerId': t.manufacturerId,
    'manufacturerName': t.manufacturerName,
    'currentHours': t.currentHours,
    'currentMiles': t.currentMiles,
    'currentTreadDepth': t.currentTreadDepth,
    'averageTreadDepth': t.averageTreadDepth,
    'percentageWorn': t.percentageWorn,
    'originalTread': t.originalTread,
    'purchasedTread': t.purchasedTread,
    'removeAt': t.removeAt,
    'mileageType': t.mileageType,
    'dispositionId': t.dispositionId,
    'dispositionName': t.dispositionName,
    'tireStatusName': t.tireStatusName,
    'dispositionGroupId': t.dispositionGroupId,
    'isMountToRim': t.isMountToRim == true ? 1 : 0,
    'compoundId': t.compoundId,
    'compoundName': t.compoundName,
    'compoundCode': t.compoundCode,
    'recommendedPressure': t.recommendedPressure,
    'currentPressure': t.currentPressure,
    'wheelPosition': t.wheelPosition,
    'lotNo': t.lotNo,
    'evaluationNo': t.evaluationNo,
    'ratingName': t.ratingName,
    'plyId': t.plyId,
    'loadRatingId': t.loadRatingId,
    'speedRatingId': t.speedRatingId,
    'starRatingId': t.starRatingId,
    'costAdjustment': t.costAdjustment,
    'purchaseCost': t.purchaseCost,
    'casingValue': t.casingValue,
    'fillCost': t.fillCost,
    'repairCost': t.repairCost,
    'retreadCost': t.retreadCost,
    'repairCount': t.repairCount,
    'retreadCount': t.retreadCount,
    'fillTypeId': t.fillTypeId,
    'typeOfTire': t.typeOfTire,
    'outsideTread': t.outsideTread,
    'insideTread': t.insideTread,
    'comments': t.comments,
    'casingConditionId': t.casingConditionId,
    'wearConditionId': t.wearConditionId,
  };

  TyreModel _mapToTyre(Map<String, dynamic> r) => TyreModel(
    tireId: r['tireId'] as int?,
    tireSerialNo: r['tireSerialNo'] as String?,
    vehicleId: r['vehicleId'] as int?,
    vehicleNumber: r['vehicleNumber'] as String?,
    locationId: r['locationId'] as int?,
    locationName: r['locationName'] as String?,
    parentAccountId: r['parentAccountId'] as int?,
    brandNo: r['brandNo'] as String?,
    typeId: r['typeId'] as int?,
    sizeId: r['sizeId'] as int?,
    sizeName: r['sizeName'] as String?,
    typeName: r['typeName'] as String?,
    manufacturerId: r['manufacturerId'] as int?,
    manufacturerName: r['manufacturerName'] as String?,
    currentHours: (r['currentHours'] as num?)?.toDouble(),
    currentMiles: (r['currentMiles'] as num?)?.toDouble(),
    currentTreadDepth: (r['currentTreadDepth'] as num?)?.toDouble(),
    averageTreadDepth: (r['averageTreadDepth'] as num?)?.toDouble(),
    percentageWorn: (r['percentageWorn'] as num?)?.toDouble(),
    originalTread: (r['originalTread'] as num?)?.toDouble(),
    purchasedTread: (r['purchasedTread'] as num?)?.toDouble(),
    removeAt: (r['removeAt'] as num?)?.toDouble(),
    mileageType: r['mileageType'] as String?,
    dispositionId: r['dispositionId'] as int?,
    dispositionName: r['dispositionName'] as String?,
    tireStatusName: r['tireStatusName'] as String?,
    dispositionGroupId: r['dispositionGroupId'] as int?,
    isMountToRim: r['isMountToRim'] == 1 || r['isMountToRim'] == true,
    compoundId: r['compoundId'] as int?,
    compoundName: r['compoundName'] as String?,
    compoundCode: r['compoundCode'] as String?,
    recommendedPressure: (r['recommendedPressure'] as num?)?.toDouble(),
    currentPressure: (r['currentPressure'] as num?)?.toDouble(),
    wheelPosition: r['wheelPosition'] as String?,
    lotNo: r['lotNo'] as String?,
    evaluationNo: r['evaluationNo'] as String?,
    ratingName: r['ratingName'] as String?,
    plyId: r['plyId'] as int?,
    loadRatingId: r['loadRatingId'] as int?,
    speedRatingId: r['speedRatingId'] as int?,
    starRatingId: r['starRatingId'] as int?,
    costAdjustment: (r['costAdjustment'] as num?)?.toDouble(),
    purchaseCost: (r['purchaseCost'] as num?)?.toDouble(),
    casingValue: (r['casingValue'] as num?)?.toDouble(),
    fillCost: (r['fillCost'] as num?)?.toDouble(),
    repairCost: (r['repairCost'] as num?)?.toDouble(),
    retreadCost: (r['retreadCost'] as num?)?.toDouble(),
    repairCount: r['repairCount'] as int?,
    retreadCount: r['retreadCount'] as int?,
    fillTypeId: r['fillTypeId'] as int?,
    typeOfTire: r['typeOfTire'] as int?,
    outsideTread: (r['outsideTread'] as num?)?.toDouble(),
    insideTread: (r['insideTread'] as num?)?.toDouble(),
    comments: r['comments'] as String?,
    casingConditionId: r['casingConditionId'] as int?,
    wearConditionId: r['wearConditionId'] as int?,
  );

  @override
  void onClose() {
    tabController?.dispose();
    super.onClose();
  }
}