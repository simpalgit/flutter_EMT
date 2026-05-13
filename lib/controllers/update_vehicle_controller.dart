import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:emtrack/services/update_vehicle_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:emtrack/controllers/all_vehicles_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/masterDataMobileModel/tire_size_model.dart';
import '../models/masterDataMobileModel/manufacturer_model.dart';
import '../models/masterDataMobileModel/vehicle_model_item_model.dart';
import '../models/masterDataMobileModel/vehicle_type_model.dart';
import '../models/vehicle_model.dart';
import '../routes/app_pages.dart';
import '../services/master_data_service.dart';
import '../services/offline_hive_service.dart';
import '../utils/app_snackbar.dart';
import '../inspection/vehicle_inspe_service.dart';
import '../inspection/vehicle_inspe_model.dart';
import '../utils/hive_prefe.dart';
import '../l10n/app_localizations.dart';

class UpdateVehicleController extends GetxController {
  final UpdateVehicleService _vehicleService = UpdateVehicleService();
  final VehicleInspeService _inspeService = VehicleInspeService();

  RxList<InstalledTire> installedTires = <InstalledTire>[].obs;
  RxBool tiresLoading = false.obs;
  RxBool isSubmitting = false.obs;
  final MasterDataService _masterService = MasterDataService();

  final RxString pressureUnit = 'PSI'.obs;
  final RxString measurementUnit = '/32nds'.obs;
  final RxString kmMilesLabel = 'KM'.obs;

  final manufacturerCtrl = TextEditingController();
  final typeCtrl = TextEditingController();
  final modelCtrl = TextEditingController();
  final tyreSizeCtrl = TextEditingController();
  final TextEditingController vehicleIdCtrl = TextEditingController();
  final TextEditingController vehicleNumberCtrl = TextEditingController();
  final TextEditingController removalTreadCtrl = TextEditingController();
  final TextEditingController commentsCtrl = TextEditingController();
  final TextEditingController currentHoursCtrl = TextEditingController();
  final TextEditingController currentKmCtrl = TextEditingController(text: "0");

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

  RxInt vehicleId = 0.obs;
  RxList<int> axlePressures = <int>[0, 0].obs;

  RxInt manufacturerId = 0.obs;
  RxInt typeId = 0.obs;
  RxInt modelId = 0.obs;
  RxInt tireSizeId = 0.obs;
  RxInt locationId = 11711.obs;

  RxString manufacturer = ''.obs;
  RxString type = ''.obs;
  RxString model = ''.obs;
  RxString tyreSize = ''.obs;

  // ✅ Reactive axleConfig — diagram automatically update hoga
  final RxString rxAxleConfig = "22".obs;
  final RxInt rxAxleConfigId = 1.obs;

  // Internal variables (submit ke liye)
  String _loadedAxleConfig = "22";
  int _loadedAxleConfigId = 0;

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

  List<Manufacturer> manufacturers = [];
  List<VehicleType> types = [];
  List<VehicleModelItem> models = [];
  List<TireSize> tireSizes = [];

  RxList<String> manufacturerList = <String>[].obs;
  RxList<String> typeList = <String>[].obs;
  RxList<String> modelList = <String>[].obs;
  RxList<String> tyreSizeList = <String>[].obs;

  bool get showPressureSection => tireSizeId.value != 0;

  int get axleCount => axlePressures.length.clamp(1, 10);

  int get installedTyreCount => axleCount * 2;

  // ✅ rxAxleConfig se lo — reactive
  String get axleConfigValue => rxAxleConfig.value;
  int get axleConfigIdValue => rxAxleConfigId.value;

  String get recommendedPressureString {
    if (axlePressures.isEmpty) return "0,0";
    return axlePressures.join(',');
  }

  String _cleanDecimal(dynamic value) {
    if (value == null) return '0';
    final d = double.tryParse(value.toString()) ?? 0;
    return d % 1 == 0 ? d.toInt().toString() : d.toString();
  }

  @override
  void onInit() {
    super.onInit();

    final int argVehicleId = Get.arguments as int;
    vehicleId.value = argVehicleId;
    vehicleIdCtrl.text = argVehicleId.toString();

    // ✅ FIX: User ka selected locationId load karo
    SecureStorage.getLocationId().then((locId) {
      if (locId != null && locId.isNotEmpty) {
        final parsed = int.tryParse(locId);
        if (parsed != null && parsed != 0) {
          locationId.value = parsed;
          print('✅ UpdateVehicle locationId set from SecureStorage: $parsed');
        }
      }
    });


    removalTreadCtrl.text = removalTread.value;
    ever(removalTread, (v) => removalTreadCtrl.text = v);

    commentsCtrl.text = comments.value;
    ever(comments, (v) => commentsCtrl.text = v);

    currentHoursCtrl.text = currentHours.value;
    ever(currentHours, (v) => currentHoursCtrl.text = v);

    currentKmCtrl.text = currentKm.value;
    ever(currentKm, (v) => currentKmCtrl.text = v);

    loadMasterData().then((_) => loadVehicleForEdit(argVehicleId));

    ever(manufacturer, (v) => manufacturerCtrl.text = v);
    ever(type, (v) => typeCtrl.text = v);
    ever(model, (v) => modelCtrl.text = v);
    ever(tyreSize, (v) => tyreSizeCtrl.text = v);
    _loadPreferences();
  }

  Future<void> loadVehicleForEdit(int vId) async {
    try {
      final vehicle = await _vehicleService.getVehicleById(vId);
      if (vehicle == null) {
        Get.snackbar('Error', 'Vehicle details not found');
        return;
      }

      vehicleId.value = vehicle.vehicleId ?? 0;
      vehicleIdCtrl.text = vehicleId.value.toString();
      manufacturerId.value = vehicle.manufacturerId ?? 0;
      typeId.value = vehicle.typeId ?? 0;
      modelId.value = vehicle.modelId ?? 0;
      tireSizeId.value = vehicle.tireSizeId ?? 0;

      vehicleNumber.value = vehicle.vehicleNumber ?? '';
      vehicleNumberCtrl.text = vehicleNumber.value;

      trackingMethodText.value = _trackingTextFromValue(vehicle.mileageType);

      removalTread.value = _cleanDecimal(vehicle.removalTread);
      removalTreadCtrl.text = removalTread.value;

      comments.value = vehicle.severityComments ?? '';
      commentsCtrl.text = comments.value;

      currentHours.value = _cleanDecimal(vehicle.currentHours);
      currentHoursCtrl.text = currentHours.value;

      currentKm.value = _cleanDecimal(vehicle.currentMiles);
      currentKmCtrl.text = currentKm.value;

      manufacturer.value = (vehicle.manufacturer ?? '').toUpperCase();
      type.value = vehicle.typeName ?? '';
      model.value = vehicle.modelName ?? '';
      tyreSize.value = vehicle.tireSize ?? '';

      if (manufacturerId.value == 0 && manufacturer.value.isNotEmpty) {
        final matched = manufacturers
            .where(
              (e) =>
          e.manufacturerName.toUpperCase() ==
              manufacturer.value.toUpperCase(),
        )
            .toList();
        if (matched.isNotEmpty) {
          manufacturerId.value = matched.first.manufacturerId;
        }
      }

      if (typeId.value == 0 && type.value.isNotEmpty) {
        final matched = types
            .where(
              (t) =>
          t.typeName == type.value &&
              t.manufacturerId == manufacturerId.value,
        )
            .toList();
        if (matched.isNotEmpty) {
          typeId.value = matched.first.typeId;
        }
      }

      if (modelId.value == 0 && model.value.isNotEmpty) {
        final matched = models
            .where((m) => m.modelName == model.value)
            .toList();
        if (matched.isNotEmpty) {
          modelId.value = matched.first.modelId;
        }
      }

      if (tireSizeId.value == 0 && tyreSize.value.isNotEmpty) {
        final matched = tireSizes
            .where((t) => t.tireSizeName == tyreSize.value)
            .toList();
        if (matched.isNotEmpty) {
          tireSizeId.value = matched.first.tireSizeId;
        }
      }

      typeList.value = types
          .where((t) => t.manufacturerId == manufacturerId.value)
          .map((e) => e.typeName)
          .toSet()
          .toList();

      modelList.value = models
          .where(
            (m) =>
        m.vehicleManufacturerId == manufacturerId.value &&
            m.vehicleTypeId == typeId.value,
      )
          .map((e) => e.modelName)
          .toSet()
          .toList();

      // ✅ axleConfig set karo — dono internal aur reactive
      _loadedAxleConfig = vehicle.axleConfig ?? "22";
      _loadedAxleConfigId = vehicle.axleConfigId ?? 0;
      rxAxleConfig.value = _loadedAxleConfig;
      rxAxleConfigId.value = _loadedAxleConfigId > 0 ? _loadedAxleConfigId : 1;

      print(
        '🔍 axleConfig loaded: $_loadedAxleConfig | axleConfigId: $_loadedAxleConfigId',
      );

      final String recPressureStr = vehicle.recommendedPressure ?? "";
      if (recPressureStr.isNotEmpty && recPressureStr.contains(',')) {
        final parts = recPressureStr.split(',');
        axlePressures.value = parts
            .map((p) => int.tryParse(p.trim()) ?? 0)
            .toList();
      } else {
        final int axleCountFromConfig = _loadedAxleConfig
            .split('')
            .where((c) => RegExp(r'[0-9]').hasMatch(c))
            .length;
        final int singleVal = int.tryParse(recPressureStr.trim()) ?? 0;
        axlePressures.value = List.filled(
          axleCountFromConfig > 0 ? axleCountFromConfig : 2,
          singleVal,
        );
      }

      for (int i = 0; i < axlePressures.length; i++) {
        final ctrl = getPressureController(i);
        ctrl.text = axlePressures[i].toString();
      }

      await fetchInstalledTires(vehicleId.value);

      update();
    } catch (e) {
      print("❌ loadVehicleForEdit error: $e");
      Get.snackbar('Error', 'Failed to load vehicle data');
    }
  }

  void _loadPreferences() {
    final savedPressure = HivePref.get<String>('pref_pressure');
    if (savedPressure != null && savedPressure.isNotEmpty) {
      pressureUnit.value = savedPressure.toUpperCase();
    }

    final savedMeasurement = HivePref.get<String>('pref_measurement');
    if (savedMeasurement != null && savedMeasurement.isNotEmpty) {
      kmMilesLabel.value = savedMeasurement.toLowerCase() == 'metric'
          ? 'KM'
          : 'Miles';
    }
  }

  Future<void> fetchInstalledTires(int vId) async {
    tiresLoading.value = true;
    try {
      // ✅ Connectivity check karein
      final results = await Connectivity().checkConnectivity();
      final isOnline = results.any((r) => r != ConnectivityResult.none);

      if (isOnline) {
        // ── ONLINE MODE ──────────────────────────────────────────
        final response = await _inspeService.getInspectionRecord(vId.toString());
        if (response != null && response.didError == false) {
          installedTires.assignAll(response.model?.installedTires ?? []);
          print('📡 Online: Installed tires loaded from API');
        }
      } else {
        // ── OFFLINE MODE ──────────────────────────────────────────
        // ✅ Hive cache se data uthao taaki offline me diagram refresh ho sake
        final cachedJson = OfflineHiveService.getInspectionCache(vId.toString());
        if (cachedJson != null) {
          final decoded = jsonDecode(cachedJson);
          final modelData = decoded['model'];

          if (modelData != null && modelData['installedTires'] != null) {
            final List<dynamic> tiresJson = modelData['installedTires'];

            // JSON list ko InstalledTire objects me convert karein
            final List<InstalledTire> offlineTires = tiresJson
                .map((t) => InstalledTire.fromJson(t as Map<String, dynamic>))
                .toList();

            installedTires.assignAll(offlineTires);
            print('📦 Offline: Loaded ${installedTires.length} tires from Hive Cache');
          }
        } else {
          print('⚠️ Offline: No inspection cache found for vehicle $vId');
          installedTires.clear();
        }
      }
    } catch (e) {
      print('⚠️ UpdateVehicle fetchInstalledTires error: $e');
    } finally {
      tiresLoading.value = false;
      // UI force update taaki diagram redraw ho jaye
      update();
    }
  }
  String _trackingTextFromValue(int? value) {
    switch (value) {
      case 1:
        return 'Hours';
      case 2:
        return 'Distance';
      case 3:
        return 'Both';
      default:
        return 'Hours';
    }
  }

  Future<void> loadMasterData() async {
    final data = await _masterService.fetchMasterData();

    manufacturers = (data['vehicleManufacturers'] as List)
        .map((e) => Manufacturer.fromJson(e))
        .toList();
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

    manufacturerList.value = manufacturers
        .map((e) => e.manufacturerName.toUpperCase())
        .toSet()
        .toList();
    tyreSizeList.value = tireSizes.map((e) => e.tireSizeName).toSet().toList();

    typeList.clear();
    modelList.clear();
  }

  void selectManufacturer(String value) {
    manufacturer.value = value;
    final m = manufacturers.firstWhere(
          (e) => e.manufacturerName.toUpperCase() == value.toUpperCase(),
      orElse: () => manufacturers.first,
    );
    manufacturerId.value = m.manufacturerId;

    final mfgTypeIds = models
        .where((m) => m.vehicleManufacturerId == manufacturerId.value)
        .map((m) => m.vehicleTypeId)
        .toSet();

    typeList.value = types
        .where((t) => mfgTypeIds.contains(t.typeId))
        .map((e) => e.typeName)
        .toSet()
        .toList();

    type.value = '';
    typeId.value = 0;
    typeCtrl.clear();
    model.value = '';
    modelId.value = 0;
    modelCtrl.clear();
    modelList.clear();

    // ✅ Manufacturer change pe diagram + axle reset
    installedTires.clear();
    _loadedAxleConfig = "22";
    _loadedAxleConfigId = 1;
    rxAxleConfig.value = "22";
    rxAxleConfigId.value = 1;
    axlePressures.value = [0, 0];
    axlePressures.refresh();
    update();
  }

  void selectType(String value) {
    type.value = value;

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
      typeId.value = 0;
      modelList.clear();
      model.value = '';
      modelId.value = 0;
      modelCtrl.clear();
      return;
    }

    typeId.value = matchedTypeId;

    modelList.value = models
        .where(
          (m) =>
      m.vehicleManufacturerId == manufacturerId.value &&
          m.vehicleTypeId == matchedTypeId,
    )
        .map((e) => e.modelName)
        .toSet()
        .toList();

    model.value = '';
    modelId.value = 0;
    modelCtrl.clear();
  }

  String _getTypeNameById(int typeId) {
    final found = types.firstWhereOrNull((t) => t.typeId == typeId);
    return found?.typeName ?? '';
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

    // ✅ Model change pe axle + diagram refresh
    _refreshAxleFromModel(matched.first);
  }

  Future<void> _refreshAxleFromModel(VehicleModelItem selectedModel) async {
    try {
      // 1. New Config Save karein
      _loadedAxleConfig = selectedModel.axleConfig;
      _loadedAxleConfigId = selectedModel.axleConfigId;
      rxAxleConfig.value = _loadedAxleConfig;
      rxAxleConfigId.value = _loadedAxleConfigId;

      // 2. Pressure List Handle karein
      final newAxleCount = selectedModel.axleCount;
      if (axlePressures.length < newAxleCount) {
        axlePressures.addAll(List.filled(newAxleCount - axlePressures.length, 0));
      } else if (axlePressures.length > newAxleCount) {
        axlePressures.removeRange(newAxleCount, axlePressures.length);
      }
      axlePressures.refresh();

      // 3. Data Load karein (Hive Cache ya API se)
      if (vehicleId.value != 0) {
        await fetchInstalledTires(vehicleId.value);
      }

      // 4. ✅ POSITION REMAPPER (Sabse Important)
      // Agar config change hone pe L/R dual (LO/LI) ban gaya hai, toh tire ko auto-shift karein
      if (installedTires.isNotEmpty) {
        List<InstalledTire> updatedList = [];

        for (var tire in installedTires) {
          String pos = tire.wheelPosition ?? "";

          // Agar purana position "2L" hai aur naya config wahan 4 tires (dual) mang raha hai
          // Toh "2L" ko "2LO" (Left Outer) bana do taaki wo gayab na ho
          if (pos.endsWith("L") && !pos.contains("I") && !pos.contains("O")) {
            String axleNum = pos.replaceAll("L", "");
            int axleIdx = int.tryParse(axleNum) != null ? int.parse(axleNum) - 1 : -1;

            if (axleIdx != -1 && axleIdx < selectedModel.axleConfig.length) {
              if (selectedModel.axleConfig[axleIdx] == "4") {
                tire.wheelPosition = "${axleNum}LO"; // Auto shift to Outer
              }
            }
          }
          // Same for Right side
          else if (pos.endsWith("R") && !pos.contains("I") && !pos.contains("O")) {
            String axleNum = pos.replaceAll("R", "");
            int axleIdx = int.tryParse(axleNum) != null ? int.parse(axleNum) - 1 : -1;

            if (axleIdx != -1 && axleIdx < selectedModel.axleConfig.length) {
              if (selectedModel.axleConfig[axleIdx] == "4") {
                tire.wheelPosition = "${axleNum}RO"; // Auto shift to Outer
              }
            }
          }
          updatedList.add(tire);
        }
        installedTires.assignAll(updatedList);
      }

      // 5. Sync Controllers
      for (int i = 0; i < axlePressures.length; i++) {
        final ctrl = getPressureController(i);
        ctrl.text = axlePressures[i].toString();
      }

      update();
      print('✅ Axle Refreshed & Positions Remapped: $rxAxleConfig');
    } catch (e) {
      print('⚠️ _refreshAxleFromModel error: $e');
    }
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
      final ctrl = getPressureController(index);
      final newText = axlePressures[index].toString();
      if (ctrl.text != newText) {
        ctrl.text = newText;
        ctrl.selection = TextSelection.collapsed(offset: newText.length);
      }
    }
  }

  void incrementPressure(int index) {
    if (index < axlePressures.length) {
      axlePressures[index]++;
      axlePressures.refresh();
      final ctrl = getPressureController(index);
      ctrl.text = axlePressures[index].toString();
      ctrl.selection = TextSelection.collapsed(offset: ctrl.text.length);
    }
  }

  void decrementPressure(int index) {
    if (index < axlePressures.length && axlePressures[index] > 0) {
      axlePressures[index]--;
      axlePressures.refresh();
      final ctrl = getPressureController(index);
      ctrl.text = axlePressures[index].toString();
      ctrl.selection = TextSelection.collapsed(offset: ctrl.text.length);
    }
  }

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

  Future<void> updateForm(AppLocalizations t) async {
    if (vehicleId.value == 0) {
      Get.snackbar(t.error, 'Vehicle ID missing, cannot update');
      return;
    }
    if (!_validateForm(t)) return;

    // ✅ CRITICAL FIX: Submit se pehle remapped tires ko save karein
    // Isse Axle change hone ke baad positions (L -> LO) permanent ho jayengi
    if (installedTires.isNotEmpty) {
      final cachedJson = OfflineHiveService.getInspectionCache(vehicleId.value.toString());
      if (cachedJson != null) {
        try {
          final decoded = jsonDecode(cachedJson);
          // Hamare controller ki remapped list ko JSON me convert karke cache me dalein
          decoded['model']['installedTires'] = installedTires.map((e) => e.toJson()).toList();

          await OfflineHiveService.saveInspectionCache(
              vehicleId.value.toString(),
              jsonEncode(decoded)
          );
          print('💾 Pre-submit: Re-mapped tires saved to Inspection Cache');
        } catch (e) {
          print('⚠️ Error updating pre-submit cache: $e');
        }
      }
    }

    final String? parentAccountId = await SecureStorage.getParentAccountId();
    final isOnline = await _isOnline();

    double parsedMiles = 0;
    if (trackingMethodValue == 2 || trackingMethodValue == 3) {
      parsedMiles = double.tryParse(currentKm.value) ?? 0;
    }

    final vehicle = VehicleModel(
      vehicleId: vehicleId.value,
      locationId: locationId.value,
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
      axleConfig: axleConfigValue,
      axleConfigId: axleConfigIdValue,
      installedTireCount: installedTires.length, // ✅ Dynamic count use karein
      currentMiles: parsedMiles,
      currentHours: double.tryParse(currentHours.value) ?? 0.0,
      severityComments: comments.value,
      recommendedPressure: recommendedPressureString,
      updatedDate: DateTime.now(),
      lastUpdatedDate: DateTime.now(),
    );

    print("📤 UPDATE VEHICLE PAYLOAD: ${vehicle.toJson()}");

    isSubmitting.value = true;
    try {
      if (isOnline) {
        final success = await _vehicleService.updateVehicle(vehicle);
        if (!success) {
          Get.snackbar(t.error, 'Vehicle update failed. Please try again.');
          return;
        }
      } else {
        print("📴 Offline — saving locally...");
        // Service update logic internally Hive aur pending queue sambhal lega
        await _vehicleService.updateVehicle(vehicle);
      }

      if (Get.isRegistered<AllVehicleController>()) {
        Get.find<AllVehicleController>().refreshVehicles();
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('vehicle_comment_${vehicleId.value}');
      resetForm();

      Get.offAllNamed(
        AppPages.HOME,
        arguments: {
          "showSuccess": true,
          "module": "vehicle",
          "type": "update",
          "savedOffline": !isOnline,
          "vehicleNo": vehicle.vehicleNumber,
          "vehicleId": vehicle.vehicleId,
        },
      );
    } catch (e) {
      print("❌ Update error: $e");
      Get.snackbar(t.error, 'Something went wrong. Please try again.');
    } finally {
      isSubmitting.value = false;
    }
  }
  bool _validateForm(AppLocalizations t) {
    _clearErrors();
    bool isValid = true;

    if (vehicleNumber.value.trim().isEmpty) {
      vehicleNumberError.value = t.requiredField;
      isValid = false;
    }
    if (trackingMethodText.value.trim().isEmpty) {
      trackingMethodError.value = t.requiredField;
      isValid = false;
    }

    if (trackingMethodValue == 1 || trackingMethodValue == 3) {
      if (currentHours.value.trim().isEmpty) {
        currentHoursError.value = t.currentHoursRequired;
        isValid = false;
      } else if (double.tryParse(currentHours.value) == null) {
        currentHoursError.value = t.numericOnly;
        isValid = false;
      }
    }

    if (trackingMethodValue == 2 || trackingMethodValue == 3) {
      if (currentKm.value.trim().isEmpty) {
        currentKmError.value = t.currentKmRequired;
        isValid = false;
      } else if (double.tryParse(currentKm.value) == null) {
        currentKmError.value = t.numericOnly;
        isValid = false;
      }
    }

    if (manufacturer.value.isEmpty || manufacturerId.value == 0) {
      manufacturerError.value = t.requiredField;
      isValid = false;
    }
    if (type.value.isEmpty || typeId.value == 0) {
      typeError.value = t.requiredField;
      isValid = false;
    }
    if (model.value.isEmpty || modelId.value == 0) {
      modelError.value = t.requiredField;
      isValid = false;
    }
    if (tyreSize.value.isEmpty || tireSizeId.value == 0) {
      tyreSizeError.value = t.requiredField;
      isValid = false;
    }
    if (removalTread.value.trim().isEmpty) {
      removalTreadError.value = t.requiredField;
      isValid = false;
    } else if (double.tryParse(removalTread.value) == null) {
      removalTreadError.value = t.numericOnly;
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
    axlePressures.value = [0, 0];
    _loadedAxleConfig = "22";
    _loadedAxleConfigId = 0;
    rxAxleConfig.value = "22";
    rxAxleConfigId.value = 1;
    installedTires.clear();
    currentHoursCtrl.clear();
    currentKmCtrl.clear();
    for (final ctrl in _pressureControllers) {
      ctrl.text = '0';
    }
  }

  static Future<bool> _isOnline() async {
    final results = await Connectivity().checkConnectivity();
    return results.any((r) => r != ConnectivityResult.none);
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
    for (final ctrl in _pressureControllers) {
      ctrl.dispose();
    }
    super.onClose();
  }
}
