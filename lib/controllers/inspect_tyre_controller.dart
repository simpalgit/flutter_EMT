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
  final RxBool isSubmitting = false.obs;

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

    if ((tire.wearConditionId ?? 0) > 0) {
      selectedWearConditionsId.value = tire.wearConditionId!;
    }
    if ((tire.casingConditionId ?? 0) > 0) {
      selectedCasingConditionId.value = tire.casingConditionId!;
    }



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
      _preselectConditions();

    } catch (e) {
      Get.snackbar('Error', e.toString());
    }
  }
  void _preselectConditions() {
    // Wear Condition pre-select
    if (selectedWearConditionsId.value > 0 && wearConditionsIdList.isNotEmpty) {
      final idx = wearConditionsIdList.indexOf(selectedWearConditionsId.value);
      if (idx >= 0 && idx < wearConditionsList.length) {
        wearConditionsId.text = wearConditionsList[idx];
      }
    }

    // Casing Condition pre-select
    if (selectedCasingConditionId.value > 0 && casingConditionIdList.isNotEmpty) {
      final idx = casingConditionIdList.indexOf(selectedCasingConditionId.value);
      if (idx >= 0 && idx < casingConditionList.length) {
        casingConditionsId.text = casingConditionList[idx];
      }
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

        // ✅ Sirf tab overwrite karo jab API se actual valid value aaye
        if ((model.value.casingConditionId ?? 0) > 0) {
          selectedCasingConditionId.value = model.value.casingConditionId!;
        }
        if ((model.value.wearConditionId ?? 0) > 0) {
          selectedWearConditionsId.value = model.value.wearConditionId!;
        }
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

  Future<void> submit() async {
    if (isSubmitting.value) return; // Dubara click hone se bachane ke liye

    try {
      isSubmitting.value = true; // Loader Start

      // ─── 1. DYNAMIC VEHICLE NO FOR SNACKBAR ─────────────────────
      String displayVehicleNo = 'N/A';
      try {
        if (Get.isRegistered<VehicleInspeController>()) {
          final text = Get.find<VehicleInspeController>().vehicleNumberCtrl.text;
          if (text.isNotEmpty) displayVehicleNo = text;
        } else if (tire.brandNo != null && tire.brandNo!.isNotEmpty) {
          displayVehicleNo = tire.brandNo!;
        }
      } catch (_) {}

      // ─── 2. IDS AUR AUTH DATA FETCH KARNA ───────────────────────
      final parentAccountIdStr = await SecureStorage.getParentAccountId();
      final locationIdStr      = await SecureStorage.getLocationId();
      final parentAccountId = int.tryParse(parentAccountIdStr ?? '') ?? 0;
      final locationId      = int.tryParse(locationIdStr ?? '') ?? 0;

      final int? resolvedTireId = (tire.tireId != null && tire.tireId! > 0)
          ? tire.tireId
          : (model.value.tireId != null && model.value.tireId! > 0 ? model.value.tireId : null);

      if (resolvedTireId == null || resolvedTireId <= 0) {
        Get.snackbar('Error', 'Tire ID missing.', backgroundColor: Colors.red, colorText: Colors.white);
        return;
      }

      // ─── 3. IMAGE UPLOAD LOGIC ──────────────────────────────────
      String imagesLocation = '';
      if (localImages.isNotEmpty) {
        // Images server pe upload ho rahi hain
        imagesLocation = await service.uploadTireImages(images: localImages, tireId: resolvedTireId);
      }

      // ─── 4. CALCULATIONS ────────────────────────────────────────
      final outside  = model.value.outsideTread ?? 0;
      final inside   = model.value.insideTread  ?? 0;
      final pressure = model.value.airPressure  ?? 0.0;
      final avgTread = (outside + inside) / 2;

      // Hot/Cold preference update
      await _saveHotColdPref();

      // ─── 5. PAYLOAD TAIYAR KARNA (SERVER API KE LIYE) ───────────
      final payload = {
        'action':            'Inspect',
        'inspectionDate':    DateTime.now().toIso8601String(),
        'locationId':        locationId,
        'parentAccountId':   parentAccountId,
        'vehicleId':         tire.vehicleId ?? model.value.vehicleId,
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
        'pressureType':      isHotPressure.value ? 'Hot' : 'Cold',
        'hoursAdjustToTire': 0.0,
        'milesAdjustToTire': 0.0,
        'isMobInstall':      false,
      };

      // ─── 6. SERVER SUBMISSION ───────────────────────────────────
      try {
        // API Call
        await service.submitInspection(payload);

        // Success hone par Local Parent Controller update karein
        _updateParentTireLocally(
          wheelPosition:     tire.wheelPosition ?? '',
          outsideTread:      outside.toDouble(),
          insideTread:       inside.toDouble(),
          currentTreadDepth: avgTread.toDouble(),
          currentPressure:   pressure,
          wearId:            selectedWearConditionsId.value,
          casingId:          selectedCasingConditionId.value,
          comments:          model.value.comments,
        );

        // Agar vehicle list refresh karni hai
        if (Get.isRegistered<AllVehicleController>()) {
          await Get.find<AllVehicleController>().refreshVehicles();
        }

        Get.back(result: true); // Screen band karein

        AppSnackbar.success(
          'Tire Serial: ${tire.tireSerialNo} inspected successfully on Vehicle $displayVehicleNo',
          title: 'Inspection Successful',
        );

      } catch (e) {
        // ─── 7. OFFLINE FALLBACK (AGAR API FAIL HO JAYE) ───────────
        // Hum tab bhi local update karenge taaki user ko app mein change dikhe
        _updateParentTireLocally(
          wheelPosition:     tire.wheelPosition ?? '',
          outsideTread:      outside.toDouble(),
          insideTread:       inside.toDouble(),
          currentTreadDepth: avgTread.toDouble(),
          currentPressure:   pressure,
          wearId:            selectedWearConditionsId.value,
          casingId:          selectedCasingConditionId.value,
          comments:          model.value.comments,
        );

        Get.back(result: true);

        if (e.toString().contains('Saved offline')) {
          Get.snackbar('Saved Offline', 'Inspection saved locally for later sync.',
              backgroundColor: Colors.orange, colorText: Colors.white);
        } else {
          Get.snackbar('Sync Note', 'Data updated locally. Server sync will retry.');
        }
      }
    } catch (e) {
      Get.snackbar('Error', 'An unexpected error occurred: $e');
    } finally {
      isSubmitting.value = false; // Loader Stop
    }
  }


  // =========================================================
  // LOCAL UPDATE — server fetch ke bina instant UI refresh
  // =========================================================
  void _updateParentTireLocally({
    required String wheelPosition,
    required double outsideTread,
    required double insideTread,
    required double currentTreadDepth,
    required double currentPressure,
    int? wearId,
    int? casingId,
    String? comments,
  }) {
    try {
      // Parent controller check karna
      if (!Get.isRegistered<VehicleInspeController>()) return;

      final vehicleCtrl = Get.find<VehicleInspeController>();

      // Sahi tire position find karna
      final idx = vehicleCtrl.tires.indexWhere(
            (t) => t.wheelPosition == wheelPosition,
      );

      if (idx != -1) {
        final existing = vehicleCtrl.tires[idx];

        // Naya object create karna updated values ke saath
        final updated = InstalledTire(
          tireId:            existing.tireId,
          tireSerialNo:      existing.tireSerialNo,
          wheelPosition:     existing.wheelPosition,
          vehicleId:         existing.vehicleId,
          // ✅ Updated Values
          outsideTread:      outsideTread,
          insideTread:       insideTread,
          currentTreadDepth: currentTreadDepth,
          currentPressure:   currentPressure,
          wearConditionId:   wearId ?? existing.wearConditionId,
          casingConditionId: casingId ?? existing.casingConditionId,
          comments:          comments ?? existing.comments,
          // Baki fields purani hi rahengi
          currentHours:      existing.currentHours,
          currentMiles:      existing.currentMiles,
          brandNo:           existing.brandNo,
          sizeName:          existing.sizeName,
          manufacturerName:  existing.manufacturerName,
          mountedRimId:      existing.mountedRimId,
          inspectionDate:    DateTime.now().toIso8601String(), // Last inspection date abhi ki
        );

        // List update karke refresh karna
        vehicleCtrl.tires[idx] = updated;
        vehicleCtrl.tires.refresh();
        print('✅ Local parent state updated for position: $wheelPosition');
      }
    } catch (e) {
      print('⚠️ Local update error: $e');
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