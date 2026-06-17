import 'dart:convert';
import 'package:emtrack/inspection/vehicle_inspe_controller.dart';
import 'package:emtrack/inspection/vehicle_inspe_view.dart';
import 'package:emtrack/models/masterDataMobileModel/Tire_remove_reason_model.dart';
import 'package:emtrack/models/masterDataMobileModel/tire_desposition_model.dart';
import 'package:emtrack/models/remove_tyre_model.dart';
import 'package:emtrack/models/all_vehicle_account_model.dart';
import 'package:emtrack/models/tyre_model.dart';
import 'package:emtrack/services/inspection_service.dart';
import 'package:emtrack/services/offline_hive_service.dart';
import 'package:emtrack/services/remove_tyre_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../utils/app_snackbar.dart';
import 'all_tyre_controller.dart';
import 'all_vehicles_controller.dart';
import 'package:emtrack/utils/app_logger.dart';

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

    _loadMasterData().then((_) {
      if (model.value.dispositionId == 0 && dispositions.isNotEmpty) {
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

    int resolvedVehicleId = args['vehicleId'] ?? 0;
    if (resolvedVehicleId == 0) {
      try {
        if (Get.isRegistered<VehicleInspeController>()) {
          final vic = Get.find<VehicleInspeController>();
          resolvedVehicleId = int.tryParse(vic.vehicleId.value) ?? 0;
          AppLogger.d(
            '🔧 RemoveTyre: vehicleId resolved from VehicleInspeController → $resolvedVehicleId',
          );
        }
      } catch (e) {
        AppLogger.d('⚠️ RemoveTyre: vehicleId resolve error: $e');
      }
    }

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
      AppLogger.d('❌ _loadMasterData error: $e');
    }
  }

  int _resolveDispositionId(String name) {
    final normalized = name.toLowerCase().replaceAll(RegExp(r'[\s\-_]'), '');
    switch (normalized) {
      case 'scrap':
        return 1;
      case 'repair':
        return 2;
      case 'retread':
        return 3;
      case 'onhold':
        return 4;
      case 'installed':
        return 7;
      case 'inventory':
        return 8;
      default:
        return 8;
    }
  }

  void _navigateAfterRemove() {
    final vehicleId = model.value.vehicleId;
    if (vehicleId != 0) {
      if (Get.isRegistered<VehicleInspeController>()) {
        Get.delete<VehicleInspeController>(force: true);
      }
      Get.back();
      Get.off(
        () => VehicleInspeView(),
        arguments: vehicleId,
        preventDuplicates: false,
      );
    } else {
      Get.back();
      Get.back();
    }
  }

  // =========================================================
  // ✅ FIX 1+2: SP se tempId→realId reverse lookup helper
  // Jab list/cache mein realId nahi milta, SP scan karke tempId dhundho
  // =========================================================
  Future<int> _resolveToListTireId(int realTireId) async {
    // Pehle direct check — agar realId already list mein hai
    if (Get.isRegistered<VehicleInspeController>()) {
      final ctrl = Get.find<VehicleInspeController>();
      final directFound = ctrl.tires.any((t) => t.tireId == realTireId);
      if (directFound) return realTireId;
    }

    // ✅ FIX Bug-1+2: SP reverse lookup SIRF negative (temp) IDs ke liye karo.
    // Positive real IDs ke liye kabhi reverse lookup mat karo — warna
    // ek alag tire ka purana SP mapping galti se match ho sakta hai aur
    // wrong tire remove ho jaata hai (e.g. G2 remove pe G1 bhi remove hona).
    if (realTireId < 0) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final realId = prefs.getInt('tyre_real_id_$realTireId');
        if (realId != null && realId > 0) {
          AppLogger.d(
            '🔑 _resolveToListTireId: tempId=$realTireId → realId=$realId',
          );
          return realId;
        }
      } catch (e) {
        AppLogger.d('⚠️ _resolveToListTireId SP lookup error: $e');
      }
    }

    // Kuch nahi mila — as-is return
    return realTireId;
  }

  // =========================================================
  // ✅ FIX 1: _removeFromVehicleController — async, tempId bhi handle karo
  // =========================================================
  Future<void> _removeFromVehicleController() async {
    try {
      if (!Get.isRegistered<VehicleInspeController>()) return;
      final vehicleCtrl = Get.find<VehicleInspeController>();

      // ✅ FIX: SP reverse lookup se sahi ID resolve karo jo list mein actually hai
      final targetTireId = await _resolveToListTireId(model.value.tireId);

      final exists = vehicleCtrl.tires.any((t) => t.tireId == targetTireId);
      if (!exists) {
        AppLogger.d(
          '⚠️ _removeFromVehicleController: tireId=$targetTireId not found in list — skip',
        );
        return;
      }

      vehicleCtrl.tires.removeWhere((t) => t.tireId == targetTireId);
      vehicleCtrl.inspectionResponse.update((val) {
        val?.model?.installedTires?.removeWhere(
          (t) => t.tireId == targetTireId,
        );
      });
      vehicleCtrl.tires.refresh();
      AppLogger.d(
        '✅ UI updated: tireId=$targetTireId (model=${model.value.tireId}) removed from list',
      );
    } catch (e) {
      AppLogger.d('⚠️ Remove local UI update error: $e');
    }
  }

  // =========================================================
  // ✅ FIX 2: _removeFromInspectionCache — tempId bhi handle karo
  // =========================================================
  Future<void> _removeFromInspectionCache(int vId) async {
    try {
      final cacheKey = vId.toString();
      String? cached = OfflineHiveService.getInspectionCache(cacheKey);
      if (cached == null) return;

      final jsonData = jsonDecode(cached) as Map<String, dynamic>;
      final innerModel = jsonData['model'] as Map<String, dynamic>?;
      if (innerModel == null) return;

      final installedTires = innerModel['installedTires'] as List<dynamic>?;
      if (installedTires == null) return;

      int targetTireId = model.value.tireId;

      // Direct check — realId cache mein hai?
      final directFound = installedTires.any(
        (t) => t is Map && t['tireId']?.toString() == targetTireId.toString(),
      );

      // ✅ FIX Bug-1+2: Direct nahi mila — SIRF negative (temp) IDs ke liye SP lookup karo.
      // Positive IDs ke liye reverse scan kabhi mat karo — isse galat tire
      // match ho sakta hai (G2 remove karne pe G1 bhi remove hona).
      if (!directFound && targetTireId < 0) {
        try {
          final prefs = await SharedPreferences.getInstance();
          final realId = prefs.getInt('tyre_real_id_$targetTireId');
          if (realId != null && realId > 0) {
            final foundByReal = installedTires.any(
              (t) => t is Map && t['tireId']?.toString() == realId.toString(),
            );
            if (foundByReal) {
              AppLogger.d(
                '🔑 _removeFromInspectionCache: tempId=$targetTireId → realId=$realId',
              );
              targetTireId = realId;
            }
          }
        } catch (e) {
          AppLogger.d('⚠️ SP lookup error in _removeFromInspectionCache: $e');
        }
      }

      final finalTargetId = targetTireId;
      installedTires.removeWhere(
        (t) => t is Map && t['tireId']?.toString() == finalTargetId.toString(),
      );
      innerModel['installedTires'] = installedTires;
      jsonData['model'] = innerModel;

      await OfflineHiveService.saveInspectionCache(
        vId.toString(),
        jsonEncode(jsonData),
      );
      AppLogger.d(
        '🔄 InspectionCache: model.tireId=${model.value.tireId} (resolved=$finalTargetId) removed from vehicleId=$vId',
      );
    } catch (e) {
      AppLogger.d('⚠️ InspectionCache remove error: $e');
    }
  }

  // =========================================================
  // ✅ FIX 3: Offline queue mein push karne se pehle tireId+vehicleId resolve karo
  // Taaki queue mein tempId nahi, realId jaaye — double remove prevent hoga
  // =========================================================
  Future<void> _resolveModelIdsForQueue() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // tireId resolve
      final storedTireId = model.value.tireId;
      if (storedTireId < 0) {
        final realTireId = prefs.getInt('tyre_real_id_$storedTireId');
        if (realTireId != null && realTireId > 0) {
          model.update((m) => m!.tireId = realTireId);
          AppLogger.d(
            '🔑 _resolveModelIdsForQueue: tempTireId=$storedTireId → realTireId=$realTireId',
          );
        }
      }

      // vehicleId resolve
      final storedVehicleId = model.value.vehicleId;
      if (storedVehicleId < 0) {
        final realVehicleId = prefs.getInt('vehicle_real_id_$storedVehicleId');
        if (realVehicleId != null && realVehicleId > 0) {
          model.update((m) => m!.vehicleId = realVehicleId);
          AppLogger.d(
            '🔑 _resolveModelIdsForQueue: tempVehicleId=$storedVehicleId → realVehicleId=$realVehicleId',
          );
        }
      }
    } catch (e) {
      AppLogger.d('⚠️ _resolveModelIdsForQueue error: $e');
    }
  }

  void _refreshAllVehicleTireCount(int vehicleId) {
    try {
      if (Get.isRegistered<AllVehicleController>()) {
        final allVehicleCtrl = Get.find<AllVehicleController>();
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
          final updatedVehicle = allVehicleCtrl.vehicleList[idx];
          allVehicleCtrl.vehicleList.refresh();
          final fidx = allVehicleCtrl.filteredList.indexWhere(
            (v) => v.vehicleId == vehicleId,
          );
          if (fidx != -1) {
            allVehicleCtrl.filteredList[fidx] = updatedVehicle;
            allVehicleCtrl.filteredList.refresh();
          }
          AppLogger.d(
            '🔄 AllVehicleController tireCount updated: vehicleId=$vehicleId → $updatedCount',
          );
        }
      }
    } catch (e) {
      AppLogger.d('⚠️ AllVehicle tireCount UI update error: $e');
    }
  }

  // ✅ FIX Bug-1+3: async banaya — agar idx==-1 ho toh fetchData() ki jagah
  // sirf Hive update karo. fetchData() mein saveTyres() call hoti hai jo
  // Hive box clear karke server se rebuild karti hai — agar server pe cloned
  // tyre (CV1) ka data abhi reflect nahi hua toh woh wipe ho jaata hai.
  Future<void> _refreshAllTyreDisposition({
    required int tireId,
    required int dispositionId,
    required String dispositionName,
  }) async {
    try {
      final resolvedName = dispositionName.isNotEmpty
          ? dispositionName
          : _dispositionIdToName(dispositionId);

      AppLogger.d(
        '🔄 _refreshAllTyreDisposition: tireId=$tireId, dispositionId=$dispositionId, name=$resolvedName',
      );

      if (!Get.isRegistered<AllTyreController>()) {
        AppLogger.d(
          '⚠️ AllTyreController not registered — skipping UI update (Hive already updated)',
        );
        return;
      }
      final allTyreCtrl = Get.find<AllTyreController>();

      final idx = allTyreCtrl.allTyres.indexWhere((t) => t.tireId == tireId);
      if (idx == -1) {
        // ✅ FIX Bug-1+3: fetchData() mat karo — woh Hive wipe karke server se
        // rebuild karta hai. Agar server pe abhi cloned tyre reflect nahi hua
        // (e.g. CV1 clone recently synced) toh woh AllTires se gayab ho jaata hai.
        // Sirf Hive mein disposition update karo — UI next AllTires open pe refresh hoga.
        AppLogger.d(
          '⚠️ tireId=$tireId not found in allTyres list — Hive-only update (no fetchData to avoid wiping cloned/synced tires)',
        );
        await OfflineHiveService.updateTyreDisposition(
          tireId: tireId,
          dispositionId: dispositionId,
          dispositionName: resolvedName,
          vehicleId: 0,
          wheelPosition: '',
        );
        return;
      }

      final old = allTyreCtrl.allTyres[idx];
      allTyreCtrl.allTyres[idx] = TyreModel(
        tireId: old.tireId,
        tireSerialNo: old.tireSerialNo,
        brandNo: old.brandNo,
        sizeName: old.sizeName,
        sizeId: old.sizeId,
        typeName: old.typeName,
        typeId: old.typeId,
        tireStatusName: resolvedName,
        vehicleId: null,
        vehicleNumber: null,
        wheelPosition: null,
        dispositionId: dispositionId,
        dispositionName: resolvedName,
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
      AppLogger.d(
        '🔄 AllTyreController tyre updated: tireId=$tireId → disposition=$dispositionName (id=$dispositionId)',
      );
    } catch (e) {
      AppLogger.d('⚠️ AllTyre disposition UI update error: $e');
    }
  }

  String _dispositionIdToName(int id) {
    switch (id) {
      case 1:
        return 'Scrap';
      case 2:
        return 'Repair';
      case 3:
        return 'Retread';
      case 4:
        return 'On Hold';
      case 7:
        return 'Installed';
      case 8:
        return 'Inventory';
      default:
        return 'Inventory';
    }
  }

  // =========================================================
  // SUBMIT
  // =========================================================
  Future<void> submit() async {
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

      final m = model.value;
      m.parentAccountId = int.tryParse(parentAccountIdStr ?? '') ?? 0;
      m.locationId = int.tryParse(locationIdStr ?? '') ?? 0;
      m.action = 'Remove';
      m.inspectionDate = DateTime.now().toIso8601String();
      m.isMobInstall = true;
      m.createdBy = parentAccountName ?? 'mobile';

      if (m.dispositionName.isNotEmpty) {
        final resolvedId = _resolveDispositionId(m.dispositionName);
        if (resolvedId != m.dispositionId) {
          AppLogger.d(
            '⚠️ dispositionId corrected: ${m.dispositionId} → $resolvedId (${m.dispositionName})',
          );
          m.dispositionId = resolvedId;
        }
      }
      if (m.dispositionId == 0) {
        m.dispositionId = 8;
        AppLogger.d('⚠️ dispositionId was 0 — defaulting to 8 (Inventory)');
      }

      // vehicleId last-resort
      if (m.vehicleId == 0) {
        try {
          if (Get.isRegistered<VehicleInspeController>()) {
            final vic = Get.find<VehicleInspeController>();
            final vId = int.tryParse(vic.vehicleId.value) ?? 0;
            if (vId > 0) {
              m.vehicleId = vId;
              AppLogger.d('🔧 Submit: vehicleId resolved late → $vId');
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

      model.refresh();

      final payload = model.value.toJson();
      AppLogger.d('📦 REMOVE TYRE PAYLOAD => $payload');

      bool apiSuccess = false;
      bool savedOffline = false;
      try {
        apiSuccess = await service.submitRemoveTyre(payload);
        AppLogger.d('✅ submitRemoveTyre result: $apiSuccess');
      } catch (e) {
        final msg = e.toString();
        AppLogger.d('⚠️ submitRemoveTyre exception: $msg');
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
        // ✅ FIX 3: Offline queue mein push hone se PEHLE tireId+vehicleId resolve karo
        // Taaki queue mein tempId nahi, realId jaaye — sync ke waqt double remove prevent hoga
        await _resolveModelIdsForQueue();

        final resolvedDispName = model.value.dispositionName.isNotEmpty
            ? model.value.dispositionName
            : _dispositionIdToName(model.value.dispositionId);

        // ✅ FIX 1: await lagao — async ban gaya
        await _removeFromVehicleController();
        // ✅ FIX 2: await lagao — async ban gaya
        await _removeFromInspectionCache(model.value.vehicleId);
        _refreshAllVehicleTireCount(model.value.vehicleId);
        // ✅ FIX: await — method is now async
        await _refreshAllTyreDisposition(
          tireId: model.value.tireId,
          dispositionId: model.value.dispositionId,
          dispositionName: resolvedDispName,
        );
        await OfflineHiveService.updateVehicleTireCount(
          model.value.vehicleId,
          -1,
        );
        await OfflineHiveService.updateTyreDisposition(
          tireId: model.value.tireId,
          dispositionId: model.value.dispositionId,
          dispositionName: resolvedDispName,
          vehicleId: 0,
          wheelPosition: '',
        );

        _navigateAfterRemove();
        AppSnackbar.offlineSuccess(
          'Tire with Serial No: ${model.value.tireSerialNo} removed successfully from Vehicle ${vehicleNo.value}',
          title: 'Tire Removed Successfully',
        );
        return;
      }

      // ── Online success path ───────────────────────────────────────────────
      if (apiSuccess) {
        final serialNo = model.value.tireSerialNo;
        final vehicleId = model.value.vehicleId;
        final vehicleNumber = vehicleNo.value;
        final resolvedDispName = model.value.dispositionName.isNotEmpty
            ? model.value.dispositionName
            : _dispositionIdToName(model.value.dispositionId);

        // ✅ FIX 1: await lagao
        await _removeFromVehicleController();
        // ✅ FIX 2: await lagao
        await _removeFromInspectionCache(vehicleId);
        _refreshAllVehicleTireCount(vehicleId);
        // ✅ FIX Bug-1+3: _refreshAllTyreDisposition is now async — await it
        await _refreshAllTyreDisposition(
          tireId: model.value.tireId,
          dispositionId: model.value.dispositionId,
          dispositionName: resolvedDispName,
        );

        // ✅ FIX Bug-1: .refresh() triggers fetchData() → saveTyres() → Hive box clear+rebuild.
        // If server hasn't reflected the recently-synced cloned tyre (CV1), it gets wiped.
        // Use reapplyFilters() instead — only refreshes the UI filter, no network call.
        try {
          if (Get.isRegistered<AllTyreController>()) {
            Get.find<AllTyreController>().reapplyFilters();
          }
        } catch (e) {
          AppLogger.d('⚠️ AllTyre refresh error: $e');
        }

        // ✅ FIX Bug-2: Cache protection clear karne ki bajaye, RE-PROTECT karo.
        // Pehle clear kiya tha — lekin clear ke baad _navigateAfterRemove() creates
        // a new VehicleInspeController which immediately calls fetchInspectionData().
        // Online hone ki wajah se woh server se data fetch karta hai aur
        // GetInspectionRecordForVehicle returns a STALE snapshot that still has
        // CV3/CV4 (already removed before sync). Re-protecting ensures the controller
        // loads the local cache (which already has CV3/CV4 removed) instead.
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setInt(
            'cache_protected_$vehicleId',
            DateTime.now().millisecondsSinceEpoch,
          );
          AppLogger.d(
            '🔒 Cache re-protected after online remove: vehicleId=$vehicleId',
          );
        } catch (e) {
          AppLogger.d('⚠️ Cache re-protection error: $e');
        }

        _navigateAfterRemove();
        AppSnackbar.success(
          'Tire with Serial No: Tire $serialNo removed successfully from Vehicle $vehicleNumber\n\nVehicle with ID: Vehicle $vehicleNumber Inspected successfully',
          title: 'Tire Removed Successfully',
        );
      } else {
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
        // ✅ FIX 1: await lagao
        await _removeFromVehicleController();
        // ✅ FIX 2: await lagao
        await _removeFromInspectionCache(model.value.vehicleId);

        _navigateAfterRemove();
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
      AppLogger.d('❌ RemoveTyre submit error: $e');
      Get.snackbar(
        'Error',
        'Check connection and try again.',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    }
  }

  @override
  void onClose() {
    reasonController.dispose();
    super.onClose();
  }
}
