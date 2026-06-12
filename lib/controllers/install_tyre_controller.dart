import 'package:emtrack/inspection/vehicle_inspe_controller.dart';
import 'package:emtrack/controllers/search_install_tire_controller.dart';
import 'package:emtrack/controllers/all_vehicles_controller.dart';
import 'package:emtrack/models/all_vehicle_account_model.dart';
import 'package:emtrack/models/install_tyre_model.dart';
import 'package:emtrack/services/inspection_service.dart';
import 'package:emtrack/services/master_data_service.dart';
import 'package:emtrack/services/offline_hive_service.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../models/tyre_model.dart';
import '../services/tyre_service.dart';
import '../services/install_tyre_service.dart';
import '../utils/app_snackbar.dart';
import '../utils/hive_prefe.dart';
import '../utils/network_helper.dart';
import '../utils/secure_storage.dart';
import 'package:emtrack/utils/app_logger.dart';

class InstallTyreController extends GetxController {
  final tyreService = TyreService();
  final picker = ImagePicker();
  final _masterService = MasterDataService();
  final _installService = InstallTyreService();
  final inspectionService = InspectionService();

  final RxString lastInspectionDateStr = 'N/A'.obs;
  final RxString pressureUnit = 'PSI'.obs;
  final RxString measurementUnit = '/32nds'.obs;
  final RxString kmMilesLabel = 'KM'.obs;

  final RxBool isSubmitting = false.obs;
  final RxBool isInitialLoading = false.obs;
  final RxBool isOfflineTyre = false.obs;

  /// noOfTreadDepthReadings from location setting (Web Portal → Manage Location → Edit)
  /// 1 = Only Outside, 2 = Outside + Inside, 3 = Outside + Middle + Inside
  final RxInt noOfTreadDepthReadings = 3.obs;

  Rx<InstallTireModel> model = InstallTireModel().obs;

  final wearConditionsList = <String>[].obs;
  final wearConditionsIdList = <int>[].obs;
  final RxInt selectedWearConditionsId = 0.obs;
  final wearConditionsId = TextEditingController();

  final casingConditionList = <String>[].obs;
  final casingConditionIdList = <int>[].obs;
  final RxInt selectedCasingConditionId = 0.obs;
  final casingConditionsId = TextEditingController();

  final dispositionList = <String>[].obs;
  final dispositionIdList = <int>[].obs;
  final RxInt installedDispositionId = 0.obs;

  RxList<TyreModel> tyreList = <TyreModel>[].obs;
  RxDouble avgTread = 0.0.obs;
  final RxString vehicleNumber = ''.obs;

  double safeOriginalTread = 140.0;
  double safeRemoveAt = 0.0;

  final commentsController = TextEditingController();
  final previousCommentController = TextEditingController();
  final airPressureController = TextEditingController();

  // ✅ Still Relevant checkbox state — same as old Ionic app & inspect_tyre_controller
  final RxBool stillRelevant = false.obs;

  /// Toggle stillRelevant checkbox.
  /// When checked → previous comments copy hote hain comments field mein
  /// Submit pe: stillRelevant ? prevComments : typed comments use hoga
  void previousCommentsOnChange() {
    stillRelevant.value = !stillRelevant.value;
  }

  // ✅ NEW: Tread TextEditingControllers — user directly type kar sake
  final outsideTreadController = TextEditingController();
  final middleTreadController = TextEditingController();
  final insideTreadController = TextEditingController();

  String _formatDate(DateTime dt) {
    return "${dt.day.toString().padLeft(2, '0')}-"
        "${dt.month.toString().padLeft(2, '0')}-"
        "${dt.year}";
  }

  String _parseDateStr(String raw) {
    try {
      final parsed = DateTime.parse(raw);
      return _formatDate(parsed);
    } catch (_) {
      return raw;
    }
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
  void onInit() async {
    super.onInit();
    _loadPreferences();

    final args = Get.arguments ?? {};
    final int vId = args['vehicleId'] ?? 0;
    final String vNumber = args['vehicleNumber'] ?? '';
    final String wheelPos = args['wheelPosition'] ?? '';
    final int tId = args['tireId'] ?? 0;
    final String serialNo = args['serialNo'] ?? '';
    final String inspectionDate = args['inspectionDate'] ?? '';

    final double outsideTread =
        (args['outsideTread'] as num?)?.toDouble() ?? 0.0;
    final double middleTread =
        (args['middleTread'] as num?)?.toDouble() ?? 0.0;
    final double insideTread =
        (args['insideTread'] as num?)?.toDouble() ?? 0.0;
    final double currentPressure =
        (args['currentPressure'] as num?)?.toDouble() ?? 0.0;

    final double currentTreadDepth =
        (args['currentTreadDepth'] as num?)?.toDouble() ?? middleTread;

    final double currentHours =
        (args['currentHours'] as num?)?.toDouble() ?? 0.0;
    final double currentMiles =
        (args['currentMiles'] as num?)?.toDouble() ?? 0.0;

    final String manufacturerName = args['manufacturerName'] ?? '';
    final String sizeName = args['sizeName'] ?? '';
    final String typeName = args['typeName'] ?? '';
    final String brandNo = args['brandNo'] ?? '';
    final String dispositionName = args['dispositionName'] ?? '';
    final int dispositionId = args['dispositionId'] ?? 0;
    final int dispositionGroupId = args['dispositionGroupId'] ?? 0;

    final double originalTread =
        (args['originalTread'] as num?)?.toDouble() ?? 0.0;
    final double removeAt = (args['removeAt'] as num?)?.toDouble() ?? 0.0;

    if (originalTread > 0) safeOriginalTread = originalTread;
    if (removeAt > 0) safeRemoveAt = removeAt;

    isOfflineTyre.value =
        args['isOfflineTyre'] ?? (tId <= 0 && serialNo.isNotEmpty);

    AppLogger.d(
        '🔍 InstallTyre Args => tireId: $tId | serialNo: $serialNo | vehicleId: $vId | middleTread: $middleTread | currentTreadDepth: $currentTreadDepth');

    // ✅ FIX: Teeno values available hain toh proper average lo
    // Pehle sirf middleTread return hota tha — jo galat tha (4rfgg case: o=122 m=55 i=44 → 55 aata tha, sahi 73.3 hona chahiye)
    final double avgTreadVal = () {
      if (currentTreadDepth > 0) return currentTreadDepth;

      // Available values count karo
      final List<double> available = [];
      if (outsideTread > 0) available.add(outsideTread);
      if (middleTread > 0) available.add(middleTread);
      if (insideTread > 0) available.add(insideTread);

      if (available.isEmpty) return 0.0;

      final sum = available.fold(0.0, (a, b) => a + b);
      return double.parse((sum / available.length).toStringAsFixed(2));
    }();

    vehicleNumber.value = vNumber;

    model.update((m) {
      m!.vehicleId = vId;
      m.wheelPosition = wheelPos;
      m.tireId = tId;
      m.tireSerialNo = serialNo;
      m.outsideTread = outsideTread > 0 ? outsideTread : avgTreadVal;
      m.middleTread = middleTread > 0 ? middleTread : avgTreadVal;
      m.insideTread = insideTread > 0 ? insideTread : avgTreadVal;
      m.currentPressure = currentPressure;
      m.currentTreadDepth = avgTreadVal;
      m.currentHours = currentHours;
      m.currentMiles = currentMiles;
    });

    // TextControllers initial values set karo
    outsideTreadController.text = clean(model.value.outsideTread);
    middleTreadController.text = clean(model.value.middleTread);
    insideTreadController.text = clean(model.value.insideTread);
    airPressureController.text = clean(currentPressure);
    commentsController.text = model.value.comments ?? '';

    if (tId > 0 || serialNo.isNotEmpty) {
      tyreList.assignAll([
        TyreModel(
          tireId: tId > 0 ? tId : null,
          tireSerialNo: serialNo,
          outsideTread: model.value.outsideTread,
          middleTread: model.value.middleTread,
          insideTread: model.value.insideTread,
          currentPressure: currentPressure,
          currentTreadDepth: avgTreadVal,
          currentHours: currentHours,
          currentMiles: currentMiles,
          manufacturerName: manufacturerName,
          sizeName: sizeName,
          typeName: typeName,
          brandNo: brandNo,
          dispositionName: dispositionName,
          dispositionId: dispositionId,
          dispositionGroupId: dispositionGroupId,
          originalTread: originalTread > 0 ? originalTread : null,
          removeAt: removeAt > 0 ? removeAt : null,
        ),
      ]);
    }

    if (args['inspectionDate'] == null || inspectionDate.isEmpty) {
      lastInspectionDateStr.value = _formatDate(DateTime.now());
    } else {
      lastInspectionDateStr.value = _parseDateStr(inspectionDate);
    }

    // Load noOfTreadDepthReadings from SecureStorage (set by Web Portal → Manage Location)
    noOfTreadDepthReadings.value = SecureStorage.getNoOfTreadDepthReadings();

    loadMasterData();

    final online = await NetworkHelper.hasInternet();
    if (online && tId > 0) {
      _loadTyreFromApi(tId);
    }

    Future.microtask(() => model.refresh());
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
    final parsed = double.tryParse(value);
    if (parsed != null) model.value.currentPressure = parsed;
  }

  // =========================================================
  // ✅ TREAD onChange HANDLERS — user type kare toh model update ho
  // =========================================================
  void onOutsideTreadChanged(String value) {
    final val = double.tryParse(value) ?? 0.0;
    model.update((m) {
      m!.outsideTread = val;
      _avg(m);
    });
  }

  void onMiddleTreadChanged(String value) {
    final val = double.tryParse(value) ?? 0.0;
    model.update((m) {
      m!.middleTread = val;
      _avg(m);
    });
  }

  void onInsideTreadChanged(String value) {
    final val = double.tryParse(value) ?? 0.0;
    model.update((m) {
      m!.insideTread = val;
      _avg(m);
    });
  }

  // =========================================================
  // ✅ INC/DEC — button press pe controller text bhi sync ho
  // =========================================================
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

  void incOutside() => model.update((m) {
    m!.outsideTread++;
    outsideTreadController.text = clean(m.outsideTread);
    _avg(m);
  });

  void decOutside() => model.update((m) {
    if (m!.outsideTread > 0) m.outsideTread--;
    outsideTreadController.text = clean(m.outsideTread);
    _avg(m);
  });

  void incMiddle() => model.update((m) {
    m!.middleTread++;
    middleTreadController.text = clean(m.middleTread);
    _avg(m);
  });

  void decMiddle() => model.update((m) {
    if (m!.middleTread > 0) m.middleTread--;
    middleTreadController.text = clean(m.middleTread);
    _avg(m);
  });

  void incInside() => model.update((m) {
    m!.insideTread++;
    insideTreadController.text = clean(m.insideTread);
    _avg(m);
  });

  void decInside() => model.update((m) {
    if (m!.insideTread > 0) m.insideTread--;
    insideTreadController.text = clean(m.insideTread);
    _avg(m);
  });

  void _avg(InstallTireModel m) {
    final count = noOfTreadDepthReadings.value;
    double avg;
    if (count == 1) {
      avg = m.outsideTread;
    } else if (count == 2) {
      avg = (m.outsideTread + m.insideTread) / 2;
    } else {
      final mid = m.middleTread;
      avg = mid > 0
          ? (m.outsideTread + mid + m.insideTread) / 3
          : (m.outsideTread + m.insideTread) / 2;
    }
    m.currentTreadDepth = double.parse(avg.toStringAsFixed(2));
  }

  Future<void> _loadTyreFromApi(int tireId) async {
    if (tireId <= 0) return;

    final online = await NetworkHelper.hasInternet();
    if (!online) {
      AppLogger.d('⚠️ Offline — using args data for tire $tireId');
      return;
    }

    try {
      final tyres = await tyreService.getTyresById(tireId);
      if (tyres.isEmpty) return;

      final t = tyres.first;
      tyreList
        ..clear()
        ..addAll(tyres);

      final double apiOutside = t.outsideTread ?? 0.0;
      final double apiMiddle = t.middleTread ?? 0.0;
      final double apiInside = t.insideTread ?? 0.0;
      final double apiPressure = t.currentPressure ?? 0.0;
      final double apiHours = t.currentHours ?? 0.0;
      final double apiMiles = t.currentMiles ?? 0.0;

      model.update((m) {
        if (apiOutside > 0) m!.outsideTread = apiOutside;
        if (apiMiddle > 0) m!.middleTread = apiMiddle;
        if (apiInside > 0) m!.insideTread = apiInside;
        if (apiPressure > 0) m!.currentPressure = apiPressure;
        if (apiHours > 0) m!.currentHours = apiHours;
        if (apiMiles > 0) m!.currentMiles = apiMiles;
        final mid = m!.middleTread;
        final avg = mid > 0
            ? (m.outsideTread + mid + m.insideTread) / 3
            : (m.outsideTread + m.insideTread) / 2;
        m.currentTreadDepth = double.parse(avg.toStringAsFixed(2));
      });

      outsideTreadController.text = clean(model.value.outsideTread);
      middleTreadController.text = clean(model.value.middleTread);
      insideTreadController.text = clean(model.value.insideTread);

      if (apiPressure > 0) {
        airPressureController.text = clean(model.value.currentPressure);
      }
    } catch (e) {
      AppLogger.d('⚠️ API load failed: $e — args data use hoga');
    }
  }

  Future<void> loadMasterData() async {
    try {
      final data = await _masterService.fetchMasterData();

      wearConditionsList.assignAll(
        (data['wearConditions'] as List)
            .map((e) => e['wearConditionName'].toString().toUpperCase())
            .toSet()
            .toList(),
      );
      wearConditionsIdList.assignAll(
        (data['wearConditions'] as List)
            .map((e) => e['wearConditionId'] as int)
            .toSet()
            .toList(),
      );

      casingConditionList.assignAll(
        (data['casingCondition'] as List)
            .map((e) => e['casingConditionName'].toString().toUpperCase())
            .toSet()
            .toList(),
      );
      casingConditionIdList.assignAll(
        (data['casingCondition'] as List)
            .map((e) => e['casingConditionId'] as int)
            .toSet()
            .toList(),
      );

      selectedWearConditionsId.value = 0;
      selectedCasingConditionId.value = 0;
      wearConditionsId.clear();
      casingConditionsId.clear();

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
      AppLogger.d('❌ Master data error: $e');
      installedDispositionId.value = 2;
    }
  }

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

      final int resolvedTireId = m.tireId ?? 0;
      final String resolvedSerial = (m.tireSerialNo ?? '').trim();

      if (resolvedTireId <= 0 && resolvedSerial.isEmpty) {
        Get.snackbar(
          'Error',
          'Tyre data missing. Please go back and select a tyre.',
          backgroundColor: Colors.red,
          colorText: Colors.white,
          snackPosition: SnackPosition.TOP,
        );
        isSubmitting.value = false;
        return;
      }

      if ((m.wheelPosition ?? '').trim().isEmpty) {
        Get.snackbar(
          'Error',
          'Wheel position missing',
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
        isSubmitting.value = false;
        return;
      }

      final tyreData = tyreList.isNotEmpty ? tyreList.first : null;

      // ✅ FIX: Form submission ke dauran inputs ke actual entered values ko strictly capture karein
      final double actualOutside =
          double.tryParse(outsideTreadController.text) ?? m.outsideTread;
      final double actualInside = noOfTreadDepthReadings.value >= 2
          ? (double.tryParse(insideTreadController.text) ?? m.insideTread)
          : actualOutside;
      final double actualMiddle = noOfTreadDepthReadings.value == 3
          ? (double.tryParse(middleTreadController.text) ?? m.middleTread)
          : double.parse(
          ((actualOutside + actualInside) / 2).toStringAsFixed(2));

      final double finalOutside = actualOutside > 0 ? actualOutside : 1.0;
      final double finalInside =
      actualInside > 0 ? actualInside : finalOutside;
      final double finalMiddle = actualMiddle > 0
          ? actualMiddle
          : double.parse(
          ((finalOutside + finalInside) / 2).toStringAsFixed(2));

      final String tireSerialNo = resolvedSerial.isNotEmpty
          ? resolvedSerial
          : (tyreData?.tireSerialNo ?? '');

      final String wheelPosition = m.wheelPosition!.trim().toUpperCase();

      final locationIdStr = await SecureStorage.getLocationId();
      final parentAccountIdStr = await SecureStorage.getParentAccountId();
      final int locationId = int.tryParse(locationIdStr ?? '0') ?? 0;
      final int parentAccountId =
          int.tryParse(parentAccountIdStr ?? '0') ?? 0;

      final double tireHours = m.currentHours ?? 0.0;
      final double tireMiles = m.currentMiles ?? 0.0;

      final now = DateTime.now();

      final payload = <String, dynamic>{
        'action': 'Install',
        'inspectionDate': now.toIso8601String(),
        'wheelPosition': wheelPosition,
        'tireId': resolvedTireId,
        'currentHours': tireHours,
        'currentTreadDepth': finalMiddle,
        'currentMiles': tireMiles,
        'tireSerialNo': tireSerialNo,
        'vehicleId': m.vehicleId ?? 0,
        'locationId': locationId,
        'parentAccountId': parentAccountId,
        'currentPressure': _sanitizePressure(m.currentPressure),
        'rimDispositionId': 0,
        'pressureType': 'C',
        'casingConditionId': selectedCasingConditionId.value,
        'wearConditionId': selectedWearConditionsId.value,
        'brandNo': tyreData?.brandNo ?? '',
        'comments': stillRelevant.value
            ? previousCommentController.text.trim()
            : commentsController.text.trim(),
        'outsideTread': finalOutside,
        'insideTread': finalInside,
        'middleTread': finalMiddle,
        'dispositionId': installedDispositionId.value,
        'percentageWorn': tyreData?.percentageWorn ?? 0.0,
        'isOfflineTyre': isOfflineTyre.value,
      };

      try {
        await _installService.submitInspection(payload);

        lastInspectionDateStr.value = _formatDate(now);

        // ✅ FIX: _updateDiagram ko accurate inputs pass kiye hain taaki diagram data corrupt na ho
        _updateDiagram(
          m: m,
          tyreData: tyreData,
          tireSerialNo: tireSerialNo,
          outside: finalOutside,
          inside: finalInside,
          middle: finalMiddle,
          wheelPos: wheelPosition,
          tireHours: tireHours,
          tireMiles: tireMiles,
        );

        await _updateTireCountLocally(m.vehicleId ?? 0);

        Get.back();
        Get.back();

        AppSnackbar.success(
          'Tire with Serial No: $tireSerialNo Installed successfully on Vehicle $vehicleNumber',
          title: 'Tire Installed Successfully',
        );
      } catch (e) {
        final isOfflineError = e.toString().contains('Saved offline');

        if (isOfflineError) {
          lastInspectionDateStr.value = _formatDate(now);

          _updateDiagram(
            m: m,
            tyreData: tyreData,
            tireSerialNo: tireSerialNo,
            outside: finalOutside,
            inside: finalInside,
            middle: finalMiddle,
            wheelPos: wheelPosition,
            tireHours: tireHours,
            tireMiles: tireMiles,
          );

          await _updateTireCountLocally(m.vehicleId ?? 0);

          Get.back();
          Get.back();

          AppSnackbar.offlineSuccess(
            'Tire with Serial No: $tireSerialNo Installed successfully on Vehicle $vehicleNumber',
            title: 'Tire Installed Successfully',
          );
        } else {
          rethrow;
        }
      }
    } catch (e) {
      AppLogger.d('❌ Install error: $e');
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
    required TyreModel? tyreData,
    required String tireSerialNo,
    required double outside,
    required double inside,
    required double middle,
    required String wheelPos,
    required double tireHours,
    required double tireMiles,
  }) {
    try {
      final vehicleCtrl = Get.find<VehicleInspeController>();

      final double origTread = tyreData?.originalTread ?? safeOriginalTread;
      final double removeAt = tyreData?.removeAt ?? safeRemoveAt;
      final double currTread = middle;
      final double denominator = origTread - removeAt;
      final double calcPercentWorn = denominator > 0
          ? ((1 - (currTread - removeAt) / denominator) * 100)
          .clamp(0.0, 100.0)
          : (tyreData?.percentageWorn ?? 0.0);

      final localTyre = TyreModel(
        tireId: m.tireId,
        tireSerialNo: tireSerialNo,
        wheelPosition: wheelPos,
        currentTreadDepth: middle,
        outsideTread: outside,
        middleTread: middle,
        insideTread: inside,
        currentPressure: _sanitizePressure(m.currentPressure),
        currentHours: tireHours,
        currentMiles: tireMiles,
        percentageWorn: calcPercentWorn,
        originalTread: origTread,
        sizeName: tyreData?.sizeName ?? '',
        typeName: tyreData?.typeName ?? '',
        manufacturerName: tyreData?.manufacturerName ?? '',
        dispositionId: installedDispositionId.value,
        casingConditionId: selectedCasingConditionId.value,
        wearConditionId: selectedWearConditionsId.value,
        comments: commentsController.text.trim(),
      );
      vehicleCtrl.addInstalledTyreLocally(localTyre);

      final vId = m.vehicleId ?? 0;
      if (vId != 0) {
        final cachePayload = <String, dynamic>{
          'tireId': m.tireId ?? 0,
          'tireSerialNo': tireSerialNo,
          'wheelPosition': wheelPos,
          'outsideTread': outside,
          'middleTread': middle,
          'insideTread': inside,
          'currentTreadDepth': middle,
          'currentPressure': _sanitizePressure(m.currentPressure),
          'currentHours': tireHours,
          'currentMiles': tireMiles,
          'dispositionId': installedDispositionId.value,
          'percentageWorn': calcPercentWorn,
          'brandNo': tyreData?.brandNo ?? '',
          'casingConditionId': selectedCasingConditionId.value,
          'wearConditionId': selectedWearConditionsId.value,
          'comments': commentsController.text.trim(),
          'inspectionDate': DateTime.now().toIso8601String(),
          'manufacturerName': tyreData?.manufacturerName ?? '',
          'sizeName': tyreData?.sizeName ?? '',
          'typeName': tyreData?.typeName ?? '',
          'originalTread': tyreData?.originalTread ?? safeOriginalTread,
          'removeAt': safeRemoveAt,
          'isOfflineTyre': isOfflineTyre.value,
        };
        OfflineHiveService.addTireToInspectionCache(
          vId.toString(),
          cachePayload,
        ).catchError((e) => AppLogger.d('⚠️ InspectionCache error: $e'));
      }

      final installTireId = m.tireId ?? 0;
      if (installTireId != 0) {
        // ✅ FIX: tread/pressure/hours/miles sab pass karo taaki
        // Hive TyreBox mein fresh values store ho aur SearchInstallView
        // refresh pe sahi data dikhe
        OfflineHiveService.updateTyreDisposition(
          tireId: installTireId,
          dispositionId: installedDispositionId.value,
          dispositionName: 'Installed',
          wheelPosition: wheelPos,
          vehicleId: m.vehicleId ?? 0,
          outsideTread: outside,
          middleTread: middle,
          insideTread: inside,
          currentTreadDepth: middle,
          currentPressure: _sanitizePressure(m.currentPressure),
          currentHours: tireHours,
          currentMiles: tireMiles,
          wearConditionId: selectedWearConditionsId.value > 0
              ? selectedWearConditionsId.value
              : null,
          casingConditionId: selectedCasingConditionId.value > 0
              ? selectedCasingConditionId.value
              : null,
          comments: commentsController.text.trim().isNotEmpty
              ? commentsController.text.trim()
              : null,
        ).catchError(
                (e) => AppLogger.d('⚠️ TyreDisposition update error: $e'));
      }
    } catch (e) {
      AppLogger.d('⚠️ _updateDiagram error: $e');
    }
  }

  Future<void> _updateTireCountLocally(int vehicleId) async {
    if (vehicleId == 0) return;
    try {
      await OfflineHiveService.updateVehicleTireCount(vehicleId, 1);

      if (Get.isRegistered<AllVehicleController>()) {
        final allVehicleCtrl = Get.find<AllVehicleController>();
        final idx = allVehicleCtrl.vehicleList
            .indexWhere((v) => v.vehicleId == vehicleId);
        if (idx != -1) {
          final old = allVehicleCtrl.vehicleList[idx];
          allVehicleCtrl.vehicleList[idx] = AccountVehicleModel(
            vehicleId: old.vehicleId,
            vehicleNumber: old.vehicleNumber,
            typeName: old.typeName,
            modelName: old.modelName,
            axleConfig: old.axleConfig,
            manufacturerName: old.manufacturerName,
            currentHours: old.currentHours,
            currentMiles: old.currentMiles,
            lastRead: old.lastRead,
            assetNumber: old.assetNumber,
            tireCount: (old.tireCount ?? 0) + 1,
            locationId: old.locationId,
            isPendingSync: old.isPendingSync,
          );
          final updatedVehicle = allVehicleCtrl.vehicleList[idx];
          allVehicleCtrl.vehicleList.refresh();
          final fidx = allVehicleCtrl.filteredList
              .indexWhere((v) => v.vehicleId == vehicleId);
          if (fidx != -1) {
            allVehicleCtrl.filteredList[fidx] = updatedVehicle;
            allVehicleCtrl.filteredList.refresh();
          }
        }
      }
    } catch (e) {
      AppLogger.d('⚠️ _updateTireCountLocally error: $e');
    }
  }

  @override
  void onClose() {
    commentsController.dispose();
    previousCommentController.dispose();
    wearConditionsId.dispose();
    casingConditionsId.dispose();
    airPressureController.dispose();
    outsideTreadController.dispose();
    middleTreadController.dispose();
    insideTreadController.dispose();
    super.onClose();
  }
}