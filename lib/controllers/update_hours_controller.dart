import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:emtrack/inspection/vehicle_inspe_controller.dart';
import 'package:emtrack/inspection/vehicle_inspe_model.dart';
import 'package:emtrack/inspection/update_hours_date_picker_dialog.dart';
import 'package:emtrack/models/update_hours_model.dart';
import 'package:emtrack/utils/local_db.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:emtrack/services/update_hours_service.dart';
import 'package:intl/intl.dart';

class UpdateHoursController extends GetxController {
  var lastRecordedHours = 0.0.obs;
  var lastRecordedMiles = 0.0.obs;
  var surveyDate = "".obs;
  var vehicleNumber = "".obs;
  var lastRecordedDate = "".obs;
  var vehicleId = 0.obs;
  var loading = false.obs;

  RxnString updateHoursError = RxnString();

  final updateHoursService = UpdateHoursService();

  TextEditingController updateHoursController = TextEditingController();
  TextEditingController surveyDateController = TextEditingController();
  TextEditingController vehicleIdCtrl = TextEditingController();

  VehicleInspectionModel? vehicleModel;

  @override
  void onInit() {
    super.onInit();

    final args = Get.arguments;
    String currentDate = DateFormat("dd/MM/yyyy").format(DateTime.now());

    if (args is VehicleInspectionModel) {
      vehicleModel = args;
      vehicleId.value = vehicleModel!.vehicleId ?? 0;
      lastRecordedHours.value = vehicleModel!.lastRecordedHours ?? 0.0;
      lastRecordedMiles.value = vehicleModel!.lastRecordedMiles ?? 0.0;
      lastRecordedDate.value = formatDate(vehicleModel!.lastRecordedDate);
      surveyDate.value = currentDate;
      vehicleNumber.value = vehicleModel!.vehicleNumber ?? '';

      updateHoursController.clear();
      surveyDateController.text = currentDate;
      vehicleIdCtrl.text = vehicleId.value.toString();
    } else if (args is int) {
      vehicleId.value = args;
      surveyDate.value = currentDate;
      surveyDateController.text = currentDate;
      vehicleIdCtrl.text = args.toString();

      try {
        if (Get.isRegistered<VehicleInspeController>()) {
          final inspeCtrl = Get.find<VehicleInspeController>();
          vehicleModel = inspeCtrl.model;
          if (vehicleModel != null) {
            lastRecordedHours.value = vehicleModel!.lastRecordedHours ?? 0.0;
            lastRecordedMiles.value = vehicleModel!.lastRecordedMiles ?? 0.0;
            lastRecordedDate.value = formatDate(vehicleModel!.lastRecordedDate);
            vehicleNumber.value = vehicleModel!.vehicleNumber ?? '';
          }
        }
      } catch (e) {
        print("⚠️ Could not read VehicleInspeController: $e");
      }
    }

    print("✅ UpdateHoursController init — vehicleId=${vehicleId.value}");
  }

  void pickSurveyDate(BuildContext context) async {
    DateTime? initialDate;
    try {
      initialDate = DateFormat("dd/MM/yyyy").parse(surveyDate.value);
    } catch (_) {
      initialDate = DateTime.now();
    }

    final result = await showUpdateHoursDatePicker(
      context,
      initialDate: initialDate,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );

    if (result != null && !result.isCancel && !result.isClear) {
      final formatted = DateFormat("dd/MM/yyyy").format(result.date!);
      surveyDateController.text = formatted;
      surveyDate.value = formatted;
    } else if (result != null && result.isClear) {
      surveyDateController.text = "";
      surveyDate.value = "";
    }
  }

  Future<void> submitUpdateHours() async {
    loading.value = true;

    try {
      final error = validateHours();
      if (error != null) {
        updateHoursError.value = error;
        return;
      }

      if (vehicleId.value == 0) {
        Get.snackbar("Error", "Invalid Vehicle ID. Please go back and retry.");
        return;
      }

      final updatedHours = double.tryParse(updateHoursController.text) ?? 0.0;
      final locationIdStr = await SecureStorage.getLocationId();
      final parentAccountIdStr = await SecureStorage.getParentAccountId();
      final locationId = int.tryParse(locationIdStr ?? '');
      final parentAccountId = int.tryParse(parentAccountIdStr ?? '');

      if (locationId == null || parentAccountId == null) {
        Get.snackbar("Error", "Location or ParentAccount missing");
        return;
      }

      final model = UpdateHoursModel(
        action: "UpdateHours",
        inspectionDate: DateTime.now(),
        locationId: locationId,
        parentAccountId: parentAccountId,
        vehicleId: vehicleId.value,
        currentHours: updatedHours,
        currentMiles: lastRecordedMiles.value,
        hoursAdjustToTire: 0,
        milesAdjustToTire: 0,
        isMobInstall: true,
      );

      final payload = model.toJson();
      final conn = await Connectivity().checkConnectivity();

      if (conn == ConnectivityResult.none) {
        // ────────────── OFFLINE ──────────────
        await LocalDatabaseService.addPendingOperation(
          opType: 'update_hours',
          payload: payload,
          endpoint: '/api/Inspection/UpdateHoursForVehicle',
        );

        _updateLocalVehicleHours(vehicleId.value, updatedHours);

        Get.back(result: {'hours': updatedHours, 'isOffline': true});

        await Future.delayed(const Duration(milliseconds: 300));
        Get.snackbar(
          "Saved Offline",
          "Hours updated locally. Will sync when online.",
          backgroundColor: Colors.orange,
          colorText: Colors.white,
          snackPosition: SnackPosition.TOP,
          duration: const Duration(seconds: 3),
          margin: const EdgeInsets.all(12),
          borderRadius: 10,
          icon: const Icon(Icons.wifi_off, color: Colors.white),
        );
        return;
      }

      // ────────────── ONLINE ──────────────
      final result = await updateHoursService.submitUpdate(model);

      if (result) {
        _updateLocalVehicleHours(vehicleId.value, updatedHours);

        Get.back(result: {'hours': updatedHours, 'isOffline': false});

        await Future.delayed(const Duration(milliseconds: 300));
        Get.snackbar(
          "Success",
          "Hours updated successfully on Vehicle ${vehicleNumber.value}",
          backgroundColor: Colors.green.shade700,
          colorText: Colors.white,
          snackPosition: SnackPosition.TOP,
          duration: const Duration(seconds: 3),
          margin: const EdgeInsets.all(12),
          borderRadius: 10,
          icon: const Icon(Icons.check_circle_outline, color: Colors.white),
        );
      } else {
        await LocalDatabaseService.addPendingOperation(
          opType: 'update_hours',
          payload: payload,
          endpoint: '/api/Inspection/UpdateHoursForVehicle',
        );
        _updateLocalVehicleHours(vehicleId.value, updatedHours);

        Get.back(result: {'hours': updatedHours, 'isOffline': true});

        await Future.delayed(const Duration(milliseconds: 300));
        Get.snackbar(
          "Saved Offline",
          "Hours saved locally. Will sync automatically.",
          backgroundColor: Colors.orange,
          colorText: Colors.white,
          snackPosition: SnackPosition.TOP,
          margin: const EdgeInsets.all(12),
          borderRadius: 10,
          icon: const Icon(Icons.sync, color: Colors.white),
        );
      }
    } catch (e) {
      print("❌ submitUpdateHours error: $e");
      Get.snackbar(
        "Error",
        "Something went wrong. Please try again.",
        backgroundColor: Colors.red,
        colorText: Colors.white,
        snackPosition: SnackPosition.TOP,
        margin: const EdgeInsets.all(12),
        borderRadius: 10,
      );
    } finally {
      loading.value = false;
    }
  }

  void _updateLocalVehicleHours(int vId, double hours) {
    lastRecordedHours.value = hours;

    try {
      if (Get.isRegistered<VehicleInspeController>()) {
        final ctrl = Get.find<VehicleInspeController>();
        ctrl.hours.value = hours.toString();
        ctrl.hoursCtrl.text = hours.toString();
        ctrl.inspectionResponse.update((val) {
          if (val?.model != null) {
            val!.model!.lastRecordedHours = hours;
          }
        });
      }
    } catch (e) {
      print("⚠️ _updateLocalVehicleHours: $e");
    }
  }

  String? validateHours() {
    if (updateHoursController.text.trim().isEmpty) {
      return "Please enter hours";
    }
    final lastHours = lastRecordedHours.value;
    final enteredHours =
        double.tryParse(updateHoursController.text.trim()) ?? 0;

    if (enteredHours <= lastHours) {
      return "Value must be greater than last recorded hours (${lastHours.toStringAsFixed(2)})";
    }
    return null;
  }

  String formatDate(String? apiDate) {
    if (apiDate == null || apiDate.isEmpty) return "";
    try {
      return DateFormat("dd/MM/yyyy").format(DateTime.parse(apiDate));
    } catch (_) {}
    try {
      return DateFormat("dd/MM/yyyy")
          .format(DateFormat("MM/dd/yyyy").parse(apiDate));
    } catch (_) {}
    try {
      return DateFormat("dd/MM/yyyy")
          .format(DateFormat("dd/MM/yyyy").parse(apiDate));
    } catch (_) {}
    return apiDate;
  }

  @override
  void onClose() {
    updateHoursController.dispose();
    surveyDateController.dispose();
    vehicleIdCtrl.dispose();
    super.onClose();
  }
}