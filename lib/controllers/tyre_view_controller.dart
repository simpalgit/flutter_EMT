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
  @override
  void onInit() {
    super.onInit();
    tabController = TabController(length: 4, vsync: this);

    // Arguments check fix
    final dynamic args = Get.arguments;
    if (args != null && args is int) {
      fetchData(args);
    } else {
      // Agar id null hai toh loading band karke error dikhao
      isLoading.value = false;
      print("Error: Tire ID is null or not an int");
    }
  }

// Har Mapping method mein MasterData check lagao (Example):
  String getTireStatusName(int? id) {
    if (masterData.value == null || id == null || id == 0) return "-";
    try {
      final match = masterData.value!.tireStatus.where((e) => e.statusId == id);
      return match.isEmpty ? "-" : match.first.statusName.toString();
    } catch (e) {
      return "-";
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

  String getManufacturerName(int id) {
    if (masterData.value == null || id == 0) return "-";
    try {
      final m = masterData.value!.tireManufacturers.firstWhere(
            (e) => e.manufacturerId == id,
      );
      return m.manufacturerName;
    } catch (e) {
      return "-";
    }
  }

  String getTireSizeName(int id) {
    if (masterData.value == null || id == 0) return "-";
    try {
      final t = masterData.value!.tireSizes.firstWhere(
            (e) => e.tireSizeId == id,
      );
      return t.tireSizeName;
    } catch (e) {
      return "-";
    }
  }

  String getStarRatingName(int? id) {
    if (id == null || id == 0 || masterData.value == null) return "-";
    final match = masterData.value!.starRating.where((e) => e.ratingId == id);
    if (match.isEmpty) return "-";
    return match.first.ratingName;
  }

  String getTypeName(int id) {
    if (masterData.value == null || id == 0) return "-";
    final match = masterData.value!.tireTypes.where((e) => e.typeId == id);
    if (match.isEmpty) return "-";
    return match.first.typeName;
  }

  String getIndCodeName(int id) {
    if (masterData.value == null || id == 0) return "-";
    final match = masterData.value!.tireIndCodes.where((e) => e.codeId == id);
    if (match.isEmpty) return "-";
    return match.first.codeName;
  }

  String getCompoundName(int? id) {
    if (masterData.value == null || id == null || id == 0) return "-";
    final match = masterData.value!.tireCompounds.where(
          (e) => e.compoundId == id,
    );
    if (match.isEmpty) return "-";
    return match.first.compoundName;
  }

  String getLoadRatingName(int? id) {
    if (masterData.value == null || id == null || id == 0) return "-";
    final match = masterData.value!.tireLoadRatings.where(
          (e) => e.ratingId == id,
    );
    if (match.isEmpty) return "-";
    return match.first.ratingName;
  }

  String getFillTypeName(int? id) {
    if (masterData.value == null || id == null || id == 0) return "-";
    final match = masterData.value!.tireFillTypes.where(
          (e) => e.fillTypeId == id,
    );
    if (match.isEmpty) return "-";
    return match.first.fillTypeName;
  }

  // String getTireStatusName(int? id) {
  //   if (masterData.value == null || id == null || id == 0) return "-";
  //   final match = masterData.value!.tireStatus.where((e) => e.statusId == id);
  //   if (match.isEmpty) return "-";
  //   return match.first.statusName.toString();
  // }

  String getDispositionName(int? id) {
    if (masterData.value == null || id == null || id == 0) return "-";
    final match = masterData.value!.tireDispositions.where(
          (e) => e.dispositionId == id,
    );
    if (match.isEmpty) return "-";
    return match.first.dispositionName.toString();
  }

  String getSpeedRatingName(int? id) {
    if (masterData.value == null || id == null || id == 0) return "-";
    try {
      final match = masterData.value!.tireSpeedRatings.where(
            (e) => e.speedRatingId == id,
      );
      return match.isEmpty ? "-" : match.first.speedRatingName;
    } catch (_) {
      return "-";
    }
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
        return mileageType; // Jo bhi API bheje wahi dikhao
    }
  }

  Future<String> getParentAccountName() async {
    final name = await SecureStorage.getParentAccountName();
    final id = await SecureStorage.getParentAccountId();
    if (name != null && id != null) {
      return "$name - $id";
    }
    return "NA";
  }

  @override
  void onClose() {
    tabController.dispose();
    super.onClose();
  }
}