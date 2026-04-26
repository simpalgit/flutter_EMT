import 'package:emtrack/color/app_color.dart';
import 'package:emtrack/controllers/selected_account_controller.dart';
import 'package:emtrack/inspection/vehicle_inspe_controller.dart';
import 'package:emtrack/inspection/vehicle_inspe_view.dart';
import 'package:emtrack/services/update_vehicle_service.dart';
import 'package:emtrack/widgets/vehicle_daigram_for_view.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../models/vehicle_model.dart';
import '../utils/hive_prefe.dart';

class VehicleView extends StatefulWidget {
  const VehicleView({super.key});

  @override
  State<VehicleView> createState() => _VehicleViewState();
}

class _VehicleViewState extends State<VehicleView> {
  final UpdateVehicleService _vehicleService = UpdateVehicleService();
  final selectedCtrl = Get.put(SelectedAccountController());

  VehicleModel? vehicle;
  bool isLoading = true;
  String pressureUnit = 'PSI';
  String measurementUnit = '/32nds';
  String kmMilesLabel = 'KM';

  // ✅ Controller reference — initState ke baad banayenge
  VehicleInspeController? _inspeController;

  @override
  void initState() {
    super.initState();
    _loadVehicle();
    _loadPreferences();
  }
  void _loadPreferences() {
    // Pressure unit: PSI / KPA / BAR
    final savedPressure = HivePref.get<String>('pref_pressure');
    if (savedPressure != null && savedPressure.isNotEmpty) {
      pressureUnit = savedPressure.toUpperCase();
    }

    // Measurement: Metric → KM, Imperial → Miles
    final savedMeasurement = HivePref.get<String>('pref_measurement');
    if (savedMeasurement != null && savedMeasurement.isNotEmpty) {
      kmMilesLabel =
      savedMeasurement.toLowerCase() == 'metric' ? 'KM' : 'Miles';
    }
  }
  Future<void> _loadVehicle() async {
    // ─── Load preferences ───────────────────────────────────
    final pressure    = await SecureStorage.getPreference('pref_pressure');
    final measurement = await SecureStorage.getPreference('pref_measurement');
    if (pressure != null && pressure.isNotEmpty) {
      pressureUnit = pressure;
    }
    if (measurement != null && measurement.isNotEmpty) {
      kmMilesLabel = (measurement.toLowerCase() == 'metric') ? 'KM' : 'Miles';
    }

    final int? vehicleId = Get.arguments;
    if (vehicleId == null) {
      Get.snackbar("Error", "No Vehicle ID provided");
      setState(() => isLoading = false);
      return;
    }

    final fetchedVehicle = await _vehicleService.getVehicleById(vehicleId);
    if (fetchedVehicle == null) {
      Get.snackbar("Error", "Vehicle not found");
    }

    setState(() {
      vehicle = fetchedVehicle;
      isLoading = false;
    });

    // ✅ Vehicle load hone ke baad controller banao aur data fetch karo
    if (fetchedVehicle != null) {
      // Pehle se registered ho to remove karo
      if (Get.isRegistered<VehicleInspeController>()) {
        Get.delete<VehicleInspeController>(force: true);
      }

      // ✅ Arguments set karke controller banao — vehicleId pass karo
      _inspeController = Get.put(
        VehicleInspeController(),
        // tag: 'view_$vehicleId', // optional agar clash ho
      );

      // ✅ Manually vehicleId set karo aur data fetch karo
      _inspeController!.vehicleId.value = vehicleId.toString();
      await _inspeController!.fetchInspectionData();

      // Refresh UI
      if (mounted) setState(() {});
    }
  }

  // ✅ .0 hatao helper
  String _clean(dynamic val) {
    if (val == null) return '-';
    final d = double.tryParse(val.toString());
    if (d == null) return val.toString();
    return d == d.truncateToDouble() ? d.toInt().toString() : d.toString();
  }

  int get parsedVehicleId =>
      int.tryParse(vehicle?.vehicleId.toString() ?? "0") ?? 0;

  String get _trackingLabel {
    switch (vehicle!.mileageType) {
      case 1:  return "Hours";
      case 2:  return "Distance";
      case 3:  return "Both";
      default: return "-";
    }
  }

  List<String> get _pressureValues {
    final raw = vehicle?.recommendedPressure ?? "";
    if (raw.isEmpty) return [];
    return raw.split(',').map((p) => p.trim()).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        title: const Text("View Vehicle",
            style: TextStyle(color: Colors.white)),
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : vehicle == null
          ? const Center(child: Text("Vehicle not available"))
          : SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Parent account ─────────────────────────────────
            const Text("Selected parent account & Location"),
            Obx(() => Text(
              "${selectedCtrl.parentAccountName.value} - ${selectedCtrl.locationName.value}",
              style: TextStyle(
                color: AppColors.buttonDanger,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            )),

            _row("Vehicle ID", vehicle!.vehicleNumber ?? '-'),
            _row("Tracking Method", _trackingLabel),

            if (vehicle!.mileageType == 1 || vehicle!.mileageType == 3)
              _row(
                "Current Hours",
                // ✅ .0 fix
                _clean(vehicle!.currentHours),
              ),

            if (vehicle!.mileageType == 2 || vehicle!.mileageType == 3)
              _row(
                "Current $kmMilesLabel",
                _clean(vehicle!.currentMiles),
              ),

            _row("Manufacturer", vehicle!.manufacturer ?? "-"),
            _row("Type", vehicle!.typeName ?? "-"),
            _row("Model", vehicle!.modelName ?? "-"),
            _row("Tyre Size", vehicle!.tireSize ?? "-"),
            _row(
              "Removal Tread",
              _clean(vehicle!.removalTread),
            ),
            _row("Vehicle Comments", vehicle!.severityComments ?? "-"),

            const SizedBox(height: 20),
            const Text("Vehicle Diagram"),

            _inspeController == null
                ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(child: CircularProgressIndicator()),
            )
                : Obx(() {
              final response = _inspeController!.inspectionResponse.value;
              if (response == null) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: Text(
                      "No inspection data",
                      style: TextStyle(color: Colors.grey),
                    ),
                  ),
                );
              }
              return VehicleDiagramForView(
                tires:      _inspeController!.tires,
                vehicleId:  parsedVehicleId,
                axleConfig: vehicle?.axleConfig ?? "22",
              );
            }),

            const SizedBox(height: 20),

            if (_pressureValues.isNotEmpty)
              ...List.generate(
                _pressureValues.length,
                    (i) => _row(
                  "Recommended Pressure for Axle ${i + 1}",
                  "${_pressureValues[i]} $pressureUnit",
                ),
              )
            else
              _row("Recommended Pressure", "-"),

            const SizedBox(height: 100),
          ],
        ),
      ),
      floatingActionButton: SizedBox(
        width: MediaQuery.of(context).size.width - 24,
        height: 56,
        child: Material(
          color: Colors.red,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () {
              if (Get.isRegistered<VehicleInspeController>()) {
                Get.delete<VehicleInspeController>(force: true);
              }
              Get.to(
                    () => VehicleInspeView(),
                arguments: vehicle?.vehicleId,
              );
            },
            child: const Center(
              child: Text(
                "Inspect",
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label),
          Text(
            value,
            style: const TextStyle(fontSize: 20, color: Colors.black87),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    if (Get.isRegistered<VehicleInspeController>()) {
      Get.delete<VehicleInspeController>(force: true);
    }
    super.dispose();
  }
}