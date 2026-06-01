import 'package:emtrack/models/masterDataMobileModel/master_model.dart';
import 'package:emtrack/services/offline_hive_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../models/tyre_view_model.dart';
import '../services/tyre_view_service.dart';
import '../models/tyre_model.dart';
import '../utils/mesurment_helper_class.dart'; // ✅ Added list model import
import 'package:emtrack/utils/app_logger.dart';

class TyreViewController extends GetxController
    with GetSingleTickerProviderStateMixin {
  final TyreViewService _service = TyreViewService();

  RxBool isLoading = true.obs;
  Rx<TyreViewModel?> tyre = Rx<TyreViewModel?>(null);
  Rx<MasterModel?> masterData = Rx<MasterModel?>(null);

  final distLabel = MeasurementHelper.distanceLabel;


  late final TabController tabController;
  final int? tireId;

  TyreViewController({this.tireId});

  @override
  void onInit() {
    super.onInit();
    tabController = TabController(length: 4, vsync: this);

    final dynamic args = Get.arguments;

    // ✅ PRIORITY 1: Agar poora TyreModel object aaya — INSTANT load, no loader
    if (args != null && args is TyreModel) {
      _loadInstantFromModel(args);
      return; // ← ye missing tha, isliye neeche ka code bhi run hota tha
    }

    // ✅ PRIORITY 2: tireId constructor se
    if (tireId != null && tireId! > 0) {
      fetchData(tireId!);
      return;
    }

    if (tireId != null && tireId! < 0) {

      _loadOfflineTyre(tireId!);
      return;
    }

    // ✅ PRIORITY 3: args se int
    if (args != null && args is int) {
      if (args > 0) {
        fetchData(args);
      } else {
        _loadOfflineTyre(args);
      }
      return;
    }

    isLoading.value = false;
    AppLogger.d("❌ Error: Tire ID is null or invalid");
  }

// ============================================================
// tyre_view_controller.dart mein sirf _loadInstantFromModel
// method replace karo — baaki sab same rehne do
// ============================================================

  void _loadInstantFromModel(TyreModel m) {
    tyre.value = TyreViewModel(
      tireId:            m.tireId,
      tireSerialNo:      m.tireSerialNo ?? '-',
      brandNo:           m.brandNo,
      manufacturerName:  m.manufacturerName,
      manufacturerId:    m.manufacturerId,
      sizeName:          m.sizeName,
      sizeId:            m.sizeId,
      typeName:          m.typeName,
      typeId:            m.typeId,
      tireStatusName:    m.tireStatusName,
      vehicleId:         m.vehicleId,
      vehicleNumber:     m.vehicleNumber,
      wheelPosition:     m.wheelPosition,
      outsideTread:      m.outsideTread,
      middleTread:       m.middleTread,   // ✅ FIX: yeh missing tha
      insideTread:       m.insideTread,
      currentTreadDepth: m.currentTreadDepth,
      currentPressure:   m.currentPressure,
      currentHours:      m.currentHours,
      currentMiles:      m.currentMiles,
      dispositionId:     m.dispositionId,
      dispositionName:   m.dispositionName,
      starRatingId:      m.starRatingId,
      plyId:             m.plyId,         // ✅ FIX: yeh missing tha
      ratingName:        m.ratingName,    // ✅ FIX: fallback ke liye
      compoundId:        m.compoundId,
      compoundName:      m.compoundName,
      indCodeId:         m.indCodeId,
      loadRatingId:      m.loadRatingId,
      speedRatingId:     m.speedRatingId,
      originalTread:     m.originalTread,
      purchasedTread:    m.purchasedTread,
      removeAt:          m.removeAt,
      percentageWorn:    m.percentageWorn,
      averageTreadDepth: m.averageTreadDepth,
      warrantyAdjustment: m.warrantyAdjustment, // ✅ FIX
      costAdjustment:    m.costAdjustment,       // ✅ FIX
      soldAmount:        m.soldAmount,           // ✅ FIX
    );
    isLoading.value = false;

    // Background mein full detail + master data fetch (silently)
    if (m.tireId != null && m.tireId! > 0) {
      _service.fetchTyreDetailsById(m.tireId!).then((fullDetail) {
        if (fullDetail != null) tyre.value = fullDetail;
      }).catchError((_) {});

      _service.fetchMasterData().then((md) {
        masterData.value = md;
      }).catchError((_) {});
    }
  }


  Future<void> fetchData(int tireId) async {
    final hiveTyre = OfflineHiveService.getTyreById(tireId);
    if (hiveTyre != null) {
      tyre.value = TyreViewModel(
        tireId: hiveTyre.tireId,
        tireSerialNo: hiveTyre.serialNumber ?? '-',
        manufacturerName: hiveTyre.manufacturerName,
        manufacturerId: hiveTyre.manufacturerId,
        sizeName: hiveTyre.tireSizeName,
        sizeId: hiveTyre.tireSizeId,
        typeName: hiveTyre.tireTypeName ?? hiveTyre.typeName,
        typeId: hiveTyre.tireTypeId,
        dispositionId: hiveTyre.dispositionId,
        dispositionName: hiveTyre.dispositionName,
        vehicleId: hiveTyre.vehicleId,
        wheelPosition: hiveTyre.wheelPosition,
        outsideTread: hiveTyre.outsideTread,
        insideTread: hiveTyre.insideTread,
        currentTreadDepth: hiveTyre.currentTreadDepth,
        currentPressure: hiveTyre.currentPressure,
        currentHours: hiveTyre.currentHours,
        currentMiles: hiveTyre.currentMiles,
        brandNo: hiveTyre.brandNo,
        registeredDate: hiveTyre.registeredDate != null
            ? DateTime.tryParse(hiveTyre.registeredDate!)
            : null,
        mileageType: hiveTyre.mileageType,
        tireStatusId: hiveTyre.tireStatusId,
        originalTread: hiveTyre.originalTread,
        purchasedTread: hiveTyre.purchasedTread,
        removeAt: hiveTyre.removeAt,
        starRatingId: hiveTyre.starRatingId,
        // ✅ FIX: fetchData mein bhi plyId aur middleTread add kiye
        plyId: hiveTyre.plyId,
        middleTread: hiveTyre.middleTread,
        indCodeId: hiveTyre.indCodeId,
        compoundId: hiveTyre.compoundId,
        loadRatingId: hiveTyre.loadRatingId,
        speedRatingId: hiveTyre.speedRatingId,
        purchaseCost: hiveTyre.purchaseCost,
        casingValue: hiveTyre.casingValue,
        fillTypeId: hiveTyre.fillTypeId,
        fillCost: hiveTyre.fillCost,
        repairCost: hiveTyre.repairCost,
        retreadCost: hiveTyre.retreadCost,
        warrantyAdjustment: hiveTyre.warrantyAdjustment,
        costAdjustment: hiveTyre.costAdjustment,
        soldAmount: hiveTyre.soldAmount,
        netCost: hiveTyre.netCost,
        evaluationNo: hiveTyre.evaluationNo,
        lotNo: hiveTyre.lotNo,
        poNo: hiveTyre.poNo,
        percentageWorn: hiveTyre.percentageWorn,
        averageTreadDepth: hiveTyre.averageTreadDepth,
      );
      isLoading.value = false; // ✅ Turant screen dikhao
    }

    // ✅ STEP 2: Background mein API se fresh data fetch karo (silently)
    try {
      final results = await Future.wait([
        _service.fetchTyreDetailsById(tireId),
        _service.fetchMasterData(),
      ]);
      if (results[0] != null) tyre.value = results[0] as TyreViewModel;
      if (results[1] != null) masterData.value = results[1] as MasterModel;
    } catch (e) {
      AppLogger.d('⚠️ Background fetch error: $e');
    } finally {
      // ✅ Agar hive data nahi tha toh yahan loader band hoga
      isLoading.value = false;
    }
  }
  void _loadOfflineTyre(int tireId) {
    isLoading.value = true;
    try {
      final hiveTyre = OfflineHiveService.getTyreById(tireId);
      if (hiveTyre != null) {
        tyre.value = TyreViewModel(
          tireId: hiveTyre.tireId,
          tireSerialNo: hiveTyre.serialNumber ?? '-',
          manufacturerName: hiveTyre.manufacturerName,
          manufacturerId: hiveTyre.manufacturerId,
          sizeName: hiveTyre.tireSizeName,
          sizeId: hiveTyre.tireSizeId,
          typeName: hiveTyre.tireTypeName ?? hiveTyre.typeName,
          typeId: hiveTyre.tireTypeId,
          dispositionId: hiveTyre.dispositionId,
          dispositionName: hiveTyre.dispositionName,
          vehicleId: hiveTyre.vehicleId,
          wheelPosition: hiveTyre.wheelPosition,
          outsideTread: hiveTyre.outsideTread,
          insideTread: hiveTyre.insideTread,
          currentTreadDepth: hiveTyre.currentTreadDepth,
          currentPressure: hiveTyre.currentPressure,
          currentHours: hiveTyre.currentHours,
          currentMiles: hiveTyre.currentMiles,
          brandNo: hiveTyre.brandNo,
          registeredDate: hiveTyre.registeredDate != null
              ? DateTime.tryParse(hiveTyre.registeredDate!)
              : null,
          mileageType: hiveTyre.mileageType,
          tireStatusId: hiveTyre.tireStatusId,
          originalTread: hiveTyre.originalTread,
          purchasedTread: hiveTyre.purchasedTread,
          removeAt: hiveTyre.removeAt,
          starRatingId: hiveTyre.starRatingId,
          indCodeId: hiveTyre.indCodeId,
          compoundId: hiveTyre.compoundId,
          loadRatingId: hiveTyre.loadRatingId,
          speedRatingId: hiveTyre.speedRatingId,
          purchaseCost: hiveTyre.purchaseCost,
          casingValue: hiveTyre.casingValue,
          fillTypeId: hiveTyre.fillTypeId,
          fillCost: hiveTyre.fillCost,
          repairCost: hiveTyre.repairCost,
          retreadCost: hiveTyre.retreadCost,
          warrantyAdjustment: hiveTyre.warrantyAdjustment,
          costAdjustment: hiveTyre.costAdjustment,
          soldAmount: hiveTyre.soldAmount,
          netCost: hiveTyre.netCost,
          evaluationNo: hiveTyre.evaluationNo,
          lotNo: hiveTyre.lotNo,
          poNo: hiveTyre.poNo,
          percentageWorn: hiveTyre.percentageWorn,
          averageTreadDepth: hiveTyre.averageTreadDepth,
          // ✅ FIX: plyId aur middleTread offline view mein show hoga
          plyId: hiveTyre.plyId,
          middleTread: hiveTyre.middleTread,
        );
        _loadMasterDataOffline();
      }
    } catch (e) {
      AppLogger.d('❌ _loadOfflineTyre error: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _loadMasterDataOffline() async {
    try {
      masterData.value = await _service.fetchMasterData();
    } catch (_) {}
  }

  // ... (Baaki Mapping Methods wahi rahenge jo aapne diye hain)
  String getTireStatusName(int? id, {String? fallbackName}) {
    if (masterData.value != null && id != null && id != 0) {
      try {
        final match = masterData.value!.tireStatus.where(
              (e) => e.statusId == id,
        );
        if (match.isNotEmpty) return match.first.statusName.toString();
      } catch (_) {}
    }
    if (fallbackName != null && fallbackName.isNotEmpty) return fallbackName;
    return "-";
  }

  String getManufacturerName(int id, {String? fallbackName}) {
    if (masterData.value != null && id != 0) {
      try {
        final m = masterData.value!.tireManufacturers.firstWhere(
              (e) => e.manufacturerId == id,
        );
        return m.manufacturerName;
      } catch (_) {}
    }
    if (fallbackName != null && fallbackName.isNotEmpty) return fallbackName;
    return "-";
  }

  String getTireSizeName(int id, {String? fallbackName}) {
    if (masterData.value != null && id != 0) {
      try {
        final t = masterData.value!.tireSizes.firstWhere(
              (e) => e.tireSizeId == id,
        );
        return t.tireSizeName;
      } catch (_) {}
    }
    if (fallbackName != null && fallbackName.isNotEmpty) return fallbackName;
    return "-";
  }

  String getStarRatingName(int? id, {String? fallbackName}) {
    if (masterData.value != null && id != null && id != 0) {
      final match = masterData.value!.starRating.where((e) => e.ratingId == id);
      if (match.isNotEmpty) return match.first.ratingName;
    }
    if (fallbackName != null && fallbackName.isNotEmpty) return fallbackName;
    return "-";
  }

  String getPlyRatingName(int? id, {String? fallbackName}) {
    // 1123 ek dummy/placeholder value thi — isko ignore karo
    if (id == null || id == 0 || id == 1123) {
      if (fallbackName != null && fallbackName.isNotEmpty) return fallbackName;
      return "-";
    }
    if (masterData.value != null) {
      final match = masterData.value!.plyRating.where((e) => e.ratingId == id);
      if (match.isNotEmpty) return match.first.ratingName;
    }
    if (fallbackName != null && fallbackName.isNotEmpty) return fallbackName;
    return "-";
  }

  String getTypeName(int id, {String? fallbackName}) {
    if (masterData.value != null && id != 0) {
      final match = masterData.value!.tireTypes.where((e) => e.typeId == id);
      if (match.isNotEmpty) return match.first.typeName;
    }
    if (fallbackName != null && fallbackName.isNotEmpty) return fallbackName;
    return "-";
  }

  String getIndCodeName(int id, {String? fallbackName}) {
    if (masterData.value != null && id != 0) {
      final match = masterData.value!.tireIndCodes.where((e) => e.codeId == id);
      if (match.isNotEmpty) return match.first.codeName;
    }
    if (fallbackName != null && fallbackName.isNotEmpty) return fallbackName;
    return "-";
  }

  String getCompoundName(int? id, {String? fallbackName}) {
    if (masterData.value != null && id != null && id != 0) {
      final match = masterData.value!.tireCompounds.where(
            (e) => e.compoundId == id,
      );
      if (match.isNotEmpty) return match.first.compoundName;
    }
    if (fallbackName != null && fallbackName.isNotEmpty) return fallbackName;
    return "-";
  }

  String getLoadRatingName(int? id, {String? fallbackName}) {
    if (masterData.value != null && id != null && id != 0) {
      final match = masterData.value!.tireLoadRatings.where(
            (e) => e.ratingId == id,
      );
      if (match.isNotEmpty) return match.first.ratingName;
    }
    if (fallbackName != null && fallbackName.isNotEmpty) return fallbackName;
    return "-";
  }

  String getFillTypeName(int? id, {String? fallbackName}) {
    if (masterData.value != null && id != null && id != 0) {
      final match = masterData.value!.tireFillTypes.where(
            (e) => e.fillTypeId == id,
      );
      if (match.isNotEmpty) return match.first.fillTypeName;
    }
    if (fallbackName != null && fallbackName.isNotEmpty) return fallbackName;
    return "-";
  }

  String getDispositionName(int? id, {String? fallbackName}) {
    if (masterData.value != null && id != null && id != 0) {
      final match = masterData.value!.tireDispositions.where(
            (e) => e.dispositionId == id,
      );
      if (match.isNotEmpty) return match.first.dispositionName.toString();
    }
    if (fallbackName != null && fallbackName.isNotEmpty) return fallbackName;
    return "-";
  }

  String getSpeedRatingName(int? id, {String? fallbackName}) {
    if (masterData.value != null && id != null && id != 0) {
      try {
        final match = masterData.value!.tireSpeedRatings.where(
              (e) => e.speedRatingId == id,
        );
        if (match.isNotEmpty) return match.first.speedRatingName;
      } catch (_) {}
    }
    if (fallbackName != null && fallbackName.isNotEmpty) return fallbackName;
    return "-";
  }

  String getTrackingMethod(String? mileageType) {
    if (mileageType == null || mileageType.isEmpty) return "-";
    switch (mileageType.toLowerCase()) {
      case "hours":
      case "1":
        return "Hours";
      case "distance":
      case "miles":
      case "2":
        return "Distance";
      case "both":
      case "3":
        return "Both";
      default:
        return mileageType;
    }
  }

  String getMultiTireSizeNames(dynamic idOrIds, {String? fallbackName}) {
    if (masterData.value == null) return fallbackName ?? "-";
    List<int> ids = [];
    if (idOrIds is List<int>) {
      ids = idOrIds;
    } else if (idOrIds is int && idOrIds != 0) {
      ids = [idOrIds];
    } else if (idOrIds is String && idOrIds.isNotEmpty) {
      ids = idOrIds
          .split(',')
          .map((e) => int.tryParse(e.trim()) ?? 0)
          .where((id) => id != 0)
          .toList();
    }
    if (ids.isEmpty) return fallbackName ?? "-";
    List<String> names = [];
    for (var id in ids) {
      try {
        final t = masterData.value!.tireSizes.firstWhere(
              (e) => e.tireSizeId == id,
        );
        names.add(t.tireSizeName);
      } catch (_) {}
    }
    return names.isNotEmpty ? names.join(", ") : (fallbackName ?? "-");
  }

  @override
  void onClose() {
    tabController.dispose();
    super.onClose();
  }
}