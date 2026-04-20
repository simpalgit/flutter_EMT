import 'package:emtrack/services/update_vehicle_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:emtrack/controllers/all_vehicles_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../models/masterDataMobileModel/tire_size_model.dart';
import '../models/masterDataMobileModel/manufacturer_model.dart';
import '../models/masterDataMobileModel/vehicle_model_item_model.dart';
import '../models/masterDataMobileModel/vehicle_type_model.dart';
import '../models/vehicle_model.dart';
import '../services/master_data_service.dart';
import '../utils/app_snackbar.dart';
import '../inspection/vehicle_inspe_service.dart';
import '../inspection/vehicle_inspe_model.dart';

class UpdateVehicleController extends GetxController {
  final UpdateVehicleService _vehicleService = UpdateVehicleService();
  final VehicleInspeService  _inspeService   = VehicleInspeService();

  /* ── Installed Tires for diagram ── */
  RxList<InstalledTire> installedTires = <InstalledTire>[].obs;
  RxBool tiresLoading = false.obs;
  final MasterDataService _masterService = MasterDataService();

  /* ── TEXT CONTROLLERS ── */
  final manufacturerCtrl  = TextEditingController();
  final typeCtrl          = TextEditingController();
  final modelCtrl         = TextEditingController();
  final tyreSizeCtrl      = TextEditingController();
  final TextEditingController vehicleIdCtrl      = TextEditingController();
  final TextEditingController vehicleNumberCtrl  = TextEditingController();
  final TextEditingController removalTreadCtrl   = TextEditingController();
  final TextEditingController commentsCtrl       = TextEditingController();
  final TextEditingController currentHoursCtrl   = TextEditingController();
  // ✅ NEW: Current KM controller
  final TextEditingController currentKmCtrl      = TextEditingController(text: "0");

  /* ── BASIC ── */
  RxString vehicleNumber        = ''.obs;
  RxString trackingMethodText   = 'Hours'.obs;
  RxString removalTread         = ''.obs;
  RxString currentHours         = '0'.obs;
  // ✅ NEW: Current KM
  RxString currentKm            = '0'.obs;
  RxString comments             = ''.obs;

  /* ── SELECTED VALUES ── */
  RxString selectedManufecturer = "".obs;
  RxString selectedType         = "".obs;
  RxString selectedModel        = "".obs;
  RxString selectedTyreSize     = "".obs;

  /* ── PRESSURE — supports up to 6 axles ── */
  RxInt vehicleId     = 0.obs;
  RxInt axel1Pressure = 0.obs;
  RxInt axel2Pressure = 0.obs;
  RxInt axel3Pressure = 0.obs;
  RxInt axel4Pressure = 0.obs;
  RxInt axel5Pressure = 0.obs;
  RxInt axel6Pressure = 0.obs;

  /* ── IDS ── */
  RxInt manufacturerId = 0.obs;
  RxInt typeId         = 0.obs;
  RxInt modelId        = 0.obs;
  RxInt tireSizeId     = 0.obs;
  RxInt locationId     = 11711.obs;

  /* ── DISPLAY ── */
  RxString manufacturer = ''.obs;
  RxString type         = ''.obs;
  RxString model        = ''.obs;
  RxString tyreSize     = ''.obs;

  /* ── ERROR MESSAGES ── */
  RxString vehicleNumberError   = ''.obs;
  RxString trackingMethodError  = ''.obs;
  RxString manufacturerError    = ''.obs;
  RxString typeError            = ''.obs;
  RxString modelError           = ''.obs;
  RxString tyreSizeError        = ''.obs;
  RxString removalTreadError    = ''.obs;
  RxString currentHoursError    = ''.obs;
  // ✅ NEW: Current KM error
  RxString currentKmError       = ''.obs;
  RxString commentsError        = ''.obs;

  /* ── MASTER DATA ── */
  List<Manufacturer>         manufacturers = [];
  List<VehicleType>          types         = [];
  List<VehicleModelItem>     models        = [];
  List<TireSize>             tireSizes     = [];

  /* ── DROPDOWN LISTS ── */
  RxList<String> manufacturerList = <String>[].obs;
  RxList<String> typeList         = <String>[].obs;
  RxList<String> modelList        = <String>[].obs;
  RxList<String> tyreSizeList     = <String>[].obs;

  /* ── VISIBILITY ── */
  bool get showPressureSection => tireSizeId.value != 0;

  int get axleCount {
    if (installedTires.isNotEmpty) {
      final axleNumbers = installedTires
          .map((t) => t.wheelPosition ?? '')
          .where((pos) => pos.isNotEmpty)
          .map((pos) =>
      int.tryParse(pos.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
          .where((n) => n > 0)
          .toSet();
      if (axleNumbers.isNotEmpty) return axleNumbers.length.clamp(1, 6);
    }
    int count = 0;
    if (axel1Pressure.value > 0) count++;
    if (axel2Pressure.value > 0) count++;
    if (axel3Pressure.value > 0) count++;
    if (axel4Pressure.value > 0) count++;
    if (axel5Pressure.value > 0) count++;
    if (axel6Pressure.value > 0) count++;
    return count.clamp(1, 6);
  }

  int    get installedTyreCount => axleCount * 2;
  String get axleConfigValue    => List.filled(axleCount, '2').join();

  int get axleConfigIdValue {
    switch (axleCount) {
      case 1:  return 1;
      case 2:  return 1;
      case 3:  return 2;
      case 4:  return 3;
      default: return 1;
    }
  }

  @override
  void onInit() {
    super.onInit();
    final int argVehicleId = Get.arguments as int;
    vehicleId.value    = argVehicleId;
    vehicleIdCtrl.text = argVehicleId.toString();

    removalTreadCtrl.text = removalTread.value;
    ever(removalTread, (v) => removalTreadCtrl.text = v);

    commentsCtrl.text = comments.value;
    ever(comments, (v) => commentsCtrl.text = v);

    currentHoursCtrl.text = currentHours.value;
    ever(currentHours, (v) => currentHoursCtrl.text = v);

    // ✅ sync KM controller
    currentKmCtrl.text = currentKm.value;
    ever(currentKm, (v) => currentKmCtrl.text = v);

    loadMasterData().then((_) => loadVehicleForEdit(argVehicleId));

    ever(manufacturer, (v) => manufacturerCtrl.text = v);
    ever(type,         (v) => typeCtrl.text = v);
    ever(model,        (v) => modelCtrl.text = v);
    ever(tyreSize,     (v) => tyreSizeCtrl.text = v);
  }

  Future<void> loadVehicleForEdit(int vId) async {
    final vehicle = await _vehicleService.getVehicleById(vId);
    if (vehicle == null) return;

    vehicleId.value    = vehicle.vehicleId ?? 0;
    vehicleIdCtrl.text = vehicleId.value.toString();

    vehicleNumber.value    = vehicle.vehicleNumber ?? '';
    vehicleNumberCtrl.text = vehicleNumber.value;
    trackingMethodText.value = _trackingTextFromValue(vehicle.mileageType);

    removalTread.value    = vehicle.removalTread?.toString() ?? '';
    removalTreadCtrl.text = removalTread.value;

    comments.value    = vehicle.severityComments ?? '';
    commentsCtrl.text = comments.value;

    currentHours.value    = vehicle.currentHours?.toString() ?? '0';
    currentHoursCtrl.text = currentHours.value;

    // ✅ Load current KM from vehicle
    currentKm.value    = vehicle.currentMiles?.toString() ?? '0';
    currentKmCtrl.text = currentKm.value;

    manufacturerId.value = vehicle.manufacturerId ?? 0;
    typeId.value         = vehicle.typeId ?? 0;
    modelId.value        = vehicle.modelId ?? 0;
    tireSizeId.value     = vehicle.tireSizeId ?? 0;

    manufacturer.value = vehicle.manufacturer!.toUpperCase();
    type.value         = vehicle.typeName ?? '';
    model.value        = vehicle.modelName ?? '';
    tyreSize.value     = vehicle.tireSize ?? '';

    selectedManufecturer.value = manufacturer.value;
    selectedType.value         = type.value;
    selectedModel.value        = model.value;
    selectedTyreSize.value     = tyreSize.value;

    typeList.value = types
        .where((t) => t.manufacturerId == manufacturerId.value)
        .map((e) => e.typeName)
        .toList();

    final recommended = vehicle.recommendedPressure?.toInt() ?? 0;
    axel1Pressure.value = recommended;
    axel2Pressure.value = recommended;

    await fetchInstalledTires(vehicleId.value);
    update();
  }

  Future<void> fetchInstalledTires(int vId) async {
    tiresLoading.value = true;
    try {
      final response = await _inspeService.getInspectionRecord(vId.toString());
      if (response != null && response.didError == false) {
        installedTires.assignAll(response.model?.installedTires ?? []);
      }
    } catch (e) {
      print('⚠️ UpdateVehicle fetchInstalledTires error: $e');
    } finally {
      tiresLoading.value = false;
    }
  }

  String _trackingTextFromValue(int? value) {
    switch (value) {
      case 1:  return 'Hours';
      case 2:  return 'Distance';
      case 3:  return 'Both';
      default: return 'Hours';
    }
  }

  /* ── LOAD MASTER DATA ── */
  Future<void> loadMasterData() async {
    final data = await _masterService.fetchMasterData();

    manufacturers = (data['vehicleManufacturers'] as List).map((e) {
      final m = Manufacturer.fromJson(e);
      return Manufacturer(
        manufacturerId:   m.manufacturerId,
        manufacturerName: m.manufacturerName.toUpperCase(),
        activeFlag:       false,
      );
    }).toList();

    types = (data['vehicleTypes'] as List)
        .map((e) => VehicleType.fromJson(e))
        .toList();

    models = (data['vehicleModels'] as List)
        .map((e) => VehicleModelItem.fromJson(e))
        .toList();

    tireSizes = (data['tireSizes'] as List)
        .map((e) => TireSize.fromJson(e))
        .where((t) => t.tireSizeName.trim().isNotEmpty)
        .toList();

    manufacturerList.value =
        manufacturers.map((e) => e.manufacturerName.toUpperCase()).toList();
    modelList.value   = models.map((e) => e.modelName).toSet().toList();
    tyreSizeList.value = tireSizes.map((e) => e.tireSizeName).toSet().toList();
  }

  /* ── SELECTIONS ── */
  void selectManufacturer(String value) {
    manufacturer.value = value;
    final m = manufacturers.firstWhere(
            (e) => e.manufacturerName.toUpperCase() == value,
        orElse: () => manufacturers.first);
    manufacturerId.value = m.manufacturerId;
    typeList.value = types
        .where((t) => t.manufacturerId == manufacturerId.value)
        .map((e) => e.typeName)
        .toList();
    type.value = ''; typeId.value = 0;
    if (typeList.isEmpty) _showDialog('Type');
  }

  void selectType(String value) {
    type.value = value;
    final t = types.firstWhere((e) => e.typeName == value,
        orElse: () => types.first);
    typeId.value = t.typeId;
  }

  void selectModel(String value) {
    model.value = value;
    final matched = models.where((e) => e.modelName == value).toList();
    if (matched.isEmpty) {
      modelId.value = 0;
      Get.snackbar('Error', 'Selected model not found');
      return;
    }
    modelId.value = matched.first.modelId;
  }

  void selectTyreSize(String value) {
    tyreSize.value = value;
    final matched = tireSizes.where((e) => e.tireSizeName == value).toList();
    if (matched.isEmpty) {
      tireSizeId.value = 0;
      Get.snackbar('Error', 'Selected tyre size not found');
      return;
    }
    tireSizeId.value = matched.first.tireSizeId;
  }

  int get trackingMethodValue {
    switch (trackingMethodText.value) {
      case 'Hours':    return 1;
      case 'Distance': return 2;
      case 'Both':     return 3;
      default:         return 1;
    }
  }

  /* ── UPDATE SUBMIT ── */
  Future<void> updateForm() async {
    if (vehicleId.value == 0) {
      Get.snackbar('Error', 'Vehicle ID missing, cannot update');
      return;
    }
    if (!_validateForm()) return;

    final String? parentAccountId = await SecureStorage.getParentAccountId();

    final List<RxInt> allPressures = [
      axel1Pressure, axel2Pressure, axel3Pressure,
      axel4Pressure, axel5Pressure, axel6Pressure,
    ];
    final activePressures = allPressures
        .take(axleCount)
        .map((p) => p.value)
        .where((p) => p > 0)
        .toList();
    final double avgPressure = activePressures.isEmpty
        ? 0
        : activePressures.reduce((a, b) => a + b) / activePressures.length;

    // ✅ currentMiles = currentKm when Distance/Both
    double parsedMiles = 0;
    if (trackingMethodValue == 2 || trackingMethodValue == 3) {
      parsedMiles = double.tryParse(currentKm.value) ?? 0;
    }

    final vehicle = VehicleModel(
      vehicleId:           vehicleId.value,
      locationId:          locationId.value,
      manufacturerId:      manufacturerId.value,
      modelId:             modelId.value,
      parentAccountId:     int.parse(parentAccountId.toString()),
      registeredDate:      DateTime.now(),
      tireSizeId:          tireSizeId.value,
      typeId:              typeId.value,
      vehicleNumber:       vehicleNumber.value,
      mileageType:         trackingMethodValue,
      removalTread:        double.parse(removalTread.value),
      manufacturer:        manufacturer.value,
      typeName:            type.value,
      modelName:           model.value,
      hoursDate:           DateTime.now(),
      vehjsonFootprint:    '{}',
      tireSize:            tyreSize.value,
      axleConfig:          axleConfigValue,
      areaOfOperation:     '',
      modifications:       '',
      imagesLocation:      '',
      installedTireCount:  installedTyreCount,
      axleConfigId:        axleConfigIdValue,
      // ✅ updated
      currentMiles:        parsedMiles,
      currentHours:        double.tryParse(currentHours.value) ?? 0.0,
      averageLoadingReqId: 0,
      averageLoadingReq:   '',
      speedId:             0,
      speed:               '',
      cutting:             '',
      cuttingId:           0,
      trackingMethod:      trackingMethodValue,
      severityComments:    comments.value,
      recommendedPressure: avgPressure,
      createdBy:           parentAccountId,
      createdDate:         DateTime.now(),
      updatedBy:           parentAccountId,
      updatedDate:         DateTime.now(),
      lastUpdatedDate:     DateTime.now(),
    );

    await _vehicleService.updateVehicle(vehicle);

    if (Get.isRegistered<AllVehicleController>()) {
      Get.find<AllVehicleController>().refreshVehicles();
    }

    Get.offAllNamed('/vehicle-inspec-view', arguments: vehicleId.value);
    AppSnackbar.success('Vehicle Updated Successfully',
        title: 'Vehicle Updated Successfully');
    resetForm();
  }

  /* ── VALIDATION ── */
  bool _validateForm() {
    _clearErrors();
    bool isValid = true;

    if (vehicleNumber.value.trim().isEmpty) {
      vehicleNumberError.value = 'This field is required';
      isValid = false;
    }
    if (trackingMethodText.value.trim().isEmpty) {
      trackingMethodError.value = 'This field is required';
      isValid = false;
    }

    // ✅ Hours validation
    if (trackingMethodValue == 1 || trackingMethodValue == 3) {
      if (currentHours.value.trim().isEmpty) {
        currentHoursError.value = 'Current hours is required.';
        isValid = false;
      } else if (double.tryParse(currentHours.value) == null) {
        currentHoursError.value = 'Only numeric value allowed.';
        isValid = false;
      }
    }

    // ✅ KM validation
    if (trackingMethodValue == 2 || trackingMethodValue == 3) {
      if (currentKm.value.trim().isEmpty) {
        currentKmError.value = 'Current KM is required.';
        isValid = false;
      } else if (double.tryParse(currentKm.value) == null) {
        currentKmError.value = 'Only numeric value allowed.';
        isValid = false;
      }
    }

    if (manufacturer.value.isEmpty || manufacturerId.value == 0) {
      manufacturerError.value = 'This field is required';
      isValid = false;
    }
    if (type.value.isEmpty || typeId.value == 0) {
      typeError.value = 'This field is required';
      isValid = false;
    }
    if (model.value.isEmpty || modelId.value == 0) {
      modelError.value = 'This field is required';
      isValid = false;
    }
    if (tyreSize.value.isEmpty || tireSizeId.value == 0) {
      tyreSizeError.value = 'This field is required';
      isValid = false;
    }
    if (removalTread.value.trim().isEmpty) {
      removalTreadError.value = 'This field is required';
      isValid = false;
    } else if (double.tryParse(removalTread.value) == null) {
      removalTreadError.value = 'Must be a valid number';
      isValid = false;
    }
    return isValid;
  }

  void _clearErrors() {
    vehicleNumberError.value  = '';
    trackingMethodError.value = '';
    manufacturerError.value   = '';
    typeError.value           = '';
    modelError.value          = '';
    tyreSizeError.value       = '';
    removalTreadError.value   = '';
    commentsError.value       = '';
    currentHoursError.value   = '';
    currentKmError.value      = '';
  }

  void clearVehicleNumberError()  => vehicleNumberError.value  = '';
  void clearTrackingMethodError() => trackingMethodError.value = '';
  void clearManufacturerError()   => manufacturerError.value   = '';
  void clearTypeError()           => typeError.value           = '';
  void clearModelError()          => modelError.value          = '';
  void clearTyreSizeError()       => tyreSizeError.value       = '';
  void clearRemovalTreadError()   => removalTreadError.value   = '';
  void clearCommentsError()       => commentsError.value       = '';
  void clearCurrentHoursError()   => currentHoursError.value   = '';
  void clearCurrentKmError()      => currentKmError.value      = '';

  /* ── RESET ── */
  void resetForm() {
    vehicleNumber.value  = '';
    manufacturer.value   = '';
    type.value           = '';
    model.value          = '';
    tyreSize.value       = '';
    removalTread.value   = '';
    comments.value       = '';
    currentHours.value   = '0';
    currentKm.value      = '0';
    manufacturerId.value = 0;
    typeId.value         = 0;
    modelId.value        = 0;
    tireSizeId.value     = 0;
    for (final p in [axel1Pressure,axel2Pressure,axel3Pressure,
      axel4Pressure,axel5Pressure,axel6Pressure]) {
      p.value = 0;
    }
    installedTires.clear();
    currentHoursCtrl.clear();
    currentKmCtrl.clear();
  }

  void _showDialog(String name) {
    Get.defaultDialog(
      title: 'Data Not Available',
      middleText: '$name data not available',
      textConfirm: 'OK',
      onConfirm: Get.back,
    );
  }

  @override
  void onClose() {
    vehicleIdCtrl.dispose();
    manufacturerCtrl.dispose();
    typeCtrl.dispose();
    modelCtrl.dispose();
    tyreSizeCtrl.dispose();
    vehicleNumberCtrl.dispose();
    removalTreadCtrl.dispose();
    commentsCtrl.dispose();
    currentHoursCtrl.dispose();
    currentKmCtrl.dispose();
    super.onClose();
  }

  void setremoveZero(dynamic value) {
    double d = double.tryParse(value.toString()) ?? 0;
    currentHoursCtrl.text =
    d % 1 == 0 ? d.toInt().toString() : d.toString();
  }
}