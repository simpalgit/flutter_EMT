import 'package:emtrack/color/app_color.dart';
import 'package:emtrack/controllers/selected_account_controller.dart';
import 'package:emtrack/inspection/vehicle_inspe_controller.dart';
import 'package:emtrack/inspection/vehicle_inspe_model.dart';
import 'package:emtrack/inspection/vehicle_inspe_view.dart';
import 'package:emtrack/services/update_vehicle_service.dart';
import 'package:emtrack/widgets/vehicle_daigram_for_view.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../models/vehicle_model.dart';

class VehicleView extends StatefulWidget {
  const VehicleView({super.key});

  @override
  State<VehicleView> createState() => _VehicleViewState();
}

class _VehicleViewState extends State<VehicleView> {
  final UpdateVehicleService _vehicleService = UpdateVehicleService();
  final selectedCtrl = Get.put(SelectedAccountController());
  final VehicleInspeController c = Get.put(VehicleInspeController());

  VehicleModel? vehicle;
  bool isLoading = true;

  final RxList<InstalledTire> rxTires = <InstalledTire>[].obs;

  @override
  void initState() {
    super.initState();
    _loadVehicle();
  }

  Future<void> _loadVehicle() async {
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
  }

  int get parsedVehicleId =>
      int.tryParse(vehicle?.vehicleId.toString() ?? "0") ?? 0;

  /// Readable label for mileage type
  String get _trackingLabel {
    switch (vehicle!.mileageType) {
      case 1: return "Hours";
      case 2: return "Distance";
      case 3: return "Both";
      default: return "-";
    }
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
            // ── Parent account ────────────────────────────────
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

            // ✅ Current Hours — only when Hours or Both
            if (vehicle!.mileageType == 1 ||
                vehicle!.mileageType == 3)
              _row(
                "Current Hours",
                vehicle!.currentHours != null
                    ? vehicle!.currentHours!.toStringAsFixed(0)
                    : '-',
              ),

            // ✅ Current KM — only when Distance or Both
            if (vehicle!.mileageType == 2 ||
                vehicle!.mileageType == 3)
              _row(
                "Current KM",
                vehicle!.currentMiles != null
                    ? vehicle!.currentMiles!.toStringAsFixed(0)
                    : '-',
              ),

            _row("Manufacturer", vehicle!.manufacturer ?? "-"),
            _row("Type", vehicle!.typeName ?? "-"),
            _row("Model", vehicle!.modelName ?? "-"),
            _row("Tyre Size", vehicle!.tireSize ?? "-"),
            _row(
              "Removal Tread",
              vehicle!.removalTread != null
                  ? vehicle!.removalTread!.toStringAsFixed(0)
                  : '-',
            ),
            _row("Vehicle Comments",
                vehicle!.severityComments ?? "-"),

            const SizedBox(height: 20),
            const Text("Vehicle Diagram"),

            Obx(() {
              final response = c.inspectionResponse.value;
              if (response == null) {
                return const Center(child: Text(""));
              }
              return VehicleDiagramForView(
                tires: c.tires,
                vehicleId: parsedVehicleId,
                axleConfig: vehicle?.axleConfig ?? "22",
              );
            }),

            const SizedBox(height: 20),

            // ✅ Pressure rows — only shown when relevant
            if (vehicle!.mileageType != 2)
              _row(
                "Recommended Pressure for Axel1",
                vehicle!.recommendedPressure != null
                    ? "${vehicle!.recommendedPressure!.toStringAsFixed(0)} PSI"
                    : "-",
              ),
            if (vehicle!.mileageType != 2)
              _row(
                "Recommended Pressure for Axel2",
                vehicle!.recommendedPressure != null
                    ? "${vehicle!.recommendedPressure!.toStringAsFixed(0)} PSI"
                    : "-",
              ),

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
              Get.to(() => VehicleInspeView(),
                  arguments: vehicle?.vehicleId);
            },
            child: const Center(
              child: Text("Inspect",
                  style: TextStyle(
                      fontSize: 16,
                      color: Colors.white,
                      fontWeight: FontWeight.w600)),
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
          Text(value,
              style:
              const TextStyle(fontSize: 20, color: Colors.black87)),
        ],
      ),
    );
  }
}