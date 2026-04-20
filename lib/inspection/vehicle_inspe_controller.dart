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

class VehicleInspeController extends GetxController {
  final VehicleInspeService service = VehicleInspeService();

  RxList<InstalledTire> tires = <InstalledTire>[].obs;
  VehicleInspectionModel? model;

  final TextEditingController commentsCtrl      = TextEditingController();
  final TextEditingController vehicleNumberCtrl = TextEditingController();
  final TextEditingController vehicleIdCtrl     = TextEditingController();
  final TextEditingController hoursCtrl         = TextEditingController();
  final TextEditingController kmCtrl            = TextEditingController();

  RxString vehicleId     = ''.obs;
  RxString hours         = ''.obs;
  RxString km            = ''.obs;
  RxString mileageType   = 'Both'.obs;
  RxBool isSubmitting    = false.obs;
  RxBool showHourWarning = true.obs;
  RxBool isUploadingImages = false.obs;

  // ✅ Server se fetch ki gayi image URLs
  RxList<String> serverImages = <String>[].obs;

  Rxn<VehicleInspectionResponse> inspectionResponse = Rxn<VehicleInspectionResponse>();

  // ✅ uploadedImages — yeh kabhi auto-clear nahi hoga
  RxList<File> uploadedImages = <File>[].obs;
  final ImagePicker _picker   = ImagePicker();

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
  }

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

      tires.assignAll(model?.installedTires ?? []);
      vehicleNumberCtrl.text = model!.vehicleNumber.toString();
      mileageType.value = model?.vehicleMileageType ?? 'Both';

      // ✅ FIX .0 — toInt() se decimal nahi aayega
      final rawHours = model?.lastRecordedHours;
      hours.value    = rawHours != null ? rawHours.toInt().toString() : "";
      hoursCtrl.text = hours.value;

      final rawKm = model?.lastRecordedMiles;
      km.value    = rawKm != null ? rawKm.toInt().toString() : "";
      kmCtrl.text = km.value;

      commentsCtrl.text = model?.comments ?? "";

      // ✅ uploadedImages yahan CLEAR NAHI HOGA — preserve rehta hai
      // Sirf server images fetch karo
      _fetchServerImages();

      print("🔄 Hours: ${hours.value}  KM: ${km.value}");
      print("🔄 MileageType: ${mileageType.value}");
    } else {
      print("❌ Failed to load inspection data");
    }
  }

  /// Server pe already uploaded images fetch karo aur dikhao
  Future<void> _fetchServerImages() async {
    final urls = await service.fetchInspectionImages(vehicleId.value);
    serverImages.assignAll(urls);
    print("🖼️ Server images fetched: ${urls.length}");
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

      // ✅ Step 1: Pehle images server pe upload karo
      String imagesLocation = '';
      List<String> base64Images = [];

      if (uploadedImages.isNotEmpty) {
        isUploadingImages.value = true;

        // Server upload
        imagesLocation = await service.uploadInspectionImages(
          images: uploadedImages,
          vehicleId: vehicleId.value,
        );
        print("📸 Images uploaded to server. Location: $imagesLocation");

        // Base64 bhi bhejo backup ke liye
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

      // ✅ Step 2: Har tire ke liye inspection submit karo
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
          "imagesLocation":    imagesLocation,   // ✅ server URL
          "imgsrc":            base64Images,     // ✅ base64 backup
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
        // ✅ Submit ke baad images clear karo — successfully upload ho gayi
        uploadedImages.clear();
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
        // ✅ FIX .0
        hours.value    = parsedHours.toInt().toString();
        hoursCtrl.text = parsedHours.toInt().toString();
        model?.lastRecordedHours = parsedHours;
      }

      if (parsedKm != null) {
        // ✅ FIX .0
        km.value    = parsedKm.toInt().toString();
        kmCtrl.text = parsedKm.toInt().toString();
        model?.lastRecordedMiles = parsedKm;
      }

      print("🔄 Updated Hours: ${hours.value}  KM: ${km.value}");
    }
  }

  void closeWarning() => showHourWarning.value = false;

  Future<void> pickImageMobile(ImageSource source) async {
    try {
      if (!Platform.isAndroid && !Platform.isIOS) return;
      final XFile? image = await _picker.pickImage(source: source, imageQuality: 80);
      if (image != null) {
        // ✅ List mein add karo — yeh tab tak rahega jab tak user delete na kare ya submit na ho
        uploadedImages.add(File(image.path));
        print("📸 Image added. Total: ${uploadedImages.length}");
      }
    } catch (e) {
      debugPrint('Mobile pick error: $e');
    }
  }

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