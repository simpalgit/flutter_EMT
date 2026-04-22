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

  RxList<File> uploadedImages = <File>[].obs;
  final ImagePicker _picker   = ImagePicker();

  Rxn<VehicleInspectionResponse> inspectionResponse = Rxn<VehicleInspectionResponse>();

  String get _prefsKey => 'vehicle_images_${vehicleId.value}';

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
  void onInit() {
    super.onInit();
    final argVehicleId = Get.arguments;
    vehicleId.value    = argVehicleId.toString();
    vehicleIdCtrl.text = argVehicleId.toString();
    fetchInspectionData();
    _loadSavedImages(); // ✅ pehle se saved images reload karo
  }

  // =========================================================
  // ✅ SharedPreferences se images reload karo
  // =========================================================
  Future<void> _loadSavedImages() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final List<String> paths = prefs.getStringList(_prefsKey) ?? [];
      // Sirf woh files load karo jo abhi bhi exist karti hain device pe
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

  // =========================================================
  // ✅ Image paths SharedPreferences mein save karo
  // =========================================================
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

  // =========================================================
  // ✅ Submit ke baad saved paths clear karo
  // =========================================================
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
        }
      }

      // Vehicle ke lastRecordedHours/Miles se base lo aur +1 add karo
      // Server tire-level hours update nahi karta, isliye vehicle value reliable hai
      final vehicleHours = model?.lastRecordedHours ?? 0.0;
      final vehicleKm    = model?.lastRecordedMiles  ?? 0.0;

      final rawTires = model?.installedTires ?? [];
      final syncedTires = rawTires.map((tire) {
        return InstalledTire(
          tireId:            tire.tireId,
          tireSerialNo:      tire.tireSerialNo,
          wheelPosition:     tire.wheelPosition,
          currentTreadDepth: tire.currentTreadDepth,
          currentPressure:   tire.currentPressure,

          // Vehicle ka lastRecordedHours + 1 = tire display value
          // (server tire.currentHours unreliable hai)
          currentHours: vehicleHours + 1.0,
          currentMiles: vehicleKm    + 1.0,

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

      tires.assignAll(syncedTires);

      vehicleNumberCtrl.text = model!.vehicleNumber.toString();
      mileageType.value      = model?.vehicleMileageType ?? 'Both';

      final rawHours = model?.lastRecordedHours;
      hours.value    = rawHours != null ? rawHours.toInt().toString() : "";
      hoursCtrl.text = hours.value;

      final rawKm = model?.lastRecordedMiles;
      km.value    = rawKm != null ? rawKm.toInt().toString() : "";
      kmCtrl.text = km.value;

      commentsCtrl.text = model?.comments ?? "";

      print("🔄 Hours: ${hours.value}  KM: ${km.value}");
      print("🔄 MileageType: ${mileageType.value}");
      print("✅ Tires synced with vehicle hours: $vehicleHours | km: $vehicleKm");
    } else {
      print("❌ Failed to load inspection data");
    }
  }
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
      );
      tires.add(installedTire);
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
        await _saveImagePaths(); // ✅ pick ke baad save karo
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
      await _saveImagePaths(); // ✅ delete ke baad bhi update karo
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

      // ✅ KEY FIX: hoursCtrl aur kmCtrl se latest value lo
      final double submittedHours = showHours
          ? (double.tryParse(hoursCtrl.text) ?? model?.lastRecordedHours ?? 0.0)
          : (model?.lastRecordedHours ?? 0.0);

      final double submittedKm = showKm
          ? (double.tryParse(kmCtrl.text) ?? model?.lastRecordedMiles ?? 0.0)
          : (model?.lastRecordedMiles ?? 0.0);

      print("📊 Submitting — Hours: $submittedHours | KM: $submittedKm");

      bool allSuccess = true;
      List<String> failedTires = [];

      for (var tire in tires) {
        final String action = _getTireAction(tire);

        final vehicleData = {
          "action":            action,
          "inspectionDate":    DateTime.now().toIso8601String(),
          "locationId":        int.tryParse(locationId   ?? "0") ?? 0,
          "parentAccountId":   int.tryParse(parentAccountId ?? "0") ?? 0,
          "vehicleId":         model!.vehicleId ?? 0,
          "inspectionId":      0,
          "tireId":            tire.tireId ?? 0,

          // ✅ KEY FIX: tire ka purana hours nahi,
          //    hoursCtrl se latest submitted value bhejo
          "currentHours":      submittedHours,
          "currentMiles":      submittedKm,

          "imagesLocation":    imagesLocation,
          "imgsrc":            base64Images,
          "tireSerialNo":      tire.tireSerialNo  ?? "",
          "brandNumber":       tire.brandNo       ?? "",
          "originalTread":     tire.originalTread ?? 0.0,
          "removeAt":          tire.removeAt      ?? 0.0,
          "outsideTread":      tire.outsideTread  ?? 0.0,
          "middleTread":       tire.middleTread   ?? 0.0,
          "insideTread":       tire.insideTread   ?? 0.0,
          "currentTreadDepth": tire.currentTreadDepth ?? 0.0,
          "currentPressure":   tire.currentPressure   ?? 0.0,
          "pressureUnitId":    0,
          "casingConditionId": tire.casingConditionId ?? 0,
          "wearConditionId":   tire.wearConditionId   ?? 0,
          "comments":          commentsCtrl.text.trim(),
          "removalReasonId":   tire.removalReasonId   ?? 0,
          "dispositionId":     tire.dispositionId     ?? 0,
          "rimDispositionId":  tire.dispositionId     ?? 0,
          "wheelPosition":     tire.wheelPosition     ?? "",
          "mountedRimId":      tire.mountedRimId      ?? 0,
          "createdBy":         parentAccountName      ?? "",
          "pressureType":      tire.pressureType      ?? "",
          "hoursAdjustToTire": 0.0,
          "milesAdjustToTire": 0.0,
          "isMobInstall":      false,
        };

        print("📤 Tire [${tire.tireSerialNo}] payload hours: $submittedHours");

        final result = await service.submitInspection(vehicleData: vehicleData);
        if (!result) {
          allSuccess = false;
          failedTires.add(tire.tireSerialNo ?? "Unknown");
        }
      }

      // ✅ Submit ke baad images clear karo
      await _clearSavedImages();

      if (allSuccess) {
        Get.toNamed(AppPages.HOME);
        Get.snackbar(
          "Success", "Vehicle Inspection Submitted Successfully",
          backgroundColor: Colors.green,
          colorText:       Colors.white,
          snackPosition:   SnackPosition.TOP,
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
      print("❌ submit error: $e");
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

  Future<void> goToUpdateHours() async {
    final result = await Get.to(
          () => UpdateHoursView(),
      arguments: int.parse(vehicleId.value),
    );

    if (result != null) {
      double? parsedHours;
      double? parsedKm;

      if (result is Map) {
        final rawHours = result['hours'] ?? result['currentHours'];
        final rawKm    = result['km']    ?? result['currentMiles'];
        parsedHours = (rawHours as num?)?.toDouble();
        parsedKm    = (rawKm    as num?)?.toDouble();
      } else if (result is double) {
        parsedHours = result;
      } else if (result is int) {
        parsedHours = result.toDouble();
      } else if (result is String) {
        parsedHours = double.tryParse(result);
      }

      if (parsedHours != null) {
        hours.value    = parsedHours.toInt().toString();
        hoursCtrl.text = parsedHours.toInt().toString();
        model?.lastRecordedHours = parsedHours;
      }

      if (parsedKm != null) {
        km.value    = parsedKm.toInt().toString();
        kmCtrl.text = parsedKm.toInt().toString();
        model?.lastRecordedMiles = parsedKm;
      }

      // Tires display: sirf +1 karo — vehicle ka naya value tire pe set mat karo
      _addOneTireHours(
        doHours: parsedHours != null && showHours,
        doKm:    parsedKm    != null && showKm,
      );

      print("🔄 Updated Hours: ${hours.value}  KM: ${km.value}");
    }
  }

  // ─── Har UpdateHours pe tire display mein sirf +1 add karo ─────────
  // Vehicle ka naya value (3000, 5000) tire pe set nahi hoga
  // Sirf: tire.currentHours + 1  (2010 → 2011 → 2012 ...)
  void _addOneTireHours({required bool doHours, required bool doKm}) {
    final updatedTires = tires.map((tire) {
      return InstalledTire(
        tireId:            tire.tireId,
        tireSerialNo:      tire.tireSerialNo,
        wheelPosition:     tire.wheelPosition,
        currentTreadDepth: tire.currentTreadDepth,
        currentPressure:   tire.currentPressure,

        // Sirf +1 — pichla tire value + 1
        currentHours: doHours ? (tire.currentHours ?? 0.0) + 1.0 : tire.currentHours,
        currentMiles: doKm    ? (tire.currentMiles ?? 0.0) + 1.0 : tire.currentMiles,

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
    print("✅ Tire +1 done — doHours=$doHours | doKm=$doKm");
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