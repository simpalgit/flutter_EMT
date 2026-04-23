import 'dart:io';
import 'package:emtrack/controllers/all_vehicles_controller.dart';
import 'package:emtrack/inspection/vehicle_inspe_model.dart';
import 'package:emtrack/models/inspect_tyre_model.dart';
import 'package:emtrack/models/tyre_model.dart';
import 'package:emtrack/services/inspect_tyre_service.dart';
import 'package:emtrack/services/master_data_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:emtrack/views/remove_tyre_view.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../inspection/vehicle_inspe_controller.dart';

class InspectTyreController extends GetxController {
  final InspectTyreService service = InspectTyreService();
  final MasterDataService _masterService = MasterDataService();

  final RxList<InstalledTire> tires = <InstalledTire>[].obs;
  final picker = ImagePicker();

  late InstalledTire tire;


  final airPressureController = TextEditingController();

  // Dropdown Data
  final wearConditionsId      = TextEditingController();
  final wearConditionsList    = <String>[].obs;
  final wearConditionsIdList  = <int>[].obs;
  final selectedWearConditionsId = 0.obs;

  final casingConditionsId       = TextEditingController();
  final casingConditionList      = <String>[].obs;
  final casingConditionIdList    = <int>[].obs;
  final selectedCasingConditionId = 0.obs;

  Rx<InspectTyreModel> model = InspectTyreModel().obs;
  Rx<TyreModel?> tyre = Rx<TyreModel?>(null);
  final RxString lastInspectionDateStr = 'N/A'.obs;

  // ✅ Local images — device pe persist hoti hain
  RxList<File> localImages = <File>[].obs;

  RxBool isUploadingImages = false.obs;

  // ✅ Pressure Type Toggle: false = Cold, true = Hot
  final RxBool isHotPressure = false.obs;

  // ─── Preferences (from user settings) ───
  final RxString pressureUnit = 'PSI'.obs;        // PSI / KPA / Bar
  final RxString measurementUnit = '/32nds'.obs;  // /32nds (Imperial) or mm (Metric)
  final RxString kmMilesLabel = 'KM'.obs;         // KM or Miles

  // SharedPreferences key — tireId se unique
  String get _prefsKey => 'inspect_tire_images_${tire.tireId ?? 0}';

  String clean(dynamic val) {
    if (val == null) return '';
    final d = double.tryParse(val.toString());
    if (d == null) return val.toString();
    return d == d.truncateToDouble() ? d.toInt().toString() : d.toString();
  }

  @override
  void onInit() async {
    super.onInit();

    // 1. Sabse pehle Arguments se basic tire data uthao
    if (Get.arguments is InstalledTire) {
      tire = Get.arguments as InstalledTire;
    }

    // 2. Preferences (Units) load karo
    await _loadPreferences();

    // 3. Dropdowns ke liye Master Data fetch karo
    await loadMasterData();

    // 4. API se tire ka detailed data load karo
    // Note: Iske andar model update hoga aur airPressure sync hoga
    await loadTireData();

    // 5. SACHIN30 FIX: Parent Controller se Vehicle Number sync karo
    if (Get.isRegistered<VehicleInspeController>()) {
      final parentCtrl = Get.find<VehicleInspeController>();

      // Parent screen ka actual vehicle number (sachin30) uthao
      String currentVehicleName = parentCtrl.vehicleNumberCtrl.text;
      print("🎯 Syncing Vehicle Number from Parent: $currentVehicleName");

      // Agar aapke tire model mein field hai toh update karein
      // tire.vehicleNumber = currentVehicleName;
    }

    // 6. Local images reload karo (SharedPreferences se)
    await _loadSavedImages();

    // 7. TextField mein initial air pressure set karo (Manual typing ke liye)
    // Ye line ensure karegi ki box khali na dikhe
    airPressureController.text = clean(model.value.airPressure ?? 0.0);
  }

  // =========================================================
  // ✅ SharedPreferences se local images reload
  // =========================================================
  Future<void> _loadSavedImages() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final List<String> paths = prefs.getStringList(_prefsKey) ?? [];
      final existing = paths
          .map((p) => File(p))
          .where((f) => f.existsSync())
          .toList();
      localImages.assignAll(existing);
      print("📂 Tire saved images loaded: ${existing.length}");
    } catch (e) {
      print("⚠️ _loadSavedImages error: $e");
    }
  }

  // ✅ Pick/delete ke baad paths save karo
  Future<void> _saveImagePaths() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final paths = localImages.map((f) => f.path).toList();
      await prefs.setStringList(_prefsKey, paths);
      print("💾 Tire image paths saved: ${paths.length}");
    } catch (e) {
      print("⚠️ _saveImagePaths error: $e");
    }
  }

  // =========================================================
  // ✅ LOAD USER PREFERENCES (pressure unit + measurement)
  // =========================================================
  Future<void> _loadPreferences() async {
    try {
      final pressure    = await SecureStorage.getPreference('pref_pressure');
      final measurement = await SecureStorage.getPreference('pref_measurement');

      // Pressure unit: PSI (default), KPA, Bar
      if (pressure != null && pressure.isNotEmpty) {
        pressureUnit.value = pressure;
      }

      // Measurement: Imperial = /32nds, Metric = mm
      if (measurement != null && measurement.isNotEmpty) {
        if (measurement.toLowerCase() == 'metric') {
          measurementUnit.value = 'mm';
          kmMilesLabel.value = 'KM';
        } else {
          measurementUnit.value = '/32nds';
          kmMilesLabel.value = 'Miles';
        }
      }

      print('✅ Preferences loaded: pressure=${pressureUnit.value}, measurement=${measurementUnit.value}');
    } catch (e) {
      print('⚠️ _loadPreferences error: $e');
    }
  }

  // =========================================================
  // LOAD MASTER DATA
  // =========================================================
  Future<void> loadMasterData() async {
    try {
      final data = await _masterService.fetchMasterData();
      wearConditionsList.assignAll(
        (data['wearConditions'] as List)
            .map((e) => e['wearConditionName'].toString())
            .toList(),
      );
      wearConditionsIdList.assignAll(
        (data['wearConditions'] as List)
            .map((e) => e['wearConditionId'] as int)
            .toList(),
      );
      casingConditionList.assignAll(
        (data['casingCondition'] as List)
            .map((e) => e['casingConditionName'].toString())
            .toList(),
      );
      casingConditionIdList.assignAll(
        (data['casingCondition'] as List)
            .map((e) => e['casingConditionId'] as int)
            .toList(),
      );
    } catch (e) {
      Get.snackbar("Error", e.toString());
    }
  }

  // =========================================================
  // LOAD TIRE DATA
  // =========================================================
  Future<void> loadTireData() async {
    // ── Last inspection date ──────────────────────────────────
    if (tire.inspectionDate != null && tire.inspectionDate!.isNotEmpty) {
      try {
        final parsedDate = DateTime.parse(tire.inspectionDate!);
        lastInspectionDateStr.value =
            DateFormat('dd/MM/yyyy').format(parsedDate);
      } catch (e) {
        lastInspectionDateStr.value = tire.inspectionDate!;
      }
    } else {
      lastInspectionDateStr.value = "No Previous Record";
    }

    // ── API se tire data load karo ────────────────────────────
    if (tire.tireId != null && tire.tireId! > 0) {
      try {
        final data = await service.getTireById(tire.tireId!);
        print("📥 getTireById response: $data");
        model.value = InspectTyreModel.fromJson(data);
        selectedCasingConditionId.value = model.value.casingConditionId ?? 0;
        selectedWearConditionsId.value  = model.value.wearConditionId   ?? 0;
      } catch (e) {
        print("❌ API data load failed (using local fallback): $e");
      }
    }

    // ── Model fields fill karo ────────────────────────────────
    model.update((m) {
      // Outside / Inside tread
      m!.outsideTread = (m.outsideTread == 0.0 && tire.outsideTread != null)
          ? tire.outsideTread!
          : m.outsideTread;
      m.insideTread = (m.insideTread == 0.0 && tire.insideTread != null)
          ? tire.insideTread!
          : m.insideTread;

      // ✅ KEY FIX: airPressure priority:
      // 1. API se jo currentPressure aaya (fromJson mein set hua)
      // 2. Agar woh bhi 0 hai toh tire.currentPressure lo
      // 3. Sab 0 hain toh 0 hi rakho
      if ((m.airPressure ?? 0) == 0) {
        final tirePressure = tire.currentPressure ?? 0.0;
        m.airPressure = tirePressure > 0 ? tirePressure : 0.0;
      }
      // currentPressure bhi sync karo
      m.currentPressure = m.airPressure ?? 0.0;

      // Baaki fields
      m.vehicleId = m.vehicleId ?? tire.vehicleId;
      m.wheelPosition =
      (m.wheelPosition == null || m.wheelPosition!.isEmpty)
          ? (tire.wheelPosition?.isNotEmpty == true
          ? tire.wheelPosition
          : 'N/A')
          : m.wheelPosition;
      m.tireSerialNo  = m.tireSerialNo  ?? tire.tireSerialNo;
      m.currentHours  = m.currentHours  ?? tire.currentHours;
      m.currentMiles  = m.currentMiles  ?? tire.currentMiles;
      m.originalTread = m.originalTread ?? tire.originalTread;
      m.removeAt      = m.removeAt      ?? tire.removeAt;
      m.comments =
      m.comments.isNotEmpty ? m.comments : (tire.comments ?? '');

      // Average tread
      final avg = (m.outsideTread + m.insideTread) / 2;
      m.averageTread = avg == avg.truncateToDouble()
          ? avg.toInt().toString()
          : avg.toStringAsFixed(2);

      // Inspection date
      if (tire.inspectionDate != null && tire.inspectionDate!.isNotEmpty) {
        try {
          m.inspectionDate = DateTime.parse(tire.inspectionDate!);
        } catch (_) {}
      }
    });
    airPressureController.text = clean(model.value.airPressure);
    print("✅ loadTireData done — airPressure: ${model.value.airPressure}");
  }  // =========================================================
  // COUNTERS
  // =========================================================

  void incOutside() => model.update((m) { m!.outsideTread++; _calcAverage(m); });
  void decOutside() => model.update((m) { if (m!.outsideTread > 0) m.outsideTread--; _calcAverage(m); });

  void incInside() => model.update((m) { m!.insideTread++; _calcAverage(m); });
  void decInside() => model.update((m) { if (m!.insideTread > 0) m.insideTread--; _calcAverage(m); });

  void _calcAverage(InspectTyreModel m) {
    final avg = (m.outsideTread + m.insideTread) / 2;
    m.averageTread = avg == avg.truncateToDouble()
        ? avg.toInt().toString()
        : avg.toStringAsFixed(2);
  }


  // 1. Manual Typing Handler (Ye UI ke TextField se connect hoga)
  void onAirPressureChanged(String value) {
    double? parsed = double.tryParse(value);
    if (parsed != null) {
      // Model ki value update karein (Bina update() call kiye taaki cursor jump na kare)
      model.value.airPressure = parsed;
      print("⌨️ Manual Air Pressure Update: $parsed");
    }
  }

// 2. Plus Button Update (TextField ke saath sync)
  void incAir() {
    model.update((m) {
      m!.airPressure = double.parse(((m.airPressure ?? 0) + 0.5).toStringAsFixed(1));
      // Box ke andar ka text bhi badlo
      airPressureController.text = clean(m.airPressure);
    });
  }

// 3. Minus Button Update (TextField ke saath sync)
  void decAir() {
    model.update((m) {
      final current = m!.airPressure ?? 0;
      if (current > 0) {
        m.airPressure = double.parse((current - 0.5).clamp(0.0, double.infinity).toStringAsFixed(1));
        // Box ke andar ka text bhi ghatao
        airPressureController.text = clean(m.airPressure);
      }
    });
  }


  // =========================================================
  // IMAGE PICK
  // =========================================================
  Future<void> pickImage(ImageSource source) async {
    try {
      final img = await picker.pickImage(source: source, imageQuality: 80);
      if (img != null) {
        localImages.add(File(img.path));
        await _saveImagePaths();
        print("📸 Local image added. Total: ${localImages.length}");
      }
    } catch (e) {
      print("⚠️ pickImage error: $e");
    }
  }

  // =========================================================
  // REMOVE LOCAL IMAGE
  // =========================================================
  Future<void> removeLocalImage(int index) async {
    if (index >= 0 && index < localImages.length) {
      localImages.removeAt(index);
      await _saveImagePaths();
    }
  }

  // =========================================================
  // REMOVE TYRE
  // =========================================================
  void removeTyre(int tireId) {
    model.value = InspectTyreModel(tireId: tireId);
    Get.to(() => RemoveTyreView());
  }

  // =========================================================
  // SUBMIT
  // =========================================================
  Future<void> submit() async {
    try {
      final parentAccountIdStr = await SecureStorage.getParentAccountId();
      final locationIdStr      = await SecureStorage.getLocationId();

      final parentAccountId = int.tryParse(parentAccountIdStr ?? '') ?? 0;
      final locationId      = int.tryParse(locationIdStr      ?? '') ?? 0;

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
        Get.snackbar("Error", "Tire ID missing. Cannot submit inspection.",
            backgroundColor: Colors.red, colorText: Colors.white);
        return;
      }

      print('🔍 Submit: vehicleId=$resolvedVehicleId | tireId=$resolvedTireId');

      // ── Images upload ─────────────────────────────────────
      String imagesLocation = '';
      if (localImages.isNotEmpty) {
        isUploadingImages.value = true;
        imagesLocation = await service.uploadTireImages(
          images: localImages,
          tireId: resolvedTireId,
        );
        print("📸 Images uploaded. Location: $imagesLocation");
        isUploadingImages.value = false;
      }

      final outside = model.value.outsideTread;
      final inside  = model.value.insideTread;

      final double finalPressure =
      (model.value.airPressure != null && model.value.airPressure! > 0)
          ? model.value.airPressure!
          : model.value.currentPressure;

      print("💨 Submitting pressure: $finalPressure "
          "(airPressure=${model.value.airPressure}, "
          "currentPressure=${model.value.currentPressure})");

      final payload = {
        "action":            "Inspect",
        "inspectionDate":    DateTime.now().toIso8601String(),
        "locationId":        locationId,
        "parentAccountId":   parentAccountId,
        "vehicleId":         resolvedVehicleId,
        "inspectionId":      0,
        "tireId":            resolvedTireId,
        "currentHours":      (tire.currentHours ?? 0).toDouble(),
        "currentMiles":      (tire.currentMiles ?? 0).toDouble(),
        "imagesLocation":    imagesLocation,
        "tireSerialNo":      tire.tireSerialNo ?? "",
        "brandNumber":       tire.brandNo      ?? "",
        "originalTread":     (tire.originalTread ?? 0).toDouble(),
        "removeAt":          (tire.removeAt     ?? 0).toDouble(),
        "outsideTread":      outside.toDouble(),
        "middleTread":       0.0,
        "insideTread":       inside.toDouble(),
        "currentTreadDepth": ((outside + inside) / 2).toDouble(),
        "currentPressure":   finalPressure,
        "pressureUnitId":    1,
        "casingConditionId": selectedCasingConditionId.value,
        "wearConditionId":   selectedWearConditionsId.value,
        "comments":          model.value.comments ?? "",
        "removalReasonId":   0,
        "dispositionId":     0,
        "rimDispositionId":  0,
        "wheelPosition":     tire.wheelPosition ?? "",
        "mountedRimId":      tire.mountedRimId  ?? 0,
        "createdBy":         "mobile",
        "pressureType":      isHotPressure.value ? "Hot" : "Cold",
        "hoursAdjustToTire": 0.0,
        "milesAdjustToTire": 0.0,
        "isMobInstall":      false,

      };

      print("📤 PAYLOAD => $payload");
      await service.submitInspection(payload);

      // ── SharedPreferences images clear karo ──────────────
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove(_prefsKey);
        localImages.clear();
        print("🗑️ Local images cleared after submit");
      } catch (e) {
        print("⚠️ Clear images error: $e");
      }

      // ── Vehicle list refresh ──────────────────────────────
      // ── Vehicle list refresh ──────────────────────────────
      try {
        if (Get.isRegistered<AllVehicleController>()) {
          await Get.find<AllVehicleController>().refreshVehicles();
        }
      } catch (refreshError) {
        print("⚠️ Vehicle list refresh failed (non-critical): $refreshError");
      }

      try {
        if (Get.isRegistered<VehicleInspeController>()) {
          final vehicleCtrl = Get.find<VehicleInspeController>();

          final updatedTires = vehicleCtrl.tires.map((t) {
            if (t.tireId == resolvedTireId) {
              return InstalledTire(
                tireId:            t.tireId,
                tireSerialNo:      t.tireSerialNo,
                wheelPosition:     t.wheelPosition,
                currentPressure:   finalPressure,
                currentTreadDepth: ((outside + inside) / 2),
                outsideTread:      outside,
                insideTread:       inside,
                currentHours:      t.currentHours,
                currentMiles:      t.currentMiles,
                middleTread:       t.middleTread,
                originalTread:     t.originalTread,
                removeAt:          t.removeAt,
                dispositionId:     t.dispositionId,
                casingConditionId: selectedCasingConditionId.value,
                wearConditionId:   selectedWearConditionsId.value,
                percentageWorn:    t.percentageWorn,
                sizeName:          t.sizeName,
                typeName:          t.typeName,
                manufacturerName:  t.manufacturerName,
                brandNo:           t.brandNo,
                mountedRimId:      t.mountedRimId,
                pressureType:      isHotPressure.value ? "Hot" : "Cold",
                vehicleId:         t.vehicleId,
                removalReasonId:   t.removalReasonId,
                comments:          model.value.comments ?? t.comments,
                inspectionDate:    DateTime.now().toIso8601String(),
                mileageType:       t.mileageType,
                imagesLocation:    imagesLocation,
                locationId:        t.locationId,
                parentAccountId:   t.parentAccountId,
                registeredDate:    t.registeredDate,
                manufacturerId:    t.manufacturerId,
                typeId:            t.typeId,
                sizeId:            t.sizeId,
                wearNonSkid:       t.wearNonSkid,
                createdBy:         t.createdBy,
              );
            }
            return t; // baaki tires same rahenge
          }).toList();

          vehicleCtrl.tires.assignAll(updatedTires);
          print("✅ VehicleInspeController tires instantly updated for tireId: $resolvedTireId");
        }
      } catch (e) {
        print("⚠️ Instant tire update error: $e");
      }

      Get.back();
      Get.snackbar(
        "Success", "Inspection Submitted!",
        backgroundColor: Colors.green,
        colorText: Colors.white,
      );
    } catch (e) {
      Get.snackbar("Error", e.toString());
    } finally {
      isUploadingImages.value = false;
    }
  }
  @override
  void onClose() {
    wearConditionsId.dispose();
    casingConditionsId.dispose();
    super.onClose();
  }
}