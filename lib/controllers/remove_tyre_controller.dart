import 'dart:convert';
import 'package:emtrack/inspection/vehicle_inspe_controller.dart';
import 'package:emtrack/models/masterDataMobileModel/Tire_remove_reason_model.dart';
import 'package:emtrack/models/masterDataMobileModel/tire_desposition_model.dart';
import 'package:emtrack/models/remove_tyre_model.dart';
import 'package:emtrack/models/all_vehicle_account_model.dart';
import 'package:emtrack/models/tyre_model.dart';
import 'package:emtrack/services/inspection_service.dart';
import 'package:emtrack/services/offline_hive_service.dart';
import 'package:emtrack/services/remove_tyre_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../utils/app_snackbar.dart';
import 'all_tyre_controller.dart';
import 'all_vehicles_controller.dart';

class RemoveTyreController extends GetxController {
  final service = RemoveTyreService();
  final _inspectionService = InspectionService();

  RxString vehicleNo = ''.obs;

  Rx<RemoveTyreModel> model = RemoveTyreModel(
    action: 'Remove',
    inspectionDate: DateTime.now().toIso8601String(),
    locationId: 0,
    parentAccountId: 0,
    vehicleId: 0,
    inspectionId: 0,
    tireId: 0,
    currentHours: 0.0,
    currentMiles: 0.0,
    tireSerialNo: '',
    outsideTread: 0.0,
    middleTread: 0.0,
    insideTread: 0.0,
    currentTreadDepth: 0.0,
    currentPressure: 0.0,
    pressureUnitId: 1,
    casingConditionId: 1,
    wearConditionId: 1,
    comments: '',
    removalReasonId: 0,
    dispositionId: 0,
    rimDispositionId: 0,
    wheelPosition: '',
    mountedRimId: 0,
    createdBy: 'mobile',
    pressureType: 'PSI',
    hoursAdjustToTire: 0.0,
    milesAdjustToTire: 0.0,
    isMobInstall: false,
  ).obs;

  RxList<TireRemovalReason> reasons = <TireRemovalReason>[].obs;
  RxList<TireDisposition> dispositions = <TireDisposition>[].obs;

  final Rxn<TireRemovalReason> selectedReason = Rxn<TireRemovalReason>();
  final TextEditingController reasonController = TextEditingController();

  @override
  void onInit() {
    super.onInit();

    // 🔥 FIX: Master data load hone ke baad default set karne ka logic dala hai
    _loadMasterData().then((_) {
      if (model.value.dispositionId == 0 && dispositions.isNotEmpty) {
        // 'Inventory' (8) ko dhundho, nahi toh pehla wala set kar do
        final defaultDisp =
            dispositions.firstWhereOrNull((d) => d.dispositionId == 8) ??
                dispositions.first;
        selectDisposition(defaultDisp);
      }
    });

    final args = Get.arguments ?? {};

    vehicleNo.value =
        args['vehicleNo']?.toString() ??
            args['vehicleNumber']?.toString() ??
            args['vehicleId']?.toString() ??
            '';

    // ✅ FIX: vehicleId args se aaye, ya VehicleInspeController se resolve karo
    // tire.vehicleId API mein null hoti hai (redundant field) —
    // isliye VehicleInspeController ka vehicleId use karo as fallback
    int resolvedVehicleId = args['vehicleId'] ?? 0;
    if (resolvedVehicleId == 0) {
      try {
        if (Get.isRegistered<VehicleInspeController>()) {
          final vic = Get.find<VehicleInspeController>();
          resolvedVehicleId = int.tryParse(vic.vehicleId.value) ?? 0;
          print('🔧 RemoveTyre: vehicleId resolved from VehicleInspeController → $resolvedVehicleId');
        }
      } catch (e) {
        print('⚠️ RemoveTyre: vehicleId resolve error: $e');
      }
    }

    // vehicleNo bhi properly set karo
    if (vehicleNo.value.isEmpty || vehicleNo.value == '0') {
      try {
        if (Get.isRegistered<VehicleInspeController>()) {
          final vic = Get.find<VehicleInspeController>();
          final vNum = vic.vehicleNumberCtrl.text;
          if (vNum.isNotEmpty) vehicleNo.value = vNum;
        }
      } catch (_) {}
    }

    model.update((m) {
      m!.vehicleId = resolvedVehicleId;
      m.tireId = args['tireId'] ?? 0;
      m.wheelPosition = args['wheelPosition'] ?? '';
      m.tireSerialNo = args['tireSerialNo'] ?? '';
      m.brandNumber = args['brandNumber'] ?? '';
      m.currentHours = args['currentHours'] ?? 0.0;
      m.currentMiles = args['currentMiles'] ?? 0.0;
      m.outsideTread = args['outsideTread'] ?? 0.0;
      m.middleTread = args['middleTread'] ?? 0.0;
      m.insideTread = args['insideTread'] ?? 0.0;
      m.currentTreadDepth = args['currentTreadDepth'] ?? 0.0;
      m.currentPressure = args['currentPressure'] ?? 0.0;
      m.originalTread = (args['originalTread'] ?? 0.0).toDouble();
      m.removeAt = (args['removeAt'] ?? 0.0).toDouble();
    });
  }

  void selectReason(TireRemovalReason reason) {
    selectedReason.value = reason;
    reasonController.text = reason.reasonName;
    model.update((m) => m!.removalReasonId = reason.reasonId);
  }

  void selectDisposition(TireDisposition disposition) {
    model.update((m) {
      // ✅ FIX: dispositionId aur dispositionName dono save karo.
      // dispositionId fromJson mein galat parse hoti hai agar server field name alag ho,
      // isliye name bhi store karo — submit mein name se id re-resolve hoga.
      m!.dispositionId = disposition.dispositionId;
      m.dispositionName = disposition.dispositionName;
    });
  }

  Future<void> _loadMasterData() async {
    try {
      final master = await service.getMasterData();
      if (master != null) {
        reasons.assignAll(master.tireRemovalReasons);
        dispositions.assignAll(master.tireDispositions);
      }
    } catch (e) {
      print('❌ _loadMasterData error: $e');
    }
  }

  // =========================================================
  // ✅ DispositionName → correct Id
  // (Guard against TireDisposition.fromJson field-name mismatch)
  // =========================================================
  int _resolveDispositionId(String name) {
    switch (name.toLowerCase().trim()) {
      case 'scrap':
        return 1;  // Web portal: dispositionId = 1
      case 'repair':
        return 2;  // Web portal: dispositionId = 2
      case 'retread':
        return 3;  // Web portal: dispositionId = 3
      case 'on hold':
        return 4;  // Web portal: dispositionId = 4
      case 'installed':
        return 7;  // Web portal: dispositionId = 7
      case 'inventory':
        return 8;  // Web portal: dispositionId = 8
      default:
        return 8;
    }
  }

  // =========================================================
  // SUBMIT — API success → navigate | API fail → Hive save
  // =========================================================
  Future<void> submit() async {
    // ✅ FIX: Disposition check
    if (model.value.dispositionId == 0 && model.value.dispositionName.isEmpty) {
      Get.snackbar(
        'Validation Error',
        'Please select a disposition before submitting.',
        backgroundColor: Colors.orange,
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    // ✅ FIX: Removal Reason check — removalReasonId 0 se submit nahi hona chahiye
    if (model.value.removalReasonId == 0) {
      Get.snackbar(
        'Validation Error',
        'Please select a removal reason before submitting.',
        backgroundColor: Colors.orange,
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    // ✅ tireId zero check — yeh genuinely invalid hai
    if (model.value.tireId == 0) {
      Get.snackbar(
        'Error',
        'Invalid tire data. Please go back and try again.',
        backgroundColor: Colors.red,
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    Get.dialog(
      const Center(child: CircularProgressIndicator(color: Colors.red)),
      barrierDismissible: false,
    );

    try {
      final parentAccountIdStr = await SecureStorage.getParentAccountId();
      final locationIdStr = await SecureStorage.getLocationId();
      final parentAccountName = await SecureStorage.getParentAccountName();
      final locationName = await SecureStorage.getLocationName() ?? '';
      final requestorName = await SecureStorage.getUserProfileName() ?? '';

      // ✅ FIX: model.update() ke bahar direct assignment use karo
      // GetX ka Rx.update() internally exceptions swallow karta hai — isliye
      // koi error nahi dikhta tha aur dialog silently band ho jaata tha.
      final m = model.value;
      m.parentAccountId = int.tryParse(parentAccountIdStr ?? '') ?? 0;
      m.locationId = int.tryParse(locationIdStr ?? '') ?? 0;
      m.action = 'Remove';
      m.inspectionDate = DateTime.now().toIso8601String();
      m.isMobInstall = true;
      m.createdBy = parentAccountName ?? 'mobile';

      // dispositionName se id re-resolve karo
      if (m.dispositionName.isNotEmpty) {
        final resolvedId = _resolveDispositionId(m.dispositionName);
        if (resolvedId != m.dispositionId) {
          print('⚠️ dispositionId corrected: ${m.dispositionId} → $resolvedId (${m.dispositionName})');
          m.dispositionId = resolvedId;
        }
      }
      if (m.dispositionId == 0) {
        m.dispositionId = 8;
        print('⚠️ dispositionId was 0 — defaulting to 8 (Inventory)');
      }

      // ✅ FIX: vehicleId last-resort — agar abhi bhi 0 hai toh VehicleInspeController se lo
      if (m.vehicleId == 0) {
        try {
          if (Get.isRegistered<VehicleInspeController>()) {
            final vic = Get.find<VehicleInspeController>();
            final vId = int.tryParse(vic.vehicleId.value) ?? 0;
            if (vId > 0) {
              m.vehicleId = vId;
              print('🔧 Submit: vehicleId resolved late → $vId');
            }
          }
        } catch (_) {}
      }

      m.rimDispositionId = m.dispositionId;

      if (m.brandNumber.isEmpty) m.brandNumber = 'N/A';
      if (m.outsideTread == 0.0 && m.insideTread > 0) {
        m.outsideTread = m.insideTread;
      }
      if (m.originalTread == 0.0) m.originalTread = m.outsideTread;

      model.refresh(); // UI update trigger karo

      final payload = model.value.toJson();
      print('📦 REMOVE TYRE PAYLOAD => $payload');

      // ─── API call try karo ────────────────────────────────────────────────
      // NAYA:
      bool apiSuccess = false;
      bool savedOffline = false;
      try {
        apiSuccess = await service.submitRemoveTyre(payload);
        print('✅ submitRemoveTyre result: $apiSuccess');
      } catch (e) {
        final msg = e.toString();
        print('⚠️ submitRemoveTyre exception: $msg');
        if (msg.contains('Saved offline') || msg.contains('offline')) {
          savedOffline = true;
        } else {
          if (Get.isDialogOpen ?? false) Get.back();
          Get.snackbar(
            'Error',
            'Remove failed: $e',
            backgroundColor: Colors.red,
            colorText: Colors.white,
          );
          return;
        }
      }

      if (Get.isDialogOpen ?? false) Get.back();

      // ── Offline path ──────────────────────────────────────────────────────
      if (savedOffline) {
        _removeFromVehicleController();
        _removeFromInspectionCache(model.value.vehicleId);

        // ✅ FIX 1: AllVehicleController mein tireCount -1 karo (offline UI)
        _refreshAllVehicleTireCount(model.value.vehicleId);

        // ✅ FIX 2: AllTyreController mein tyre dispositionName update karo (offline UI)
        _refreshAllTyreDisposition(
          tireId: model.value.tireId,
          dispositionId: model.value.dispositionId,
          dispositionName: model.value.dispositionName,
        );

        // ✅ FIX 3: Hive vehicleBox mein tireCount -1 karo
        // Taaki All Vehicles screen dobara kholne pe bhi sahi count dikhe
        await OfflineHiveService.updateVehicleTireCount(
          model.value.vehicleId,
          -1,
        );
        print('🔄 Hive vehicleBox tireCount -1: vehicleId=\${model.value.vehicleId}');

        // ✅ FIX 4: Hive tireBox mein disposition update karo
        // Taaki All Tires screen dobara kholne pe Scrap/Repair/etc tab mein tire dikhe
        await OfflineHiveService.updateTyreDisposition(
          tireId: model.value.tireId,
          dispositionId: model.value.dispositionId,
          dispositionName: model.value.dispositionName,
        );
        print('🔄 Hive tireBox disposition updated: tireId=\${model.value.tireId} → \${model.value.dispositionName}');

        Get.back();
        Get.back();
        AppSnackbar.offlineSuccess(
          'Tire with Serial No: \${model.value.tireSerialNo} removed successfully from Vehicle \${vehicleNo.value}\n\nVehicle with ID: Vehicle \${vehicleNo.value} Inspected successfully\nWill be synced when you are back online.',
          title: 'Tire Removed Successfully',
        );
        return;
      }

      // ── Online success path ───────────────────────────────────────────────
      if (apiSuccess) {
        final serialNo = model.value.tireSerialNo;
        final vehicleId = model.value.vehicleId;
        final vehicleNumber = vehicleNo.value;

        _removeFromVehicleController();
        _removeFromInspectionCache(vehicleId);

        // ✅ FIX: Online remove ke baad bhi AllVehicleController tireCount -1 karo
        _refreshAllVehicleTireCount(vehicleId);

        // ✅ FIX: Online remove ke baad AllTyreController mein disposition update karo
        // (sirf refresh() call karna naafi tha — list mein tyre installed hi rehta tha)
        _refreshAllTyreDisposition(
          tireId: model.value.tireId,
          dispositionId: model.value.dispositionId,
          dispositionName: model.value.dispositionName,
        );

        try {
          if (Get.isRegistered<AllTyreController>()) {
            Get.find<AllTyreController>().refresh();
          }
        } catch (e) {
          print('⚠️ AllTyre refresh error: $e');
        }

        Get.back();
        Get.back();
        AppSnackbar.success(
          'Tire with Serial No: Tire $serialNo removed successfully from Vehicle $vehicleNumber\n\nVehicle with ID: Vehicle $vehicleNumber Inspected successfully',
          title: 'Tire Removed Successfully',
        );
      } else {
        // ── API returned false (non-exception failure) ────────────────────
        final hivePayload = {
          'vehicleId': model.value.vehicleId.toString(),
          'vehicleNumber': vehicleNo.value,
          'accountName': parentAccountName ?? '',
          'locationName': locationName,
          'parentAccountId': model.value.parentAccountId,

          'locationId': model.value.locationId,
          'inspectionDate': DateTime.now().toIso8601String(),
          'approverName': '',
          'requestorName': requestorName,
          'comments': model.value.comments ?? '',
          'status': 'A',
          'action': 'Remove',
          'approverEmail': '',
          'inspectedTyreCount': 1,
          'totalTyreCount': 1,
          'isSynced': false,
        };

        await _inspectionService.saveInspectionOffline(hivePayload);
        _removeFromVehicleController();
        _removeFromInspectionCache(model.value.vehicleId);

        Get.back();
        Get.snackbar(
          'Saved Offline',
          'Remove saved locally. Will sync when internet available.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Colors.orange.shade700,
          colorText: Colors.white,
          duration: const Duration(seconds: 4),
        );
      }
    } catch (e) {
      if (Get.isDialogOpen ?? false) Get.back();
      print('❌ RemoveTyre submit error: $e');
      Get.snackbar(
        'Error',
        'Check connection and try again.',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    }
  }

  // ─── Helper: VehicleInspeController se tire remove karo ──────────────────
  void _removeFromVehicleController() {
    try {
      if (Get.isRegistered<VehicleInspeController>()) {
        final vehicleCtrl = Get.find<VehicleInspeController>();
        vehicleCtrl.tires.removeWhere((t) => t.tireId == model.value.tireId);
        vehicleCtrl.inspectionResponse.update((val) {
          val?.model?.installedTires?.removeWhere(
                (t) => t.tireId == model.value.tireId,
          );
        });
        vehicleCtrl.tires.refresh();
      }
    } catch (e) {
      print('⚠️ Remove local UI update error: $e');
    }
  }

  // ─── Helper: InspectionCache se tire remove karo ─────────────────────────
  Future<void> _removeFromInspectionCache(int vId) async {
    try {
      // ✅ FIX: Offline vehicles ka vehicleId negative hota hai — skip mat karo!
      // Pehle negative tempId se try karo, phir resolvedId se bhi try karo
      final cacheKey = vId.toString();
      String? cached = OfflineHiveService.getInspectionCache(cacheKey);
      if (cached == null) return;

      final jsonData = jsonDecode(cached) as Map<String, dynamic>;
      final innerModel = jsonData['model'] as Map<String, dynamic>?;
      if (innerModel == null) return;

      final installedTires = innerModel['installedTires'] as List<dynamic>?;
      if (installedTires == null) return;

      installedTires.removeWhere(
            (t) =>
        t is Map &&
            t['tireId']?.toString() == model.value.tireId.toString(),
      );
      innerModel['installedTires'] = installedTires;
      jsonData['model'] = innerModel;

      await OfflineHiveService.saveInspectionCache(
        vId.toString(),
        jsonEncode(jsonData),
      );
      print(
        '🔄 InspectionCache: tireId=${model.value.tireId} removed from vehicleId=$vId',
      );
    } catch (e) {
      print('⚠️ InspectionCache remove error: $e');
    }
  }

  // ─── Helper: AllVehicleController mein tireCount update karo (offline) ───
  void _refreshAllVehicleTireCount(int vehicleId) {
    try {
      if (Get.isRegistered<AllVehicleController>()) {
        final allVehicleCtrl = Get.find<AllVehicleController>();
        // vehicleList mein uss vehicle ka tireCount -1 karo
        final idx = allVehicleCtrl.vehicleList.indexWhere(
              (v) => v.vehicleId == vehicleId,
        );
        if (idx != -1) {
          final v = allVehicleCtrl.vehicleList[idx];
          final updatedCount = ((v.tireCount ?? 1) - 1).clamp(0, 9999);
          allVehicleCtrl.vehicleList[idx] = AccountVehicleModel(
            vehicleId: v.vehicleId,
            vehicleNumber: v.vehicleNumber,
            typeName: v.typeName,
            modelName: v.modelName,
            axleConfig: v.axleConfig,
            manufacturerName: v.manufacturerName,
            tireCount: updatedCount,
            locationId: v.locationId,
            assetNumber: v.assetNumber,
            currentHours: v.currentHours,
            currentMiles: v.currentMiles,
            lastRead: v.lastRead,
            isPendingSync: v.isPendingSync,
          );
          // ✅ BUG FIX: updatedVehicle ko capture karo vehicleList.refresh() se PEHLE
          // Warna filteredList[fidx] = vehicleList[idx] galat vehicle la sakta tha
          // agar filter/search applied ho aur indices alag hon.
          final updatedVehicle = allVehicleCtrl.vehicleList[idx];
          allVehicleCtrl.vehicleList.refresh();
          // filteredList bhi update karo — vehicleId se match karke sahi index dhundho
          final fidx = allVehicleCtrl.filteredList.indexWhere(
                (v) => v.vehicleId == vehicleId,
          );
          if (fidx != -1) {
            allVehicleCtrl.filteredList[fidx] = updatedVehicle;
            allVehicleCtrl.filteredList.refresh();
          }
          print(
            '🔄 AllVehicleController tireCount updated: vehicleId=$vehicleId → $updatedCount',
          );
        }
      }
    } catch (e) {
      print('⚠️ AllVehicle tireCount UI update error: $e');
    }
  }

  // ─── Helper: AllTyreController mein tyre dispositionName update karo ─────
  // Taaki offline remove ke baad Scrap/Repair/etc tab mein tyre search pe dikhne lage
  void _refreshAllTyreDisposition({
    required int tireId,
    required int dispositionId,
    required String dispositionName,
  }) {
    try {
      if (!Get.isRegistered<AllTyreController>()) return;
      final allTyreCtrl = Get.find<AllTyreController>();

      final idx = allTyreCtrl.allTyres.indexWhere((t) => t.tireId == tireId);
      if (idx == -1) return;

      final old = allTyreCtrl.allTyres[idx];
      allTyreCtrl.allTyres[idx] = TyreModel(
        tireId: old.tireId,
        tireSerialNo: old.tireSerialNo,
        brandNo: old.brandNo,
        sizeName: old.sizeName,
        sizeId: old.sizeId,
        typeName: old.typeName,
        typeId: old.typeId,
        tireStatusName: dispositionName,
        vehicleId: null, // removed — no longer installed
        vehicleNumber: null,
        wheelPosition: null,
        dispositionId: dispositionId,
        dispositionName: dispositionName,
        dispositionGroupId: old.dispositionGroupId,
        manufacturerName: old.manufacturerName,
        manufacturerId: old.manufacturerId,
        currentTreadDepth: old.currentTreadDepth,
        outsideTread: old.outsideTread,
        insideTread: old.insideTread,
        currentPressure: old.currentPressure,
        inspectionDate: old.inspectionDate,
        evaluationNo: old.evaluationNo,
        lotNo: old.lotNo,
        poNo: old.poNo,
        mileageType: old.mileageType,
        currentHours: old.currentHours,
        currentMiles: old.currentMiles,
        originalTread: old.originalTread,
        purchasedTread: old.purchasedTread,
        removeAt: old.removeAt,
        starRatingId: old.starRatingId,
        compoundId: old.compoundId,
        loadRatingId: old.loadRatingId,
        speedRatingId: old.speedRatingId,
        fillTypeId: old.fillTypeId,
        purchaseCost: old.purchaseCost,
        casingValue: old.casingValue,
        fillCost: old.fillCost,
        repairCost: old.repairCost,
        retreadCost: old.retreadCost,
        costAdjustment: old.costAdjustment,
        netCost: old.netCost,
      );
      allTyreCtrl.allTyres.refresh();

      allTyreCtrl.reapplyFilters();
      print(
        '🔄 AllTyreController tyre updated: tireId=$tireId → disposition=$dispositionName',
      );
    } catch (e) {
      print('⚠️ AllTyre disposition UI update error: $e');
    }
  }

  @override
  void onClose() {
    reasonController.dispose();
    super.onClose();
  }
}