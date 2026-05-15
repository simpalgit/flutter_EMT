import 'dart:convert';
import 'dart:io';
import 'package:emtrack/controllers/all_vehicles_controller.dart';
import 'package:emtrack/inspection/vehicle_inspe_controller.dart';
import 'package:emtrack/inspection/vehicle_inspe_model.dart';
import 'package:emtrack/models/inspect_tyre_model.dart';
import 'package:emtrack/models/tyre_model.dart';
import 'package:emtrack/services/inspect_tyre_service.dart';
import 'package:emtrack/services/inspection_service.dart';
import 'package:emtrack/services/master_data_service.dart';
import 'package:emtrack/services/offline_hive_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:emtrack/views/remove_tyre_view.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/app_snackbar.dart';
import '../utils/hive_prefe.dart';

class InspectTyreController extends GetxController {
  final InspectTyreService service = InspectTyreService();
  final MasterDataService _masterService = MasterDataService();
  final InspectionService _inspectionService = InspectionService();
  final commentCtrl = TextEditingController();
  final previousCommentsCtrl = TextEditingController();

  final RxList<InstalledTire> tires = <InstalledTire>[].obs;
  final picker = ImagePicker();

  late InstalledTire tire;
  final RxBool isSubmitting = false.obs;

  final airPressureController = TextEditingController();
  final RxBool isHotPressure = false.obs;

  final RxString pressureUnit = 'PSI'.obs;
  final RxString measurementUnit = '/32nds'.obs;
  final RxString kmMilesLabel = 'KM'.obs;

  final wearConditionsId = TextEditingController();
  final wearConditionsList = <String>[].obs;
  final wearConditionsIdList = <int>[].obs;
  final selectedWearConditionsId = 0.obs;

  final casingConditionsId = TextEditingController();
  final casingConditionList = <String>[].obs;
  final casingConditionIdList = <int>[].obs;
  final selectedCasingConditionId = 0.obs;

  Rx<InspectTyreModel> model = InspectTyreModel().obs;
  Rx<TyreModel?> tyreData = Rx<TyreModel?>(
    null,
  ); // renamed to avoid conflict with tire variable
  final RxString lastInspectionDateStr = 'N/A'.obs;

  RxList<File> localImages = <File>[].obs;
  RxBool isUploadingImages = false.obs;

  // Flag: user ne manually comment type kiya toh overwrite mat karo
  bool _userEditedComment = false;

  // ✅ FIX: TextEditingController disposed crash guard
  // Jab user quickly back press kare aur async loadTireData chal rahi ho
  bool _isDisposed = false;

  String get _prefsKey => 'inspect_tire_images_${tire.tireId ?? 0}';
  String get _hotColdKey => 'inspect_tire_hotcold_${tire.tireId ?? 0}';
  String get _commentKey => 'inspect_tire_comment_${tire.tireId ?? 0}';

  // =========================================================
  // CONDITION IDs PERSISTENCE (SP-based)
  // =========================================================
  String _conditionKey(int tireId) => 'tire_conditions_$tireId';

  Future<void> _saveConditionIds({
    required int tireId,
    required int wearId,
    required int casingId,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _conditionKey(tireId),
        jsonEncode({'wearId': wearId, 'casingId': casingId}),
      );
      print('💾 Conditions saved: tire=$tireId wear=$wearId casing=$casingId');
    } catch (e) {
      print('⚠️ _saveConditionIds error: $e');
    }
  }

  Future<Map<String, int>> _loadConditionIds(int tireId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_conditionKey(tireId));
      if (raw == null) return {'wearId': 0, 'casingId': 0};
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return {
        'wearId': (decoded['wearId'] as num?)?.toInt() ?? 0,
        'casingId': (decoded['casingId'] as num?)?.toInt() ?? 0,
      };
    } catch (e) {
      print('⚠️ _loadConditionIds error: $e');
      return {'wearId': 0, 'casingId': 0};
    }
  }

  // =========================================================
  // HELPERS
  // =========================================================
  String clean(dynamic val) {
    if (val == null) return '';
    final d = double.tryParse(val.toString());
    if (d == null) return val.toString();
    return d == d.truncateToDouble() ? d.toInt().toString() : d.toString();
  }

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

  // =========================================================
  // COMMENT PERSISTENCE
  // =========================================================
  Future<String> _loadPersistedComment() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_commentKey) ?? '';
    } catch (e) {
      print('⚠️ _loadPersistedComment error: $e');
      return '';
    }
  }

  Future<void> _savePersistedComment(String comment) async {
    try {
      final cleaned = comment.trim();
      if (cleaned.isEmpty || cleaned.toLowerCase() == 'rotation') return;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_commentKey, cleaned);
      print('💾 Comment saved for tire ${tire.tireId}: "$cleaned"');
    } catch (e) {
      print('⚠️ _savePersistedComment error: $e');
    }
  }

  /// Priority: SP persisted > apiComment > tireComment > ''
  String _resolveComment({
    required String? tireComment,
    required String? apiComment,
    required String persistedComment,
  }) {
    if (persistedComment.isNotEmpty &&
        persistedComment.toLowerCase() != 'rotation') {
      return persistedComment;
    }

    final api = (apiComment ?? '').trim();
    if (api.isNotEmpty && api.toLowerCase() != 'rotation') {
      return api;
    }

    final tc = (tireComment ?? '').trim();
    if (tc.isNotEmpty && tc.toLowerCase() != 'rotation') {
      return tc;
    }

    return '';
  }

  // =========================================================
  // onInit
  // =========================================================
  @override
  void onInit() async {
    super.onInit();
    tire = Get.arguments as InstalledTire;
    _loadPreferences();
    await _loadHotColdPref();
    await _setInitialValuesFromTire();
    await loadMasterData();
    await loadTireData();
    await _loadSavedImages();
    // Final call — sab async complete hone ke baad
    _preselectConditions();
  }

  void _loadPreferences() {
    final savedPressure = HivePref.get<String>('pref_pressure');
    if (savedPressure != null && savedPressure.isNotEmpty) {
      pressureUnit.value = savedPressure.toUpperCase();
    }

    final savedMeasurement = HivePref.get<String>('pref_measurement');
    if (savedMeasurement != null && savedMeasurement.isNotEmpty) {
      measurementUnit.value = savedMeasurement.toLowerCase() == 'metric'
          ? 'mm'
          : '/32nds';
      kmMilesLabel.value = savedMeasurement.toLowerCase() == 'metric'
          ? 'KM'
          : 'Miles';
    }
  }

  // =========================================================
  // _setInitialValuesFromTire
  // =========================================================
  Future<void> _setInitialValuesFromTire() async {
    final persistedComment = await _loadPersistedComment();

    final rawTireComment = (tire.comments ?? '').trim();
    final tireComment = rawTireComment.toLowerCase() == 'rotation'
        ? ''
        : rawTireComment;

    final resolvedComment = _resolveComment(
      tireComment: tireComment,
      apiComment: null,
      persistedComment: persistedComment,
    );

    // Listener pehle add karo — phir text set karo
    commentCtrl.addListener(() {
      _userEditedComment = true;
      model.update((m) => m!.comments = commentCtrl.text);
    });

    commentCtrl.text = resolvedComment;
    previousCommentsCtrl.text = resolvedComment;
    _userEditedComment = false;

    model.update((m) {
      m!.outsideTread = tire.outsideTread ?? 0.0;
      m.middleTread = tire.middleTread ?? 0.0;
      m.insideTread = tire.insideTread ?? 0.0;
      m.airPressure = tire.currentPressure ?? 0.0;
      m.currentPressure = tire.currentPressure ?? 0.0;
      m.wheelPosition = tire.wheelPosition;
      m.tireSerialNo = tire.tireSerialNo;
      m.vehicleId = tire.vehicleId;
      m.currentHours = tire.currentHours;
      m.currentMiles = tire.currentMiles;
      m.originalTread = tire.originalTread;
      m.removeAt = tire.removeAt;
      m.comments = resolvedComment;

      _calcAverage(m);
    });

    airPressureController.text = clean(tire.currentPressure ?? 0.0);

    // Initial set from tire argument — will be overridden by SP in loadTireData
    if (tire.wearConditionId != null && tire.wearConditionId! > 0) {
      selectedWearConditionsId.value = tire.wearConditionId!;
    } else {
      selectedWearConditionsId.value = 0;
      wearConditionsId.clear();
    }

    if (tire.casingConditionId != null && tire.casingConditionId! > 0) {
      selectedCasingConditionId.value = tire.casingConditionId!;
    } else {
      selectedCasingConditionId.value = 0;
      casingConditionsId.clear();
    }

    if (tire.inspectionDate != null && tire.inspectionDate!.isNotEmpty) {
      lastInspectionDateStr.value = _parseDateStr(tire.inspectionDate!);
    } else {
      final saved = await SecureStorage.getLastInspectionDate();
      if (saved != null && saved.isNotEmpty) {
        lastInspectionDateStr.value = _parseDateStr(saved);
      } else {
        lastInspectionDateStr.value = 'No Previous Record';
      }
    }
  }

  // =========================================================
  // _preselectConditions
  // =========================================================
  void _preselectConditions() {
    // ✅ FIX: Controller dispose ho gaya toh TextEditingController use mat karo
    if (_isDisposed) return;
    if (selectedWearConditionsId.value > 0 && wearConditionsIdList.isNotEmpty) {
      final idx = wearConditionsIdList.indexOf(selectedWearConditionsId.value);
      if (idx >= 0 && idx < wearConditionsList.length) {
        wearConditionsId.text = wearConditionsList[idx];
      } else {
        wearConditionsId.clear();
      }
    } else {
      wearConditionsId.clear();
    }

    // CASING
    if (selectedCasingConditionId.value > 0 &&
        casingConditionIdList.isNotEmpty) {
      final idx = casingConditionIdList.indexOf(
        selectedCasingConditionId.value,
      );
      if (idx >= 0 && idx < casingConditionList.length) {
        casingConditionsId.text = casingConditionList[idx];
      } else {
        casingConditionsId.clear();
      }
    } else {
      casingConditionsId.clear();
    }

    update(); // GetBuilder rebuild
  }

  // =========================================================
  // loadMasterData
  // =========================================================
  Future<void> loadMasterData() async {
    try {
      final data = await _masterService.fetchMasterData();

      wearConditionsList.assignAll(
        (data['wearConditions'] as List)
            .map((e) => e['wearConditionName'].toString())
            .toList(),
      );
      wearConditionsIdList.assignAll(
        (data['wearConditions'] as List)
            .map((e) => e['wearConditionId'] as int)
            .toList(),
      );
      casingConditionList.assignAll(
        (data['casingCondition'] as List)
            .map((e) => e['casingConditionName'].toString())
            .toList(),
      );
      casingConditionIdList.assignAll(
        (data['casingCondition'] as List)
            .map((e) => e['casingConditionId'] as int)
            .toList(),
      );

      // Agar IDs abhi tak 0 hain (tire se set nahi hui) toh yahan bhi try karo
      if (selectedWearConditionsId.value == 0 &&
          (tire.wearConditionId ?? 0) > 0) {
        selectedWearConditionsId.value = tire.wearConditionId!;
      }
      if (selectedCasingConditionId.value == 0 &&
          (tire.casingConditionId ?? 0) > 0) {
        selectedCasingConditionId.value = tire.casingConditionId!;
      }

      _preselectConditions();
    } catch (e) {
      Get.snackbar('Error', e.toString());
    }
  }

  // =========================================================
  // loadTireData
  // =========================================================
  Future<void> loadTireData() async {
    if (_isDisposed) return;

    if (tire.inspectionDate != null && tire.inspectionDate!.isNotEmpty) {
      lastInspectionDateStr.value = _parseDateStr(tire.inspectionDate!);
    } else {
      final savedDate = await SecureStorage.getLastInspectionDate();
      if (savedDate != null && savedDate.isNotEmpty) {
        lastInspectionDateStr.value = _parseDateStr(savedDate);
      } else {
        lastInspectionDateStr.value = 'No Previous Record';
      }
    }

    if (tire.tireId != null && tire.tireId != 0) {
      final saved = await _loadConditionIds(tire.tireId!);
      print('📦 SP conditions: wear=$saved wear=${saved['wearId']}');

      // ✅ FIX: Tire argument ke values "floor" hain —
      // API sirf tab override kare jab uski values STRICTLY GREATER hain
      // Reason: install ke time user ne jo values set kiye woh fresh hain
      // API mein abhi bhi purane (pre-install) values ho sakte hain
      // kyunki server async update hota hai ya cache stale hai
      final argOutside  = tire.outsideTread    ?? 0.0;
      final argMiddle   = tire.middleTread     ?? 0.0;
      final argInside   = tire.insideTread     ?? 0.0;
      final argPressure = tire.currentPressure ?? 0.0;

      try {
        final data = await service.getTireById(tire.tireId!);
        if (_isDisposed) return;
        final apiModel = InspectTyreModel.fromJson(data);

        model.update((m) {
          final apiOutside  = apiModel.outsideTread ?? 0.0;
          final apiMiddle   = apiModel.middleTread  ?? 0.0;
          final apiInside   = apiModel.insideTread  ?? 0.0;
          final apiPressure = apiModel.airPressure  ?? apiModel.currentPressure ?? 0.0;

          // ✅ KEY FIX: API value sirf tab use karo jab woh arg se GREATER ho
          m!.outsideTread  = apiOutside  > argOutside  ? apiOutside  : argOutside;
          m.middleTread    = apiMiddle   > argMiddle   ? apiMiddle   : argMiddle;
          m.insideTread    = apiInside   > argInside   ? apiInside   : argInside;
          m.airPressure    = apiPressure > argPressure ? apiPressure : argPressure;
          m.currentPressure = m.airPressure!;

          // ✅ Condition IDs: SP > API > Arg (unchanged)
          selectedWearConditionsId.value = saved['wearId']! > 0
              ? saved['wearId']!
              : (apiModel.wearConditionId ?? tire.wearConditionId ?? 0);
          selectedCasingConditionId.value = saved['casingId']! > 0
              ? saved['casingId']!
              : (apiModel.casingConditionId ?? tire.casingConditionId ?? 0);

          _calcAverage(m);
        });

        airPressureController.text = clean(model.value.airPressure);
      } catch (e) {
        print('❌ API load failed — arg/Hive se values use kar rahe hain');
        final hiveTyre = (tire.tireId != null && tire.tireId! > 0)
            ? OfflineHiveService.getTyreById(tire.tireId!)
            : null;

        model.update((m) {
          if (hiveTyre != null) {
            final hiveOutside  = hiveTyre.outsideTread   ?? 0.0;
            final hiveMiddle   = hiveTyre.middleTread    ?? 0.0;
            final hiveInside   = hiveTyre.insideTread    ?? 0.0;
            final hivePressure = hiveTyre.currentPressure ?? 0.0;

            // ✅ Same fix for offline path: max of hive vs arg
            m!.outsideTread   = hiveOutside  > argOutside  ? hiveOutside  : argOutside;
            m.middleTread     = hiveMiddle   > argMiddle   ? hiveMiddle   : argMiddle;
            m.insideTread     = hiveInside   > argInside   ? hiveInside   : argInside;
            m.airPressure     = hivePressure > argPressure ? hivePressure : argPressure;
            m.currentPressure = m.airPressure!;

            print(
              '📦 Values after Hive/arg merge: '
                  'outside=${m.outsideTread} middle=${m.middleTread} inside=${m.insideTread} pressure=${m.airPressure}',
            );
          } else {
            // No Hive data — arg values already set in _setInitialValuesFromTire, keep them
            m!.outsideTread   = argOutside;
            m.middleTread     = argMiddle;
            m.insideTread     = argInside;
            m.airPressure     = argPressure;
            m.currentPressure = argPressure;
          }
          _calcAverage(m);
        });

        if (model.value.airPressure != null && model.value.airPressure! > 0) {
          airPressureController.text = clean(model.value.airPressure);
        }
      }
    }
    _preselectConditions();
  }
  // =========================================================
  // IMAGE helpers
  // =========================================================
  Future<void> _loadSavedImages() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final List<String> paths = prefs.getStringList(_prefsKey) ?? [];
      final existing = paths
          .map((p) => File(p))
          .where((f) => f.existsSync())
          .toList();
      localImages.assignAll(existing);
    } catch (e) {
      print('⚠️ _loadSavedImages error: $e');
    }
  }

  Future<void> _saveImagePaths() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final paths = localImages.map((f) => f.path).toList();
      await prefs.setStringList(_prefsKey, paths);
    } catch (e) {
      print('⚠️ _saveImagePaths error: $e');
    }
  }

  // =========================================================
  // AIR PRESSURE
  // =========================================================
  void onAirPressureChanged(String value) {
    final parsed = double.tryParse(value);
    if (parsed != null) {
      model.value.airPressure = parsed;
      model.value.currentPressure = parsed;
    }
  }

  void incAir() {
    final step = isHotPressure.value ? 1.0 : 0.5;
    model.update((m) {
      m!.airPressure = double.parse(
        ((m.airPressure ?? 0) + step).toStringAsFixed(1),
      );
      m.currentPressure = m.airPressure!;
    });
    airPressureController.text = clean(model.value.airPressure);
  }

  void decAir() {
    final step = isHotPressure.value ? 1.0 : 0.5;
    model.update((m) {
      final current = m!.airPressure ?? 0;
      if (current > 0) {
        m.airPressure = double.parse(
          (current - step).clamp(0.0, double.infinity).toStringAsFixed(1),
        );
        m.currentPressure = m.airPressure!;
      }
    });
    airPressureController.text = clean(model.value.airPressure);
  }

  void incOutside() => model.update((m) {
    m!.outsideTread++;
    _calcAverage(m);
  });
  void decOutside() => model.update((m) {
    if (m!.outsideTread > 0) m.outsideTread--;
    _calcAverage(m);
  });
  void incMiddle() => model.update((m) {
    m!.middleTread++;
    _calcAverage(m);
  });
  void decMiddle() => model.update((m) {
    if (m!.middleTread > 0) m.middleTread--;
    _calcAverage(m);
  });
  void incInside() => model.update((m) {
    m!.insideTread++;
    _calcAverage(m);
  });
  void decInside() => model.update((m) {
    if (m!.insideTread > 0) m.insideTread--;
    _calcAverage(m);
  });

  void _calcAverage(InspectTyreModel m) {
    final mid = m.middleTread;
    final avg = mid > 0
        ? (m.outsideTread + mid + m.insideTread) / 3
        : (m.outsideTread + m.insideTread) / 2;
    m.averageTread = avg == avg.truncateToDouble()
        ? avg.toInt().toString()
        : avg.toStringAsFixed(2);
  }

  // =========================================================
  // IMAGE PICK
  // =========================================================
  Future<void> pickImage(ImageSource source) async {
    try {
      final img = await picker.pickImage(source: source, imageQuality: 80);
      if (img != null) {
        localImages.add(File(img.path));
        await _saveImagePaths();
      }
    } catch (e) {
      print('⚠️ pickImage error: $e');
    }
  }

  Future<void> removeLocalImage(int index) async {
    if (index >= 0 && index < localImages.length) {
      localImages.removeAt(index);
      await _saveImagePaths();
    }
  }

  void removeTyre(int tireId) {
    model.value = InspectTyreModel(tireId: tireId);
    // ✅ FIX: tire data arguments pass karo taaki RemoveTyreController
    // mein vehicleId, tireSerialNo, wheelPosition etc. sahi aaye
    Get.to(
          () => RemoveTyreView(),
      arguments: {
        'vehicleId': tire.vehicleId ?? 0,
        'vehicleNo': tire.vehicleNumber ?? tire.vehicleId?.toString() ?? '',
        'vehicleNumber': tire.vehicleNumber ?? tire.vehicleId?.toString() ?? '',
        'tireId': tire.tireId ?? tireId,
        'wheelPosition': tire.wheelPosition ?? '',
        'tireSerialNo': tire.tireSerialNo ?? '',
        'brandNumber': '',
        'currentHours': (tire.currentHours ?? 0).toDouble(),
        'currentMiles': (tire.currentMiles ?? 0).toDouble(),
        'outsideTread': (tire.outsideTread ?? 0).toDouble(),
        'middleTread': 0.0,
        'insideTread': (tire.insideTread ?? 0).toDouble(),
        'currentTreadDepth': (tire.currentTreadDepth ?? 0).toDouble(),
        'currentPressure': (tire.currentPressure ?? 0).toDouble(),
        'originalTread': (tire.originalTread ?? 0).toDouble(),
        'removeAt': (tire.removeAt ?? 0).toDouble(),
      },
    );
  }

  // =========================================================
  // SUBMIT
  // =========================================================
  Future<void> submit() async {
    if (isSubmitting.value) return;

    try {
      isSubmitting.value = true;

      String displayVehicleNo = 'N/A';
      try {
        if (Get.isRegistered<VehicleInspeController>()) {
          final text =
              Get.find<VehicleInspeController>().vehicleNumberCtrl.text;
          if (text.isNotEmpty) displayVehicleNo = text;
        } else if (tire.brandNo != null && tire.brandNo!.isNotEmpty) {
          displayVehicleNo = tire.brandNo!;
        }
      } catch (_) {}

      final parentAccountIdStr = await SecureStorage.getParentAccountId();
      final locationIdStr = await SecureStorage.getLocationId();
      final parentAccountId = int.tryParse(parentAccountIdStr ?? '') ?? 0;
      final locationId = int.tryParse(locationIdStr ?? '') ?? 0;
      final locationName = await SecureStorage.getLocationName() ?? '';
      final requestorName = await SecureStorage.getUserProfileName() ?? '';
      final accountName = await SecureStorage.getParentAccountName() ?? '';

      final int? resolvedTireId = (tire.tireId != null && tire.tireId != 0)
          ? tire.tireId
          : (model.value.tireId != null && model.value.tireId != 0
          ? model.value.tireId
          : null);

      if (resolvedTireId == null || resolvedTireId == 0) {
        Get.snackbar(
          'Error',
          'Tire ID missing.',
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
        return;
      }

      String imagesLocation = '';
      if (localImages.isNotEmpty) {
        imagesLocation = await service.uploadTireImages(
          images: localImages,
          tireId: resolvedTireId,
        );
      }

      final outside = model.value.outsideTread ?? 0;
      final inside = model.value.insideTread ?? 0;
      // ✅ FIX: middle tread actual value use karo
      final middle = model.value.middleTread ?? 0;
      final pressure = model.value.airPressure ?? 0.0;
      // ✅ FIX: avgTread mein middle bhi include karo (outside+middle+inside / 3 ya outside+inside / 2)
      final avgTread = middle > 0
          ? (outside + middle + inside) / 3
          : (outside + inside) / 2;

      await _saveHotColdPref();

      String vehicleNumber = '';
      try {
        if (Get.isRegistered<VehicleInspeController>()) {
          vehicleNumber =
              Get.find<VehicleInspeController>().vehicleNumberCtrl.text;
        }
      } catch (_) {}

      int? resolvedVehicleId = tire.vehicleId ?? model.value.vehicleId;
      if (resolvedVehicleId == null || resolvedVehicleId == 0) {
        try {
          if (Get.isRegistered<VehicleInspeController>()) {
            final vIdStr = Get.find<VehicleInspeController>().vehicleId.value;
            resolvedVehicleId = int.tryParse(vIdStr);
          }
        } catch (_) {}
      }
      // ✅ FIX: SearchVehicleTyreView se aane par VehicleInspeController nahi hota
      // TyreHive se vehicleId try karo pehle, phir InspectionCache se
      if (resolvedVehicleId == null || resolvedVehicleId == 0) {
        try {
          if (resolvedTireId > 0) {
            final hiveTyre = OfflineHiveService.getTyreById(resolvedTireId);
            if (hiveTyre?.vehicleId != null && hiveTyre!.vehicleId! > 0) {
              resolvedVehicleId = hiveTyre.vehicleId;
              print('🔄 vehicleId resolved from TyreHive: $resolvedVehicleId');
            } else {
              // InspectionCache se scan karo
              final keys = OfflineHiveService.listInspectionCacheKeys();
              for (final key in keys) {
                final cached = OfflineHiveService.getInspectionCache(key);
                if (cached == null) continue;
                try {
                  final jd = jsonDecode(cached) as Map<String, dynamic>;
                  final tires =
                  (jd['model'] as Map?)?.entries
                      .firstWhere(
                        (e) => e.key == 'installedTires',
                    orElse: () => const MapEntry('', null),
                  )
                      .value
                  as List?;
                  if (tires != null &&
                      tires.any(
                            (t) =>
                        t is Map &&
                            t['tireId']?.toString() ==
                                resolvedTireId.toString(),
                      )) {
                    resolvedVehicleId = int.tryParse(key);
                    print(
                      '🔄 vehicleId resolved from InspectionCache: $resolvedVehicleId (tireId=$resolvedTireId)',
                    );
                    break;
                  }
                } catch (_) {}
              }
            }
          }
        } catch (e) {
          print('⚠️ vehicleId resolution error: $e');
        }
      }

      final finalComment = commentCtrl.text.trim();

      // Submit se PEHLE SP mein save karo
      await _savePersistedComment(finalComment);

      final payload = {
        'action': 'Inspect',
        'inspectionDate': DateTime.now().toIso8601String(),
        'locationId': locationId,
        'parentAccountId': parentAccountId,
        'vehicleId': resolvedVehicleId,
        'vehicleNumber': vehicleNumber,
        'locationName': locationName,
        'accountName': accountName,
        'requestorName': requestorName,
        'inspectedTyreCount': 1,
        'totalTyreCount': 1,
        'tireId': resolvedTireId,
        'currentHours': (tire.currentHours ?? 0).toDouble(),
        'currentMiles': (tire.currentMiles ?? 0).toDouble(),
        'imagesLocation': imagesLocation,
        'tireSerialNo': tire.tireSerialNo ?? '',
        'brandNo': tire.brandNo ?? '',
        'outsideTread': outside.toDouble(),
        'middleTread': middle.toDouble(),
        'insideTread': inside.toDouble(),
        'currentTreadDepth': avgTread.toDouble(),
        'currentPressure': pressure,
        'casingConditionId': selectedCasingConditionId.value,
        'wearConditionId': selectedWearConditionsId.value,
        'comments': finalComment,
        'dispositionId': tire.dispositionId ?? 0,
        'rimDispositionId': 0,
        'wheelPosition': tire.wheelPosition ?? '',
        'percentageWorn': tire.percentageWorn ?? 0.0,
        'pressureType': isHotPressure.value ? 'H' : 'C',
      };

      try {
        await service.submitInspection(payload);

        // ✅ Submit success — wear/casing SP mein save karo
        await _saveConditionIds(
          tireId: resolvedTireId,
          wearId: selectedWearConditionsId.value,
          casingId: selectedCasingConditionId.value,
        );

        // ✅ FIX Bug 1: TyreHive box mein updated tread/pressure save karo
        // Taaki agli baar inspect karne pe fresh values start hon (0 se nahi)
        await OfflineHiveService.updateTyreInBox(resolvedTireId, {
          'outsideTread': outside.toDouble(),
          'middleTread': middle.toDouble(), // ✅ FIX: middleTread save
          'insideTread': inside.toDouble(),
          'currentPressure': pressure,
          'wearConditionId': selectedWearConditionsId.value,
          'casingConditionId': selectedCasingConditionId.value,
        });

        // ✅ FIX Bug 1: TireDetailCache bhi update karo (getTireById yahi se padhta hai offline mein)
        // Warna cache mein purane values rahenge aur loadTireData fresh nahi dikhayega
        await _updateTireDetailCache(
          tireId: resolvedTireId,
          outsideTread: outside.toDouble(),
          middleTread: middle.toDouble(), // ✅ FIX: middleTread cache update
          insideTread: inside.toDouble(),
          currentPressure: pressure,
          wearConditionId: selectedWearConditionsId.value,
          casingConditionId: selectedCasingConditionId.value,
        );

        _updateParentTireLocally(
          wheelPosition: tire.wheelPosition ?? '',
          outsideTread: outside.toDouble(),
          insideTread: inside.toDouble(),
          currentTreadDepth: avgTread.toDouble(),
          currentPressure: pressure,
          wear: selectedWearConditionsId.value,
          casing: selectedCasingConditionId.value,
          comments: finalComment,
        );

        lastInspectionDateStr.value = _formatDate(DateTime.now());

        // ✅ FIX: LastInspectionDate SecureStorage mein save karo
        // Taaki agli baar inspect screen khulne pe "Last Inspection" sahi dikhe
        await SecureStorage.saveLastInspectionDate(
          DateTime.now().toIso8601String(),
        );

        // ✅ FIX: InspectionCache mein bhi inspectionDate update karo
        // Taaki offline mode mein bhi "Last Inspection" sahi dikhe
        if (resolvedVehicleId != null && resolvedVehicleId! > 0) {
          await OfflineHiveService.updateTireInInspectionCache(
            resolvedVehicleId!.toString(),
            {
              'tireId': resolvedTireId,
              'wheelPosition': tire.wheelPosition ?? '',
              'inspectionDate': DateTime.now().toIso8601String(),
            },
          );
        }

        if (Get.isRegistered<AllVehicleController>()) {
          await Get.find<AllVehicleController>().refreshVehicles();
        }

        Get.back(result: true);

        AppSnackbar.success(
          'Tire Serial: ${tire.tireSerialNo} inspected successfully on Vehicle $displayVehicleNo',
          title: 'Inspection Successful',
        );
      } catch (e) {
        // Offline case mein bhi save karo
        await _saveConditionIds(
          tireId: resolvedTireId,
          wearId: selectedWearConditionsId.value,
          casingId: selectedCasingConditionId.value,
        );

        // ✅ FIX Bug 1: Offline submit ke baad bhi TyreHive update karo
        await OfflineHiveService.updateTyreInBox(resolvedTireId, {
          'outsideTread': outside.toDouble(),
          'middleTread': middle.toDouble(), // ✅ FIX: middleTread offline bhi save
          'insideTread': inside.toDouble(),
          'currentPressure': pressure,
          'wearConditionId': selectedWearConditionsId.value,
          'casingConditionId': selectedCasingConditionId.value,
        });

        // ✅ FIX Bug 1: TireDetailCache bhi update karo
        await _updateTireDetailCache(
          tireId: resolvedTireId,
          outsideTread: outside.toDouble(),
          middleTread: middle.toDouble(), // ✅ FIX: middleTread cache update
          insideTread: inside.toDouble(),
          currentPressure: pressure,
          wearConditionId: selectedWearConditionsId.value,
          casingConditionId: selectedCasingConditionId.value,
        );

        _updateParentTireLocally(
          wheelPosition: tire.wheelPosition ?? '',
          outsideTread: outside.toDouble(),
          insideTread: inside.toDouble(),
          currentTreadDepth: avgTread.toDouble(),
          currentPressure: pressure,
          wear: selectedWearConditionsId.value,
          casing: selectedCasingConditionId.value,
          comments: finalComment,
        );

        // ✅ FIX: Offline path mein bhi LastInspectionDate save karo
        await SecureStorage.saveLastInspectionDate(
          DateTime.now().toIso8601String(),
        );

        // ✅ FIX: Offline InspectionCache mein bhi inspectionDate update karo
        if (resolvedVehicleId != null && resolvedVehicleId! > 0) {
          await OfflineHiveService.updateTireInInspectionCache(
            resolvedVehicleId!.toString(),
            {
              'tireId': resolvedTireId,
              'wheelPosition': tire.wheelPosition ?? '',
              'inspectionDate': DateTime.now().toIso8601String(),
            },
          );
        }
        lastInspectionDateStr.value = _formatDate(DateTime.now());

        Get.back(result: true);

        if (e.toString().contains('Saved offline')) {
          AppSnackbar.offlineSuccess(
            'Tire Serial: ${tire.tireSerialNo} inspected successfully on Vehicle $displayVehicleNo\nWill be synced when you are back online.',
            title: 'Inspection Successful',
          );
        } else {
          Get.snackbar(
            'Sync Note',
            'Data updated locally. Server sync will retry.',
          );
        }
      }
    } catch (e) {
      Get.snackbar('Error', 'An unexpected error occurred: $e');
    } finally {
      isSubmitting.value = false;
    }
  }

  // =========================================================
  // _updateParentTireLocally
  // =========================================================
  void _updateParentTireLocally({
    required String wheelPosition,
    required double outsideTread,
    required double insideTread,
    required double currentTreadDepth,
    required double currentPressure,
    int? wear,
    int? casing,
    String? comments,
  }) {
    try {
      if (!Get.isRegistered<VehicleInspeController>()) return;

      final vehicleCtrl = Get.find<VehicleInspeController>();
      final idx = vehicleCtrl.tires.indexWhere(
            (t) => t.wheelPosition == wheelPosition,
      );

      if (idx == -1) {
        print('⚠️ Tire not found at position: $wheelPosition');
        return;
      }

      final existing = vehicleCtrl.tires[idx];
      final updated = InstalledTire(
        tireId: existing.tireId,
        tireSerialNo: existing.tireSerialNo,
        wheelPosition: existing.wheelPosition,
        vehicleId: existing.vehicleId,
        outsideTread: outsideTread,
        insideTread: insideTread,
        currentTreadDepth: currentTreadDepth,
        currentPressure: currentPressure,
        wearConditionId: wear ?? existing.wearConditionId,
        casingConditionId: casing ?? existing.casingConditionId,
        comments: comments ?? existing.comments,
        // ✅ Saare missing fields preserve karo
        middleTread: existing.middleTread,
        currentHours: existing.currentHours,
        currentMiles: existing.currentMiles,
        brandNo: existing.brandNo,
        sizeName: existing.sizeName,
        typeName: existing.typeName,
        manufacturerName: existing.manufacturerName,
        mountedRimId: existing.mountedRimId,
        percentageWorn: existing.percentageWorn,
        originalTread: existing.originalTread,
        removeAt: existing.removeAt,
        dispositionId: existing.dispositionId,
        removalReasonId: existing.removalReasonId,
        pressureType: existing.pressureType,
        locationId: existing.locationId,
        parentAccountId: existing.parentAccountId,
        mileageType: existing.mileageType,
        imagesLocation: existing.imagesLocation,
        inspectionDate: DateTime.now().toIso8601String(),
        registeredDate: existing.registeredDate,
        manufacturerId: existing.manufacturerId,
        typeId: existing.typeId,
        sizeId: existing.sizeId,
        wearNonSkid: existing.wearNonSkid,
        createdBy: existing.createdBy,
      );

      vehicleCtrl.tires[idx] = updated;
      vehicleCtrl.tires.refresh();

      // ✅ Cache bhi patch karo
      vehicleCtrl.patchTireInCache(updated);

      print(
        '✅ Local tire updated: pos=$wheelPosition '
            'outside=$outsideTread inside=$insideTread pressure=$currentPressure',
      );
    } catch (e) {
      print('⚠️ Local update error: $e');
    }
  }

  // =========================================================
  // HOT / COLD
  // =========================================================
  Future<void> toggleHotCold() async {
    isHotPressure.value = !isHotPressure.value;
    await _saveHotColdPref();
  }

  Future<void> _saveHotColdPref() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_hotColdKey, isHotPressure.value);
    } catch (e) {
      print('⚠️ _saveHotColdPref error: $e');
    }
  }

  // =========================================================
  // _updateTireDetailCache
  // Submit ke baad TireDetailCache update karo taaki
  // next time getTireById cache se fresh outsideTread/insideTread/pressure laaye
  // =========================================================
  Future<void> _updateTireDetailCache({
    required int tireId,
    required double outsideTread,
    required double insideTread,
    required double currentPressure,
    required int wearConditionId,
    required int casingConditionId,
    double middleTread = 0.0, // ✅ FIX: middleTread param added
  }) async {
    try {
      final cached = OfflineHiveService.getTireDetailCache(tireId);
      if (cached == null) return;

      final decoded = jsonDecode(cached) as Map<String, dynamic>;
      final innerModel = decoded['model'] as Map<String, dynamic>?;
      if (innerModel == null) return;

      innerModel['outsideTread'] = outsideTread;
      // ✅ FIX: middleTread bhi cache mein update karo
      innerModel['middleTread'] = middleTread;
      innerModel['insideTread'] = insideTread;
      innerModel['airPressure'] = currentPressure;
      innerModel['currentPressure'] = currentPressure;
      innerModel['wearConditionId'] = wearConditionId;
      innerModel['casingConditionId'] = casingConditionId;
      decoded['model'] = innerModel;

      await OfflineHiveService.saveTireDetailCache(tireId, jsonEncode(decoded));
      print(
        '💾 TireDetailCache updated: tireId=$tireId outside=$outsideTread middle=$middleTread inside=$insideTread pressure=$currentPressure',
      );
    } catch (e) {
      print('⚠️ _updateTireDetailCache error: $e');
    }
  }

  Future<void> _loadHotColdPref() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.containsKey(_hotColdKey)) {
        isHotPressure.value = prefs.getBool(_hotColdKey) ?? false;
      }
    } catch (e) {
      print('⚠️ _loadHotColdPref error: $e');
    }

  }

  @override
  void onClose() {
    _isDisposed = true;
    airPressureController.dispose();
    commentCtrl.dispose();
    wearConditionsId.dispose();
    casingConditionsId.dispose();
    previousCommentsCtrl.dispose();
    super.onClose();
  }
}