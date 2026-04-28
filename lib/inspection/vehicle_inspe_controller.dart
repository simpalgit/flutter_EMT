import 'dart:convert';
import 'dart:io';
import 'package:emtrack/inspection/update_hours_view.dart';
import 'package:emtrack/inspection/vehicle_inspe_model.dart';
import 'package:emtrack/inspection/vehicle_inspe_service.dart';
import 'package:emtrack/models/tyre_model.dart';
import 'package:emtrack/routes/app_pages.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/app_snackbar.dart';

class VehicleInspeController extends GetxController {
  final VehicleInspeService service = VehicleInspeService();

  RxList<InstalledTire> tires = <InstalledTire>[].obs;
  VehicleInspectionModel? model;

  final TextEditingController commentsCtrl      = TextEditingController();
  final TextEditingController vehicleNumberCtrl = TextEditingController();
  final TextEditingController vehicleIdCtrl     = TextEditingController();
  final TextEditingController hoursCtrl         = TextEditingController();
  final TextEditingController kmCtrl            = TextEditingController();

  RxString vehicleId       = ''.obs;
  RxString hours           = ''.obs;
  RxString km              = ''.obs;
  RxString mileageType     = 'Both'.obs;
  RxBool isSubmitting      = false.obs;
  RxBool showHourWarning   = true.obs;
  RxBool isUploadingImages = false.obs;

  double _serverHours = 0.0;
  double _serverKm    = 0.0;

  RxList<File> uploadedImages = <File>[].obs;
  final ImagePicker _picker   = ImagePicker();

  Rxn<VehicleInspectionResponse> inspectionResponse = Rxn<VehicleInspectionResponse>();

  String get _prefsKey        => 'vehicle_images_${vehicleId.value}';
  // ─── Persistent delta keys ───────────────────────────────────────────────
  String get _hoursDeltaKey   => 'vehicle_hours_delta_${vehicleId.value}';
  String get _kmDeltaKey      => 'vehicle_km_delta_${vehicleId.value}';
  // Stores the last recorded hours/km BEFORE the user updates, so we can
  // compute the real difference when they update.
  String get _prevHoursKey    => 'vehicle_prev_hours_${vehicleId.value}';
  String get _prevKmKey       => 'vehicle_prev_km_${vehicleId.value}';
  // Stores the already-applied cumulative delta per tire (tireId → delta)
  String get _tireDeltaMapKey => 'tire_hours_delta_map_${vehicleId.value}';
  String get _tireMileDeltaMapKey => 'tire_km_delta_map_${vehicleId.value}';

  bool get showHours =>
      mileageType.value == '1' ||
          mileageType.value == '3' ||
          mileageType.value == 'Hours' ||
          mileageType.value == 'Both';

  bool get showKm =>
      mileageType.value == '2' ||
          mileageType.value == '3' ||
          mileageType.value == 'Distance' ||
          mileageType.value == 'Both';

  @override
  @override
  void onInit() {
    super.onInit();
    final argVehicleId = Get.arguments;

    // ✅ YEH ADD KARO — null/0 check
    if (argVehicleId == null || argVehicleId.toString() == '0') {
      print("❌ vehicleId missing in arguments");
      return;
    }

    vehicleId.value    = argVehicleId.toString();
    vehicleIdCtrl.text = argVehicleId.toString();
    fetchInspectionData();
    _loadSavedImages();
  }
  // =========================================================
  // SharedPreferences — images
  // =========================================================
  Future<void> _loadSavedImages() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final List<String> paths = prefs.getStringList(_prefsKey) ?? [];
      final existing = paths
          .map((p) => File(p))
          .where((f) => f.existsSync())
          .toList();
      uploadedImages.assignAll(existing);
      print("📂 Saved images loaded: ${existing.length}");
    } catch (e) {
      print("⚠️ _loadSavedImages error: $e");
    }
  }

  Future<void> _saveImagePaths() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final paths = uploadedImages.map((f) => f.path).toList();
      await prefs.setStringList(_prefsKey, paths);
      print("💾 Image paths saved: ${paths.length}");
    } catch (e) {
      print("⚠️ _saveImagePaths error: $e");
    }
  }

  Future<void> _clearSavedImages() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefsKey);
      uploadedImages.clear();
      print("🗑️ Saved image paths cleared");
    } catch (e) {
      print("⚠️ _clearSavedImages error: $e");
    }
  }

  // =========================================================
  // Persistent delta helpers
  // =========================================================

  /// Load the cumulative hours delta that was previously saved for each tire.
  Future<Map<String, double>> _loadTireHoursDeltaMap() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_tireDeltaMapKey);
      if (raw == null) return {};
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, (v as num).toDouble()));
    } catch (e) {
      print("⚠️ _loadTireHoursDeltaMap error: $e");
      return {};
    }
  }

  Future<Map<String, double>> _loadTireKmDeltaMap() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_tireMileDeltaMapKey);
      if (raw == null) return {};
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, (v as num).toDouble()));
    } catch (e) {
      print("⚠️ _loadTireKmDeltaMap error: $e");
      return {};
    }
  }

  Future<void> _saveTireHoursDeltaMap(Map<String, double> map) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_tireDeltaMapKey, jsonEncode(map));
    } catch (e) {
      print("⚠️ _saveTireHoursDeltaMap error: $e");
    }
  }

  Future<void> _saveTireKmDeltaMap(Map<String, double> map) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_tireMileDeltaMapKey, jsonEncode(map));
    } catch (e) {
      print("⚠️ _saveTireKmDeltaMap error: $e");
    }
  }

  // =========================================================
  // FETCH INSPECTION DATA
  // =========================================================
  Future<void> fetchInspectionData() async {
    final response = await service.getInspectionRecord(vehicleId.value);

    if (response != null && response.didError == false) {
      inspectionResponse.value = response;
      model = response.model;

      if (model != null) {
        final axle = model!.axleConfig?.trim() ?? '';
        if (axle.isEmpty) {
          model!.axleConfig = _resolveFromAxleConfigId(model!.axleConfigId ?? 1);
          print("⚠️ axleConfig resolved: ${model!.axleConfig}");
        }
      }

      vehicleNumberCtrl.text = model!.vehicleNumber.toString();
      mileageType.value = model?.vehicleMileageType ?? 'Both';

      final rawHours = model?.lastRecordedHours;
      hours.value    = rawHours != null ? rawHours.toInt().toString() : "";
      hoursCtrl.text = hours.value;
      _serverHours   = rawHours ?? 0.0; // raw server value — diff ke liye

      final rawKm = model?.lastRecordedMiles;
      km.value    = rawKm != null ? rawKm.toInt().toString() : "";
      kmCtrl.text = km.value;
      _serverKm    = rawKm ?? 0.0;    // raw server value — diff ke liye

      commentsCtrl.text = model?.comments ?? "";

      // ─── Apply any previously saved tire deltas on top of fresh API data ──
      final rawTires = model?.installedTires ?? [];
      final hoursDeltaMap = await _loadTireHoursDeltaMap();
      final kmDeltaMap    = await _loadTireKmDeltaMap();

      final adjustedTires = rawTires.map((tire) {
        final key          = _tireKey(tire);
        final hoursDelta   = hoursDeltaMap[key] ?? 0.0;
        final kmDelta      = kmDeltaMap[key]    ?? 0.0;

        if (hoursDelta == 0.0 && kmDelta == 0.0) return tire;

        return InstalledTire(
          tireId:            tire.tireId,
          tireSerialNo:      tire.tireSerialNo,
          wheelPosition:     tire.wheelPosition,
          currentTreadDepth: tire.currentTreadDepth,
          currentPressure:   tire.currentPressure,
          currentHours:      (tire.currentHours  ?? 0.0) + hoursDelta,
          currentMiles:      (tire.currentMiles  ?? 0.0) + kmDelta,
          outsideTread:      tire.outsideTread,
          middleTread:       tire.middleTread,
          insideTread:       tire.insideTread,
          originalTread:     tire.originalTread,
          removeAt:          tire.removeAt,
          dispositionId:     tire.dispositionId,
          casingConditionId: tire.casingConditionId,
          wearConditionId:   tire.wearConditionId,
          percentageWorn:    tire.percentageWorn,
          sizeName:          tire.sizeName,
          typeName:          tire.typeName,
          manufacturerName:  tire.manufacturerName,
          brandNo:           tire.brandNo,
          mountedRimId:      tire.mountedRimId,
          pressureType:      tire.pressureType,
          vehicleId:         tire.vehicleId,
          removalReasonId:   tire.removalReasonId,
          comments:          tire.comments,
          inspectionDate:    tire.inspectionDate,
          mileageType:       tire.mileageType,
          imagesLocation:    tire.imagesLocation,
          locationId:        tire.locationId,
          parentAccountId:   tire.parentAccountId,
          registeredDate:    tire.registeredDate,
          manufacturerId:    tire.manufacturerId,
          typeId:            tire.typeId,
          sizeId:            tire.sizeId,
          wearNonSkid:       tire.wearNonSkid,
          createdBy:         tire.createdBy,
        );
      }).toList();

      tires.assignAll(adjustedTires);

      print("🔄 Hours: ${hours.value}  KM: ${km.value}");
      print("🔄 MileageType: ${mileageType.value}");
    } else {
      print("❌ Failed to load inspection data");
    }
  }

  /// Unique string key per tire for delta maps
  String _tireKey(InstalledTire tire) =>
      '${tire.tireId ?? 0}_${tire.wheelPosition ?? ""}';

  String _resolveFromAxleConfigId(int axleConfigId) {
    switch (axleConfigId) {
      case 1:  return "22";
      case 2:  return "222";
      case 3:  return "2222";
      case 4:  return "22222";
      case 5:  return "24";
      case 6:  return "224";
      case 7:  return "2";
      case 8:  return "242";
      case 9:  return "24";
      default: return "22";
    }
  }

  void addInstalledTyreLocally(TyreModel tyreModel) {
    try {
      tires.removeWhere(
            (t) => t.wheelPosition?.trim() == tyreModel.wheelPosition?.trim(),
      );

      final installedTire = InstalledTire(
        tireId:            tyreModel.tireId,
        tireSerialNo:      tyreModel.tireSerialNo,
        wheelPosition:     tyreModel.wheelPosition,
        currentTreadDepth: tyreModel.currentTreadDepth,
        currentPressure:   tyreModel.currentPressure,
        currentHours:      tyreModel.currentHours,
        // 👇 YEH LINE ADD KAREIN: Miles/KM value assign karne ke liye
        currentMiles:      tyreModel.currentMiles ?? 0.0,
        outsideTread:      tyreModel.outsideTread,
        insideTread:       tyreModel.insideTread,
        dispositionId:     tyreModel.dispositionId,
        casingConditionId: tyreModel.casingConditionId,
        wearConditionId:   tyreModel.wearConditionId,
        percentageWorn:    tyreModel.percentageWorn,
        originalTread:     tyreModel.originalTread,
        sizeName:          tyreModel.sizeName,
        typeName:          tyreModel.typeName,
        manufacturerName:  tyreModel.manufacturerName,
        // Baaki fields jo zaruri ho sakte hain
        removeAt:          tyreModel.removeAt,
        brandNo:           tyreModel.brandNo,
      );

      tires.add(installedTire);
      tires.refresh(); // UI ko force update karne ke liye
    } catch (e) {
      print("⚠️ addInstalledTyreLocally error: $e");
    }
  }
  String _getTireAction(InstalledTire tire) {
    if (tire.tireId == null || tire.tireId == 0) return "Install";
    return "Inspect";
  }

  // =========================================================
  // IMAGE PICK
  // =========================================================
  Future<void> pickImageMobile(ImageSource source) async {
    try {
      if (!Platform.isAndroid && !Platform.isIOS) return;
      final XFile? image = await _picker.pickImage(source: source, imageQuality: 80);
      if (image != null) {
        uploadedImages.add(File(image.path));
        await _saveImagePaths();
        print("📸 Image added. Total: ${uploadedImages.length}");
      }
    } catch (e) {
      debugPrint('Mobile pick error: $e');
    }
  }

  // =========================================================
  // REMOVE LOCAL IMAGE
  // =========================================================
  Future<void> removeUploadedImage(int index) async {
    if (index >= 0 && index < uploadedImages.length) {
      uploadedImages.removeAt(index);
      await _saveImagePaths();
    }
  }

  // =========================================================
  // SUBMIT
  // =========================================================
  Future<void> submit() async {
    try {
      isSubmitting.value = true;

      final parentAccountId   = await SecureStorage.getParentAccountId();
      final parentAccountName = await SecureStorage.getParentAccountName();
      final locationId        = await SecureStorage.getLocationId();

      if (model == null) {
        Get.snackbar("Error", "Vehicle data not loaded");
        isSubmitting.value = false;
        return;
      }

      if (tires.isEmpty) {
        Get.snackbar("Error", "No tires found for this vehicle");
        isSubmitting.value = false;
        return;
      }

      String imagesLocation = '';
      List<String> base64Images = [];

      if (uploadedImages.isNotEmpty) {
        isUploadingImages.value = true;

        imagesLocation = await service.uploadInspectionImages(
          images: uploadedImages,
          vehicleId: vehicleId.value,
        );
        print("📸 Images uploaded to server. Location: $imagesLocation");

        for (final file in uploadedImages) {
          try {
            final bytes = await file.readAsBytes();
            base64Images.add(base64Encode(bytes));
          } catch (e) {
            print("⚠️ Image encode error: $e");
          }
        }

        isUploadingImages.value = false;
      }

      final double submittedHours = showHours
          ? (double.tryParse(hoursCtrl.text) ?? 0.0)
          : (model?.lastRecordedHours ?? 0.0);

      final double submittedKm = showKm
          ? (double.tryParse(kmCtrl.text) ?? 0.0)
          : (model?.lastRecordedMiles ?? 0.0);

      bool allSuccess = true;
      List<String> failedTires = [];

      for (var tire in tires) {
        final String action = _getTireAction(tire);
        final vehicleData = {
          "action":            action,
          "inspectionDate":    DateTime.now().toIso8601String(),
          "locationId":        int.tryParse(locationId ?? "0") ?? 0,
          "parentAccountId":   int.tryParse(parentAccountId ?? "0") ?? 0,
          "vehicleId":         model!.vehicleId ?? 0,
          "inspectionId":      0,
          "tireId":            tire.tireId ?? 0,
          "currentHours":      submittedHours,
          "currentMiles":      submittedKm,
          "imagesLocation":    imagesLocation,
          "imgsrc":            base64Images,
          "tireSerialNo":      tire.tireSerialNo ?? "",
          "brandNumber":       tire.brandNo ?? "",
          "originalTread":     tire.originalTread ?? 0.0,
          "removeAt":          tire.removeAt ?? 0.0,
          "outsideTread":      tire.outsideTread ?? 0.0,
          "middleTread":       tire.middleTread ?? 0.0,
          "insideTread":       tire.insideTread ?? 0.0,
          "currentTreadDepth": tire.currentTreadDepth ?? 0.0,
          "currentPressure":   tire.currentPressure ?? 0.0,
          "pressureUnitId":    0,
          "casingConditionId": tire.casingConditionId ?? 0,
          "wearConditionId":   tire.wearConditionId ?? 0,
          "comments":          commentsCtrl.text.trim(),
          "removalReasonId":   tire.removalReasonId ?? 0,
          "dispositionId":     tire.dispositionId ?? 0,
          "rimDispositionId":  tire.dispositionId ?? 0,
          "wheelPosition":     tire.wheelPosition ?? "",
          "mountedRimId":      tire.mountedRimId ?? 0,
          "createdBy":         parentAccountName ?? "",
          "pressureType":      tire.pressureType ?? "",
          "hoursAdjustToTire": 0.0,
          "milesAdjustToTire": 0.0,
          "isMobInstall":      false,
        };

        final result = await service.submitInspection(vehicleData: vehicleData);
        if (!result) {
          allSuccess = false;
          failedTires.add(tire.tireSerialNo ?? "Unknown");
        }
      }

      if (allSuccess) {
        Get.toNamed(AppPages.HOME);
        AppSnackbar.success(
          'Vehicle with ID: vehicle ${vehicleNumberCtrl.text} Inspected successfully', // Ya vc.vehicleId.value
          title: 'Vehicle Inspection Successful.',
        );

      } else {
        Get.snackbar(
          "Partial Failure", "Failed tires: ${failedTires.join(', ')}",
          backgroundColor: Colors.orange,
          colorText:       Colors.white,
          snackPosition:   SnackPosition.TOP,
        );
      }
    } catch (e) {
      Get.snackbar("Error", "Something went wrong: $e");
    } finally {
      isSubmitting.value = false;
      isUploadingImages.value = false;
    }
  }

  Future<bool> submitRotationOnly() async {
    try {
      final parentAccountId = await SecureStorage.getParentAccountId();
      final locationId      = await SecureStorage.getLocationId();

      if (model == null) { print("⚠️ submitRotationOnly: model is null"); return false; }
      if (tires.isEmpty) { print("⚠️ submitRotationOnly: no tires");     return false; }

      final now      = DateTime.now().toIso8601String();
      final locId    = int.tryParse(locationId ?? "0") ?? 0;
      final parentId = int.tryParse(parentAccountId ?? "0") ?? 0;
      final vId      = model!.vehicleId ?? 0;

      final double currentHours = showHours
          ? (double.tryParse(hoursCtrl.text) ?? 0.0)
          : (model?.lastRecordedHours ?? 0.0);

      final double currentKm = showKm
          ? (double.tryParse(kmCtrl.text) ?? 0.0)
          : (model?.lastRecordedMiles ?? 0.0);

      final List<Map<String, dynamic>> removeList = tires.map((tire) => {
        "action":            "Remove",
        "inspectionDate":    now,
        "locationId":        locId,
        "parentAccountId":   parentId,
        "vehicleId":         vId,
        "inspectionId":      0,
        "tireId":            tire.tireId ?? 0,
        "currentHours":      currentHours,
        "currentMiles":      currentKm,
        "tireSerialNo":      tire.tireSerialNo ?? "",
        "brandNumber":       tire.brandNo ?? "",
        "originalTread":     tire.originalTread ?? 0.0,
        "removeAt":          tire.removeAt ?? 0.0,
        "outsideTread":      tire.outsideTread ?? 0.0,
        "middleTread":       tire.middleTread ?? 0.0,
        "insideTread":       tire.insideTread ?? 0.0,
        "currentTreadDepth": tire.currentTreadDepth ?? 0.0,
        "currentPressure":   tire.currentPressure ?? 0.0,
        "pressureUnitId":    1,
        "casingConditionId": tire.casingConditionId ?? 0,
        "wearConditionId":   tire.wearConditionId ?? 0,
        "comments":          "Rotation",
        "removalReasonId":   tire.removalReasonId ?? 0,
        "dispositionId":     tire.dispositionId ?? 7,
        "rimDispositionId":  tire.dispositionId ?? 7,
        "wheelPosition":     tire.wheelPosition ?? "",
        "mountedRimId":      tire.mountedRimId ?? 0,
        "pressureType":      "",
        "hoursAdjustToTire": 0.0,
        "milesAdjustToTire": 0.0,
        "isMobInstall":      true,
      }).toList();

      final removeOk = await service.removeTiresForRotation(tiresData: removeList);
      if (!removeOk) { print("❌ RemoveTire step failed"); return false; }

      bool allInstalled = true;
      for (var tire in tires) {
        final installData = {
          "action":            "Install",
          "inspectionDate":    DateTime.now().toIso8601String(),
          "locationId":        locId,
          "parentAccountId":   parentId,
          "vehicleId":         vId,
          "inspectionId":      0,
          "tireId":            tire.tireId ?? 0,
          "currentHours":      currentHours,
          "currentMiles":      currentKm,
          "tireSerialNo":      tire.tireSerialNo ?? "",
          "brandNumber":       tire.brandNo ?? "",
          "originalTread":     tire.originalTread ?? 0.0,
          "removeAt":          tire.removeAt ?? 0.0,
          "outsideTread":      tire.outsideTread ?? 0.0,
          "middleTread":       tire.middleTread ?? 0.0,
          "insideTread":       tire.insideTread ?? 0.0,
          "currentTreadDepth": tire.currentTreadDepth ?? 0.0,
          "currentPressure":   tire.currentPressure ?? 0.0,
          "pressureUnitId":    1,
          "casingConditionId": tire.casingConditionId ?? 0,
          "wearConditionId":   tire.wearConditionId ?? 0,
          "comments":          "Rotation",
          "removalReasonId":   0,
          "dispositionId":     tire.dispositionId ?? 7,
          "rimDispositionId":  tire.dispositionId ?? 7,
          "wheelPosition":     tire.wheelPosition ?? "",
          "mountedRimId":      tire.mountedRimId ?? 0,
          "pressureType":      "",
          "hoursAdjustToTire": 0.0,
          "milesAdjustToTire": 0.0,
          "isMobInstall":      true,
        };

        final installed = await service.installTireAtPosition(tireData: installData);
        if (!installed) {
          allInstalled = false;
          print("❌ InstallTire failed: ${tire.tireSerialNo}");
        }
      }

      return allInstalled;
    } catch (e) {
      print("⚠️ submitRotationOnly error: $e");
      return false;
    }
  }

  // =========================================================
  // goToUpdateHours — REAL difference vehicle se tire pe add karo
  // =========================================================
  Future<void> goToUpdateHours() async {
    // _serverHours/_serverKm = woh value jo server se aayi thi (fetchInspectionData mein set hoti hai).
    // Yeh KABHI display ya delta se affect nahi hoti — isliye yahi use karo
    // difference nikalne ke liye, hoursCtrl.text se NAHI.
    //
    // Example:
    //   Vehicle server hours = 500  (_serverHours = 500)
    //   User ne update kiya  = 1000 (newHours = 1000)
    //   Difference           = 500  → har tire ke currentHours mein 500 add hoga
    final double baseHours = _serverHours; // e.g. 500
    final double baseKm    = _serverKm;    // e.g. 0 ya jo bhi tha

    final result = await Get.to(
          () => UpdateHoursView(),
      arguments: int.parse(vehicleId.value),
    );

    if (result != null) {
      double? newHours;
      double? newKm;

      if (result is Map) {
        final rawHours = result['hours'] ?? result['currentHours'];
        final rawKm    = result['km']    ?? result['currentMiles'];
        newHours = (rawHours as num?)?.toDouble();
        newKm    = (rawKm    as num?)?.toDouble();
      } else if (result is double) {
        newHours = result;
      } else if (result is int) {
        newHours = result.toDouble();
      } else if (result is String) {
        newHours = double.tryParse(result);
      }

      // ─── Display fields update karo ──────────────────────────────────────
      if (newHours != null) {
        hours.value    = newHours.toInt().toString();
        hoursCtrl.text = newHours.toInt().toString();
        model?.lastRecordedHours = newHours;
      }
      if (newKm != null) {
        km.value    = newKm.toInt().toString();
        kmCtrl.text = newKm.toInt().toString();
        model?.lastRecordedMiles = newKm;
      }

      // ─── REAL difference = newValue − server ki purani value ─────────────
      // newHours=1000, baseHours=500  → diff=500 ✅
      // newHours=500,  baseHours=500  → diff=0   (kuch nahi badla)
      // newHours=300,  baseHours=500  → diff=0   (kam kiya, ignore)
      final double hoursDiff = (newHours != null && newHours > baseHours)
          ? (newHours - baseHours)
          : 0.0;
      final double kmDiff    = (newKm != null && newKm > baseKm)
          ? (newKm - baseKm)
          : 0.0;

      print("📊 Vehicle hours: base=$baseHours → new=$newHours → diff=$hoursDiff");
      print("📊 Vehicle KM:    base=$baseKm    → new=$newKm    → diff=$kmDiff");

      if (hoursDiff > 0 || kmDiff > 0) {
        await _applyDeltaToTires(hoursDiff: hoursDiff, kmDiff: kmDiff);

        // ─── Server base update karo — taaki NEXT update bhi sahi diff le ──
        // Agar user dobara update kare (1000 → 1500), toh base 1000 hona chahiye
        if (newHours != null) _serverHours = newHours;
        if (newKm    != null) _serverKm    = newKm;
      }

      print("🔄 Updated Hours: ${hours.value}  KM: ${km.value}");
    }
  }

  // =========================================================
  // FIX 2 (core): Apply real delta to tires & persist forever
  // =========================================================
  Future<void> _applyDeltaToTires({
    required double hoursDiff,
    required double kmDiff,
  }) async {
    // Load existing cumulative deltas from SharedPreferences
    final hoursDeltaMap = await _loadTireHoursDeltaMap();
    final kmDeltaMap    = await _loadTireKmDeltaMap();

    final updatedTires = tires.map((tire) {
      final key = _tireKey(tire);

      // Accumulate delta (adds on top of whatever was already stored)
      final prevHoursDelta = hoursDeltaMap[key] ?? 0.0;
      final prevKmDelta    = kmDeltaMap[key]    ?? 0.0;

      final newHoursDelta = prevHoursDelta + hoursDiff;
      final newKmDelta    = prevKmDelta    + kmDiff;

      // Save updated cumulative deltas
      hoursDeltaMap[key] = newHoursDelta;
      kmDeltaMap[key]    = newKmDelta;

      return InstalledTire(
        tireId:            tire.tireId,
        tireSerialNo:      tire.tireSerialNo,
        wheelPosition:     tire.wheelPosition,
        currentTreadDepth: tire.currentTreadDepth,
        currentPressure:   tire.currentPressure,
        // Add ONLY the new delta increment on top of current displayed value
        currentHours:      (tire.currentHours ?? 0.0) + hoursDiff,
        currentMiles:      (tire.currentMiles ?? 0.0) + kmDiff,
        outsideTread:      tire.outsideTread,
        middleTread:       tire.middleTread,
        insideTread:       tire.insideTread,
        originalTread:     tire.originalTread,
        removeAt:          tire.removeAt,
        dispositionId:     tire.dispositionId,
        casingConditionId: tire.casingConditionId,
        wearConditionId:   tire.wearConditionId,
        percentageWorn:    tire.percentageWorn,
        sizeName:          tire.sizeName,
        typeName:          tire.typeName,
        manufacturerName:  tire.manufacturerName,
        brandNo:           tire.brandNo,
        mountedRimId:      tire.mountedRimId,
        pressureType:      tire.pressureType,
        vehicleId:         tire.vehicleId,
        removalReasonId:   tire.removalReasonId,
        comments:          tire.comments,
        inspectionDate:    tire.inspectionDate,
        mileageType:       tire.mileageType,
        imagesLocation:    tire.imagesLocation,
        locationId:        tire.locationId,
        parentAccountId:   tire.parentAccountId,
        registeredDate:    tire.registeredDate,
        manufacturerId:    tire.manufacturerId,
        typeId:            tire.typeId,
        sizeId:            tire.sizeId,
        wearNonSkid:       tire.wearNonSkid,
        createdBy:         tire.createdBy,
      );
    }).toList();

    tires.assignAll(updatedTires);

    // Persist both delta maps so they survive restarts/back navigation
    await _saveTireHoursDeltaMap(hoursDeltaMap);
    await _saveTireKmDeltaMap(kmDeltaMap);

    print(
      "✅ Tire deltas applied & saved — "
          "Hours+$hoursDiff | KM+$kmDiff | "
          "Tires updated: ${updatedTires.length}",
    );
  }

  // =========================================================
  // FIX 1: Call this from VehicleInspeView when returning from InspectTyreView
  // Refreshes tire data from server but re-applies all persisted deltas.
  // =========================================================
  Future<void> refreshAfterTireInspection() async {
    await fetchInspectionData(); // already re-applies persisted deltas inside
  }

  void closeWarning() => showHourWarning.value = false;

  @override
  void onClose() {
    commentsCtrl.dispose();
    vehicleNumberCtrl.dispose();
    vehicleIdCtrl.dispose();
    hoursCtrl.dispose();
    kmCtrl.dispose();
    super.onClose();
  }
}