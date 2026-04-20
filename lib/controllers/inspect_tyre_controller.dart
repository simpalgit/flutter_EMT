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

class InspectTyreController extends GetxController {
  final InspectTyreService service = InspectTyreService();
  final MasterDataService _masterService = MasterDataService();

  final RxList<InstalledTire> tires = <InstalledTire>[].obs;
  final picker = ImagePicker();

  late InstalledTire tire;

  /// Dropdown Data
  final wearConditionsId = TextEditingController();
  final wearConditionsList = <String>[].obs;
  final wearConditionsIdList = <int>[].obs;
  final selectedWearConditionsId = 0.obs;

  final casingConditionsId = TextEditingController();
  final casingConditionList = <String>[].obs;
  final casingConditionIdList = <int>[].obs;
  final selectedCasingConditionId = 0.obs;

  Rx<InspectTyreModel> model = InspectTyreModel().obs;
  Rx<TyreModel?> tyre = Rx<TyreModel?>(null);
  final RxString lastInspectionDateStr = 'N/A'.obs;

  // =========================================================
  // INIT
  // =========================================================
  @override
  void onInit() async {
    super.onInit();

    tire = Get.arguments as InstalledTire;
    await loadMasterData();
    await loadTireData();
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
    if (tire.inspectionDate != null && tire.inspectionDate!.isNotEmpty) {
      try {
        DateTime parsedDate = DateTime.parse(tire.inspectionDate!);
        lastInspectionDateStr.value = DateFormat('dd/MM/yyyy').format(parsedDate);
      } catch (e) {
        lastInspectionDateStr.value = tire.inspectionDate!;
        print("❌ Date parse error: $e");
      }
    } else {
      lastInspectionDateStr.value = "No Previous Record";
    }

    if (tire.tireId != null && tire.tireId! > 0) {
      try {
        final data = await service.getTireById(tire.tireId!);
        model.value = InspectTyreModel.fromJson(data);
        selectedCasingConditionId.value = model.value.casingConditionId ?? 0;
        selectedWearConditionsId.value  = model.value.wearConditionId   ?? 0;
      } catch (e) {
        print("❌ API data load failed (using local fallback): $e");
      }
    }

    model.update((m) {
      m!.outsideTread  = (m.outsideTread == 0.0 && tire.outsideTread != null)
          ? tire.outsideTread! : m.outsideTread;
      m.insideTread    = (m.insideTread == 0.0 && tire.insideTread != null)
          ? tire.insideTread! : m.insideTread;
      m.airPressure    = (m.airPressure == null || m.airPressure == 0)
          ? (tire.currentPressure ?? 0.0) : m.airPressure;
      m.vehicleId      = m.vehicleId   ?? tire.vehicleId;
      m.wheelPosition  = (m.wheelPosition == null || m.wheelPosition!.isEmpty)
          ? (tire.wheelPosition?.isNotEmpty == true ? tire.wheelPosition : 'N/A')
          : m.wheelPosition;
      m.tireSerialNo   = m.tireSerialNo  ?? tire.tireSerialNo;
      m.currentHours   = m.currentHours  ?? tire.currentHours;
      m.currentMiles   = m.currentMiles  ?? tire.currentMiles;
      m.originalTread  = m.originalTread ?? tire.originalTread;
      m.removeAt       = m.removeAt      ?? tire.removeAt;
      m.comments       = m.comments.isNotEmpty ? m.comments : (tire.comments ?? '');

      m.averageTread = ((m.outsideTread + m.insideTread) / 2).toStringAsFixed(2);

      if (tire.inspectionDate != null && tire.inspectionDate!.isNotEmpty) {
        try {
          m.inspectionDate = DateTime.parse(tire.inspectionDate!);
        } catch (_) {}
      }
    });
  }
  // =========================================================
  // COUNTERS
  // =========================================================
  void incAir() => model.update((m) {
    m!.airPressure = (m.airPressure ?? 0) + 1;
  });

  void decAir() => model.update((m) {
    if ((m!.airPressure ?? 0) > 0) {
      m.airPressure = m.airPressure! - 1;
    }
  });

  void incOutside() => model.update((m) {
    m!.outsideTread++;
    _calcAverage(m);
  });

  void decOutside() => model.update((m) {
    if (m!.outsideTread > 0) m.outsideTread--;
    _calcAverage(m);
  });

  void incInside() => model.update((m) {
    m!.insideTread++;
    _calcAverage(m);
  });

  void decInside() => model.update((m) {
    if (m!.insideTread > 0) m.insideTread--;
    _calcAverage(m);
  });

  void _calcAverage(InspectTyreModel m) {
    m.averageTread = ((m.outsideTread + m.insideTread) / 2).toStringAsFixed(2);
  }

  // =========================================================
  // IMAGE PICK
  // =========================================================
  Future<void> pickImage(ImageSource source) async {
    final img = await picker.pickImage(source: source);
    if (img != null) {
      model.update((m) => m!.images.add(img.path));
    }
  }

  // =========================================================
  // REMOVE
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
      final locationIdStr = await SecureStorage.getLocationId();

      final parentAccountId = int.tryParse(parentAccountIdStr ?? '') ?? 0;
      final locationId = int.tryParse(locationIdStr ?? '') ?? 0;

      // ✅ Wear & Casing condition validation HATA DIYA — optional hai

      // ✅ vehicleId — tire se lo, fallback model se
      final int? resolvedVehicleId =
      (tire.vehicleId != null && tire.vehicleId! > 0)
          ? tire.vehicleId
          : (model.value.vehicleId != null && model.value.vehicleId! > 0
          ? model.value.vehicleId
          : null);

      // ✅ tireId — tire se lo, fallback model se
      final int? resolvedTireId =
      (tire.tireId != null && tire.tireId! > 0)
          ? tire.tireId
          : (model.value.tireId != null && model.value.tireId! > 0
          ? model.value.tireId
          : null);

      if (resolvedTireId == null || resolvedTireId <= 0) {
        Get.snackbar(
          "Error",
          "Tire ID missing. Cannot submit inspection.",
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
        return;
      }

      print('🔍 Submit: vehicleId=$resolvedVehicleId | tireId=$resolvedTireId');

      final outside = model.value.outsideTread ?? 0;
      final inside  = model.value.insideTread  ?? 0;

      final payload = {
        "action": "Inspect",
        "inspectionDate": DateTime.now().toIso8601String(),

        "locationId":      locationId,
        "parentAccountId": parentAccountId,
        "vehicleId":       resolvedVehicleId,
        "inspectionId":    0,

        "tireId":          resolvedTireId,

        "currentHours": (tire.currentHours ?? 0).toDouble(),
        "currentMiles": (tire.currentMiles ?? 0).toDouble(),

        "imagesLocation": "",

        "tireSerialNo": tire.tireSerialNo ?? "",
        "brandNumber":  tire.brandNo      ?? "",

        "originalTread": (tire.originalTread ?? 0).toDouble(),
        "removeAt":      (tire.removeAt      ?? 0).toDouble(),

        "outsideTread": outside.toDouble(),
        "middleTread":  0.0,
        "insideTread":  inside.toDouble(),

        "currentTreadDepth": ((outside + inside) / 2).toDouble(),

        "currentPressure": (model.value.airPressure ?? 0).toDouble(),

        "pressureUnitId": 1,

        // ✅ Select nahi kiya toh 0 jayega — backend handle karega
        "casingConditionId": selectedCasingConditionId.value,
        "wearConditionId":   selectedWearConditionsId.value,

        "comments": model.value.comments ?? "",

        "removalReasonId":   0,
        "dispositionId":     0,
        "rimDispositionId":  0,

        "wheelPosition": tire.wheelPosition ?? "",
        "mountedRimId":  tire.mountedRimId  ?? 0,

        "createdBy":   "mobile",
        "pressureType": "Hot",

        "hoursAdjustToTire": 0.0,
        "milesAdjustToTire": 0.0,

        "isMobInstall": false,
      };

      print("📤 PAYLOAD => $payload");

      await service.submitInspection(payload);

      try {
        if (Get.isRegistered<AllVehicleController>()) {
          print("🔄 Refreshing vehicle list after inspection submit...");
          await Get.find<AllVehicleController>().refreshVehicles();
          print("✅ Vehicle list refreshed successfully");
        }
      } catch (refreshError) {
        print("⚠️ Vehicle list refresh failed (non-critical): $refreshError");
      }

      Get.back();
      Get.snackbar(
        "Success",
        "Inspection Submitted!",
        backgroundColor: Colors.green,
        colorText: Colors.white,
      );
    } catch (e) {
      Get.snackbar("Error", e.toString());
    }
  }}