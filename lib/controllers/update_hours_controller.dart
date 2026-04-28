import 'package:emtrack/inspection/vehicle_inspe_controller.dart';
import 'package:emtrack/inspection/vehicle_inspe_model.dart';
import 'package:emtrack/models/update_hours_model.dart';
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

  RxString mileageType = 'Both'.obs;

  RxnString updateHoursError = RxnString();
  RxnString updateKmError = RxnString();

  final updateHoursService = UpdateHoursService();

  TextEditingController updateHoursController = TextEditingController();
  TextEditingController updateKmController = TextEditingController();
  TextEditingController surveyDateController = TextEditingController();
  TextEditingController vehicleIdCtrl = TextEditingController();

  VehicleInspectionModel? vehicleModel;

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

    final args = Get.arguments;
    String currentDate = DateFormat("dd/MM/yyyy").format(DateTime.now());

    if (args is VehicleInspectionModel) {
      vehicleModel = args;

      // ✅ Null check with safe access
      vehicleId.value = vehicleModel?.vehicleId ?? 0;
      lastRecordedHours.value = vehicleModel?.lastRecordedHours ?? 0.0;
      lastRecordedMiles.value = vehicleModel?.lastRecordedMiles ?? 0.0;
      lastRecordedDate.value = formatDate(vehicleModel?.lastRecordedDate);
      surveyDate.value = currentDate;
      vehicleNumber.value = vehicleModel?.vehicleNumber ?? '';
      mileageType.value = vehicleModel?.vehicleMileageType ?? '3';

      updateHoursController.clear();
      updateKmController.clear();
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
            lastRecordedHours.value = vehicleModel?.lastRecordedHours ?? 0.0;
            lastRecordedMiles.value = vehicleModel?.lastRecordedMiles ?? 0.0;
            lastRecordedDate.value = formatDate(vehicleModel?.lastRecordedDate);
            vehicleNumber.value = vehicleModel?.vehicleNumber ?? '';
            mileageType.value = vehicleModel?.vehicleMileageType ?? '3';
          }
        }
      } catch (e) {
        print("⚠️ Could not read VehicleInspeController: $e");
      }

    } else {
      // ✅ Fallback — args null/unknown type pe crash mat karo
      print("⚠️ UpdateHoursController: Unknown args type => ${args.runtimeType}");
      surveyDate.value = currentDate;
      surveyDateController.text = currentDate;

      // VehicleInspeController se data lene ki koshish karo
      try {
        if (Get.isRegistered<VehicleInspeController>()) {
          final inspeCtrl = Get.find<VehicleInspeController>();
          vehicleModel = inspeCtrl.model;
          if (vehicleModel != null) {
            vehicleId.value = vehicleModel?.vehicleId ?? 0;
            lastRecordedHours.value = vehicleModel?.lastRecordedHours ?? 0.0;
            lastRecordedMiles.value = vehicleModel?.lastRecordedMiles ?? 0.0;
            lastRecordedDate.value = formatDate(vehicleModel?.lastRecordedDate);
            vehicleNumber.value = vehicleModel?.vehicleNumber ?? '';
            mileageType.value = vehicleModel?.vehicleMileageType ?? '3';
            vehicleIdCtrl.text = vehicleId.value.toString();
          }
        }
      } catch (e) {
        print("⚠️ Fallback also failed: $e");
      }
    }
  }

  Future<DateTime?> showCustomDatePicker(
    BuildContext context,
    DateTime initialDate,
  ) async {
    DateTime selectedDate = initialDate;
    return await showDialog<DateTime>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => Dialog(
          backgroundColor: const Color(0xFF1E1E1E),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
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
              Theme(
                data: ThemeData.dark().copyWith(
                  colorScheme: const ColorScheme.dark(
                    surface: Color(0xFF1E1E1E),
                    onSurface: Colors.white,
                    primary: Color(0xFFD32F2F), // Selected date circle color
                    onPrimary: Colors.white,
                  ),
                  // ✅ Modern logic to remove current date highlight
                  datePickerTheme: DatePickerThemeData(
                    todayBorder: BorderSide.none, // Today ka border hatane ke liye
                    todayBackgroundColor: WidgetStateProperty.resolveWith((states) {
                      if (states.contains(WidgetState.selected)) {
                        return const Color(0xFFD32F2F); // Agar today select ho tabhi color aaye
                      }
                      return Colors.transparent; // Default me transparent
                    }),
                    todayForegroundColor: WidgetStateProperty.resolveWith((states) {
                      return Colors.white; // Text hamesha white rahega
                    }),
                  ),
                  dividerColor: Colors.transparent,
                ),
                child: SizedBox(
                  height: 320,
                  child: CalendarDatePicker(
                    initialDate: selectedDate,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                    onDateChanged: (d) => setState(() => selectedDate = d),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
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
    }

  Future<void> submitUpdateHours() async {
    loading.value = true;
    try {
      final hoursErr = showHours ? validateHours() : null;
      final kmErr = showKm ? validateKm() : null;

      if (hoursErr != null) {
        updateHoursError.value = hoursErr;
        return;
      }
      if (kmErr != null) {
        updateKmError.value = kmErr;
        return;
      }

      // ✅ Survey date empty check
      if (surveyDate.value.isEmpty) {
        Get.snackbar("Error", "Please select a survey date");
        return;
      }

      if (vehicleId.value == 0) {
        Get.snackbar("Error", "Invalid Vehicle ID. Please go back and retry.");
        return;
      }

      final updatedHours = showHours
          ? (double.tryParse(updateHoursController.text) ?? 0.0)
          : lastRecordedHours.value;

      final updatedKm = showKm
          ? (double.tryParse(updateKmController.text) ?? 0.0)
          : lastRecordedMiles.value;

      final locationIdStr = await SecureStorage.getLocationId();
      final parentAccountIdStr = await SecureStorage.getParentAccountId();
      final locationId = int.tryParse(locationIdStr ?? '');
      final parentAccountId = int.tryParse(parentAccountIdStr ?? '');

      if (locationId == null || parentAccountId == null) {
        Get.snackbar("Error", "Location or ParentAccount missing");
        return;
      }

      // ✅ FIX 1: surveyDate ko parse karke API mein bhejo
      DateTime parsedSurveyDate;
      try {
        parsedSurveyDate = DateFormat("dd/MM/yyyy").parse(surveyDate.value);
      } catch (_) {
        parsedSurveyDate = DateTime.now();
      }

      final model = UpdateHoursModel(
        action: "UpdateHours",
        inspectionDate: parsedSurveyDate, // ✅ Selected survey date
        locationId: locationId,
        parentAccountId: parentAccountId,
        vehicleId: vehicleId.value,
        currentHours: updatedHours,
        currentMiles: updatedKm,
        hoursAdjustToTire: 0,
        milesAdjustToTire: 0,
        isMobInstall: true,
      );

      final result = await updateHoursService.submitUpdate(model);

      if (result) {
        _updateLocalVehicleData(vehicleId.value, updatedHours, updatedKm);
        Get.back(
          result: {'hours': updatedHours, 'km': updatedKm, 'isOffline': false},
        );
        await Future.delayed(const Duration(milliseconds: 300));
        Get.snackbar(
          "Updated Successfully",
          "Vehicle data updated successfully",
          backgroundColor: Colors.green.shade700,
          colorText: Colors.white,
          snackPosition: SnackPosition.TOP,
          duration: const Duration(seconds: 3),
          margin: const EdgeInsets.all(12),
          borderRadius: 10,
          icon: const Icon(Icons.check_circle_outline, color: Colors.white),
        );
      } else {
        Get.snackbar(
          "Error",
          "Failed to update. Please try again.",
          backgroundColor: Colors.red,
          colorText: Colors.white,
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

  void _updateLocalVehicleData(int vId, double hours, double km) {
    lastRecordedHours.value = hours;
    lastRecordedMiles.value = km;
    lastRecordedDate.value = surveyDate.value; // ✅ Observable update

    // ✅ vehicleModel bhi update karo taaki dobara open pe sahi aaye
    if (vehicleModel != null) {
      vehicleModel!.lastRecordedHours = hours;
      vehicleModel!.lastRecordedMiles = km;

      // surveyDate "30/04/2026" → ISO format mein convert karo
      try {
        final parsed = DateFormat("dd/MM/yyyy").parse(surveyDate.value);
        vehicleModel!.lastRecordedDate = parsed.toIso8601String();
      } catch (_) {}
    }

    try {
      if (Get.isRegistered<VehicleInspeController>()) {
        final ctrl = Get.find<VehicleInspeController>();
        ctrl.hours.value = hours.toInt().toString();
        ctrl.hoursCtrl.text = hours.toInt().toString();
        ctrl.km.value = km.toInt().toString();
        ctrl.kmCtrl.text = km.toInt().toString();
        ctrl.inspectionResponse.update((val) {
          if (val?.model != null) {
            val!.model!.lastRecordedHours = hours;
            val.model!.lastRecordedMiles = km;
            // ✅ Yahan bhi date update karo
            try {
              final parsed = DateFormat("dd/MM/yyyy").parse(surveyDate.value);
              val.model!.lastRecordedDate = parsed.toIso8601String();
            } catch (_) {}
          }
        });
      }
    } catch (e) {
      print("⚠️ _updateLocalVehicleData: $e");
    }
  }

  String? validateHours() {
    if (updateHoursController.text.trim().isEmpty) return "Please enter hours";
    final entered = double.tryParse(updateHoursController.text.trim()) ?? 0;
    if (entered <= lastRecordedHours.value) {
      return "Must be greater than last recorded hours (${lastRecordedHours.value.toStringAsFixed(2)})";
    }
    return null;
  }

  String? validateKm() {
    if (updateKmController.text.trim().isEmpty) return "Please enter KM";
    final entered = double.tryParse(updateKmController.text.trim()) ?? 0;
    if (entered < 0) return "KM cannot be negative";
    return null;
  }

  String formatDate(String? apiDate) {
    if (apiDate == null || apiDate.isEmpty) return "";
    try {
      return DateFormat("dd/MM/yyyy").format(DateTime.parse(apiDate));
    } catch (_) {}
    try {
      return DateFormat(
        "dd/MM/yyyy",
      ).format(DateFormat("MM/dd/yyyy").parse(apiDate));
    } catch (_) {}
    try {
      return DateFormat(
        "dd/MM/yyyy",
      ).format(DateFormat("dd/MM/yyyy").parse(apiDate));
    } catch (_) {}
    return apiDate;
  }

  @override
  void onClose() {
    updateHoursController.dispose();
    updateKmController.dispose();
    surveyDateController.dispose();
    vehicleIdCtrl.dispose();
    super.onClose();
  }
}
