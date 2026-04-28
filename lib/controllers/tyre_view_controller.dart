import 'package:emtrack/models/masterDataMobileModel/master_model.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../models/tyre_view_model.dart';
import '../services/tyre_view_service.dart';

class TyreViewController extends GetxController
    with GetSingleTickerProviderStateMixin {
  final TyreViewService _service = TyreViewService();

  RxBool isLoading = true.obs;
  Rx<TyreViewModel?> tyre = Rx<TyreViewModel?>(null);
  Rx<MasterModel?> masterData = Rx<MasterModel?>(null);

  late final TabController tabController;
  final int? tireId;

  TyreViewController({this.tireId});

  @override
  void onInit() {
    super.onInit();
    tabController = TabController(length: 4, vsync: this);

    if (tireId != null && tireId! > 0) {
      fetchData(tireId!);
    } else {
      final dynamic args = Get.arguments;
      if (args != null && args is int && args > 0) {
        fetchData(args);
      } else {
        isLoading.value = false;
        print("❌ Error: Tire ID is null or invalid — tireId=$tireId, args=$args");
      }
    }
  }

  Future<void> fetchData(int tireId) async {
    isLoading.value = true;
    try {
      final results = await Future.wait([
        _service.fetchTyreDetailsById(tireId),
        _service.fetchMasterData(),
      ]);
      tyre.value = results[0] as TyreViewModel;
      masterData.value = results[1] as MasterModel;
    } catch (e) {
      Get.snackbar('Error', e.toString());
    } finally {
      isLoading.value = false;
    }
  }

  // ----------------------- MAPPING METHODS -----------------------
  String getTireStatusName(int? id, {String? fallbackName}) {
    if (masterData.value != null && id != null && id != 0) {
      try {
        final match = masterData.value!.tireStatus.where((e) => e.statusId == id);
        if (match.isNotEmpty) return match.first.statusName.toString();
      } catch (_) {}
    }
    if (fallbackName != null && fallbackName.isNotEmpty) return fallbackName;
    return "-";
  }

  String getManufacturerName(int id, {String? fallbackName}) {
    if (masterData.value != null && id != 0) {
      try {
        final m = masterData.value!.tireManufacturers
            .firstWhere((e) => e.manufacturerId == id);
        return m.manufacturerName;
      } catch (_) {}
    }
    if (fallbackName != null && fallbackName.isNotEmpty) return fallbackName;
    return "-";
  }

  String getTireSizeName(int id, {String? fallbackName}) {
    if (masterData.value != null && id != 0) {
      try {
        final t = masterData.value!.tireSizes
            .firstWhere((e) => e.tireSizeId == id);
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
      final match = masterData.value!.tireCompounds.where((e) => e.compoundId == id);
      if (match.isNotEmpty) return match.first.compoundName;
    }
    if (fallbackName != null && fallbackName.isNotEmpty) return fallbackName;
    return "-";
  }

  String getLoadRatingName(int? id, {String? fallbackName}) {
    if (masterData.value != null && id != null && id != 0) {
      final match = masterData.value!.tireLoadRatings.where((e) => e.ratingId == id);
      if (match.isNotEmpty) return match.first.ratingName;
    }
    if (fallbackName != null && fallbackName.isNotEmpty) return fallbackName;
    return "-";
  }

  String getFillTypeName(int? id, {String? fallbackName}) {
    if (masterData.value != null && id != null && id != 0) {
      final match = masterData.value!.tireFillTypes.where((e) => e.fillTypeId == id);
      if (match.isNotEmpty) return match.first.fillTypeName;
    }
    if (fallbackName != null && fallbackName.isNotEmpty) return fallbackName;
    return "-";
  }

  String getDispositionName(int? id, {String? fallbackName}) {
    if (masterData.value != null && id != null && id != 0) {
      final match = masterData.value!.tireDispositions.where((e) => e.dispositionId == id);
      if (match.isNotEmpty) return match.first.dispositionName.toString();
    }
    if (fallbackName != null && fallbackName.isNotEmpty) return fallbackName;
    return "-";
  }

  String getSpeedRatingName(int? id, {String? fallbackName}) {
    if (masterData.value != null && id != null && id != 0) {
      try {
        final match = masterData.value!.tireSpeedRatings.where((e) => e.speedRatingId == id);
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

  Future<String> getParentAccountName() async {
    final name = await SecureStorage.getParentAccountName();
    final id = await SecureStorage.getParentAccountId();
    if (name != null && id != null) return "$name - $id";
    return "NA";
  }

  String formatDisplayDate(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty) return "-";
    try {
      final raw      = dateStr.trim();
      final datePart = raw.contains('T') ? raw.split('T')[0] : raw.split(' ')[0];
      final parts    = datePart.split('-');
      if (parts.length < 3) return raw;
      final year     = parts[0];
      final month    = parts[1];
      final day      = parts[2];
      return "$day/$month/$year";
    } catch (_) {
      return dateStr;
    }
  }
  // TyreViewController ke andar ye method update ya add karein:

  String getMultiTireSizeNames(dynamic idOrIds, {String? fallbackName}) {
    if (masterData.value == null) return fallbackName ?? "-";

    List<int> ids = [];

    // Check agar data multiple IDs (List) hai ya single int
    if (idOrIds is List<int>) {
      ids = idOrIds;
    } else if (idOrIds is int && idOrIds != 0) {
      ids = [idOrIds];
    } else if (idOrIds is String && idOrIds.isNotEmpty) {
      // Agar API se "1,2,3" string format mein aa raha ho
      ids = idOrIds.split(',').map((e) => int.tryParse(e.trim()) ?? 0).where((id) => id != 0).toList();
    }

    if (ids.isEmpty) return fallbackName ?? "-";

    List<String> names = [];
    for (var id in ids) {
      try {
        final t = masterData.value!.tireSizes.firstWhere((e) => e.tireSizeId == id);
        names.add(t.tireSizeName);
      } catch (_) {
        // Agar master data me na mile toh fallback use karein
      }
    }

    return names.isNotEmpty ? names.join(", ") : (fallbackName ?? "-");
  }

  @override
  void onClose() {
    tabController.dispose();
    super.onClose();
  }
}