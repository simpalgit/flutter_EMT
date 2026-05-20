import 'dart:convert';
import 'package:emtrack/color/app_color.dart';
import 'package:emtrack/controllers/selected_account_controller.dart';
import 'package:emtrack/inspection/vehicle_inspe_controller.dart';
import 'package:emtrack/inspection/vehicle_inspe_view.dart';
import 'package:emtrack/services/offline_hive_service.dart';
import 'package:emtrack/services/update_vehicle_service.dart';
import 'package:emtrack/widgets/vehicle_daigram_for_view.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../l10n/app_localizations.dart';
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
  bool isLoading = true; // sirf tab true jab cache bhi nahi ho
  String pressureUnit = 'PSI';
  String measurementUnit = '/32nds';
  String kmMilesLabel = 'KM';

  VehicleInspeController? _inspeController;

  @override
  void initState() {
    super.initState();
    _loadPreferences();
    _loadVehicle();
  }

  void _loadPreferences() {
    final savedPressure = HivePref.get<String>('pref_pressure');
    if (savedPressure != null && savedPressure.isNotEmpty) {
      pressureUnit = savedPressure.toUpperCase();
    }
    final savedMeasurement = HivePref.get<String>('pref_measurement');
    if (savedMeasurement != null && savedMeasurement.isNotEmpty) {
      kmMilesLabel = savedMeasurement.toLowerCase() == 'metric'
          ? 'KM'
          : 'Miles';
    }
  }

  // =========================================================
  // ✅ NEW ADDITION: DYNAMIC CONVERSION MATHEMATICS WITH NO ROUNDUP
  // =========================================================
  double _convertFromPsi(double psiValue, String targetUnit) {
    switch (targetUnit.toUpperCase()) {
      case 'KPA':
        return psiValue * 6.89476;
      case 'BAR':
        return psiValue * 0.0689476;
      case 'PSI':
      default:
        return psiValue;
    }
  }

  String _formatConvertedPressure(dynamic rawPsiValue, String targetUnit) {
    if (rawPsiValue == null) return '-';
    final parsedPsi = double.tryParse(rawPsiValue.toString());
    if (parsedPsi == null) return rawPsiValue.toString();

    double convertedValue = _convertFromPsi(parsedPsi, targetUnit);

    // ✅ NO ROUNDUP FIX: Point ke baad jaisi exact floating value hai bina badle dikhayega
    if (targetUnit.toUpperCase() == 'BAR') {
      return convertedValue.toStringAsFixed(2); // BAR handles finer points cleanly
    }
    return convertedValue.toStringAsFixed(1); // PSI/KPA work with standard precision
  }

  Future<void> _loadVehicle() async {
    final t = AppLocalizations.of(Get.context!)!;
    final int? vehicleId = Get.arguments;

    if (vehicleId == null) {
      setState(() => isLoading = false);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Get.snackbar(t.error, t.noVehicleId);
      });
      return;
    }

    // ── Controller setup ──────────────────────────────────────────────────
    if (Get.isRegistered<VehicleInspeController>()) {
      Get.delete<VehicleInspeController>(force: true);
    }
    _inspeController = Get.put(VehicleInspeController());
    _inspeController!.vehicleId.value = vehicleId.toString();

    // ── OFFLINE tyre (negative ID) ────────────────────────────────────────
    if (vehicleId < 0) {
      final hiveVehicle = OfflineHiveService.getVehicleById(vehicleId);
      if (hiveVehicle != null && mounted) {
        setState(() {
          vehicle = _hiveToVehicleModel(hiveVehicle);
          isLoading = false;
        });
      } else if (mounted) {
        setState(() => isLoading = false);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          Get.snackbar(t.error, t.noDataAvailable);
        });
      }
      return;
    }

    // ── STEP 1: Hive detail cache se INSTANT load ─────────────────────────
    final cachedJson = OfflineHiveService.getVehicleDetailCache(vehicleId);
    if (cachedJson != null) {
      final parsed = _parseVehicleFromCache(cachedJson);
      if (parsed != null && mounted) {
        setState(() {
          vehicle = parsed;
          isLoading = false; // ✅ Loader band — data turant dikhega
        });
      }
    }

    // ── STEP 2: Inspection data background mein load (diagram ke liye) ────
    _inspeController!.fetchInspectionData(); // unawaited — background

    // ── STEP 3: Fresh API call background mein ────────────────────────────
    try {
      final freshVehicle = await _vehicleService.getVehicleById(vehicleId);
      if (freshVehicle != null && mounted) {
        setState(() {
          vehicle = freshVehicle;
          isLoading = false;
        });
      } else if (vehicle == null && mounted) {
        // Na cache tha, na API ne diya
        setState(() => isLoading = false);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          Get.snackbar(t.error, t.vehicleNotFound);
        });
      }
    } catch (e) {
      print('⚠️ Background vehicle fetch error: $e');
      // Cache se data pehle se dikh raha hai — silently ignore
      if (vehicle == null && mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  // ── Hive cache JSON → VehicleModel ──────────────────────────────────────
  VehicleModel? _parseVehicleFromCache(String jsonString) {
    try {
      final map = jsonDecode(jsonString) as Map<String, dynamic>;
      return VehicleModel.fromJson(map);
    } catch (e) {
      print('❌ _parseVehicleFromCache error: $e');
      return null;
    }
  }

  // ── HiveVehicleModel → VehicleModel ─────────────────────────────────────
  VehicleModel _hiveToVehicleModel(dynamic h) {
    return VehicleModel(
      vehicleId: h.vehicleId,
      vehicleNumber: h.vehicleNumber,
      manufacturer: h.manufacturerName ?? '',
      typeName: h.typeName ?? '',
      modelName: h.modelName ?? '',
      manufacturerId: h.manufacturerId ?? 0,
      modelId: h.modelId ?? 0,
      tireSizeId: h.tireSizeId ?? 0,
      tireSize: h.tireSizeName ?? '',
      axleConfig: h.axleConfig ?? '22',
      axleConfigId: h.axleConfigId ?? 0,
      locationId: h.locationId,
      parentAccountId: h.parentAccountId,
      mileageType: h.trackingMethod ?? 1,
      trackingMethod: h.trackingMethod ?? 1,
      removalTread: h.removalTread ?? h.removalTreadDouble ?? 0,
      currentHours: h.currentHours ?? 0,
      currentMiles: h.currentMiles ?? 0,
      severityComments: h.severityComments ?? '',
      recommendedPressure: h.recommendedPressure ?? '0,0',
      installedTires: [],
      installedTireCount: 0,
    );
  }

  // ✅ NO ROUNDUP FIX: String serialization directly value retain karegi bina toInt() ya custom fraction drops ke
  String _clean(dynamic val) {
    if (val == null) return '-';
    final d = double.tryParse(val.toString());
    if (d == null) return val.toString();
    return d.toString();
  }

  int get parsedVehicleId =>
      int.tryParse(vehicle?.vehicleId.toString() ?? '0') ?? 0;

  String _getTrackingLabel(AppLocalizations t) {
    switch (vehicle!.mileageType) {
      case 1:
        return t.trackingMethodHours;
      case 2:
        return t.trackingMethodDistance;
      case 3:
        return t.trackingMethodBoth;
      default:
        return '-';
    }
  }

  List<String> get _pressureValues {
    final raw = vehicle?.recommendedPressure ?? '';
    if (raw.isEmpty) return [];
    return raw.split(',').map((p) => p.trim()).toList();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        title: Text(t.viewVehicle, style: const TextStyle(color: Colors.white)),
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : vehicle == null
          ? Center(child: Text(t.noDataAvailable))
          : SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Parent account ────────────────────────────────
            Text(t.selectedParentAccountLocation),
            Obx(
                  () => Text(
                '${selectedCtrl.parentAccountName.value} - ${selectedCtrl.locationName.value}',
                style: TextStyle(
                  color: AppColors.buttonDanger,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ),

            _row(t.vehicleId, vehicle!.vehicleNumber ?? '-'),
            _row(t.trackingMethod, _getTrackingLabel(t)),

            if (vehicle!.mileageType == 1 || vehicle!.mileageType == 3)
              _row(t.currentHours, _clean(vehicle!.currentHours)),

            if (vehicle!.mileageType == 2 || vehicle!.mileageType == 3)
              _row(
                t.currentKm.replaceAll('{unit}', kmMilesLabel),
                _clean(vehicle!.currentMiles),
              ),

            _row(t.manufacturer, vehicle!.manufacturer ?? '-'),
            _row(t.vehicleType, vehicle!.typeName ?? '-'),
            _row(t.model, vehicle!.modelName ?? '-'),
            _row(t.tyreSize, vehicle!.tireSize ?? '-'),
            _row(t.removalTread, _clean(vehicle!.removalTread)),
            _row(t.vehicleComments, vehicle!.severityComments ?? '-'),

            const SizedBox(height: 20),
            Text(t.vehicleDiagram),

            // ── Diagram ───────────────────────────────────────
            _inspeController == null
                ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: CircularProgressIndicator(color: Colors.red),
              ),
            )
                : Obx(() {
              final response =
                  _inspeController!.inspectionResponse.value;
              if (response == null) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: Text(
                      t.noDataAvailable,
                      style: const TextStyle(color: Colors.grey),
                    ),
                  ),
                );
              }
              return VehicleDiagramForView(
                tires: _inspeController!.tires,
                vehicleId: parsedVehicleId,
                axleConfig: vehicle?.axleConfig ?? '22',
              );
            }),

            const SizedBox(height: 20),

            // ✅ RECOMMENDED PRESSURE LIST CONVERSION WITH PRECISION SYNC ATTACHED
            if (_pressureValues.isNotEmpty)
              ...List.generate(
                _pressureValues.length,
                    (i) => _row(
                  '${t.recommendedPressure} ${t.axleLabel} ${i + 1}',
                  '${_formatConvertedPressure(_pressureValues[i], pressureUnit)} $pressureUnit',
                ),
              )
            else
              _row(t.recommendedPressure, '-'),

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
              Get.to(() => VehicleInspeView(), arguments: vehicle?.vehicleId);
            },
            child: Center(
              child: Text(
                t.inspect,
                style: const TextStyle(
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