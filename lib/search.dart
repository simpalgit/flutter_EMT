// ============================================================
// IW Search Controller — Fully Dynamic
// ============================================================
import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:emtrack/inspection/vehicle_inspe_model.dart';
import 'package:emtrack/search_tyre_vehicle/search_api_service.dart';
import 'package:emtrack/search_tyre_vehicle/tire_item_model.dart';
import 'package:emtrack/search_tyre_vehicle/vehicle_item_model.dart';
import 'package:emtrack/services/offline_hive_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:get/get.dart';
import 'package:emtrack/utils/app_logger.dart';

enum IWInspectionStatus { pending, approved, rejected }

class IWSearchController extends GetxController {
  final int initialTab;
  IWSearchController({this.initialTab = 0});

  final SearchApi _api = SearchApi();

  final RxInt selectedTab = 0.obs;
  final RxString searchText = ''.obs;
  final RxBool isLoading = false.obs;

  // ✅ Real typed lists — VehicleItem + TireItem (same as SearchVehicleTyreController)
  final RxList<VehicleItem> vehicles = <VehicleItem>[].obs;
  final RxList<TireItem> tyres = <TireItem>[].obs;
  final RxList<dynamic> visibleList = <dynamic>[].obs;

  // ✅ Recent lists — typed
  final RxList<VehicleItem> recentVehicles = <VehicleItem>[].obs;
  final RxList<TireItem> recentTyres = <TireItem>[].obs;

  // ✅ Status map — keyed by vehicleId or tireId string
  final Map<String, IWInspectionStatus> statusMap = {};

  static Future<bool> _isOnline() async {
    final results = await Connectivity().checkConnectivity();
    return results.any((r) => r != ConnectivityResult.none);
  }

  @override
  void onInit() {
    super.onInit();
    selectedTab.value = initialTab;
    _loadData();
    _loadRecentFromStorage();
  }

  // =========================================================
  // LOAD DATA — same logic as SearchVehicleTyreController
  // =========================================================
  Future<void> _loadData() async {
    try {
      isLoading.value = true;

      final String? accountIdStr = await SecureStorage.getParentAccountId();
      if (accountIdStr == null || accountIdStr.isEmpty) return;
      final int? accountId = int.tryParse(accountIdStr);
      if (accountId == null) return;

      final online = await _isOnline();

      if (online) {
        try {
          vehicles.value = await _api.fetchVehicles(accountId);

          final remoteTyres = await _api.fetchTyres(accountId);

          // ✅ Hive cross-check — offline remove filter (same as SearchVehicleTyreController)
          final hiveTyres = OfflineHiveService.getAllTyres(
            parentAccountId: accountId,
          );
          final hiveMap = {for (final h in hiveTyres) h.tireId: h};

          tyres.value = remoteTyres.where((t) {
            if (t.vehicleId == null || t.vehicleId == 0) return false;
            final hive = hiveMap[t.tireId];
            if (hive != null) {
              final hiveVehicleId = hive.vehicleId;
              final hiveDispId = hive.dispositionId ?? 0;
              if ((hiveVehicleId == null || hiveVehicleId == 0) &&
                  hiveDispId != 7) {
                AppLogger.d(
                  '🚫 IWSearch: tireId=${t.tireId} API installed lekin Hive removed — skip',
                );
                return false;
              }
            }
            return true;
          }).toList();

          AppLogger.d('✅ IWSearch vehicles: ${vehicles.length}');
          AppLogger.d('✅ IWSearch tyres (filtered): ${tyres.length}');
        } catch (e) {
          AppLogger.d('⚠️ Online fetch failed, fallback to Hive: $e');
          _loadFromHive(accountId);
        }
      } else {
        AppLogger.d('🔌 IWSearch offline — Hive se load kar rahe hain');
        _loadFromHive(accountId);
      }

      // ✅ Default all pending
      for (final v in vehicles) {
        final key = v.vehicleId?.toString() ?? '';
        statusMap.putIfAbsent(key, () => IWInspectionStatus.pending);
      }
      for (final t in tyres) {
        final key = t.tireId?.toString() ?? '';
        statusMap.putIfAbsent(key, () => IWInspectionStatus.pending);
      }

      _updateVisibleList();
    } catch (e) {
      AppLogger.d('❌ IWSearch _loadData error: $e');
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

    final hiveTyres = OfflineHiveService.getAllTyres(
      parentAccountId: accountId,
    );
    tyres.value = hiveTyres
        .where((h) => h.vehicleId != null && h.vehicleId != 0)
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

    AppLogger.d('📦 IWSearch Hive vehicles: ${vehicles.length}');
    AppLogger.d('📦 IWSearch Hive tyres: ${tyres.length}');
  }

  // =========================================================
  // RECENT — persist typed objects (same as SearchVehicleTyreController)
  // =========================================================
  Future<void> _loadRecentFromStorage() async {
    try {
      final savedVehiclesStr = await SecureStorage.getVehicle();
      if (savedVehiclesStr != null && savedVehiclesStr.isNotEmpty) {
        final List decoded = jsonDecode(savedVehiclesStr);
        recentVehicles.value =
            decoded.map((e) => VehicleItem.fromJson(e)).toList();
      }

      final savedTyresStr = await SecureStorage.getTyre();
      if (savedTyresStr != null && savedTyresStr.isNotEmpty) {
        final List decoded = jsonDecode(savedTyresStr);
        final List<TireItem> total =
        decoded.map((e) => TireItem.fromJson(e)).toList();

        // ✅ Hive validate — removed tyres recent se hatao
        recentTyres.value = total.where((t) {
          if (t.vehicleId == null || t.vehicleId == 0) return false;
          if (t.tireId != null && t.tireId! != 0) {
            final hive = OfflineHiveService.getTyreById(t.tireId!);
            if (hive != null) {
              final hiveVehicleId = hive.vehicleId;
              final hiveDispId = hive.dispositionId ?? 0;
              if ((hiveVehicleId == null || hiveVehicleId == 0) &&
                  hiveDispId != 7) {
                return false;
              }
            }
          }
          return true;
        }).toList();

        if (recentTyres.length != total.length) {
          await _saveRecentTyres();
        }
      }
    } catch (e) {
      AppLogger.d('⚠️ IWSearch _loadRecentFromStorage error: $e');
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

  // =========================================================
  // SEARCH / TAB
  // =========================================================
  void switchTab(int index) {
    selectedTab.value = index;
    searchText.value = '';
    _updateVisibleList();
  }

  void onSearch(String value) {
    searchText.value = value;
    _updateVisibleList();
  }

  void _updateVisibleList() {
    final query = searchText.value.toLowerCase().trim();

    if (selectedTab.value == 0) {
      // ── VEHICLES ──────────────────────────────────────────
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
      // ── TYRES ─────────────────────────────────────────────
      if (query.isEmpty) {
        visibleList.value = List.from(tyres);
      } else {
        visibleList.value = tyres.where((t) {
          return (t.tireSerialNo ?? '').toLowerCase().contains(query);
        }).toList();
      }
    }

    AppLogger.d(
      '🔍 IWSearch "$query" tab=${selectedTab.value} → ${visibleList.length} results',
    );
  }

  void clearSearch() {
    searchText.value = '';
    _updateVisibleList();
  }

  // =========================================================
  // SELECT — add to recent
  // =========================================================
  void selectItem(dynamic item) {
    if (selectedTab.value == 0) {
      final vehicle = item as VehicleItem;
      if (!recentVehicles.any((e) => e.vehicleId == vehicle.vehicleId)) {
        recentVehicles.insert(0, vehicle);
        if (recentVehicles.length > 5) recentVehicles.removeLast();
        _saveRecentVehicles();
      }
    } else {
      final tyre = item as TireItem;
      if (!recentTyres.any((e) => e.tireId == tyre.tireId)) {
        recentTyres.insert(0, tyre);
        if (recentTyres.length > 5) recentTyres.removeLast();
        _saveRecentTyres();
      }
    }
  }

  // =========================================================
  // STATUS — keyed by vehicleId or tireId string
  // =========================================================
  void updateStatus(String itemId, IWInspectionStatus status) {
    statusMap[itemId] = status;
    visibleList.refresh();
  }

  IWInspectionStatus getStatus(dynamic item) {
    if (item is VehicleItem) {
      return statusMap[item.vehicleId?.toString() ?? ''] ??
          IWInspectionStatus.pending;
    } else if (item is TireItem) {
      return statusMap[item.tireId?.toString() ?? ''] ??
          IWInspectionStatus.pending;
    }
    return IWInspectionStatus.pending;
  }

  // =========================================================
  // REMOVE RECENT
  // =========================================================
  void removeRecentVehicle(VehicleItem item) {
    recentVehicles.removeWhere((e) => e.vehicleId == item.vehicleId);
    _saveRecentVehicles();
  }

  void removeRecentTyre(TireItem item) {
    recentTyres.removeWhere((e) => e.tireId == item.tireId);
    _saveRecentTyres();
  }
}