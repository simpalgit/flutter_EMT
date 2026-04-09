import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:emtrack/inspection/vehicle_inspe_controller.dart';
import 'package:emtrack/models/masterDataMobileModel/Tire_remove_reason_model.dart';
import 'package:emtrack/models/masterDataMobileModel/tire_desposition_model.dart';
import 'package:emtrack/models/remove_tyre_model.dart';
import 'package:emtrack/services/remove_tyre_service.dart';
import 'package:emtrack/utils/local_db.dart';
import 'package:emtrack/utils/local_storage_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class RemoveTyreController extends GetxController {
  final service = RemoveTyreService();

  Rx<RemoveTyreModel> model = RemoveTyreModel(
    action: "Remove",
    inspectionDate: DateTime.now().toIso8601String(),
    locationId: 0,
    parentAccountId: 0,
    vehicleId: 0,
    inspectionId: 0,
    tireId: 0,
    currentHours: 0.0,
    currentMiles: 0.0,
    tireSerialNo: "",
    outsideTread: 0.0,
    middleTread: 0.0,
    insideTread: 0.0,
    currentTreadDepth: 0.0,
    currentPressure: 0.0,
    pressureUnitId: 1,
    casingConditionId: 1,
    wearConditionId: 1,
    comments: "",
    removalReasonId: 0,
    dispositionId: 0,
    rimDispositionId: 0,
    wheelPosition: "",
    mountedRimId: 0,
    createdBy: "mobile",
    pressureType: "PSI",
    hoursAdjustToTire: 0.0,
    milesAdjustToTire: 0.0,
    isMobInstall: false,
  ).obs;

  RxList<TireRemovalReason> reasons         = <TireRemovalReason>[].obs;
  RxList<TireRemovalReason> filteredReasons = <TireRemovalReason>[].obs;
  RxList<TireDisposition>   dispositions    = <TireDisposition>[].obs;

  RxBool showReasonDropdown = false.obs;

  final TextEditingController reasonController = TextEditingController();

  @override
  void onInit() {
    super.onInit();
    _loadMasterData();

    final args = Get.arguments ?? {};
    model.update((m) {
      m!.vehicleId        = args["vehicleId"]        ?? 0;
      m.tireId            = args["tireId"]            ?? 0;
      m.wheelPosition     = args["wheelPosition"]     ?? "";
      m.tireSerialNo      = args["tireSerialNo"]      ?? "";
      m.currentHours      = args["currentHours"]      ?? 0.0;
      m.currentMiles      = args["currentMiles"]      ?? 0.0;
      m.outsideTread      = args["outsideTread"]      ?? 0.0;
      m.insideTread       = args["insideTread"]       ?? 0.0;
      m.currentTreadDepth = args["currentTreadDepth"] ?? 0.0;
      m.currentPressure   = args["currentPressure"]   ?? 0.0;
    });
  }

  // ════════════════════════════════════════════════════════════════════════════
  // 📦 MASTER DATA — SharedPrefs se load, fallback to API
  // ════════════════════════════════════════════════════════════════════════════

  Future<void> _loadMasterData() async {
    try {
      // Pehle local se lo
      final localMaster = await LocalStorageService.getMasterData();
      if (localMaster != null) {
        _parseMasterData(localMaster);
        print("📦 Remove tyre master data from local");
      }

      // Background mein fresh data bhi lo
      final conn = await Connectivity().checkConnectivity();
      if (conn == ConnectivityResult.none) return;

      final master = await service.getMasterData();
      if (master != null) {
        reasons.assignAll(master.tireRemovalReasons);
        filteredReasons.assignAll(master.tireRemovalReasons);
        dispositions.assignAll(master.tireDispositions);
        print("✅ Master data from API: reasons=${reasons.length}");
      }
    } catch (e) {
      print("❌ _loadMasterData error: $e");
      if (reasons.isEmpty) {
        Get.snackbar("Error", "Failed to load master data");
      }
    }
  }

  void _parseMasterData(Map<String, dynamic> data) {
    try {
      if (data['tireRemovalReasons'] != null) {
        final list = data['tireRemovalReasons'] as List;
        reasons.assignAll(
          list.map((e) => TireRemovalReason.fromJson(e as Map<String, dynamic>)).toList(),
        );
        filteredReasons.assignAll(reasons);
      }
      if (data['tireDispositions'] != null) {
        final list = data['tireDispositions'] as List;
        dispositions.assignAll(
          list.map((e) => TireDisposition.fromJson(e as Map<String, dynamic>)).toList(),
        );
      }
    } catch (e) {
      print("⚠️ parseMasterData error: $e");
    }
  }

  // ════════════════════════════════════════════════════════════════════════════
  // 🔍 SEARCH + SELECT
  // ════════════════════════════════════════════════════════════════════════════

  void selectReason(TireRemovalReason reason) {
    reasonController.text = reason.reasonName;
    model.update((m) => m!.removalReasonId = reason.reasonId);
    showReasonDropdown.value = false;
  }

  void searchReason(String value) {
    filteredReasons.assignAll(
      reasons.where((r) => r.reasonName.toLowerCase().contains(value.toLowerCase())),
    );
  }

  void selectDisposition(TireDisposition disposition) {
    model.update((m) => m!.dispositionId = disposition.dispositionId);
  }

  // ════════════════════════════════════════════════════════════════════════════
  // ✅ SUBMIT — Offline-first
  // ════════════════════════════════════════════════════════════════════════════

  Future<void> submit() async {
    try {
      final parentAccountIdStr = await SecureStorage.getParentAccountId();
      final locationIdStr      = await SecureStorage.getLocationId();

      model.update((m) {
        m!.parentAccountId = int.tryParse(parentAccountIdStr ?? '') ?? 0;
        m.locationId       = int.tryParse(locationIdStr      ?? '') ?? 0;
        m.action           = "Remove";
        m.inspectionDate   = DateTime.now().toIso8601String();
        m.isMobInstall     = false;
        m.createdBy        = "mobile";
      });

      final payload = model.value.toJson();

      // ── STEP 1: Local DB mein tyre remove karo instantly ─────────────────
      await LocalDatabaseService.updateTireDisposition(
        tireId:          model.value.tireId!,
        dispositionId:   model.value.dispositionId ?? 8, // 8 = inventory/removed
        dispositionName: 'removed',
        wheelPosition:   null,
      );

      // ── STEP 2: VehicleInspeController se bhi hata do instantly ──────────
      try {
        final vehicleCtrl = Get.find<VehicleInspeController>();
        vehicleCtrl.inspectionResponse.update((val) {
          val?.model?.installedTires?.removeWhere(
                (t) => t.tireId == model.value.tireId,
          );
        });
      } catch (_) {}

      // ── STEP 3: Internet check ────────────────────────────────────────────
      final conn = await Connectivity().checkConnectivity();

      if (conn == ConnectivityResult.none) {
        // Offline — queue mein save karo
        await LocalDatabaseService.addPendingOperation(
          opType:   'remove_tyre',
          payload:  payload,
          endpoint: '/api/Inspection/RemoveTire',
        );

        Get.back();
        Get.back();
        Get.snackbar(
          "Saved Offline",
          "Tyre removed locally. Will sync when online.",
          backgroundColor: Colors.orange,
          colorText: Colors.white,
          snackPosition: SnackPosition.BOTTOM,
          duration: const Duration(seconds: 3),
        );
        return;
      }

      // ── STEP 4: Online — API call ─────────────────────────────────────────
      final success = await service.submitRemoveTyre(payload);

      if (success) {
        Get.back();
        Get.back();
        Get.snackbar(
          "Success",
          "Tyre Removed Successfully",
          backgroundColor: Colors.green,
          colorText: Colors.white,
        );
      } else {
        // API fail — queue mein daalo
        await LocalDatabaseService.addPendingOperation(
          opType:   'remove_tyre',
          payload:  payload,
          endpoint: '/api/Inspection/RemoveTire',
        );
        Get.back();
        Get.back();
        Get.snackbar(
          "Saved Offline",
          "Tyre removed locally. Will sync automatically.",
          backgroundColor: Colors.orange,
          colorText: Colors.white,
        );
      }
    } catch (e) {
      print("❌ RemoveTyre submit error: $e");

      // Exception pe bhi queue mein daalo
      try {
        await LocalDatabaseService.addPendingOperation(
          opType:   'remove_tyre',
          payload:  model.value.toJson(),
          endpoint: '/api/Inspection/RemoveTire',
        );
        Get.back();
        Get.back();
        Get.snackbar("Saved Offline", "Will sync when online.",
            backgroundColor: Colors.orange, colorText: Colors.white);
      } catch (_) {
        Get.snackbar("Error", "Failed to remove tyre");
      }
    }
  }

  @override
  void onClose() {
    reasonController.dispose();
    super.onClose();
  }
}