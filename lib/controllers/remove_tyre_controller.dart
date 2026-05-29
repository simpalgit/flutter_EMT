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
          print('🔧 RemoveTyre: vehicleId resolved from VehicleInspeController → $resolvedVehicleId');
        }
      } catch (e) {
        print('⚠️ RemoveTyre: vehicleId resolve error: $e');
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
      print('❌ _loadMasterData error: $e');
    }
  }

  int _resolveDispositionId(String name) {
    final normalized = name.toLowerCase().replaceAll(RegExp(r'[\s\-_]'), '');
    switch (normalized) {
      case 'scrap':     return 1;
      case 'repair':    return 2;
      case 'retread':   return 3;
      case 'onhold':    return 4;
      case 'installed': return 7;
      case 'inventory': return 8;
      default:          return 8;
    }
  }

  // =========================================================
  // ✅ BUG 1 FIX: Remove ke baad VehicleInspeView pe navigate karo
  // SearchVehicleTyreView pe wapas nahi jaana chahiye
  // =========================================================
  void _navigateAfterRemove() {
    final vehicleId = model.value.vehicleId;
    if (vehicleId != 0) {
      if (Get.isRegistered<VehicleInspeController>()) {
        Get.delete<VehicleInspeController>(force: true);
      }
      // ✅ RemoveTyreView close karo, phir VehicleInspeView pe jaao
      // Get.off() purani screen (InspectTyreView) replace karke VehicleInspeView dikhata hai
      Get.back(); // RemoveTyreView close
      Get.off(
            () => VehicleInspeView(),
        arguments: vehicleId,
        preventDuplicates: false,
      );
    } else {
      // vehicleId pata nahi — safe fallback
      Get.back(); // RemoveTyreView
      Get.back(); // InspectTyreView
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
          print('⚠️ dispositionId corrected: ${m.dispositionId} → $resolvedId (${m.dispositionName})');
          m.dispositionId = resolvedId;
        }
      }
      if (m.dispositionId == 0) {
        m.dispositionId = 8;
        print('⚠️ dispositionId was 0 — defaulting to 8 (Inventory)');
      }

      // vehicleId last-resort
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

      model.refresh();

      final payload = model.value.toJson();
      print('📦 REMOVE TYRE PAYLOAD => $payload');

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
        final resolvedDispName = model.value.dispositionName.isNotEmpty
            ? model.value.dispositionName
            : _dispositionIdToName(model.value.dispositionId);

        _removeFromVehicleController();
        _removeFromInspectionCache(model.value.vehicleId);
        _refreshAllVehicleTireCount(model.value.vehicleId);
        _refreshAllTyreDisposition(
          tireId: model.value.tireId,
          dispositionId: model.value.dispositionId,
          dispositionName: resolvedDispName,
        );
        await OfflineHiveService.updateVehicleTireCount(model.value.vehicleId, -1);
        await OfflineHiveService.updateTyreDisposition(
          tireId: model.value.tireId,
          dispositionId: model.value.dispositionId,
          dispositionName: resolvedDispName,
          vehicleId: 0,
          wheelPosition: '',
        );

        // ✅ BUG 1 FIX: Get.back(); Get.back(); → _navigateAfterRemove()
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

        _removeFromVehicleController();
        _removeFromInspectionCache(vehicleId);
        _refreshAllVehicleTireCount(vehicleId);
        _refreshAllTyreDisposition(
          tireId: model.value.tireId,
          dispositionId: model.value.dispositionId,
          dispositionName: resolvedDispName,
        );

        try {
          if (Get.isRegistered<AllTyreController>()) {
            Get.find<AllTyreController>().refresh();
          }
        } catch (e) {
          print('⚠️ AllTyre refresh error: $e');
        }

        // ✅ FIX: Cache protection clear karo taaki naya VehicleInspeController
        // fresh server data load kare (jisme removed tyre nahi hoga)
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.remove('cache_protected_$vehicleId');
          print('🔓 Cache protection cleared after remove: vehicleId=$vehicleId');
        } catch (e) {
          print('⚠️ Cache protection clear error: $e');
        }

        // ✅ BUG 1 FIX: Get.back(); Get.back(); → _navigateAfterRemove()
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
        _removeFromVehicleController();
        _removeFromInspectionCache(model.value.vehicleId);

        // ✅ BUG 1 FIX: Single Get.back() → _navigateAfterRemove()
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
      print('❌ RemoveTyre submit error: $e');
      Get.snackbar(
        'Error',
        'Check connection and try again.',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    }
  }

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
      print('🔄 InspectionCache: tireId=${model.value.tireId} removed from vehicleId=$vId');
    } catch (e) {
      print('⚠️ InspectionCache remove error: $e');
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
          print('🔄 AllVehicleController tireCount updated: vehicleId=$vehicleId → $updatedCount');
        }
      }
    } catch (e) {
      print('⚠️ AllVehicle tireCount UI update error: $e');
    }
  }

  void _refreshAllTyreDisposition({
    required int tireId,
    required int dispositionId,
    required String dispositionName,
  }) {
    try {
      final resolvedName = dispositionName.isNotEmpty
          ? dispositionName
          : _dispositionIdToName(dispositionId);

      print('🔄 _refreshAllTyreDisposition: tireId=$tireId, dispositionId=$dispositionId, name=$resolvedName');

      if (!Get.isRegistered<AllTyreController>()) {
        print('⚠️ AllTyreController not registered — skipping UI update (Hive already updated)');
        return;
      }
      final allTyreCtrl = Get.find<AllTyreController>();

      final idx = allTyreCtrl.allTyres.indexWhere((t) => t.tireId == tireId);
      if (idx == -1) {
        // ✅ FIX: Naya synced tyre abhi AllTyre list mein nahi hai (newly synced offline tyre)
        // Force full refresh karo taaki list update ho jaye
        print('⚠️ tireId=$tireId not found in allTyres list — force refresh triggered for newly synced tyre');
        allTyreCtrl.fetchData();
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
      print('🔄 AllTyreController tyre updated: tireId=$tireId → disposition=$dispositionName (id=$dispositionId)');
    } catch (e) {
      print('⚠️ AllTyre disposition UI update error: $e');
    }
  }

  String _dispositionIdToName(int id) {
    switch (id) {
      case 1:  return 'Scrap';
      case 2:  return 'Repair';
      case 3:  return 'Retread';
      case 4:  return 'On Hold';
      case 7:  return 'Installed';
      case 8:  return 'Inventory';
      default: return 'Inventory';
    }
  }

  @override
  void onClose() {
    reasonController.dispose();
    super.onClose();
  }
}