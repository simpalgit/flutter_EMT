import 'package:emtrack/inspection/vehicle_inspe_controller.dart';
import 'package:emtrack/models/masterDataMobileModel/Tire_remove_reason_model.dart';
import 'package:emtrack/models/masterDataMobileModel/tire_desposition_model.dart';
import 'package:emtrack/models/remove_tyre_model.dart';
import 'package:emtrack/services/inspection_service.dart'; // ✅ NEW
import 'package:emtrack/services/remove_tyre_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../utils/app_snackbar.dart';
import 'all_tyre_controller.dart';

class RemoveTyreController extends GetxController {
  final service = RemoveTyreService();
  final _inspectionService = InspectionService(); // ✅ NEW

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

  RxList<TireRemovalReason> reasons     = <TireRemovalReason>[].obs;
  RxList<TireDisposition>   dispositions = <TireDisposition>[].obs;

  final Rxn<TireRemovalReason> selectedReason = Rxn<TireRemovalReason>();
  final TextEditingController reasonController = TextEditingController();

  @override
  void onInit() {
    super.onInit();
    _loadMasterData();

    final args = Get.arguments ?? {};

    vehicleNo.value =
        args['vehicleNo']?.toString()     ??
            args['vehicleNumber']?.toString() ??
            args['vehicleId']?.toString()     ??
            '';

    model.update((m) {
      m!.vehicleId      = args['vehicleId']      ?? 0;
      m.tireId          = args['tireId']          ?? 0;
      m.wheelPosition   = args['wheelPosition']   ?? '';
      m.tireSerialNo    = args['tireSerialNo']    ?? '';
      m.brandNumber     = args['brandNumber']     ?? '';
      m.currentHours    = args['currentHours']    ?? 0.0;
      m.currentMiles    = args['currentMiles']    ?? 0.0;
      m.outsideTread    = args['outsideTread']    ?? 0.0;
      m.middleTread     = args['middleTread']     ?? 0.0;
      m.insideTread     = args['insideTread']     ?? 0.0;
      m.currentTreadDepth = args['currentTreadDepth'] ?? 0.0;
      m.currentPressure = args['currentPressure'] ?? 0.0;
      m.originalTread   = (args['originalTread']  ?? 0.0).toDouble();
      m.removeAt        = (args['removeAt']        ?? 0.0).toDouble();
    });
  }

  void selectReason(TireRemovalReason reason) {
    selectedReason.value = reason;
    reasonController.text = reason.reasonName;
    model.update((m) => m!.removalReasonId = reason.reasonId);
  }

  void selectDisposition(TireDisposition disposition) {
    model.update((m) => m!.dispositionId = disposition.dispositionId);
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
  // SUBMIT — API success → navigate | API fail → Hive save
  // =========================================================
  Future<void> submit() async {
    if (model.value.dispositionId == 0) {
      Get.snackbar(
        'Validation Error',
        'Please select a disposition before submitting.',
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }

    Get.dialog(
      const Center(child: CircularProgressIndicator(color: Colors.red)),
      barrierDismissible: false,
    );

    try {
      final parentAccountIdStr = await SecureStorage.getParentAccountId();
      final locationIdStr      = await SecureStorage.getLocationId();
      final parentAccountName  = await SecureStorage.getParentAccountName();
      final locationName       = await SecureStorage.getLocationName() ?? '';
      final requestorName      = await SecureStorage.getUserProfileName() ?? '';

      model.update((m) {
        m!.parentAccountId = int.tryParse(parentAccountIdStr ?? '') ?? 0;
        m.locationId       = int.tryParse(locationIdStr ?? '') ?? 0;
        m.action           = 'Remove';
        m.inspectionDate   = DateTime.now().toIso8601String();
        m.isMobInstall     = true;
        m.createdBy        = parentAccountName ?? 'mobile';
        m.rimDispositionId = m.dispositionId;

        m.brandNumber  = (m.brandNumber == null || m.brandNumber!.isEmpty)
            ? 'N/A'
            : m.brandNumber;
        m.middleTread  = m.middleTread  ?? 0.0;
        m.outsideTread = m.outsideTread ?? 0.0;
        m.insideTread  = m.insideTread  ?? 0.0;
        m.originalTread = (m.originalTread == null || m.originalTread == 0.0)
            ? m.outsideTread
            : m.originalTread;
      });

      final payload = model.value.toJson();
      print('📦 REMOVE TYRE PAYLOAD => $payload');

      // ─── API call try karo ────────────────────────────────────────────────
      bool apiSuccess = false;
      try {
        apiSuccess = await service.submitRemoveTyre(payload);
      } catch (e) {
        print('⚠️ Remove API failed: $e — saving to Hive offline');
      }

      if (Get.isDialogOpen ?? false) Get.back();

      if (apiSuccess) {
        // ✅ API success — UI update karo
        final serialNo     = model.value.tireSerialNo;
        final vehicleId    = model.value.vehicleId;
        final vehicleNumber = vehicleNo.value;

        try {
          if (Get.isRegistered<VehicleInspeController>()) {
            final vehicleCtrl = Get.find<VehicleInspeController>();
            vehicleCtrl.tires.removeWhere((t) => t.tireId == model.value.tireId);
            vehicleCtrl.inspectionResponse.update((val) {
              val?.model?.installedTires
                  ?.removeWhere((t) => t.tireId == model.value.tireId);
            });
            vehicleCtrl.tires.refresh();
          }
        } catch (e) {
          print('⚠️ VehicleInspe UI Update error: $e');
        }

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
          'Tire with Serial No: Tire $serialNo removed successfully from Vehicle $vehicleId\n\nVehicle with ID: Vehicle $vehicleNumber Inspected successfully',
          title: 'Tire Removed Successfully',
        );
      } else {
        // ❌ API fail → Hive mein save karo
        final hivePayload = {
          'vehicleId':          model.value.vehicleId.toString(),
          'vehicleNumber':      vehicleNo.value,
          'accountName':        parentAccountName ?? '',
          'locationName':       locationName,
          'parentAccountId':    model.value.parentAccountId,
          'locationId':         model.value.locationId,
          'inspectionDate':     DateTime.now().toIso8601String(),
          'approverName':       '',
          'requestorName':      requestorName,
          'comments':           model.value.comments ?? '',
          'status':             'A',
          'action':             'Remove',
          'approverEmail':      '',
          'inspectedTyreCount': 1,
          'totalTyreCount':     1,
          'isSynced':           false,
        };

        await _inspectionService.saveInspectionOffline(hivePayload);

        // Local UI update bhi karo (tyre diagram se hata do)
        try {
          if (Get.isRegistered<VehicleInspeController>()) {
            final vehicleCtrl = Get.find<VehicleInspeController>();
            vehicleCtrl.tires.removeWhere((t) => t.tireId == model.value.tireId);
            vehicleCtrl.tires.refresh();
          }
        } catch (e) {
          print('⚠️ Remove local UI update error: $e');
        }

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

  @override
  void onClose() {
    reasonController.dispose();
    super.onClose();
  }
}