import 'dart:io';
import 'package:emtrack/controllers/all_vehicles_controller.dart';
import 'package:emtrack/inspection/vehicle_inspe_controller.dart';
import 'package:emtrack/inspection/vehicle_inspe_model.dart';
import 'package:emtrack/models/inspect_tyre_model.dart';
import 'package:emtrack/models/tyre_model.dart';
import 'package:emtrack/services/inspect_tyre_service.dart';
import 'package:emtrack/services/inspection_service.dart'; // ✅ NEW
import 'package:emtrack/services/master_data_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:emtrack/utils/sync_service.dart'; // ✅ NEW
import 'package:emtrack/views/remove_tyre_view.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/app_snackbar.dart';
import '../utils/hive_prefe.dart';

class InspectTyreController extends GetxController {
  final InspectTyreService service = InspectTyreService();
  final MasterDataService _masterService = MasterDataService();
  final InspectionService _inspectionService = InspectionService(); // ✅ NEW

  final RxList<InstalledTire> tires = <InstalledTire>[].obs;
  final picker = ImagePicker();

  late InstalledTire tire;

  final airPressureController = TextEditingController();
  final RxBool isHotPressure = false.obs;

  final RxString pressureUnit    = 'PSI'.obs;
  final RxString measurementUnit = '/32nds'.obs;
  final RxString kmMilesLabel    = 'KM'.obs;

  final wearConditionsId         = TextEditingController();
  final wearConditionsList       = <String>[].obs;
  final wearConditionsIdList     = <int>[].obs;
  final selectedWearConditionsId = 0.obs;

  final casingConditionsId        = TextEditingController();
  final casingConditionList       = <String>[].obs;
  final casingConditionIdList     = <int>[].obs;
  final selectedCasingConditionId = 0.obs;

  Rx<InspectTyreModel> model = InspectTyreModel().obs;
  Rx<TyreModel?> tyre = Rx<TyreModel?>(null);
  final RxString lastInspectionDateStr = 'N/A'.obs;

  RxList<File> localImages = <File>[].obs;
  RxBool isUploadingImages = false.obs;

  String get _prefsKey   => 'inspect_tire_images_${tire.tireId ?? 0}';
  String get _hotColdKey => 'inspect_tire_hotcold_${tire.tireId ?? 0}';

  String clean(dynamic val) {
    if (val == null) return '';
    final d = double.tryParse(val.toString());
    if (d == null) return val.toString();
    return d == d.truncateToDouble() ? d.toInt().toString() : d.toString();
  }
  @override
  void onInit() async {
    super.onInit();
    tire = Get.arguments as InstalledTire;

    // ✅ 1. Pehle preferences load karo (toggle + unit) — synchronous
    _loadPreferences();

    // ✅ 2. Hot/Cold toggle load karo
    await _loadHotColdPref();

    // ✅ 3. Tire ki values turant set karo
    _setInitialValuesFromTire();

    // ✅ 4. Baaki background mein
    await loadMasterData();
    await loadTireData();
    await _loadSavedImages();
  }

  void _loadPreferences() {
    final savedPressure = HivePref.get<String>('pref_pressure');
    if (savedPressure != null && savedPressure.isNotEmpty) {
      pressureUnit.value = savedPressure.toUpperCase();
    }

    final savedMeasurement = HivePref.get<String>('pref_measurement');
    if (savedMeasurement != null && savedMeasurement.isNotEmpty) {
      measurementUnit.value =
      savedMeasurement.toLowerCase() == 'metric' ? 'mm' : '/32nds';
      kmMilesLabel.value =
      savedMeasurement.toLowerCase() == 'metric' ? 'KM' : 'Miles';
    }
  }

  void _setInitialValuesFromTire() {
    // ✅ Outside / Inside / Average / Pressure turant set karo
    model.update((m) {
      m!.outsideTread   = tire.outsideTread    ?? 0.0;
      m.insideTread     = tire.insideTread     ?? 0.0;
      m.airPressure     = tire.currentPressure ?? 0.0;
      m.currentPressure = tire.currentPressure ?? 0.0;
      m.wheelPosition   = tire.wheelPosition;
      m.tireSerialNo    = tire.tireSerialNo;
      m.vehicleId       = tire.vehicleId;
      m.currentHours    = tire.currentHours;
      m.currentMiles    = tire.currentMiles;
      m.originalTread   = tire.originalTread;
      m.removeAt        = tire.removeAt;
      m.comments        = tire.comments ?? '';

      final avg = (m.outsideTread + m.insideTread) / 2;
      m.averageTread = avg == avg.truncateToDouble()
          ? avg.toInt().toString()
          : avg.toStringAsFixed(2);
    });

    // ✅ Air pressure text field turant set karo
    airPressureController.text = clean(tire.currentPressure ?? 0.0);

    // ✅ Last inspection date turant set karo
    if (tire.inspectionDate != null && tire.inspectionDate!.isNotEmpty) {
      try {
        final parsedDate = DateTime.parse(tire.inspectionDate!);
        lastInspectionDateStr.value = DateFormat('dd/MM/yyyy').format(parsedDate);
      } catch (_) {
        lastInspectionDateStr.value = tire.inspectionDate!;
      }
    } else {
      lastInspectionDateStr.value = 'No Previous Record';
    }
  }

// ✅ YEH NAYA METHOD ADD KARO

  Future<void> _loadSavedImages() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final List<String> paths = prefs.getStringList(_prefsKey) ?? [];
      final existing = paths
          .map((p) => File(p))
          .where((f) => f.existsSync())
          .toList();
      localImages.assignAll(existing);
    } catch (e) {
      print('⚠️ _loadSavedImages error: $e');
    }
  }

  Future<void> _saveImagePaths() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final paths = localImages.map((f) => f.path).toList();
      await prefs.setStringList(_prefsKey, paths);
    } catch (e) {
      print('⚠️ _saveImagePaths error: $e');
    }
  }

  Future<void> loadMasterData() async {
    try {
      final data = await _masterService.fetchMasterData();
      wearConditionsList.assignAll(
        (data['wearConditions'] as List).map((e) => e['wearConditionName'].toString()).toList(),
      );
      wearConditionsIdList.assignAll(
        (data['wearConditions'] as List).map((e) => e['wearConditionId'] as int).toList(),
      );
      casingConditionList.assignAll(
        (data['casingCondition'] as List).map((e) => e['casingConditionName'].toString()).toList(),
      );
      casingConditionIdList.assignAll(
        (data['casingCondition'] as List).map((e) => e['casingConditionId'] as int).toList(),
      );
    } catch (e) {
      Get.snackbar('Error', e.toString());
    }
  }

  Future<void> loadTireData() async {
    if (tire.inspectionDate != null && tire.inspectionDate!.isNotEmpty) {
      try {
        final parsedDate = DateTime.parse(tire.inspectionDate!);
        lastInspectionDateStr.value = DateFormat('dd/MM/yyyy').format(parsedDate);
      } catch (e) {
        lastInspectionDateStr.value = tire.inspectionDate!;
      }
    } else {
      lastInspectionDateStr.value = 'No Previous Record';
    }

    if (tire.tireId != null && tire.tireId! > 0) {
      try {
        final data = await service.getTireById(tire.tireId!);
        model.value = InspectTyreModel.fromJson(data);

        // ✅ pressureType se sync NAHI karte — API field nahi bhejta
        // isHotPressure _loadHotColdPref se load hoga onInit mein

        selectedCasingConditionId.value = model.value.casingConditionId ?? 0;
        selectedWearConditionsId.value  = model.value.wearConditionId   ?? 0;
      } catch (e) {
        print('❌ API data load failed (using local fallback): $e');
      }
    }

    model.update((m) {
      m!.outsideTread = (m.outsideTread == 0.0 && tire.outsideTread != null)
          ? tire.outsideTread!
          : m.outsideTread;
      m.insideTread = (m.insideTread == 0.0 && tire.insideTread != null)
          ? tire.insideTread!
          : m.insideTread;
      m.airPressure = (m.airPressure == null || m.airPressure == 0)
          ? (tire.currentPressure ?? 0.0)
          : m.airPressure;
      m.vehicleId     = m.vehicleId ?? tire.vehicleId;
      m.wheelPosition = (m.wheelPosition == null || m.wheelPosition!.isEmpty)
          ? (tire.wheelPosition?.isNotEmpty == true ? tire.wheelPosition : 'N/A')
          : m.wheelPosition;
      m.tireSerialNo  = m.tireSerialNo  ?? tire.tireSerialNo;
      m.currentHours  = m.currentHours  ?? tire.currentHours;
      m.currentMiles  = m.currentMiles  ?? tire.currentMiles;
      m.originalTread = m.originalTread ?? tire.originalTread;
      m.removeAt      = m.removeAt      ?? tire.removeAt;
      m.comments      = m.comments.isNotEmpty ? m.comments : (tire.comments ?? '');

      final avg = (m.outsideTread + m.insideTread) / 2;
      m.averageTread  = avg == avg.truncateToDouble()
          ? avg.toInt().toString()
          : avg.toStringAsFixed(2);

      if (tire.inspectionDate != null && tire.inspectionDate!.isNotEmpty) {
        try {
          m.inspectionDate = DateTime.parse(tire.inspectionDate!);
        } catch (_) {}
      }
    });

    airPressureController.text = clean(model.value.airPressure);
  }  void onAirPressureChanged(String value) {
    final parsed = double.tryParse(value);
    if (parsed != null) {
      model.value.airPressure     = parsed;
      model.value.currentPressure = parsed;
    }
  }

// ✅ Controller mein replace karo
  void incAir() {
    final step = isHotPressure.value ? 1.0 : 0.5; // Hot = 1 PSI step, Cold = 0.5
    model.update((m) {
      m!.airPressure    = double.parse(((m.airPressure ?? 0) + step).toStringAsFixed(1));
      m.currentPressure = m.airPressure!;
    });
    airPressureController.text = clean(model.value.airPressure);
  }

  void decAir() {
    final step = isHotPressure.value ? 1.0 : 0.5;
    model.update((m) {
      final current = m!.airPressure ?? 0;
      if (current > 0) {
        m.airPressure     = double.parse((current - step).clamp(0.0, double.infinity).toStringAsFixed(1));
        m.currentPressure = m.airPressure!;
      }
    });
    airPressureController.text = clean(model.value.airPressure);
  }

  void incOutside() => model.update((m) { m!.outsideTread++; _calcAverage(m); });
  void decOutside() => model.update((m) { if (m!.outsideTread > 0) m.outsideTread--; _calcAverage(m); });
  void incInside()  => model.update((m) { m!.insideTread++;  _calcAverage(m); });
  void decInside()  => model.update((m) { if (m!.insideTread > 0) m.insideTread--; _calcAverage(m); });

  void _calcAverage(InspectTyreModel m) {
    final avg = (m.outsideTread + m.insideTread) / 2;
    m.averageTread = avg == avg.truncateToDouble() ? avg.toInt().toString() : avg.toStringAsFixed(2);
  }

  Future<void> pickImage(ImageSource source) async {
    try {
      final img = await picker.pickImage(source: source, imageQuality: 80);
      if (img != null) {
        localImages.add(File(img.path));
        await _saveImagePaths();
      }
    } catch (e) {
      print('⚠️ pickImage error: $e');
    }
  }

  Future<void> removeLocalImage(int index) async {
    if (index >= 0 && index < localImages.length) {
      localImages.removeAt(index);
      await _saveImagePaths();
    }
  }

  void removeTyre(int tireId) {
    model.value = InspectTyreModel(tireId: tireId);
    Get.to(() => RemoveTyreView());
  }

  // =========================================================
  // SUBMIT — API success → home navigate | API fail → Hive save
  // =========================================================
  Future<void> submit() async {
    try {
      final parentAccountIdStr = await SecureStorage.getParentAccountId();
      final locationIdStr      = await SecureStorage.getLocationId();
      final accountName        = await SecureStorage.getParentAccountName() ?? '';
      final locationName       = await SecureStorage.getLocationName() ?? '';
      final requestorName      = await SecureStorage.getUserProfileName() ?? '';

      final parentAccountId = int.tryParse(parentAccountIdStr ?? '') ?? 0;
      final locationId      = int.tryParse(locationIdStr ?? '') ?? 0;

      final int? resolvedVehicleId =
      (tire.vehicleId != null && tire.vehicleId! > 0)
          ? tire.vehicleId
          : (model.value.vehicleId != null && model.value.vehicleId! > 0
          ? model.value.vehicleId
          : null);

      final int? resolvedTireId =
      (tire.tireId != null && tire.tireId! > 0)
          ? tire.tireId
          : (model.value.tireId != null && model.value.tireId! > 0
          ? model.value.tireId
          : null);

      if (resolvedTireId == null || resolvedTireId <= 0) {
        Get.snackbar(
          'Error',
          'Tire ID missing. Cannot submit inspection.',
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
        return;
      }

      String imagesLocation = '';
      if (localImages.isNotEmpty) {
        isUploadingImages.value = true;
        imagesLocation = await service.uploadTireImages(
          images: localImages,
          tireId: resolvedTireId,
        );
        isUploadingImages.value = false;
      }

      final outside  = model.value.outsideTread ?? 0;
      final inside   = model.value.insideTread  ?? 0;
      final pressure = model.value.airPressure  ?? 0.0;
      final avgTread = (outside + inside) / 2;

      // ✅ Submit se pehle HotCold save karo
      await _saveHotColdPref();

      // ✅ Model mein pressureType sync karo
      model.update((m) => m!.pressureType = isHotPressure.value ? 'Hot' : 'Cold');

      final payload = {
        'action':            'Inspect',
        'inspectionDate':    DateTime.now().toIso8601String(),
        'locationId':        locationId,
        'parentAccountId':   parentAccountId,
        'vehicleId':         resolvedVehicleId,
        'inspectionId':      0,
        'tireId':            resolvedTireId,
        'currentHours':      (tire.currentHours ?? 0).toDouble(),
        'currentMiles':      (tire.currentMiles ?? 0).toDouble(),
        'imagesLocation':    imagesLocation,
        'tireSerialNo':      tire.tireSerialNo ?? '',
        'brandNumber':       tire.brandNo      ?? '',
        'originalTread':     (tire.originalTread ?? 0).toDouble(),
        'removeAt':          (tire.removeAt     ?? 0).toDouble(),
        'outsideTread':      outside.toDouble(),
        'middleTread':       0.0,
        'insideTread':       inside.toDouble(),
        'currentTreadDepth': avgTread.toDouble(),
        'currentPressure':   pressure,
        'pressureUnitId':    1,
        'casingConditionId': selectedCasingConditionId.value,
        'wearConditionId':   selectedWearConditionsId.value,
        'comments':          model.value.comments ?? '',
        'removalReasonId':   0,
        'dispositionId':     0,
        'rimDispositionId':  0,
        'wheelPosition':     tire.wheelPosition ?? '',
        'mountedRimId':      tire.mountedRimId  ?? 0,
        'createdBy':         'mobile',
        // ✅ isHotPressure se directly — model pe depend nahi
        'pressureType':      isHotPressure.value ? 'Hot' : 'Cold',
        'hoursAdjustToTire': 0.0,
        'milesAdjustToTire': 0.0,
        'isMobInstall':      false,
      };

      print('📤 PAYLOAD => $payload');

      // ─── API call — service handles offline automatically ──────────────────
      try {
        await service.submitInspection(payload);

        // ✅ API success
        _updateParentTireLocally(
          wheelPosition:     tire.wheelPosition ?? '',
          outsideTread:      outside.toDouble(),
          insideTread:       inside.toDouble(),
          currentTreadDepth: avgTread.toDouble(),
          currentPressure:   pressure,
        );

        try {
          if (Get.isRegistered<AllVehicleController>()) {
            await Get.find<AllVehicleController>().refreshVehicles();
          }
        } catch (_) {}

        Get.back(result: true);
        AppSnackbar.success(
          'Tire with Serial Number: ${tire.tireSerialNo ?? ''} inspected successfully on Vehicle ${tire.vehicleNumber ?? ''}',
          title: 'Tire Inspection Successfully',
        );
      } catch (e) {
        final isOffline = e.toString().contains('Saved offline');

        // UI update dono cases mein
        _updateParentTireLocally(
          wheelPosition:     tire.wheelPosition ?? '',
          outsideTread:      outside.toDouble(),
          insideTread:       inside.toDouble(),
          currentTreadDepth: avgTread.toDouble(),
          currentPressure:   pressure,
        );

        Get.back(result: true);

        if (isOffline) {
          // 📦 Offline queue mein save ho gaya
          Get.snackbar(
            'Saved Offline',
            'Inspection saved locally. Will sync when internet available.',
            snackPosition: SnackPosition.BOTTOM,
            backgroundColor: Colors.orange.shade700,
            colorText: Colors.white,
            duration: const Duration(seconds: 4),
          );
        } else {
          Get.snackbar('Error', e.toString());
        }
      }
    } catch (e) {
      Get.snackbar('Error', e.toString());
    } finally {
      isUploadingImages.value = false;
    }
  }  // =========================================================
  // LOCAL UPDATE — server fetch ke bina instant UI refresh
  // =========================================================
  void _updateParentTireLocally({
    required String wheelPosition,
    required double outsideTread,
    required double insideTread,
    required double currentTreadDepth,
    required double currentPressure,
  }) {
    try {
      final vehicleCtrl = Get.find<VehicleInspeController>();
      final idx = vehicleCtrl.tires.indexWhere(
            (t) => t.wheelPosition == wheelPosition,
      );

      if (idx == -1) {
        print('⚠️ _updateParentTireLocally: tire not found for position $wheelPosition');
        return;
      }

      final existing = vehicleCtrl.tires[idx];
      final updated = InstalledTire(
        tireId:            existing.tireId,
        tireSerialNo:      existing.tireSerialNo,
        wheelPosition:     existing.wheelPosition,
        outsideTread:      outsideTread,
        insideTread:       insideTread,
        currentTreadDepth: currentTreadDepth,
        currentPressure:   currentPressure,
        currentHours:      existing.currentHours,
        currentMiles:      existing.currentMiles,
        middleTread:       existing.middleTread,
        originalTread:     existing.originalTread,
        removeAt:          existing.removeAt,
        dispositionId:     existing.dispositionId,
        casingConditionId: existing.casingConditionId,
        wearConditionId:   existing.wearConditionId,
        percentageWorn:    existing.percentageWorn,
        sizeName:          existing.sizeName,
        typeName:          existing.typeName,
        manufacturerName:  existing.manufacturerName,
        brandNo:           existing.brandNo,
        mountedRimId:      existing.mountedRimId,
        pressureType:      existing.pressureType,
        vehicleId:         existing.vehicleId,
        removalReasonId:   existing.removalReasonId,
        comments:          existing.comments,
        inspectionDate:    existing.inspectionDate,
        mileageType:       existing.mileageType,
        imagesLocation:    existing.imagesLocation,
        locationId:        existing.locationId,
        parentAccountId:   existing.parentAccountId,
        registeredDate:    existing.registeredDate,
        manufacturerId:    existing.manufacturerId,
        typeId:            existing.typeId,
        sizeId:            existing.sizeId,
        wearNonSkid:       existing.wearNonSkid,
        createdBy:         existing.createdBy,
      );
      vehicleCtrl.tires[idx] = updated;
      print('✅ Tire locally updated at position $wheelPosition');
    } catch (e) {
      print('⚠️ _updateParentTireLocally error: $e');
    }
  }

  Future<void> toggleHotCold() async {
    isHotPressure.value = !isHotPressure.value;
    await _saveHotColdPref();
  }

  Future<void> _saveHotColdPref() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_hotColdKey, isHotPressure.value);
      print('💾 HotCold saved: ${isHotPressure.value}');
    } catch (e) {
      print('⚠️ _saveHotColdPref error: $e');
    }
  }

  Future<void> _loadHotColdPref() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.containsKey(_hotColdKey)) {
        isHotPressure.value = prefs.getBool(_hotColdKey) ?? false;
        print('✅ HotCold loaded: ${isHotPressure.value}');
      }
    } catch (e) {
      print('⚠️ _loadHotColdPref error: $e');
    }
  }

  @override
  void onClose() {
    airPressureController.dispose();
    wearConditionsId.dispose();
    casingConditionsId.dispose();
    super.onClose();
  }
}