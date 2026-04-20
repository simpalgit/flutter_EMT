import 'package:emtrack/routes/app_pages.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:emtrack/controllers/all_vehicles_controller.dart';
import 'package:emtrack/controllers/home_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../models/masterDataMobileModel/tire_size_model.dart';
import '../models/masterDataMobileModel/manufacturer_model.dart';
import '../models/masterDataMobileModel/vehicle_model_item_model.dart';
import '../models/masterDataMobileModel/vehicle_type_model.dart';
import '../models/vehicle_model.dart';
import '../services/master_data_service.dart';
import '../services/create_vehicle_service.dart';

class VehicleController extends GetxController {
  final VehicleService _vehicleService = VehicleService();
  final MasterDataService _masterService = MasterDataService();

  /* ---------------- TEXT CONTROLLERS ---------------- */
  final manufacturerCtrl = TextEditingController();
  final typeCtrl         = TextEditingController();
  final modelCtrl        = TextEditingController();
  final tyreSizeCtrl     = TextEditingController();
  TextEditingController currentHoursCtrl = TextEditingController(text: "0");
  TextEditingController currentKmCtrl    = TextEditingController(text: "0");

  /* ---------------- LOADING STATE ---------------- */
  RxBool isLoadingMasterData = true.obs;
  RxBool isSubmitting        = false.obs;

  /* ---------------- BASIC ---------------- */
  RxString vehicleNumber      = ''.obs;
  RxString trackingMethodText = 'Hours'.obs;
  RxString removalTread       = ''.obs;
  RxString currentHours       = '0'.obs;
  RxString currentKm          = '0'.obs;
  RxString comments           = ''.obs;

  RxString selectedManufecturer = "".obs;
  RxString selectedType         = "".obs;
  RxString selectedModel        = "".obs;
  RxString selectedTyreSize     = "".obs;

  /* ---------------- PRESSURE ---------------- */
  RxInt axel1Pressure = 0.obs;
  RxInt axel2Pressure = 0.obs;

  /* ---------------- IDS ---------------- */
  RxInt manufacturerId = 0.obs;
  RxInt typeId         = 0.obs;
  RxInt modelId        = 0.obs;
  RxInt tireSizeId     = 0.obs;
  RxInt locationId     = 11711.obs;

  /* ---------------- DISPLAY ---------------- */
  RxString manufacturer = ''.obs;
  RxString type         = ''.obs;
  RxString model        = ''.obs;
  RxString tyreSize     = ''.obs;

  /* ---------------- ERROR MESSAGES ---------------- */
  RxString vehicleNumberError  = ''.obs;
  RxString trackingMethodError = ''.obs;
  RxString manufacturerError   = ''.obs;
  RxString typeError           = ''.obs;
  RxString modelError          = ''.obs;
  RxString tyreSizeError       = ''.obs;
  RxString removalTreadError   = ''.obs;
  RxString currentHoursError   = ''.obs;
  RxString currentKmError      = ''.obs;
  RxString commentsError       = ''.obs;

  /* ---------------- MASTER DATA ---------------- */
  List<Manufacturer>         manufacturers = [];
  List<VehicleType>          types         = [];
  List<VehicleModelItem>     models        = [];
  List<TireSize>             tireSizes     = [];
  List<Map<String, dynamic>> axleConfigs   = [];

  int    _selectedConfigurationId = 0;
  String _selectedAxleConfigName  = "";

  /* ---------------- DROPDOWN LISTS ---------------- */
  RxList<String> manufacturerList = <String>[].obs;
  RxList<String> typeList         = <String>[].obs;
  RxList<String> modelList        = <String>[].obs;
  RxList<String> tyreSizeList     = <String>[].obs;

  /* ---------------- VISIBILITY ---------------- */
  bool get showPressureSection => tireSizeId.value != 0;

  @override
  void onInit() {
    super.onInit();
    loadMasterData();
    ever(manufacturer, (v) => manufacturerCtrl.text = v);
    ever(type,         (v) => typeCtrl.text = v);
    ever(model,        (v) => modelCtrl.text = v);
    ever(tyreSize,     (v) => tyreSizeCtrl.text = v);
  }

  /* ---------------- LOAD DATA ---------------- */
  Future<void> loadMasterData() async {
    try {
      isLoadingMasterData.value = true;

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

      if (data['axleConfigs'] != null) {
        axleConfigs = (data['axleConfigs'] as List)
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }

      manufacturerList.value =
          manufacturers.map((e) => e.manufacturerName).toList();
      tyreSizeList.value =
          tireSizes.map((e) => e.tireSizeName).toSet().toList();
      modelList.clear();
    } catch (e) {
      print("❌ Master data load error: $e");
      Get.snackbar('Error', 'Failed to load master data. Please try again.',
          backgroundColor: Colors.red, colorText: Colors.white);
    } finally {
      isLoadingMasterData.value = false;
    }
  }

  /* ---------------- MANUFACTURER ---------------- */
  void selectManufacturer(String value) {
    manufacturer.value = value;
    final m = manufacturers.firstWhere(
          (e) => e.manufacturerName == value,
      orElse: () => manufacturers.first,
    );
    manufacturerId.value = m.manufacturerId;
    typeList.value = types
        .where((t) => t.manufacturerId == manufacturerId.value)
        .map((e) => e.typeName)
        .toSet()
        .toList();

    type.value = '';  typeId.value = 0;
    model.value = ''; modelId.value = 0;
    modelList.clear();
    _selectedConfigurationId = 0;
    _selectedAxleConfigName  = "";
    if (typeList.isEmpty) _showDialog('Type');
  }

  /* ---------------- TYPE ---------------- */
  void selectType(String value) {
    type.value = value;
    final t = types.firstWhere((e) => e.typeName == value,
        orElse: () => types.first);
    typeId.value = t.typeId;
    modelList.value = models
        .where((m) =>
    m.vehicleManufacturerId == manufacturerId.value &&
        m.vehicleTypeId == t.typeId)
        .map((e) => e.modelName)
        .toSet()
        .toList();
    model.value = ''; modelId.value = 0;
    _selectedConfigurationId = 0; _selectedAxleConfigName = "";
    if (modelList.isEmpty) _showDialog('Model');
  }

  /* ---------------- MODEL ---------------- */
  void selectModel(String value) {
    model.value = value;
    final matched = models
        .where((e) =>
    e.modelName == value &&
        e.vehicleManufacturerId == manufacturerId.value &&
        e.vehicleTypeId == typeId.value)
        .toList();

    if (matched.isEmpty) {
      modelId.value = 0; _selectedConfigurationId = 0;
      _selectedAxleConfigName = "";
      Get.snackbar('Error', 'Selected model not found');
      return;
    }
    final sel = matched.first;
    modelId.value = sel.modelId;
    _selectedConfigurationId = sel.configurationId;
    if (axleConfigs.isNotEmpty) {
      final cfg = axleConfigs.firstWhereOrNull(
              (c) => (c['configurationId'] as int?) == _selectedConfigurationId);
      _selectedAxleConfigName = cfg?['configurationName'] ?? "22";
    } else {
      _selectedAxleConfigName = "22";
    }
  }

  /* ---------------- TYRE SIZE ---------------- */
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

  String get axleConfigValue =>
      _selectedAxleConfigName.isNotEmpty ? _selectedAxleConfigName : "22";

  int get axleConfigIdValue =>
      _selectedConfigurationId > 0 ? _selectedConfigurationId : 1;

  int get installedTyreCount {
    if (_selectedAxleConfigName.isEmpty) return 4;
    return _selectedAxleConfigName
        .split('')
        .where((c) => RegExp(r'[0-9]').hasMatch(c))
        .fold(0, (sum, c) => sum + (int.tryParse(c) ?? 0));
  }

  // ─── ✅ Wheel positions generator ────────────────────────────────────────
  // axleConfig "22" → 1L,1R,2L,2R
  // axleConfig "222" → 1L,1R,2L,2R,3L,3R
  // axleConfig "24" → 1L,1R, 2LO,2LI,2RO,2RI
  List<Map<String, dynamic>> _buildInstalledTires() {
    final List<Map<String, dynamic>> tires = [];
    final String config = axleConfigValue;

    final double hrs = double.tryParse(currentHours.value) ?? 0.0;
    final double kms = double.tryParse(currentKm.value) ?? 0.0;

    int axleNumber = 1;
    for (int i = 0; i < config.length; i++) {
      final int tireCount = int.tryParse(config[i]) ?? 0;

      if (tireCount == 4) {
        // Dual tire each side: LO, LI, RI, RO
        tires.add(_emptyTire("${axleNumber}LO", hrs, kms));
        tires.add(_emptyTire("${axleNumber}LI", hrs, kms));
        tires.add(_emptyTire("${axleNumber}RI", hrs, kms));
        tires.add(_emptyTire("${axleNumber}RO", hrs, kms));
      } else {
        // Single tire each side: L, R (covers tireCount 1, 2, or default)
        tires.add(_emptyTire("${axleNumber}L", hrs, kms));
        tires.add(_emptyTire("${axleNumber}R", hrs, kms));
      }
      axleNumber++;
    }

    print("🔧 axleConfig: $config → ${tires.length} positions: "
        "${tires.map((t) => t['wheelPosition']).join(', ')}");
    return tires;
  }

  Map<String, dynamic> _emptyTire(
      String wheelPosition, double hrs, double kms) {
    return {
      "tireId":            0,
      "tireSerialNo":      "",
      "wheelPosition":     wheelPosition,
      "currentTreadDepth": 0.0,
      "currentPressure":   0.0,
      "currentHours":      hrs,
      "currentMiles":      kms,
      "outsideTread":      0.0,
      "insideTread":       0.0,
      "dispositionId":     0,
      "casingConditionId": 0,
      "wearConditionId":   0,
      "percentageWorn":    0.0,
      "originalTread":     0.0,
    };
  }

  /* ---------------- SUBMIT ---------------- */
  Future<void> submitForm() async {
    if (!_validateForm()) return;

    try {
      isSubmitting.value = true;

      final String? parentAccountId = await SecureStorage.getParentAccountId();
      final String? locId           = await SecureStorage.getLocationId();

      double parsedMiles = 0;
      if (trackingMethodValue == 2 || trackingMethodValue == 3) {
        parsedMiles = double.tryParse(currentKm.value) ?? 0;
      }

      final List<Map<String, dynamic>> installedTires = [];

      final vehicle = VehicleModel(
        locationId:          int.parse(locId.toString()),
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
        installedTires:      installedTires,
        axleConfigId:        axleConfigIdValue,
        currentMiles:        parsedMiles,
        currentHours:        double.tryParse(currentHours.value) ?? 0,
        averageLoadingReqId: 0,
        averageLoadingReq:   '',
        speedId:             0,
        speed:               '',
        cutting:             '',
        cuttingId:           0,
        trackingMethod:      trackingMethodValue,
        severityComments:    comments.value,
        recommendedPressure:
        ((axel1Pressure.value + axel2Pressure.value) / 2).toDouble(),
        createdBy:           parentAccountId,
        createdDate:         DateTime.now(),
        updatedBy:           parentAccountId,
        updatedDate:         DateTime.now(),
        lastUpdatedDate:     DateTime.now(),
      );

      int? vehicleId = await _vehicleService.createVehicle(vehicle);

      if (vehicleId == null) {
        Get.snackbar('Error', 'VEHICLE creation failed');
        return;
      }

      final bool savedOffline = vehicleId < 0;

      if (Get.isRegistered<HomeController>()) {
        Get.find<HomeController>().incrementVehicleCount();
      } else {
        final curV = SecureStorage.getLastVehicleCount() ?? 0;
        final curT = SecureStorage.getLastTyreCount() ?? 0;
        await SecureStorage.saveDashboardCounts(
            vehicleCount: curV + 1, tyreCount: curT);
      }

      if (Get.isRegistered<AllVehicleController>()) {
        Get.find<AllVehicleController>().refreshVehicles();
      }

      final String vehicleNoToSend = vehicleNumber.value;
      resetForm();

      Get.offAllNamed(AppPages.HOME, arguments: {
        "showSuccess":  true,
        "type":         "submit",
        "module":       "vehicle",
        "vehicleNo":    vehicleNoToSend,
        "vehicleId":    vehicleId,
        "savedOffline": savedOffline,
      });
    } catch (e) {
      print("❌ Submit error: $e");
      Get.snackbar('Error', 'Something went wrong. Please try again.');
    } finally {
      isSubmitting.value = false;
    }
  }
  /* ---------------- VALIDATION ---------------- */
  bool _validateForm() {
    _clearErrors();
    bool isValid = true;

    if (vehicleNumber.value.trim().isEmpty) {
      vehicleNumberError.value = "Vehicle ID is required.";
      isValid = false;
    } else if (Get.isRegistered<AllVehicleController>()) {
      final isDuplicate = Get.find<AllVehicleController>()
          .vehicleList
          .any((v) =>
      v.vehicleNumber!.toLowerCase() ==
          vehicleNumber.value.trim().toLowerCase());
      if (isDuplicate) {
        vehicleNumberError.value = "Vehicle number is already taken.";
        isValid = false;
      }
    }

    if (trackingMethodText.value.trim().isEmpty) {
      trackingMethodError.value = "Please select tracking method.";
      isValid = false;
    }

    // ✅ Validate Hours only when Hours or Both
    if (trackingMethodValue == 1 || trackingMethodValue == 3) {
      if (currentHours.value.trim().isEmpty) {
        currentHoursError.value = "Current hours is required.";
        isValid = false;
      } else if (double.tryParse(currentHours.value) == null) {
        currentHoursError.value = "Only numeric value is allowed.";
        isValid = false;
      } else if (double.parse(currentHours.value) < 0) {
        currentHoursError.value = "Current hours cannot be negative.";
        isValid = false;
      }
    }

    // ✅ Validate KM only when Distance or Both
    if (trackingMethodValue == 2 || trackingMethodValue == 3) {
      if (currentKm.value.trim().isEmpty) {
        currentKmError.value = "Current KM is required.";
        isValid = false;
      } else if (double.tryParse(currentKm.value) == null) {
        currentKmError.value = "Only numeric value is allowed.";
        isValid = false;
      } else if (double.parse(currentKm.value) < 0) {
        currentKmError.value = "Current KM cannot be negative.";
        isValid = false;
      }
    }

    if (manufacturerId.value == 0) {
      manufacturerError.value = "This is a required field.";
      isValid = false;
    }
    if (typeId.value == 0) {
      typeError.value = "Vehicle type is required.";
      isValid = false;
    }
    if (modelId.value == 0) {
      modelError.value = "Vehicle model is required.";
      isValid = false;
    }
    if (tireSizeId.value == 0) {
      tyreSizeError.value = "Vehicle tire size is required.";
      isValid = false;
    }

    if (removalTread.value.trim().isEmpty) {
      removalTreadError.value = "This field is required.";
      isValid = false;
    } else if (double.tryParse(removalTread.value) == null) {
      removalTreadError.value = "Only numeric values are allowed.";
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
  void clearCurrentHoursError()   => currentHoursError.value  = '';
  void clearCurrentKmError()      => currentKmError.value      = '';

  /* ---------------- RESET ---------------- */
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
    _selectedConfigurationId = 0;
    _selectedAxleConfigName  = "";
    axel1Pressure.value  = 32;
    axel2Pressure.value  = 32;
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
}