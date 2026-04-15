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



  Future<DateTime?> showCustomDatePicker(
      BuildContext context,
      DateTime initialDate,
      ) async {
    DateTime selectedDate = initialDate;

    // ✅ Future dates allow karne ke liye lastDate ko badha kar 2100 kar diya gaya hai
    final DateTime firstAvailableDate = DateTime(2000);
    final DateTime lastAvailableDate = DateTime(2100);

    return await showDialog<DateTime>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => Dialog(
          backgroundColor: const Color(0xFF1E1E1E),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 🔴 HEADER (Date Display)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: const BoxDecoration(
                  color: Color(0xFFB71C1C),
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(8),
                    topRight: Radius.circular(8),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "${selectedDate.year}",
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      DateFormat("EEE, d MMM").format(selectedDate),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),

              // 📅 CALENDAR (Range updated to 2100)
              Theme(
                data: ThemeData.dark().copyWith(
                  colorScheme: const ColorScheme.dark(
                    surface: Color(0xFF1E1E1E),
                    onSurface: Colors.white,
                    primary: Color(0xFFD32F2F),
                    secondary: Color(0xFFD32F2F),
                  ),
                  dialogBackgroundColor: const Color(0xFF1E1E1E),
                ),
                child: SizedBox(
                  height: 320,
                  child: CalendarDatePicker(
                    initialDate: selectedDate,
                    firstDate: firstAvailableDate,
                    lastDate: lastAvailableDate, // ✅ Ab future date select hogi
                    onDateChanged: (d) {
                      setState(() {
                        selectedDate = d;
                      });
                    },
                  ),
                ),
              ),

              // 🔘 ACTION BUTTONS
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, DateTime(1900)),
                      child: const Text(
                        "CLEAR",
                        style: TextStyle(
                          color: Color(0xFFEF5350),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text(
                        "CANCEL",
                        style: TextStyle(
                          color: Color(0xFFEF5350),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: () => Navigator.pop(context, selectedDate),
                      child: const Text(
                        "SET",
                        style: TextStyle(
                          color: Color(0xFFEF5350),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void pickSurveyDate(BuildContext context) async {
    DateTime initialDate;
    try {
      initialDate = DateFormat("dd/MM/yyyy").parse(surveyDate.value);
    } catch (_) {
      initialDate = DateTime.now();
    }

    final result = await showCustomDatePicker(context, initialDate);

    if (result != null) {
      if (result.year == 1900) {
        surveyDateController.text = "";
        surveyDate.value = "";
      } else {
        final formatted = DateFormat("dd/MM/yyyy").format(result);
        surveyDateController.text = formatted;
        surveyDate.value = formatted;
      }
    }
  }  Future<void> submitUpdateHours() async {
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
          "Hours Update Successfully.",
          "Hours updated successfully on Vehicle",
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