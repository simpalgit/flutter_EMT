import 'package:emtrack/inspection/vehicle_inspe_controller.dart';
import 'package:emtrack/controllers/search_install_tire_controller.dart';
import 'package:emtrack/models/install_tyre_model.dart';
import 'package:emtrack/services/inspection_service.dart'; // ✅ NEW
import 'package:emtrack/services/master_data_service.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../models/tyre_model.dart';
import '../services/tyre_service.dart';
import '../services/install_tyre_service.dart';
import '../utils/app_snackbar.dart';
import '../utils/hive_prefe.dart';
import '../utils/secure_storage.dart';

class InstallTyreController extends GetxController {
  final tyreService     = TyreService();
  final picker          = ImagePicker();
  final _masterService  = MasterDataService();
  final _installService = InstallTyreService();
  final _inspectionService = InspectionService(); // ✅ NEW
  final RxString lastInspectionDateStr = 'N/A'.obs;
  final RxString pressureUnit    = 'PSI'.obs;
  final RxString measurementUnit = '/32nds'.obs;
  final RxString kmMilesLabel    = 'KM'.obs;

  final RxBool isSubmitting     = false.obs;
  final RxBool isInitialLoading = false.obs;

  Rx<InstallTireModel> model = InstallTireModel().obs;

  final wearConditionsList   = <String>[].obs;
  final wearConditionsIdList = <int>[].obs;
  final RxInt selectedWearConditionsId = 0.obs;
  final wearConditionsId = TextEditingController();

  final casingConditionList   = <String>[].obs;
  final casingConditionIdList = <int>[].obs;
  final RxInt selectedCasingConditionId = 0.obs;
  final casingConditionsId = TextEditingController();

  final dispositionList   = <String>[].obs;
  final dispositionIdList = <int>[].obs;
  final RxInt installedDispositionId = 0.obs;

  RxList<TyreModel> tyreList = <TyreModel>[].obs;
  RxDouble avgTread          = 0.0.obs;
  final RxString vehicleNumber = ''.obs;

  double safeOriginalTread = 140.0;
  double safeRemoveAt      = 0.0;

  final commentsController        = TextEditingController();
  final previousCommentController = TextEditingController(text: 'List Of Previous Comments');
  final airPressureController = TextEditingController();

  double _sanitizeTread(double? v, double fallback) {
    if (v == null || v <= 0 || v > 100) return fallback;
    return v;
  }

  double _sanitizePressure(double? v) {
    if (v == null || v < 0 || v > 500) return 0.0;
    return v;
  }

  String clean(dynamic val) {
    if (val == null) return '';
    final d = double.tryParse(val.toString());
    if (d == null) return val.toString();
    return d == d.truncateToDouble() ? d.toInt().toString() : d.toString();
  }

  @override
  void onInit() {
    super.onInit();
    _loadPreferences();

    final args = Get.arguments ?? {};
    print('📦 InstallTyre args => $args');

    final int    vId            = args['vehicleId']       ?? 0;
    final String vNumber        = args['vehicleNumber']   ?? '';
    final String wheelPos       = args['wheelPosition']   ?? '';
    final int    tId            = args['tireId']          ?? 0;
    final String serialNo       = args['serialNo']        ?? '';
    final String inspectionDate = args['inspectionDate']  ?? '';

    // ✅ Previous screen se turant values lo
    final double outsideTread    = (args['outsideTread']    ?? 0.0).toDouble();
    final double insideTread     = (args['insideTread']     ?? 0.0).toDouble();
    final double currentPressure = (args['currentPressure'] ?? 0.0).toDouble();
    final double avgTreadVal     = double.parse(
      ((outsideTread + insideTread) / 2).toStringAsFixed(2),
    );

    vehicleNumber.value = vNumber;

    // ✅ Turant sahi values set ho jayengi — 0ms wait
    model.update((m) {
      m!.vehicleId        = vId;
      m.wheelPosition     = wheelPos;
      m.tireId            = tId;
      m.tireSerialNo      = serialNo;
      m.outsideTread      = outsideTread;
      m.insideTread       = insideTread;
      m.currentPressure   = currentPressure;
      m.currentTreadDepth = avgTreadVal;
    });

    // ✅ AirPressure controller turant set
    airPressureController.text = clean(currentPressure);
    commentsController.text = model.value.comments ?? '';

    if (tId > 0 && serialNo.isNotEmpty) {
      tyreList.assignAll([
        TyreModel(
          tireId:       tId,
          tireSerialNo: serialNo,
        ),
      ]);
    }

    if (inspectionDate.isNotEmpty) {
      try {
        final parsed = DateTime.parse(inspectionDate);
        final day    = parsed.day.toString().padLeft(2, '0');
        final month  = parsed.month.toString().padLeft(2, '0');
        final year   = parsed.year.toString();
        lastInspectionDateStr.value = '$day/$month/$year';

      } catch (_) {
        lastInspectionDateStr.value = 'No Record';
      }
    } else {
      lastInspectionDateStr.value = 'No Record';
    }

    // onInit mein last mein:
    loadMasterData();
    if (tId > 0) _loadTyreFromApi(tId); // background update
  }
// ✅ YE NEW METHOD BANAO
  Future<void> _initWithData(int tireId) async {
    await _loadTyreFromApi(tireId); // data pehle aaye
    // ab values already set hain, UI turant sahi dikhega
  }

  void _loadPreferences() {
    final savedPressure = HivePref.get<String>('pref_pressure');
    if (savedPressure != null && savedPressure.isNotEmpty) {
      pressureUnit.value = savedPressure.toUpperCase();
    }

    final savedMeasurement = HivePref.get<String>('pref_measurement');
    if (savedMeasurement != null && savedMeasurement.isNotEmpty) {
      measurementUnit.value =
      savedMeasurement.toLowerCase() == 'metric' ? 'mm' : '/32nds';
      kmMilesLabel.value =
      savedMeasurement.toLowerCase() == 'metric' ? 'KM' : 'Miles';
    }
  }

  void onAirPressureChanged(String value) {
    double? parsed = double.tryParse(value);
    if (parsed != null) {
      model.value.currentPressure = parsed;
    }
  }

  void incAir() {
    model.update((m) {
      m!.currentPressure++;
      airPressureController.text = clean(m.currentPressure);
    });
  }

  void decAir() {
    model.update((m) {
      if (m!.currentPressure > 0) {
        m.currentPressure--;
        airPressureController.text = clean(m.currentPressure);
      }
    });
  }

  void incOutside() => model.update((m) { m!.outsideTread++; _avg(m); });
  void decOutside() => model.update((m) {
    if (m!.outsideTread > 0) m.outsideTread--;
    _avg(m);
  });
  void incInside()  => model.update((m) { m!.insideTread++; _avg(m); });
  void decInside()  => model.update((m) {
    if (m!.insideTread > 0) m.insideTread--;
    _avg(m);
  });

  void _avg(InstallTireModel m) {
    m.currentTreadDepth = double.parse(
        ((m.outsideTread + m.insideTread) / 2).toStringAsFixed(2));
  }

  Future<void> _loadTyreFromApi(int tireId) async {
    if (tireId <= 0) return;
    try {
      final tyres = await tyreService.getTyresById(tireId);
      tyreList..clear()..addAll(tyres);

      if (tyreList.isNotEmpty) {
        final t = tyreList.first;

        // ✅ Sirf tab update karo jab API se actual value aaye
        final double outside  = _sanitizeTread(t.outsideTread, 0.0);
        final double inside   = _sanitizeTread(t.insideTread,  0.0);
        final double pressure = _sanitizePressure(t.currentPressure);

        model.update((m) {
          if (outside > 0)  m!.outsideTread   = outside;
          if (inside  > 0)  m!.insideTread    = inside;
          if (pressure > 0) m!.currentPressure = pressure;

          // Average recalculate karo
          m!.currentTreadDepth = double.parse(
            ((m.outsideTread + m.insideTread) / 2).toStringAsFixed(2),
          );
        });

        if (pressure > 0) {
          airPressureController.text = clean(model.value.currentPressure);
        }
      }
    } catch (e) {
      print('⚠️ API load failed: $e');
    }
  }  Future<void> loadMasterData() async {
    try {
      final data = await _masterService.fetchMasterData();

      wearConditionsList.assignAll(
        (data['wearConditions'] as List)
            .map((e) => e['wearConditionName'].toString().toUpperCase())
            .toSet().toList(),
      );
      wearConditionsIdList.assignAll(
        (data['wearConditions'] as List)
            .map((e) => e['wearConditionId'] as int)
            .toSet().toList(),
      );

      casingConditionList.assignAll(
        (data['casingCondition'] as List)
            .map((e) => e['casingConditionName'].toString().toUpperCase())
            .toSet().toList(),
      );
      casingConditionIdList.assignAll(
        (data['casingCondition'] as List)
            .map((e) => e['casingConditionId'] as int)
            .toSet().toList(),
      );

      if (wearConditionsIdList.isNotEmpty) selectedWearConditionsId.value = wearConditionsIdList.first;
      if (casingConditionIdList.isNotEmpty) selectedCasingConditionId.value = casingConditionIdList.first;

      dispositionList.assignAll(
        (data['tireDispositions'] as List)
            .map((e) => e['dispositionName'].toString().toUpperCase())
            .toList(),
      );
      dispositionIdList.assignAll(
        (data['tireDispositions'] as List)
            .map((e) => e['dispositionId'] as int)
            .toList(),
      );

      for (var d in data['tireDispositions']) {
        if (d['dispositionName'].toString().toLowerCase() == 'installed') {
          installedDispositionId.value = d['dispositionId'];
          break;
        }
      }

      if (installedDispositionId.value == 0) installedDispositionId.value = 2;
    } catch (e) {
      print('❌ Master data error: $e');
      installedDispositionId.value = 2;
    }
  }

  // =========================================================
  // SUBMIT — API success → navigate | API fail → Hive save
  // =========================================================
  Future<void> submit() async {
    if (isSubmitting.value) return;
    if (isInitialLoading.value) {
      Get.snackbar(
        'Please Wait',
        'Tyre data still loading, please wait a moment and try again...',
        backgroundColor: Colors.orange,
        colorText: Colors.white,
        snackPosition: SnackPosition.TOP,
        duration: const Duration(seconds: 3),
      );
      return;
    }

    isSubmitting.value = true;

    try {
      final m = model.value;

      if ((m.tireId ?? 0) <= 0) {
        Get.snackbar('Error', 'Please select a tyre from inventory',
            backgroundColor: Colors.red, colorText: Colors.white);
        return;
      }

      if ((m.wheelPosition ?? '').trim().isEmpty) {
        Get.snackbar('Error', 'Wheel position missing',
            backgroundColor: Colors.red, colorText: Colors.white);
        return;
      }

      final tyreData = tyreList.isNotEmpty ? tyreList.first : null;

      final double outside = _sanitizeTread(m.outsideTread, 1.0);
      final double inside  = _sanitizeTread(m.insideTread,  1.0);
      final double middle  = double.parse(((outside + inside) / 2).toStringAsFixed(2));

      final String tireSerialNo = (m.tireSerialNo ?? '').isNotEmpty
          ? m.tireSerialNo!
          : (tyreData?.tireSerialNo ?? '');

      final String wheelPos = m.wheelPosition!.trim().toUpperCase();

      final locationIdStr      = await SecureStorage.getLocationId();
      final parentAccountIdStr = await SecureStorage.getParentAccountId();
      final accountName        = await SecureStorage.getParentAccountName() ?? '';
      final locationName       = await SecureStorage.getLocationName() ?? '';
      final requestorName      = await SecureStorage.getUserProfileName() ?? '';

      final int locationId      = int.tryParse(locationIdStr ?? '0') ?? 0;
      final int parentAccountId = int.tryParse(parentAccountIdStr ?? '0') ?? 0;

      double vehicleHours = 0.0;
      double vehicleMiles = 0.0;
      try {
        final vehicleCtrl = Get.find<VehicleInspeController>();
        final mileageType = vehicleCtrl.mileageType.value;
        final bool trackHours = mileageType == '1' || mileageType == '3' ||
            mileageType == 'Hours' || mileageType == 'Both';
        final bool trackMiles = mileageType == '2' || mileageType == '3' ||
            mileageType == 'Distance' || mileageType == 'Both';
        vehicleHours = trackHours ? (double.tryParse(vehicleCtrl.hoursCtrl.text) ?? 0.0) : 0.0;
        vehicleMiles = trackMiles ? (double.tryParse(vehicleCtrl.kmCtrl.text) ?? 0.0) : 0.0;
      } catch (e) {
        print('⚠️ VehicleInspeController not found, using 0: $e');
      }

      final payload = <String, dynamic>{
        'action':            'Install',
        'inspectionDate':    DateTime.now().toIso8601String(),
        'wheelPosition':     wheelPos,
        'tireId':            m.tireId!,
        'inspectionId':      0,
        'currentHours':      vehicleHours,
        'currentTreadDepth': middle,
        'currentMiles':      vehicleMiles,
        'tireSerialNo':      tireSerialNo,
        'vehicleId':         m.vehicleId ?? 0,
        'locationId':        locationId,
        'parentAccountId':   parentAccountId,
        'currentPressure':   _sanitizePressure(m.currentPressure),
        'rimDispositionId':  0,
        'pressureType':      'C',
        'casingConditionId': selectedCasingConditionId.value,
        'brandNo':           tyreData?.brandNo ?? '',
        'wearConditionId':   selectedWearConditionsId.value,
        'comments':          commentsController.text.trim(),
        'outsideTread':      outside,
        'insideTread':       inside,
        'middleTread':       middle,
        'dispositionId':     installedDispositionId.value,
        'percentageWorn':    tyreData?.percentageWorn ?? 0.0,
        'originalTread':     safeOriginalTread,
        'removeAt':          safeRemoveAt,
        'hoursAdjustToTire': 0.0,
        'milesAdjustToTire': 0.0,
        'isMobInstall':      true,
        'imagesLocation':    '',
        'removalReasonId':   0,
        'mountedRimId':      0,
      };

      // ─── API call — service handles offline automatically ──────────────────
      try {
        await _installService.submitInspection(payload);

        // ✅ API success
        _updateDiagram(
          m:            m,
          tyreData:     tyreData,
          tireSerialNo: tireSerialNo,
          outside:      outside,
          inside:       inside,
          middle:       middle,
          wheelPos:     wheelPos,
        );

        Get.back();
        Get.back();

        AppSnackbar.success(
          'Tire with Serial No: $tireSerialNo Installed successfully on Vehicle $vehicleNumber',
          title: 'Tire Installed Successfully',
        );
      } catch (e) {
        final isOffline = e.toString().contains('Saved offline');
        Get.back();
        Get.back();

        if (isOffline) {
          // 📦 Offline queue mein save ho gaya
          Get.snackbar(
            'Saved Offline',
            'Install saved locally. Will sync when internet available.',
            snackPosition: SnackPosition.BOTTOM,
            backgroundColor: Colors.orange.shade700,
            colorText: Colors.white,
            duration: const Duration(seconds: 4),
          );
        } else {
          rethrow;
        }
      }
    } catch (e) {
      print('❌ Install error: $e');
      Get.back();
      Get.back();
      Get.snackbar(
        'Install Failed',
        'This tire could not be installed. It may already be in use on another vehicle, or a server error occurred.',
        backgroundColor: Colors.red,
        colorText: Colors.white,
        snackPosition: SnackPosition.TOP,
        duration: const Duration(seconds: 5),
      );
    } finally {
      isSubmitting.value = false;
    }
  }

  void _updateDiagram({
    required InstallTireModel m,
    required TyreModel?       tyreData,
    required String           tireSerialNo,
    required double           outside,
    required double           inside,
    required double           middle,
    required String           wheelPos,
  }) {
    try {
      final vehicleCtrl = Get.find<VehicleInspeController>();

      final localTyre = TyreModel(
        tireId:            m.tireId,
        tireSerialNo:      tireSerialNo,
        wheelPosition:     wheelPos,
        currentTreadDepth: middle,
        outsideTread:      outside,
        insideTread:       inside,
        currentPressure:   _sanitizePressure(m.currentPressure),
        currentHours:      tyreData?.currentHours ?? 0.0,
        currentMiles:      tyreData?.currentMiles ?? 0.0,
        percentageWorn:    tyreData?.percentageWorn ?? 0.0,
        originalTread:     tyreData?.originalTread ?? safeOriginalTread,
        sizeName:          tyreData?.sizeName ?? '',
        typeName:          tyreData?.typeName ?? '',
        manufacturerName:  tyreData?.manufacturerName ?? '',
        dispositionId:     installedDispositionId.value,
        casingConditionId: selectedCasingConditionId.value,  // ✅ already tha
        wearConditionId:   selectedWearConditionsId.value,   // ✅ already tha
        comments:          commentsController.text.trim(),   // ✅ YEH ADD KARO
      );
      vehicleCtrl.addInstalledTyreLocally(localTyre);
    } catch (e) {
      print('⚠️ VehicleInspeController not found: $e');
    }
  }

  @override
  void onClose() {
    commentsController.dispose();
    previousCommentController.dispose();
    wearConditionsId.dispose();
    casingConditionsId.dispose();
    airPressureController.dispose();
    super.onClose();
  }
}