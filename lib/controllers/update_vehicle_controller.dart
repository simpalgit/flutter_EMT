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
import '../models/all_vehicle_account_model.dart'; // ✅ BUG FIX: AccountVehicleModel ke liye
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
  // ✅ Pressure display ke liye 2 decimal tak format karo
  String _fmtPressure(double v) {
    if (v % 1 == 0) return v.toInt().toString(); // 32.0 → "32"
    return double.parse(v.toStringAsFixed(2)).toString(); // 0.6548 → "0.65"
  }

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
  RxList<double> axlePressures = <double>[0.0, 0.0].obs;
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

  // ✅ Raw PSI values store karo — unit change pe convert karne ke liye
  List<double> _rawPressuresPsi = [];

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
    return axlePressures.map((p) {
      // agar decimal zero hai toh int bhejo, warna double
      return p == p.truncateToDouble() ? p.toInt().toString() : p.toString();
    }).join(',');
  }

  String _cleanDecimal(dynamic value) {
    if (value == null) return '0';
    final d = double.tryParse(value.toString()) ?? 0;
    return d % 1 == 0 ? d.toInt().toString() : d.toString();
  }

  // ✅ PSI → current unit convert karo (display ke liye)
  double _psiToCurrentUnit(double psi) {
    final unit = pressureUnit.value.toUpperCase();
    if (unit == 'BAR') return psi * 0.0689476;
    if (unit == 'KPA') return psi * 6.89476;
    return psi; // PSI default
  }

  // ✅ Current unit → PSI convert karo (save ke liye)
  double _currentUnitToPsi(double value) {
    final unit = pressureUnit.value.toUpperCase();
    if (unit == 'BAR') return value / 0.0689476;
    if (unit == 'KPA') return value / 6.89476;
    return value; // PSI default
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

    // ✅ Preferences pehle load karo, tab vehicle load karo
    _loadPreferences();
    loadMasterData().then((_) => loadVehicleForEdit(argVehicleId));

    ever(manufacturer, (v) => manufacturerCtrl.text = v);
    ever(type, (v) => typeCtrl.text = v);
    ever(model, (v) => modelCtrl.text = v);
    ever(tyreSize, (v) => tyreSizeCtrl.text = v);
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

    print('✅ Preferences loaded: pressureUnit=${pressureUnit.value}, km=${kmMilesLabel.value}');
  }

  Future<void> loadVehicleForEdit(int vId) async {
    try {
      final vehicle = await _vehicleService.getVehicleById(vId);
      if (vehicle == null) {
        Get.snackbar('Error', 'Vehicle details not found');
        return;
      }

      // 1. Basic Fields Mapping
      vehicleId.value = vehicle.vehicleId ?? 0;
      vehicleIdCtrl.text = vehicleId.value.toString();
      manufacturerId.value = vehicle.manufacturerId ?? 0;
      typeId.value = vehicle.typeId ?? 0;
      modelId.value = vehicle.modelId ?? 0;
      tireSizeId.value = vehicle.tireSizeId ?? 0;

      vehicleNumber.value = vehicle.vehicleNumber ?? '';
      trackingMethodText.value = _trackingTextFromValue(vehicle.mileageType);
      removalTread.value = _cleanDecimal(vehicle.removalTread);
      comments.value = vehicle.severityComments ?? '';
      currentHours.value = _cleanDecimal(vehicle.currentHours);
      currentKm.value = _cleanDecimal(vehicle.currentMiles);

      // Names Assignment
      manufacturer.value = (vehicle.manufacturer ?? '').toUpperCase();
      type.value = vehicle.typeName ?? '';
      model.value = vehicle.modelName ?? '';
      tyreSize.value = vehicle.tireSize ?? '';

      // ✅ FIX: Offline mode mein API se IDs nahi aatay — masterData se resolve karo
      // Agar server ne IDs diye hain toh theek hai, warna name se match karo
      if (manufacturerId.value == 0 && manufacturer.value.isNotEmpty) {
        final m = manufacturers.firstWhereOrNull(
              (e) => e.manufacturerName.toUpperCase() == manufacturer.value.toUpperCase(),
        );
        if (m != null) manufacturerId.value = m.manufacturerId;
      }
      if (typeId.value == 0 && type.value.isNotEmpty) {
        final t2 = types.firstWhereOrNull(
              (e) => e.typeName.toLowerCase() == type.value.toLowerCase(),
        );
        if (t2 != null) {
          typeId.value = t2.typeId;
          // typeList bhi populate karo taaki UI correct rahe
          if (typeList.isEmpty) {
            typeList.value = types.map((e) => e.typeName).toSet().toList();
          }
        }
      }
      if (modelId.value == 0 && model.value.isNotEmpty) {
        final m2 = models.firstWhereOrNull(
              (e) => e.modelName.toLowerCase() == model.value.toLowerCase(),
        );
        if (m2 != null) {
          modelId.value = m2.modelId;
          // modelList bhi populate karo
          if (modelList.isEmpty) {
            modelList.value = models.map((e) => e.modelName).toSet().toList();
          }
        }
      }
      if (tireSizeId.value == 0 && tyreSize.value.isNotEmpty) {
        final ts = tireSizes.firstWhereOrNull(
              (e) => e.tireSizeName.toLowerCase() == tyreSize.value.toLowerCase(),
        );
        if (ts != null) tireSizeId.value = ts.tireSizeId;
      }
      print('✅ IDs after resolution: mfgId=${manufacturerId.value}, typeId=${typeId.value}, modelId=${modelId.value}, tireSizeId=${tireSizeId.value}');

      // Axle Config
      _loadedAxleConfig = vehicle.axleConfig ?? "22";
      _loadedAxleConfigId = vehicle.axleConfigId ?? 0;
      rxAxleConfig.value = _loadedAxleConfig;
      rxAxleConfigId.value = _loadedAxleConfigId > 0 ? _loadedAxleConfigId : 1;

      // 2. 🔥 PRESSURE LOGIC (FIXED: NO AUTO-CONVERSION ON LOAD)
      final String recPressureStr = vehicle.recommendedPressure ?? "";
      print('DEBUG: API raw pressure string => $recPressureStr');

      if (recPressureStr.isNotEmpty) {
        final parts = recPressureStr.contains(',') ? recPressureStr.split(',') : [recPressureStr];

        // ✅ FIX: Seedha parse karo. Server se jo value aa rahi hai wahi display karni hai.
        // Agar server se 4 aa raha hai toh usey direct 4 hi dikhao.
        axlePressures.value = parts.map((p) {
          return double.tryParse(p.trim()) ?? 0.0;
        }).toList();

        // Raw PSI list ko sync rakho taaki calculation na bigde
        _rawPressuresPsi = axlePressures.map((p) => p.toDouble()).toList();
      } else {
        int neededAxles = _loadedAxleConfig.replaceAll(RegExp(r'[^0-9]'), '').length;
        axlePressures.value = List.filled(neededAxles > 0 ? neededAxles : 2, 0);
        _rawPressuresPsi = List.filled(axlePressures.length, 0.0);
      }

      // 3. ✅ UI SYNC: Force Update Controllers
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // Basic Text Fields
        vehicleNumberCtrl.text = vehicleNumber.value;
        removalTreadCtrl.text = removalTread.value;
        currentHoursCtrl.text = currentHours.value;
        currentKmCtrl.text = currentKm.value;
        commentsCtrl.text = comments.value;
        manufacturerCtrl.text = manufacturer.value;
        typeCtrl.text = type.value;
        modelCtrl.text = model.value;
        tyreSizeCtrl.text = tyreSize.value;

        // 🔥 Pressure Controllers (Force set values from list to UI)
        for (int i = 0; i < axlePressures.length; i++) {
          final ctrl = getPressureController(i);
          ctrl.text = _fmtPressure(axlePressures[i]); // formatted
        }

        print('✅ All Data Loaded. Axle Pressure in UI: ${axlePressures.value}');
        axlePressures.refresh();
        update();
      });

      await fetchInstalledTires(vehicleId.value);
    } catch (e) {
      print("❌ loadVehicleForEdit error: $e");
      Get.snackbar('Error', 'Failed to load vehicle data');
    }
  }
  Future<void> fetchInstalledTires(int vId) async {
    tiresLoading.value = true;
    try {
      final results = await Connectivity().checkConnectivity();
      final isOnline = results.any((r) => r != ConnectivityResult.none);

      if (isOnline) {
        final response = await _inspeService.getInspectionRecord(vId.toString());
        if (response != null && response.didError == false) {
          installedTires.assignAll(response.model?.installedTires ?? []);
          print('📡 Online: Installed tires loaded from API');
        }
      } else {
        final cachedJson = OfflineHiveService.getInspectionCache(vId.toString());
        if (cachedJson != null) {
          final decoded = jsonDecode(cachedJson);
          final modelData = decoded['model'];
          if (modelData != null && modelData['installedTires'] != null) {
            final List<dynamic> tiresJson = modelData['installedTires'];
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
      update();
    }
  }

  String _trackingTextFromValue(int? value) {
    switch (value) {
      case 1: return 'Hours';
      case 2: return 'Distance';
      case 3: return 'Both';
      default: return 'Hours';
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
    _refreshAxleFromModel(matched.first);
  }

  // Future<void> _refreshAxleFromModel(VehicleModelItem selectedModel) async {
  //   try {
  //     final newAxleCount = selectedModel.axleCount;
  //     if (axlePressures.length < newAxleCount) {
  //       axlePressures.addAll(List.filled(newAxleCount - axlePressures.length, 0));
  //       _rawPressuresPsi.addAll(List.filled(newAxleCount - _rawPressuresPsi.length, 0.0));
  //     } else if (axlePressures.length > newAxleCount) {
  //       axlePressures.removeRange(newAxleCount, axlePressures.length);
  //       _rawPressuresPsi.removeRange(newAxleCount, _rawPressuresPsi.length);
  //     }
  //     axlePressures.refresh();
  //
  //     if (vehicleId.value != 0) {
  //       await fetchInstalledTires(vehicleId.value);
  //     }
  //
  //     for (int i = 0; i < axlePressures.length; i++) {
  //       final ctrl = getPressureController(i);
  //       ctrl.text = axlePressures[i].toString();
  //     }
  //
  //     update();
  //   } catch (e) {
  //     print('⚠️ _refreshAxleFromModel error: $e');
  //   }
  //
  //
  // }

  Future<void> _refreshAxleFromModel(VehicleModelItem selectedModel) async {
    try {
      // ✅ FIXED: Edit screen pe axle count model se auto-change NAHI hoga
      // Axle count sirf manually +/- se change hoga
      // Current axle count aur pressures as-is rahenge

      // Bas installed tires refresh karo (online/offline dono mein)
      if (vehicleId.value != 0) {
        await fetchInstalledTires(vehicleId.value);
      }

      // ✅ Pressure controllers ko current values se sync karo (unchanged)
      for (int i = 0; i < axlePressures.length; i++) {
        final ctrl = getPressureController(i);
        ctrl.text = axlePressures[i].toString();
      }

      update();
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

  void setPressure(int index, double value) {
    if (index < axlePressures.length) {
      final displayVal = value < 0 ? 0.0 : value;
      axlePressures[index] = displayVal;
      axlePressures.refresh();
      while (_rawPressuresPsi.length <= index) _rawPressuresPsi.add(0.0);
      _rawPressuresPsi[index] = displayVal;
      final ctrl = getPressureController(index);
      final newText = _fmtPressure(displayVal); // ✅ formatted
      if (ctrl.text != newText) {
        ctrl.text = newText;
        ctrl.selection = TextSelection.collapsed(offset: newText.length);
      }
    }
  }  void incrementPressure(int index) {
    if (index < axlePressures.length) {
      axlePressures[index]++;
      axlePressures.refresh();

      while (_rawPressuresPsi.length <= index) _rawPressuresPsi.add(0.0);
      _rawPressuresPsi[index] = axlePressures[index].toDouble(); // ✅ NO conversion

      final ctrl = getPressureController(index);
      ctrl.text = axlePressures[index].toString();
      ctrl.selection = TextSelection.collapsed(offset: ctrl.text.length);
    }
  }

  void decrementPressure(int index) {
    if (index < axlePressures.length && axlePressures[index] > 0) {
      axlePressures[index]--;
      axlePressures.refresh();

      while (_rawPressuresPsi.length <= index) _rawPressuresPsi.add(0.0);
      _rawPressuresPsi[index] = axlePressures[index].toDouble(); // ✅ NO conversion

      final ctrl = getPressureController(index);
      ctrl.text = axlePressures[index].toString();
      ctrl.selection = TextSelection.collapsed(offset: ctrl.text.length);
    }
  }


  int get trackingMethodValue {
    switch (trackingMethodText.value) {
      case 'Hours': return 1;
      case 'Distance': return 2;
      case 'Both': return 3;
      default: return 1;
    }
  }


  Future<void> updateForm(AppLocalizations t) async {
    if (vehicleId.value == 0) {
      Get.snackbar(t.error, 'Vehicle ID missing, cannot update');
      return;
    }
    if (!_validateForm(t)) return;

    // ✅ Submit se pehle installed tires cache mein preserve karo
    if (installedTires.isNotEmpty) {
      final cachedJson = OfflineHiveService.getInspectionCache(vehicleId.value.toString());
      if (cachedJson != null) {
        try {
          final decoded = jsonDecode(cachedJson);
          decoded['model']['installedTires'] = installedTires.map((e) => e.toJson()).toList();
          await OfflineHiveService.saveInspectionCache(
            vehicleId.value.toString(),
            jsonEncode(decoded),
          );
          print('💾 Pre-submit: All installed tires preserved in cache.');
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
      installedTireCount: installedTires.length,
      currentMiles: parsedMiles,
      currentHours: double.tryParse(currentHours.value) ?? 0.0,
      severityComments: comments.value,
      // ✅ Server ko hamesha PSI mein bhejo
      recommendedPressure: recommendedPressureString,
      updatedDate: DateTime.now(),
      lastUpdatedDate: DateTime.now(),
    );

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
        await _vehicleService.updateVehicle(vehicle);
      }

      if (Get.isRegistered<AllVehicleController>()) {
        final allVehicleCtrl = Get.find<AllVehicleController>();

        // ✅ BUG FIX 1: refreshVehicles() async hai — HOME navigate hone ke baad
        // list reload hoti hai lekin card pe purana vehicleNumber/vehicleId dikhta tha.
        // Fix: vehicleList aur filteredList mein turant updated object patch karo.
        final vId = vehicle.vehicleId;
        if (vId != null) {
          final idx = allVehicleCtrl.vehicleList.indexWhere((v) => v.vehicleId == vId);
          if (idx != -1) {
            final old = allVehicleCtrl.vehicleList[idx];
            final patched = AccountVehicleModel(
              vehicleId: vId,
              vehicleNumber: vehicle.vehicleNumber,
              typeName: vehicle.typeName,
              modelName: vehicle.modelName,
              axleConfig: vehicle.axleConfig,
              manufacturerName: vehicle.manufacturer,
              tireCount: old.tireCount,
              locationId: vehicle.locationId,
              assetNumber: old.assetNumber,
              currentHours: vehicle.currentHours,
              currentMiles: vehicle.currentMiles,
              lastRead: old.lastRead,
              isPendingSync: !isOnline, // online ho toh false, offline ho toh true
            );
            allVehicleCtrl.vehicleList[idx] = patched;
            allVehicleCtrl.vehicleList.refresh();

            // filteredList bhi vehicleId se dhundho aur patch karo
            final fidx = allVehicleCtrl.filteredList.indexWhere((v) => v.vehicleId == vId);
            if (fidx != -1) {
              allVehicleCtrl.filteredList[fidx] = patched;
              allVehicleCtrl.filteredList.refresh();
            }
            print('✅ AllVehicleController card patched immediately: vehicleId=$vId, vehicleNumber=${vehicle.vehicleNumber}');
          }
        }

        // Background mein full refresh bhi karo (server se fresh data)
        allVehicleCtrl.refreshVehicles();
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
    axlePressures.value = [0.0, 0.0];
    _rawPressuresPsi = [];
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