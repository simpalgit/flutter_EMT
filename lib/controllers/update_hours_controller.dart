import 'package:emtrack/inspection/vehicle_inspe_controller.dart';
import 'package:emtrack/inspection/vehicle_inspe_model.dart';
import 'package:emtrack/models/update_hours_model.dart';
import 'package:emtrack/services/offline_hive_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:emtrack/services/update_hours_service.dart';
import 'package:intl/intl.dart';

import '../utils/app_snackbar.dart';
import '../utils/local_helper.dart';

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
    String currentDate = LocaleHelper.formatDate(DateTime.now());

    if (args is VehicleInspectionModel) {
      vehicleModel = args;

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
          } else {
            _loadOfflineData(args);
          }
        } else {
          _loadOfflineData(args);
        }
      } catch (e) {
        print("⚠️ Could not read VehicleInspeController: $e");
        _loadOfflineData(args);
      }
    } else {
      print(
        "⚠️ UpdateHoursController: Unknown args type => ${args.runtimeType}",
      );
      surveyDate.value = currentDate;
      surveyDateController.text = currentDate;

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

  void _loadOfflineData(int vId) {
    final hiveVehicle = OfflineHiveService.getVehicleById(vId);
    if (hiveVehicle != null) {
      vehicleNumber.value = hiveVehicle.vehicleNumber ?? '';
      lastRecordedHours.value = hiveVehicle.currentHours ?? 0.0;
      lastRecordedMiles.value = hiveVehicle.currentMiles ?? 0.0;

      // ✅ FIX: lastRecordedDate → savedAt → "N/A" order mein try karo
      final String? hDate = hiveVehicle.lastRecordedDate?.isNotEmpty == true
          ? hiveVehicle.lastRecordedDate
          : (hiveVehicle.savedAt?.isNotEmpty == true ? hiveVehicle.savedAt : null);

      if (hDate != null && hDate.isNotEmpty) {
        // ✅ formatDate handle karta hai both ISO aur display format
        final formatted = formatDate(hDate);
        lastRecordedDate.value = formatted.isNotEmpty ? formatted : hDate;
      } else {
        lastRecordedDate.value = "N/A";
      }

      mileageType.value = hiveVehicle.mileageType?.toString() ?? '3';
      print('📦 Offline data recovered: vehicleId=$vId, date=${lastRecordedDate.value}');
    } else {
      print('⚠️ _loadOfflineData: No Hive data found for vehicleId=$vId');
      lastRecordedDate.value = "N/A";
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
                    primary: Color(0xFFD32F2F),
                    onPrimary: Colors.white,
                  ),
                  datePickerTheme: DatePickerThemeData(
                    todayBorder: BorderSide.none,
                    todayBackgroundColor: WidgetStateProperty.resolveWith((
                      states,
                    ) {
                      if (states.contains(WidgetState.selected)) {
                        return const Color(0xFFD32F2F);
                      }
                      return Colors.transparent;
                    }),
                    todayForegroundColor: WidgetStateProperty.resolveWith((
                      states,
                    ) {
                      return Colors.white;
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
    DateTime initialDate =
        LocaleHelper.parseDisplayDate(surveyDate.value) ?? DateTime.now();

    final result = await showCustomDatePicker(context, initialDate);
    if (result != null) {
      if (result.year == 1900) {
        surveyDateController.text = "";
        surveyDate.value = "";
      } else {
        final formatted = LocaleHelper.formatDate(result);
        surveyDateController.text = formatted;
        surveyDate.value = formatted;
      }
    }
  }

  Future<void> submitUpdateHours() async {
    loading.value = true;
    try {
      // 1. Validation
      final hoursErr = showHours ? validateHours() : null;
      final kmErr = showKm ? validateKm() : null;

      if (hoursErr != null) {
        updateHoursError.value = hoursErr;
        loading.value = false;
        return;
      }
      if (kmErr != null) {
        updateKmError.value = kmErr;
        loading.value = false;
        return;
      }

      if (surveyDate.value.isEmpty) {
        Get.snackbar("Error", "Please select a survey date");
        loading.value = false;
        return;
      }

      if (vehicleId.value == 0) {
        Get.snackbar("Error", "Invalid Vehicle ID. Please go back and retry.");
        loading.value = false;
        return;
      }

      // 2. Values prepare
      final updatedHours = showHours
          ? (double.tryParse(updateHoursController.text) ?? 0.0)
          : lastRecordedHours.value;

      final updatedKm = showKm
          ? (double.tryParse(updateKmController.text) ?? 0.0)
          : lastRecordedMiles.value;

      // 3. Dynamic message
      final bool isHoursUpdated =
          showHours && updateHoursController.text.trim().isNotEmpty;
      final bool isKmUpdated =
          showKm && updateKmController.text.trim().isNotEmpty;

      String fieldName = "Vehicle data";
      if (isHoursUpdated && isKmUpdated) {
        fieldName = "Hours and KM";
      } else if (isHoursUpdated) {
        fieldName = "Hours";
      } else if (isKmUpdated) {
        fieldName = "KM";
      }

      // 4. Auth data
      final locationIdStr = await SecureStorage.getLocationId();
      final parentAccountIdStr = await SecureStorage.getParentAccountId();
      final locationId = int.tryParse(locationIdStr ?? '');
      final parentAccountId = int.tryParse(parentAccountIdStr ?? '');

      if (locationId == null || parentAccountId == null) {
        Get.snackbar("Error", "Location or ParentAccount missing");
        loading.value = false;
        return;
      }

      final parsedSurveyDate =
          LocaleHelper.parseDisplayDate(surveyDate.value) ?? DateTime.now();

      // 5. Model bind
      final model = UpdateHoursModel(
        action: "UpdateHours",
        inspectionDate: parsedSurveyDate,
        locationId: locationId,
        parentAccountId: parentAccountId,
        vehicleId: vehicleId.value,
        currentHours: updatedHours,
        currentMiles: updatedKm,
        hoursAdjustToTire: 0,
        milesAdjustToTire: 0,
        isMobInstall: true,
      );

      // 6. Submit
      final result = await updateHoursService.submitUpdate(model);

      // 7. Local update
      _updateLocalVehicleData(vehicleId.value, updatedHours, updatedKm);

      Get.back(
        result: {'hours': updatedHours, 'km': updatedKm, 'isOffline': !result},
      );

      await Future.delayed(const Duration(milliseconds: 350));

      if (result) {
        AppSnackbar.success(
          "$fieldName updated successfully",
          title: 'updated successfully',
        );
      } else {
        AppSnackbar.offlineSuccess(
          "$fieldName updated successfully. Will sync when internet available.",
          title: 'updated successfully',
        );
      }
    } catch (e) {
      print("❌ submitUpdateHours fatal error: $e");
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

  // ✅ FIXED: Hive mein bhi lastRecordedDate persist karo
  void _updateLocalVehicleData(int vId, double hours, double km) {
    // ── In-memory update ────────────────────────────────────
    lastRecordedHours.value = hours;
    lastRecordedMiles.value = km;
    lastRecordedDate.value = surveyDate.value;

    // ── vehicleModel update ─────────────────────────────────
    if (vehicleModel != null) {
      vehicleModel!.lastRecordedHours = hours;
      vehicleModel!.lastRecordedMiles = km;
      try {
        final parsed =
            LocaleHelper.parseDisplayDate(surveyDate.value) ?? DateTime.now();
        vehicleModel!.lastRecordedDate = parsed.toIso8601String();
      } catch (_) {}
    }

    // ✅ FIX: Hive mein bhi lastRecordedDate save karo
    // Taaki next time offline open karne pe sahi date dikhe
    OfflineHiveService.updateVehicleHours(
      vId,
      hours,
      km,
      lastRecordedDate: surveyDate.value,
    );

    // ── VehicleInspeController sync ─────────────────────────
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
            try {
              final parsed =
                  LocaleHelper.parseDisplayDate(surveyDate.value) ??
                  DateTime.now();
              val.model!.lastRecordedDate = parsed.toIso8601String();
            } catch (_) {}
          }
        });
      }
    } catch (e) {
      print('⚠️ _updateLocalVehicleData: $e');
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

  String formatDate(String? apiDate) => LocaleHelper.formatApiDate(apiDate);

  @override
  void onClose() {
    updateHoursController.dispose();
    updateKmController.dispose();
    surveyDateController.dispose();
    vehicleIdCtrl.dispose();
    super.onClose();
  }
}
