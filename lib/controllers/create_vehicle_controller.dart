import 'package:emtrack/controllers/preferences_controller.dart';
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
  /* ---------------- PRESSURE CONTROLLERS ---------------- */
// TextField controllers for each axle pressure input
  final List<TextEditingController> _pressureControllers = [];

  TextEditingController getPressureController(int index) {
    while (_pressureControllers.length <= index) {
      _pressureControllers.add(TextEditingController(text: '0'));
    }
    return _pressureControllers[index];
  }

  void setPressure(int index, int value) {
    if (index < axlePressures.length) {
      axlePressures[index] = value < 0 ? 0 : value;
      axlePressures.refresh();
      // Sync controller text only if different (avoid cursor jump)
      final ctrl = getPressureController(index);
      final newText = axlePressures[index].toString();
      if (ctrl.text != newText) {
        ctrl.text = newText;
        ctrl.selection = TextSelection.collapsed(offset: newText.length);
      }
    }
  }

  /* ---------------- LOADING STATE ---------------- */
  RxBool isLoadingMasterData = true.obs;
  RxBool isSubmitting        = false.obs;

// Dynamic preferences
  final RxString pressureUnit = 'PSI'.obs;
  final RxString measurementUnit = '/32nds'.obs;
  final RxString kmMilesLabel = 'KM'.obs;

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
  // ✅ FIX: pressure per axle — stored as list matching axle count from config
  RxList<int> axlePressures = <int>[0, 0].obs;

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
    _resetPressures();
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
    _resetPressures();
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
    // ✅ FIX: Initialize pressure array to match number of axles in config
    _resetPressures();
    print("🔧 Axle config selected: $_selectedAxleConfigName → ${axlePressures.length} axles");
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

  // ✅ FIX: trackingMethodValue returns integer (1/2/3) — correct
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

  /* ──────────────────────────────────────────────────────────
     ✅ FIX: recommendedPressure as COMMA STRING matching old app
     Old app: pressure[0]+","+pressure[1]+... trimmed
     e.g. axleConfig "22" → 2 axles → "32,45"
     ────────────────────────────────────────────────────────── */
  String get recommendedPressureString {
    if (axlePressures.isEmpty) return "0,0";
    return axlePressures.join(',');
  }

  /* ──────────────────────────────────────────────────────────
     Reset pressures to match axle count from config
     axleConfig "22" → 2 axles → [0, 0]
     axleConfig "222" → 3 axles → [0, 0, 0]
     ────────────────────────────────────────────────────────── */
  void _resetPressures() {
    final config = axleConfigValue;
    final int axleCount = config.replaceAll(RegExp(r'[^0-9]'), '').length;
    axlePressures.value = List.filled(axleCount > 0 ? axleCount : 2, 0);
    // Reset all pressure controllers
    for (int i = 0; i < _pressureControllers.length; i++) {
      _pressureControllers[i].text = '0';
    }
  }
  void incrementPressure(int axleIndex) {
    if (axleIndex < axlePressures.length) {
      axlePressures[axleIndex]++;
      axlePressures.refresh();
      final ctrl = getPressureController(axleIndex);
      ctrl.text = axlePressures[axleIndex].toString();
      ctrl.selection = TextSelection.collapsed(offset: ctrl.text.length);
    }
  }

  void decrementPressure(int axleIndex) {
    if (axleIndex < axlePressures.length && axlePressures[axleIndex] > 0) {
      axlePressures[axleIndex]--;
      axlePressures.refresh();
      final ctrl = getPressureController(axleIndex);
      ctrl.text = axlePressures[axleIndex].toString();
      ctrl.selection = TextSelection.collapsed(offset: ctrl.text.length);
    }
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
        trackingMethod:      trackingMethodValue,
        removalTread:        double.parse(removalTread.value),
        manufacturer:        manufacturer.value,
        typeName:            type.value,
        modelName:           model.value,
        hoursDate:           DateTime.now(),
        vehjsonFootprint:    '{}',
        tireSize:            tyreSize.value,
        // ✅ FIX: axleConfig = actual string e.g. "22", NOT empty ""
        axleConfig:          axleConfigValue,
        axleConfigId:        axleConfigIdValue,
        areaOfOperation:     '',
        modifications:       '',
        imagesLocation:      '',
        installedTireCount:  0,
        installedTires:      [],
        currentMiles:        parsedMiles,
        currentHours:        double.tryParse(currentHours.value) ?? 0,
        averageLoadingReqId: 0,
        averageLoadingReq:   '',
        speedId:             0,
        speed:               '',
        cutting:             '',
        cuttingId:           0,
        severityComments:    comments.value,
        // ✅ FIX: recommendedPressure = comma string e.g. "32,45" matching old app
        recommendedPressure: recommendedPressureString,
        createdBy:           parentAccountId,
        createdDate:         DateTime.now(),
        updatedBy:           parentAccountId,
        updatedDate:         DateTime.now(),
        lastUpdatedDate:     DateTime.now(),
      );

      print("📤 VEHICLE PAYLOAD: ${vehicle.toJson()}");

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
    axlePressures.value  = [0, 0];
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
    for (final ctrl in _pressureControllers) {
      ctrl.dispose();
    }
    super.onClose();
  }
}