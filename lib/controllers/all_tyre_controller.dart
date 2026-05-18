import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:emtrack/inspection/vehicle_inspe_view.dart';
import 'package:emtrack/routes/app_pages.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/auth_controller.dart';
import '../l10n/app_localizations.dart';
import '../models/tyre_model.dart';
import '../services/role_service.dart';
import '../services/tyre_service.dart';
import '../services/tyre_view_service.dart';
import '../services/offline_hive_service.dart';
import '../utils/network_helper.dart';
import '../views/tyre_view.dart';

class AllTyreController extends GetxController
    with GetSingleTickerProviderStateMixin {
  final TyreService service = TyreService();

  AppLocalizations get l10n => AppLocalizations.of(Get.context!);

  TabController? tabController;

  final RxBool isLoading = false.obs;
  final RxBool isOffline = false.obs;

  final RxList<TyreModel> allTyres = <TyreModel>[].obs;
  final RxList<TyreModel> tabFilteredTyres = <TyreModel>[].obs;
  final RxList<TyreModel> visibleTyres = <TyreModel>[].obs;
  final RxString searchText = ''.obs;

  StreamSubscription? _connectivitySub;

  List<String> get tabs => [
    l10n.all,
    l10n.install,
    l10n.inventory,
    l10n.onHold,
    l10n.scrap,
    l10n.repair,
    l10n.retread,
  ];

  String get currentTab => tabs[tabController?.index ?? 0];

  @override
  void onInit() {
    super.onInit();
    tabController = TabController(length: tabs.length, vsync: this);
    fetchData();

    tabController!.addListener(() {
      if (!tabController!.indexIsChanging) {
        searchText.value = '';
        _applyTabFilter();
      }
    });

    // Auto-refresh jab internet aaye
    _connectivitySub = Connectivity().onConnectivityChanged.listen((results) {
      final online = results.any((r) => r != ConnectivityResult.none);
      if (online && isOffline.value) {
        print('AllTyre: Internet aaya — auto refresh...');
        fetchData();
      }
    });
  }

  Future<void> fetchData() async {
    isLoading.value = true;
    try {
      final String? parentAccountId = await SecureStorage.getParentAccountId();
      if (parentAccountId == null || parentAccountId.isEmpty) {
        Get.snackbar("Error", "Parent account not selected");
        return;
      }
      final int accId = int.parse(parentAccountId);

      final online = await NetworkHelper.hasInternet();

      if (online) {
        // ONLINE: API se fetch + Hive mein cache
        isOffline.value = false;
        final tyres = await service.getTyresByAccount(accId);
        print("API tyres: ${tyres.length}");

        await OfflineHiveService.saveTyres(
          tyres
              .map(
                (t) => {
              'tireId': t.tireId ?? 0,
              'parentAccountId': accId,
              'locationId': 0,
              'serialNumber': t.tireSerialNo,
              'manufacturerName': t.manufacturerName,
              'manufacturerId': t.manufacturerId,
              'tireSizeName': t.sizeName,
              'tireSizeId': t.sizeId,
              'tireTypeName': t.typeName,
              'tireTypeId': t.typeId,
              'dispositionId': t.dispositionId,
              'dispositionName': t.dispositionName,
              'dispositionGroupId': t.dispositionGroupId,
              'vehicleId': t.vehicleId,
              'wheelPosition': t.wheelPosition,
              'typeName': t.typeName,
              'outsideTread': t.outsideTread,
              // ✅ FIX Bug 1&2: middleTread aur currentTreadDepth dono Hive mein save karo
              // Warna offline mein inspect karne pe middleTread 0 aata tha
              'middleTread': t.middleTread,
              'insideTread': t.insideTread,
              'currentPressure': t.currentPressure,
              // ✅ FIX: API se currentTreadDepth null aaye toh average calculate karo
              'currentTreadDepth': t.currentTreadDepth ??
                  (t.middleTread != null && t.middleTread! > 0
                      ? ((t.outsideTread ?? 0) + t.middleTread! + (t.insideTread ?? 0)) / 3
                      : (((t.outsideTread ?? 0) + (t.insideTread ?? 0)) > 0
                      ? ((t.outsideTread ?? 0) + (t.insideTread ?? 0)) / 2
                      : 0.0)),
              'brandNo': t.brandNo,
              'tireStatusName': t.tireStatusName,
              'evaluationNo': t.evaluationNo,
              'lotNo': t.lotNo,
              'poNo': t.poNo,
              'mileageType': t.mileageType,
              'currentHours': t.currentHours,
              'currentMiles': t.currentMiles,
              'originalTread': t.originalTread,
              'purchasedTread': t.purchasedTread,
              'removeAt': t.removeAt,
              'starRatingId': t.starRatingId,
              'indCodeId': null,
              'compoundId': t.compoundId,
              'loadRatingId': t.loadRatingId,
              'speedRatingId': t.speedRatingId,
              'fillTypeId': t.fillTypeId,
              'purchaseCost': t.purchaseCost,
              'casingValue': t.casingValue,
              'fillCost': t.fillCost,
              'repairCost': t.repairCost,
              'retreadCost': t.retreadCost,
              'warrantyAdjustment': null,
              'costAdjustment': t.costAdjustment,
              'soldAmount': null,
              'netCost': t.netCost,
            },
          )
              .toList(),
        );

        allTyres.assignAll(tyres);

        // ✅ FIX Bug 2: Web portal se edit ke baad stale Hive detail cache invalidate karo
        // Taaki TyreViewController dobara API se fresh data load kare
        for (final t in tyres) {
          if (t.tireId != null && t.tireId! > 0) {
            OfflineHiveService.clearTireDetailCache(t.tireId!);
          }
        }

        // Background mein saare tyres ka detail cache karo
        _preCacheAllTyres(tyres);
      } else {
        // OFFLINE: Hive cache se load
        isOffline.value = true;
        print("Offline — Hive se load...");
        final cached = OfflineHiveService.getAllTyres(parentAccountId: accId);
        print("Hive tyres: ${cached.length}");

        final converted = _hiveToTyreModels(cached);
        allTyres.assignAll(converted);
      }

      _applyTabFilter(); // ✅ index-based, no string needed
    } catch (e) {
      print("fetchData error: $e");
      await _loadFromHiveFallback();
    } finally {
      isLoading.value = false;
    }
  }

  List<TyreModel> _hiveToTyreModels(List cached) {
    return cached.map((h) {
      final String? dispositionName =
      (h.dispositionName != null && h.dispositionName!.isNotEmpty)
          ? h.dispositionName
          : null;

      final String? statusName =
      (h.tireStatusName != null && h.tireStatusName!.isNotEmpty)
          ? h.tireStatusName
          : dispositionName;

      return TyreModel(
        tireId: h.tireId,
        tireSerialNo: h.serialNumber,
        brandNo: h.brandNo,
        sizeName: h.tireSizeName,
        sizeId: h.tireSizeId,
        typeName: h.tireTypeName ?? h.typeName,
        typeId: h.tireTypeId,
        tireStatusName: statusName,
        vehicleId: h.vehicleId,
        vehicleNumber: null,
        wheelPosition: h.wheelPosition,
        dispositionId: h.dispositionId,
        dispositionName: dispositionName,
        dispositionGroupId: h.dispositionGroupId,
        manufacturerName: h.manufacturerName,
        manufacturerId: h.manufacturerId,
        // ✅ FIX Bug 2: currentTreadDepth Hive mein null tha (toJson mein field missing tha)
        // Fallback: outsideTread+middleTread+insideTread ka average use karo
        currentTreadDepth: h.currentTreadDepth ??
            (h.middleTread != null && h.middleTread! > 0
                ? ((h.outsideTread ?? 0) + h.middleTread! + (h.insideTread ?? 0)) / 3
                : (((h.outsideTread ?? 0) + (h.insideTread ?? 0)) > 0
                ? ((h.outsideTread ?? 0) + (h.insideTread ?? 0)) / 2
                : null)),
        outsideTread: h.outsideTread,
        // ✅ FIX Bug 1: middleTread Hive se pass karo — inspect mein 0 aata tha
        middleTread: h.middleTread,
        insideTread: h.insideTread,
        currentPressure: h.currentPressure,
        inspectionDate: null,
        evaluationNo: h.evaluationNo,
        lotNo: h.lotNo,
        poNo: h.poNo,
        mileageType: h.mileageType,
        currentHours: h.currentHours,
        currentMiles: h.currentMiles,
        originalTread: h.originalTread,
        purchasedTread: h.purchasedTread,
        removeAt: h.removeAt,
        starRatingId: h.starRatingId,
        compoundId: h.compoundId,
        loadRatingId: h.loadRatingId,
        speedRatingId: h.speedRatingId,
        fillTypeId: h.fillTypeId,
        purchaseCost: h.purchaseCost,
        casingValue: h.casingValue,
        fillCost: h.fillCost,
        repairCost: h.repairCost,
        retreadCost: h.retreadCost,
        costAdjustment: h.costAdjustment,
        netCost: h.netCost,
      );
    }).toList();
  }

  Future<void> _loadFromHiveFallback() async {
    try {
      final String? parentAccountId = await SecureStorage.getParentAccountId();
      if (parentAccountId == null) return;
      final int accId = int.parse(parentAccountId);
      final cached = OfflineHiveService.getAllTyres(parentAccountId: accId);
      if (cached.isNotEmpty) {
        allTyres.assignAll(_hiveToTyreModels(cached));
        _applyTabFilter(); // ✅ index-based
        isOffline.value = true;
      } else {
        Get.snackbar(
          "Error",
          "Failed to load tyres. Please check your network.",
          backgroundColor: Colors.red,
          colorText: Colors.white,
          icon: const Icon(Icons.wifi_off, color: Colors.white),
          duration: const Duration(seconds: 4),
        );
      }
    } catch (_) {}
  }

  bool _isInstalled(TyreModel t) {
    final dispName = (t.dispositionName ?? '').toLowerCase().trim();
    if (dispName == 'installed') return true;

    final dispId = t.dispositionId ?? 0;
    if (dispId == 7) return true;

    final hasVehicle = (t.vehicleId != null && t.vehicleId! > 0);
    final pos = t.wheelPosition?.trim() ?? '';
    final hasPosition = pos.isNotEmpty && pos.toLowerCase() != 'n/a';
    return hasVehicle || hasPosition;
  }

  String _getEffectiveStatus(TyreModel t) {
    final dispName = (t.dispositionName ?? '').toLowerCase().trim();
    if (dispName.isNotEmpty) return dispName;

    switch (t.dispositionId) {
      case 1:
        return 'scrap';      // Web portal: dispositionId = 1
      case 2:
        return 'repair';     // Web portal: dispositionId = 2
      case 3:
        return 'retread';    // Web portal: dispositionId = 3
      case 4:
        return 'on hold';    // Web portal: dispositionId = 4
      case 7:
        return 'installed';  // Web portal: dispositionId = 7
      case 8:
        return 'inventory';  // Web portal: dispositionId = 8
    }
    return '';
  }

  // ✅ KEY FIX: Tab index se compare karo — language-safe
  void _applyTabFilter() {
    final int index = tabController?.index ?? 0;
    List<TyreModel> filtered;

    if (index == 0) {
      // All
      filtered = List<TyreModel>.from(allTyres);
    } else if (index == 1) {
      // Install
      filtered = allTyres.where((t) => _isInstalled(t)).toList();
    } else if (index == 2) {
      // Inventory
      const otherStatuses = [
        'installed',
        'on hold',
        'scrap',
        'repair',
        'retread',
      ];
      filtered = allTyres.where((t) {
        final status = _getEffectiveStatus(t);
        if (status == 'installed' || _isInstalled(t)) return false;
        if (status.isNotEmpty && otherStatuses.contains(status)) return false;
        return true;
      }).toList();
    } else if (index == 3) {
      // On Hold
      filtered = allTyres.where((t) {
        final status = _getEffectiveStatus(t);
        return status == 'on hold';
      }).toList();
    } else if (index == 4) {
      // Scrap
      filtered = allTyres.where((t) {
        final status = _getEffectiveStatus(t);
        return status == 'scrap';
      }).toList();
    } else if (index == 5) {
      // Repair
      filtered = allTyres.where((t) {
        final status = _getEffectiveStatus(t);
        return status == 'repair';
      }).toList();
    } else if (index == 6) {
      // Retread
      filtered = allTyres.where((t) {
        final status = _getEffectiveStatus(t);
        return status == 'retread';
      }).toList();
    } else {
      filtered = List<TyreModel>.from(allTyres);
    }

    tabFilteredTyres.assignAll(filtered);
    if (searchText.value.trim().isEmpty) {
      visibleTyres.assignAll(filtered);
    } else {
      _applySearch(searchText.value);
    }
  }

  Future<void> _preCacheAllTyres(List<TyreModel> tyres) async {
    print('🔄 Background tyre pre-cache start: ${tyres.length} tyres');
    final tyreViewService = TyreViewService();

    for (final t in tyres) {
      if (t.tireId == null || t.tireId! <= 0) continue;
      try {
        if (!OfflineHiveService.hasTireDetailCache(t.tireId!)) {
          await tyreViewService.fetchTyreDetailsById(t.tireId!);
          print('  ✅ Tyre detail cached: tireId=${t.tireId}');
        }
        await Future.delayed(const Duration(milliseconds: 300));
      } catch (e) {
        print('  ⚠️ Tyre pre-cache failed for tireId=${t.tireId}: $e');
      }
    }
    print('✅ Background tyre pre-cache complete');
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
    await fetchData(); // ✅ no string argument needed
  }

  void reapplyFilters() {
    _applyTabFilter(); // ✅ index-based
  }

  void openBottomSheet(TyreModel tyre) {
    final bool installed = _isInstalled(tyre);
    final bool isOfflineTyre = (tyre.tireId ?? 0) < 0;

    final String role = Get.isRegistered<AuthController>()
        ? Get.find<AuthController>().userRole.value
        : '';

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
            if (installed && !isOfflineTyre && RoleService.canInspectVehicle(role)) ...[
              ListTile(
                title: const Center(
                  child: Text('Inspect', style: TextStyle(color: Colors.red)),
                ),
                onTap: () {
                  Get.back();
                  Get.to(() => VehicleInspeView(), arguments: tyre.vehicleId);
                },
              ),
            ],
            if (RoleService.canViewTire(role))
              ListTile(
                title: Center(
                  child: Text(
                    l10n.view,
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
                onTap: () {
                  Get.back();
                  Get.to(() => TyreView(), arguments: tyre.tireId);
                },
              ),
            if (RoleService.canEditTire(role))
              ListTile(
                title: Center(
                  child: Text(
                    l10n.edit,
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
                onTap: () {
                  Get.back();
                  Get.toNamed(
                    AppPages.EDIT_TIRE_SCREEN,
                    arguments: tyre.tireId,
                  );
                },
              ),
            if (RoleService.canCloneTire(role))
              ListTile(
                title: Center(
                  child: Text(
                    l10n.clone,
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
                onTap: () {
                  Get.back();
                  Get.toNamed(
                    AppPages.CREATE_TYRE,
                    arguments: {'tireId': tyre.tireId, 'cloneModel': tyre,    'ratingName': tyre.ratingName,
                    },
                  );
                },
              ),
          ],
        ),
      ),
      isScrollControlled: false,
    );
  }

  void _confirmDeleteTyre(TyreModel tyre) {
    Get.dialog(
      AlertDialog(
        title: const Text('Delete Tyre'),
        content: Text(
          'Are you sure you want to delete tyre "${tyre.tireSerialNo ?? ''}"?',
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              Get.back();
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  void onClose() {
    _connectivitySub?.cancel();
    tabController?.dispose();
    super.onClose();
  }
}