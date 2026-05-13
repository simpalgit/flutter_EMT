import 'package:emtrack/controllers/preferences_controller.dart';
import 'package:emtrack/l10n/app_localizations.dart';
import 'package:emtrack/routes/app_pages.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:emtrack/utils/hive_prefe.dart';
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
import '../services/update_vehicle_service.dart'; // ✅ FIX: comments cache ke liye

class VehicleController extends GetxController {
  final VehicleService _vehicleService = VehicleService();
  final MasterDataService _masterService = MasterDataService();

  /* ---------------- TEXT CONTROLLERS ---------------- */
  final manufacturerCtrl = TextEditingController();
  final typeCtrl = TextEditingController();
  final modelCtrl = TextEditingController();
  final tyreSizeCtrl = TextEditingController();
  TextEditingController currentHoursCtrl = TextEditingController(text: "0");
  TextEditingController currentKmCtrl = TextEditingController(text: "0");

  /* ---------------- LOADING STATE ---------------- */
  RxBool isLoadingMasterData = true.obs;
  RxBool isSubmitting = false.obs;


  final RxString _selectedAxleConfigNameRx = "".obs;
  String get axleConfigValue =>
      _selectedAxleConfigNameRx.value.isNotEmpty
          ? _selectedAxleConfigNameRx.value
          : "22";




  // Dynamic preferences
  final RxString pressureUnit = 'PSI'.obs;
  final RxString measurementUnit = '/32nds'.obs;
  final RxString kmMilesLabel = 'KM'.obs;

  final List<TextEditingController> _pressureControllers = [];

  TextEditingController getPressureController(int index) {
    while (_pressureControllers.length <= index) {
      _pressureControllers.add(TextEditingController(text: '0'));
    }
    return _pressureControllers[index];
  }

  /* ---------------- BASIC ---------------- */
  RxString vehicleNumber = ''.obs;
  RxString trackingMethodText = 'Hours'.obs;
  RxString removalTread = ''.obs;
  RxString currentHours = '0'.obs;
  RxString currentKm = '0'.obs;
  RxString comments = ''.obs;

  RxString selectedManufecturer = "".obs;
  RxString selectedType = "".obs;
  RxString selectedModel = "".obs;
  RxString selectedTyreSize = "".obs;

  RxList<int> axlePressures = <int>[0, 0].obs;

  /* ---------------- IDS ---------------- */
  RxInt manufacturerId = 0.obs;
  RxInt typeId = 0.obs;
  RxInt modelId = 0.obs;
  RxInt tireSizeId = 0.obs;
  RxInt locationId = 11711.obs;

  /* ---------------- DISPLAY ---------------- */
  RxString manufacturer = ''.obs;
  RxString type = ''.obs;
  RxString model = ''.obs;
  RxString tyreSize = ''.obs;

  /* ---------------- ERROR MESSAGES ---------------- */
  RxString vehicleNumberError = ''.obs;
  RxString trackingMethodError = ''.obs;
  RxString manufacturerError = ''.obs;
  RxString typeError = ''.obs;
  RxString modelError = ''.obs;
  RxString tyreSizeError = ''.obs;
  RxString removalTreadError = ''.obs;
  RxString currentHoursError = ''.obs;
  RxString currentKmError = ''.obs;
  RxString commentsError = ''.obs;

  /* ---------------- MASTER DATA ---------------- */
  List<Manufacturer> manufacturers = [];
  List<VehicleType> types = [];
  List<VehicleModelItem> models = [];
  List<TireSize> tireSizes = [];
  List<Map<String, dynamic>> axleConfigs = [];

  int _selectedConfigurationId = 0;
  String _selectedAxleConfigName = "";

  /* ---------------- DROPDOWN LISTS ---------------- */
  RxList<String> manufacturerList = <String>[].obs;
  RxList<String> typeList = <String>[].obs;
  RxList<String> modelList = <String>[].obs;
  RxList<String> tyreSizeList = <String>[].obs;

  /* ---------------- VISIBILITY ---------------- */
  bool get showPressureSection => tireSizeId.value != 0;

  @override
  void onInit() {
    super.onInit();
    _loadPreferences();
    loadMasterData();
    ever(manufacturer, (v) => manufacturerCtrl.text = v);
    ever(type, (v) => typeCtrl.text = v);
    ever(model, (v) => modelCtrl.text = v);
    ever(tyreSize, (v) => tyreSizeCtrl.text = v);
  }

  void _loadPreferences() {
    final savedPressure = HivePref.get<String>('pref_pressure');
    final savedMeasurement = HivePref.get<String>('pref_measurement');
    if (savedPressure != null && savedPressure.isNotEmpty) {
      pressureUnit.value = savedPressure.toUpperCase();
    }
    if (savedMeasurement != null && savedMeasurement.isNotEmpty) {
      kmMilesLabel.value = savedMeasurement.toLowerCase() == 'metric'
          ? 'KM'
          : 'Miles';
    }
  }

  /* ---------------- LOAD DATA ---------------- */
  Future<void> loadMasterData() async {
    try {
      isLoadingMasterData.value = true;

      final data = await _masterService.fetchMasterData();

      manufacturers = (data['vehicleManufacturers'] as List).map((e) {
        final m = Manufacturer.fromJson(e);
        return Manufacturer(
          manufacturerId: m.manufacturerId,
          manufacturerName: m.manufacturerName.toUpperCase(),
          activeFlag: false,
        );
      }).toList();

      types = (data['vehicleTypes'] as List)
          .map((e) => VehicleType.fromJson(e))
          .toList();

      print('🔍 vehicleTypes loaded: ${types.length}');
      if (types.isNotEmpty) {
        print('🔍 Sample type: ${types.first.typeName} | manufacturerId: ${types.first.manufacturerId}');
        print('🔍 All type manufacturerIds: ${types.map((t) => t.manufacturerId).toSet().toList()}');
      }

      models = (data['vehicleModels'] as List)
          .map((e) => VehicleModelItem.fromJson(e))
          .toList();

      // ✅ DEBUG — models ka raw JSON aur parsed values
      print('🔍 Total models: ${models.length}');
      if (models.isNotEmpty) {
        print('🔍 Sample model RAW JSON: ${(data['vehicleModels'] as List).first}');
        print('🔍 Sample model PARSED: modelId=${models.first.modelId} | vehicleManufacturerId=${models.first.vehicleManufacturerId} | vehicleTypeId=${models.first.vehicleTypeId} | modelName=${models.first.modelName}');
      }

      // ✅ BELL (mfgId=5) ke models check karo
      final bellModels = models.where((m) => m.vehicleManufacturerId == 5).toList();
      print('🔍 Models for manufacturerId=5 (BELL): ${bellModels.length}');
      if (bellModels.isNotEmpty) {
        print('🔍 BELL model typeIds: ${bellModels.map((m) => m.vehicleTypeId).toSet().toList()}');
        print('🔍 BELL sample model: ${bellModels.first.modelName} | typeId=${bellModels.first.vehicleTypeId}');
      }

      tireSizes = (data['tireSizes'] as List)
          .map((e) => TireSize.fromJson(e))
          .where((t) => t.tireSizeName.trim().isNotEmpty)
          .toList();

      if (data['axleConfigs'] != null) {
        axleConfigs = (data['axleConfigs'] as List)
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }

      manufacturerList.value = manufacturers
          .map((e) => e.manufacturerName)
          .toList();
      tyreSizeList.value = tireSizes
          .map((e) => e.tireSizeName)
          .toSet()
          .toList();
      modelList.clear();
    } catch (e) {
      print("❌ Master data load error: $e");
      Get.snackbar(
        'Error',
        'Failed to load master data. Please try again.',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    } finally {
      isLoadingMasterData.value = false;
    }
  }

  void incrementPressure(int axleIndex) {
    if (axleIndex < axlePressures.length) {
      axlePressures[axleIndex]++;
      axlePressures.refresh();
      // ✅ TextEditingController bhi update karo
      getPressureController(axleIndex).text = axlePressures[axleIndex]
          .toString();
    }
  }

  void decrementPressure(int axleIndex) {
    if (axleIndex < axlePressures.length && axlePressures[axleIndex] > 0) {
      axlePressures[axleIndex]--;
      axlePressures.refresh();
      // ✅ TextEditingController bhi update karo
      getPressureController(axleIndex).text = axlePressures[axleIndex]
          .toString();
    }
  }

  // ✅ YE METHOD ADD KARO - view mein setPressure call ho raha hai
  void setPressure(int axleIndex, int value) {
    if (axleIndex < axlePressures.length) {
      axlePressures[axleIndex] = value;
      axlePressures.refresh();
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

    // ✅ Pehle manufacturer ke types ka typeId nikalo models se
    final mfgTypeIds = models
        .where((model) => model.vehicleManufacturerId == m.manufacturerId)
        .map((model) => model.vehicleTypeId)
        .toSet();

    print('🔍 mfgTypeIds for ${m.manufacturerName}: $mfgTypeIds');

    // ✅ Sirf wahi types dikhao jo is manufacturer ke models mein hain
    typeList.value = types
        .where((t) => mfgTypeIds.contains(t.typeId))
        .map((e) => e.typeName)
        .toSet()
        .toList();

    print('🔍 Filtered typeList: $typeList');

    type.value = '';
    typeId.value = 0;
    typeCtrl.clear();
    model.value = '';
    modelId.value = 0;
    modelCtrl.clear();
    modelList.clear();
    _selectedConfigurationId = 0;
    _selectedAxleConfigName = "";
    _resetPressures();
  }

  void selectType(String value) {
    type.value = value;

    // ✅ Models se sahi typeId nikalo — manufacturer filter ke saath
    final matchedTypeId = models
        .where(
          (m) =>
      m.vehicleManufacturerId == manufacturerId.value &&
          _getTypeNameById(m.vehicleTypeId) == value,
    )
        .map((m) => m.vehicleTypeId)
        .toSet()
        .firstOrNull;

    if (matchedTypeId == null) {
      print('❌ TypeId not found for: $value');
      return;
    }

    typeId.value = matchedTypeId;
    print('✅ Correct typeId for $value: $matchedTypeId');

    modelList.value = models
        .where(
          (m) =>
      m.vehicleManufacturerId == manufacturerId.value &&
          m.vehicleTypeId == matchedTypeId,
    )
        .map((e) => e.modelName)
        .toSet()
        .toList();

    print('✅ modelList: $modelList');

    model.value = '';
    modelId.value = 0;
    modelCtrl.clear();
    _selectedConfigurationId = 0;
    _selectedAxleConfigName = "";
    _resetPressures();
  }

// ✅ Helper — typeId se typeName lookup
  String _getTypeNameById(int typeId) {
    final found = types.firstWhereOrNull((t) => t.typeId == typeId);
    return found?.typeName ?? '';
  }

  void selectModel(String value) {
    model.value = value;
    final matched = models
        .where(
          (e) =>
      e.modelName == value &&
          e.vehicleManufacturerId == manufacturerId.value &&
          e.vehicleTypeId == typeId.value,
    )
        .toList();

    if (matched.isEmpty) {
      modelId.value = 0;
      _selectedConfigurationId = 0;
      _selectedAxleConfigName = "";
      Get.snackbar('Error', 'Selected model not found');
      return;
    }

    final sel = matched.first;
    modelId.value = sel.modelId;
    _selectedConfigurationId = sel.configurationId;

    if (axleConfigs.isNotEmpty) {
      final cfg = axleConfigs.firstWhereOrNull(
            (c) => (c['configurationId'] as int?) == _selectedConfigurationId,
      );
      _selectedAxleConfigNameRx.value = cfg?['configurationName'] ?? "22";
    } else {
      _selectedAxleConfigName = "22";
    }

    _resetPressures();

    // ✅ Pressure controllers bhi sync karo
    for (int i = 0; i < axlePressures.length; i++) {
      final ctrl = getPressureController(i);
      ctrl.text = axlePressures[i].toString();
    }

    print(
      "🔧 Axle config: $_selectedAxleConfigName → ${axlePressures.length} axles | pressures=${axlePressures.toList()}",
    );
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
      case 'Hours':
        return 1;
      case 'Distance':
        return 2;
      case 'Both':
        return 3;
      default:
        return 1;
    }
  }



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
     Axle count adjust karo — existing pressure values PRESERVE karo
     axleConfig "22" → 2 axles → existing [80, 75, 70] → [80, 75]
     axleConfig "222" → 3 axles → existing [80, 75] → [80, 75, 0]
     ────────────────────────────────────────────────────────── */
  void _resetPressures() {
    final config = axleConfigValue;
    final int newAxleCount = config.replaceAll(RegExp(r'[^0-9]'), '').length;
    final int count = newAxleCount > 0 ? newAxleCount : 2;

    // ✅ FIX: Existing values preserve karo — sirf count adjust karo
    final oldPressures = List<int>.from(axlePressures);
    axlePressures.value = List.generate(count, (i) {
      if (i < oldPressures.length) return oldPressures[i]; // purani value
      return 0; // naya axle
    });
    axlePressures.refresh();
  }

  /* ---------------- SUBMIT ---------------- */
  Future<void> submitForm(AppLocalizations l10n) async {
    // ✅ Added l10n parameter
    if (!_validateForm(l10n)) return; // ✅ Passing l10n to validation

    try {
      isSubmitting.value = true;

      final String? parentAccountId = await SecureStorage.getParentAccountId();
      final String? locId = await SecureStorage.getLocationId();

      double parsedMiles = 0;
      if (trackingMethodValue == 2 || trackingMethodValue == 3) {
        parsedMiles = double.tryParse(currentKm.value) ?? 0;
      }

      final vehicle = VehicleModel(
        locationId: int.parse(locId.toString()),
        manufacturerId: manufacturerId.value,
        modelId: modelId.value,
        parentAccountId: int.parse(parentAccountId.toString()),
        registeredDate: DateTime.now(),
        tireSizeId: tireSizeId.value,
        typeId: typeId.value,
        vehicleNumber: vehicleNumber.value,
        mileageType: trackingMethodValue,
        trackingMethod: trackingMethodValue,
        removalTread: double.parse(removalTread.value),
        manufacturer: manufacturer.value,
        typeName: type.value,
        modelName: model.value,
        hoursDate: DateTime.now(),
        vehjsonFootprint: '{}',
        tireSize: tyreSize.value,
        // ✅ FIX: axleConfig = actual string e.g. "22", NOT empty ""
        axleConfig: axleConfigValue,
        axleConfigId: axleConfigIdValue,
        areaOfOperation: '',
        modifications: '',
        imagesLocation: '',
        installedTireCount: 0,
        installedTires: [],
        currentMiles: parsedMiles,
        currentHours: double.tryParse(currentHours.value) ?? 0,
        averageLoadingReqId: 0,
        averageLoadingReq: '',
        speedId: 0,
        speed: '',
        cutting: '',
        cuttingId: 0,
        severityComments: comments.value,
        // ✅ FIX: recommendedPressure = comma string e.g. "32,45" matching old app
        recommendedPressure: recommendedPressureString,
        createdBy: parentAccountId,
        createdDate: DateTime.now(),
        updatedBy: parentAccountId,
        updatedDate: DateTime.now(),
        lastUpdatedDate: DateTime.now(),
      );

      print("📤 VEHICLE PAYLOAD: ${vehicle.toJson()}");

      int? vehicleId = await _vehicleService.createVehicle(vehicle);

      if (vehicleId == null) {
        Get.snackbar('Error', 'VEHICLE creation failed');
        return;
      }

      final bool savedOffline = vehicleId < 0;

      // ✅ FIX: Vehicle create ke baad inspection cache mein comments aur vehicle data save karo
      // Ye ensure karta hai ki VehicleInspeView mein comments dikhe (online aur offline dono mein)
      try {
        // vehicle object mein vehicleId already set hai create ke baad (from service return)
        // Hum ek naya VehicleModel banate hain sirf vehicleId update karke
        final vehicleForCache = VehicleModel(
          vehicleId: vehicleId,
          locationId: vehicle.locationId,
          manufacturerId: vehicle.manufacturerId,
          modelId: vehicle.modelId,
          parentAccountId: vehicle.parentAccountId,
          registeredDate: vehicle.registeredDate,
          tireSizeId: vehicle.tireSizeId,
          typeId: vehicle.typeId,
          vehicleNumber: vehicle.vehicleNumber,
          mileageType: vehicle.mileageType,
          trackingMethod: vehicle.trackingMethod,
          removalTread: vehicle.removalTread,
          manufacturer: vehicle.manufacturer,
          typeName: vehicle.typeName,
          modelName: vehicle.modelName,
          hoursDate: vehicle.hoursDate,
          vehjsonFootprint: vehicle.vehjsonFootprint,
          tireSize: vehicle.tireSize,
          axleConfig: vehicle.axleConfig,
          axleConfigId: vehicle.axleConfigId,
          areaOfOperation: vehicle.areaOfOperation,
          modifications: vehicle.modifications,
          imagesLocation: vehicle.imagesLocation,
          installedTireCount: vehicle.installedTireCount,
          currentMiles: vehicle.currentMiles,
          currentHours: vehicle.currentHours,
          averageLoadingReqId: vehicle.averageLoadingReqId,
          averageLoadingReq: vehicle.averageLoadingReq,
          speedId: vehicle.speedId,
          speed: vehicle.speed,
          cutting: vehicle.cutting,
          cuttingId: vehicle.cuttingId,
          severityComments: vehicle.severityComments,
          recommendedPressure: vehicle.recommendedPressure,
          createdBy: vehicle.createdBy,
          createdDate: vehicle.createdDate,
          updatedBy: vehicle.updatedBy,
          updatedDate: vehicle.updatedDate,
          lastUpdatedDate: vehicle.lastUpdatedDate,
        );
        await UpdateVehicleService().patchInspectionCacheWithVehicleFields(vehicleForCache);
      } catch (e) {
        print('⚠️ Create vehicle: inspection cache setup error: $e');
      }

      if (Get.isRegistered<HomeController>()) {
        Get.find<HomeController>().incrementVehicleCount();
      } else {
        final curV = SecureStorage.getLastVehicleCount() ?? 0;
        final curT = SecureStorage.getLastTyreCount() ?? 0;
        await SecureStorage.saveDashboardCounts(
          vehicleCount: curV + 1,
          tyreCount: curT,
        );
      }

      if (Get.isRegistered<AllVehicleController>()) {
        Get.find<AllVehicleController>().refreshVehicles();
      }

      final String vehicleNoToSend = vehicleNumber.value;
      resetForm();

      Get.offAllNamed(
        AppPages.HOME,
        arguments: {
          "showSuccess": true,
          "type": "submit",
          "module": "vehicle",
          "vehicleNo": vehicleNoToSend,
          "vehicleId": vehicleId,
          "savedOffline": savedOffline,
        },
      );
    } catch (e) {
      print("❌ Submit error: $e");
      Get.snackbar('Error', 'Something went wrong. Please try again.');
    } finally {
      isSubmitting.value = false;
    }
  }

  /* ---------------- VALIDATION (LOCALIZED) ---------------- */
  bool _validateForm(AppLocalizations t) {
    // ✅ Added t for localization
    _clearErrors();
    bool isValid = true;

    if (vehicleNumber.value.trim().isEmpty) {
      vehicleNumberError.value = t.requiredField; // ✅ Localized
      isValid = false;
    } else if (Get.isRegistered<AllVehicleController>()) {
      final isDuplicate = Get.find<AllVehicleController>().vehicleList.any(
            (v) =>
        v.vehicleNumber!.toLowerCase() ==
            vehicleNumber.value.trim().toLowerCase(),
      );
      if (isDuplicate) {
        vehicleNumberError.value = t.duplicateVehicleError; // ✅ Localized
        isValid = false;
      }
    }

    if (trackingMethodText.value.trim().isEmpty) {
      trackingMethodError.value = t.requiredField; // ✅ Localized
      isValid = false;
    }

    if (trackingMethodValue == 1 || trackingMethodValue == 3) {
      if (currentHours.value.trim().isEmpty) {
        currentHoursError.value = t.requiredField; // ✅ Localized
        isValid = false;
      } else if (double.tryParse(currentHours.value) == null) {
        currentHoursError.value = t.numericOnly; // ✅ Localized
        isValid = false;
      } else if (double.parse(currentHours.value) < 0) {
        currentHoursError.value = t.negativeValueError; // ✅ Localized
        isValid = false;
      }
    }

    if (trackingMethodValue == 2 || trackingMethodValue == 3) {
      if (currentKm.value.trim().isEmpty) {
        currentKmError.value = t.requiredField; // ✅ Localized
        isValid = false;
      } else if (double.tryParse(currentKm.value) == null) {
        currentKmError.value = t.numericOnly; // ✅ Localized
        isValid = false;
      } else if (double.parse(currentKm.value) < 0) {
        currentKmError.value = t.negativeValueError; // ✅ Localized
        isValid = false;
      }
    }

    if (manufacturerId.value == 0) {
      manufacturerError.value = t.requiredField; // ✅ Localized
      isValid = false;
    }
    if (typeId.value == 0) {
      typeError.value = t.requiredField; // ✅ Localized
      isValid = false;
    }
    if (modelId.value == 0) {
      modelError.value = t.requiredField; // ✅ Localized
      isValid = false;
    }
    if (tireSizeId.value == 0) {
      tyreSizeError.value = t.requiredField; // ✅ Localized
      isValid = false;
    }

    if (removalTread.value.trim().isEmpty) {
      removalTreadError.value = t.requiredField; // ✅ Localized
      isValid = false;
    } else if (double.tryParse(removalTread.value) == null) {
      removalTreadError.value = t.numericOnly; // ✅ Localized
      isValid = false;
    }

    return isValid;
  }

  void _clearErrors() {
    vehicleNumberError.value = '';
    trackingMethodError.value = '';
    manufacturerError.value = '';
    typeError.value = '';
    modelError.value = '';
    tyreSizeError.value = '';
    removalTreadError.value = '';
    commentsError.value = '';
    currentHoursError.value = '';
    currentKmError.value = '';
  }

  void clearVehicleNumberError() => vehicleNumberError.value = '';
  void clearTrackingMethodError() => trackingMethodError.value = '';
  void clearManufacturerError() => manufacturerError.value = '';
  void clearTypeError() => typeError.value = '';
  void clearModelError() => modelError.value = '';
  void clearTyreSizeError() => tyreSizeError.value = '';
  void clearRemovalTreadError() => removalTreadError.value = '';
  void clearCommentsError() => commentsError.value = '';
  void clearCurrentHoursError() => currentHoursError.value = '';
  void clearCurrentKmError() => currentKmError.value = '';

  /* ---------------- RESET ---------------- */
  void resetForm() {
    vehicleNumber.value = '';
    manufacturer.value = '';
    type.value = '';
    model.value = '';
    tyreSize.value = '';
    removalTread.value = '';
    comments.value = '';
    currentHours.value = '0';
    currentKm.value = '0';
    manufacturerId.value = 0;
    typeId.value = 0;
    modelId.value = 0;
    tireSizeId.value = 0;
    _selectedConfigurationId = 0;
    _selectedAxleConfigNameRx.value = "";
    axlePressures.value = [0, 0];
    currentHoursCtrl.clear();
    currentKmCtrl.clear();
  }

}
