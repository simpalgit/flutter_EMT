import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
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
import 'package:emtrack/inspection/vehicle_inspe_view.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/app_snackbar.dart';
import '../utils/hive_prefe.dart';
import 'package:emtrack/utils/app_logger.dart';

class InspectTyreController extends GetxController {
  final InspectTyreService service = InspectTyreService();
  final MasterDataService _masterService = MasterDataService();
  final InspectionService _inspectionService = InspectionService();
  final commentCtrl = TextEditingController();
  final previousCommentsCtrl = TextEditingController();

  // ✅ Still Relevant checkbox state (old app: stillRelevant boolean)
  final RxBool stillRelevant = false.obs;

  /// Toggle "Still Relevant" checkbox — same logic as old Ionic app's
  /// previousCommentsOnChange(). When checked, copy prevComments into
  /// comment field; when unchecked, clear so user types fresh comment.
  /// Toggle stillRelevant checkbox — old Ionic app ka exact behaviour:
  /// Checked   → commentCtrl mein prevComments copy ho (editable, submit pe prevComments jaata hai)
  /// Unchecked → commentCtrl clear ho (fresh comment ke liye blank box)
  void previousCommentsOnChange() {
    stillRelevant.value = !stillRelevant.value;
    if (stillRelevant.value) {
      // ✅ Checked: purana comment comment field mein copy karo
      commentCtrl.text = previousCommentsCtrl.text;
    } else {
      // ✅ Unchecked: blank box — user naya comment type kare
      commentCtrl.clear();
    }
  }

  final RxList<InstalledTire> tires = <InstalledTire>[].obs;
  final picker = ImagePicker();

  late InstalledTire tire;
  final RxBool isSubmitting = false.obs;

  /// noOfTreadDepthReadings from location setting (Web Portal → Manage Location → Edit)
  /// 1 = Only Outside, 2 = Outside + Inside, 3 = Outside + Middle + Inside
  final RxInt noOfTreadDepthReadings = 3.obs;

  final airPressureController = TextEditingController();

  // ✅ NEW: Tread TextEditingControllers — user directly type kar sake
  final outsideTreadController = TextEditingController();
  final middleTreadController = TextEditingController();
  final insideTreadController = TextEditingController();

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
  Rx<TyreModel?> tyreData = Rx<TyreModel?>(null);
  final RxString lastInspectionDateStr = 'N/A'.obs;

  RxList<File> localImages = <File>[].obs;
  RxBool isUploadingImages = false.obs;

  bool _userEditedComment = false;
  bool _isDisposed = false;

  String pget_prefsKey() => 'inspect_tire_images_${tire.tireId ?? 0}';
  String get _prefsKey => 'inspect_tire_images_${tire.tireId ?? 0}';
  String get _hotColdKey => 'inspect_tire_hotcold_${tire.tireId ?? 0}';
  String get _commentKey => 'inspect_tire_comment_${tire.tireId ?? 0}';
  // ✅ stillRelevant checkbox state persist karne ke liye key (per tireId)
  String get _stillRelevantKey => 'inspect_tire_still_relevant_${tire.tireId ?? 0}';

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
      AppLogger.d('💾 Conditions saved: tire=$tireId wear=$wearId casing=$casingId');
    } catch (e) {
      AppLogger.d('⚠️ _saveConditionIds error: $e');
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
      AppLogger.d('⚠️ _loadConditionIds error: $e');
      return {'wearId': 0, 'casingId': 0};
    }
  }

  // =========================================================
  // UNIT CONVERSION
  // =========================================================
  double convertFromPsi(double psiValue, String targetUnit) {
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

  double convertToPsi(double currentVal, String currentUnit) {
    switch (currentUnit.toUpperCase()) {
      case 'KPA':
        return currentVal / 6.89476;
      case 'BAR':
        return currentVal / 0.0689476;
      case 'PSI':
      default:
        return currentVal;
    }
  }

  // =========================================================
  // HELPERS
  // =========================================================
  String clean(dynamic val) {
    if (val == null) return '';
    final d = double.tryParse(val.toString());
    if (d == null) return val.toString();
    if (d == d.truncateToDouble()) return d.toInt().toString();
    return d.toStringAsFixed(2);
  }

  String cleanPressure(dynamic val) {
    if (val == null) return '';
    final d = double.tryParse(val.toString());
    if (d == null) return val.toString();
    if (d == d.truncateToDouble()) return d.toInt().toString();
    if (pressureUnit.value.toUpperCase() == 'BAR') {
      return d.toStringAsFixed(2);
    }
    return d.toStringAsFixed(1);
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
      if (prefs.containsKey(_commentKey)) {
        return prefs.getString(_commentKey) ?? '';
      }
      // ✅ FIX Bug-3: Sync ke baad realId SP mein nahi hoti — tempId se migrate karo
      final realId = tire.tireId;
      if (realId != null && realId > 0) {
        for (final key in prefs.getKeys()) {
          if (!key.startsWith('inspect_tire_comment_-')) continue;
          final tempIdStr = key.replaceFirst('inspect_tire_comment_', '');
          final tempId = int.tryParse(tempIdStr);
          if (tempId == null || tempId >= 0) continue;
          final mapped = prefs.getInt('tyre_real_id_$tempId');
          if (mapped == realId) {
            final val = prefs.getString(key) ?? '';
            if (val.isNotEmpty) {
              await prefs.setString(_commentKey, val);
              AppLogger.d('🔑 Migrated comment: $key → $_commentKey');
            }
            return val;
          }
        }
      }
      return '';
    } catch (e) {
      AppLogger.d('⚠️ _loadPersistedComment error: $e');
      return '';
    }
  }

  Future<void> _savePersistedComment(String comment) async {
    try {
      final cleaned = comment.trim();
      if (cleaned.isEmpty || cleaned.toLowerCase() == 'rotation') return;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_commentKey, cleaned);
      AppLogger.d('💾 Comment saved for tire ${tire.tireId}: "$cleaned"');
    } catch (e) {
      AppLogger.d('⚠️ _savePersistedComment error: $e');
    }
  }

  // ✅ stillRelevant checkbox state save karo (per tireId)
  Future<void> _saveStillRelevant(bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_stillRelevantKey, value);
      AppLogger.d('💾 stillRelevant saved for tire ${tire.tireId}: $value');
    } catch (e) {
      AppLogger.d('⚠️ _saveStillRelevant error: $e');
    }
  }

  // ✅ stillRelevant checkbox state load karo (per tireId)
  Future<bool> _loadStillRelevant() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.containsKey(_stillRelevantKey)) {
        return prefs.getBool(_stillRelevantKey) ?? false;
      }
      // ✅ FIX Bug-3: Sync ke baad realId SP mein nahi hoti — tempId se migrate karo
      final realId = tire.tireId;
      if (realId != null && realId > 0) {
        for (final key in prefs.getKeys()) {
          if (!key.startsWith('inspect_tire_still_relevant_-')) continue;
          final tempIdStr = key.replaceFirst('inspect_tire_still_relevant_', '');
          final tempId = int.tryParse(tempIdStr);
          if (tempId == null || tempId >= 0) continue;
          final mapped = prefs.getInt('tyre_real_id_$tempId');
          if (mapped == realId) {
            final val = prefs.getBool(key) ?? false;
            await prefs.setBool(_stillRelevantKey, val);
            AppLogger.d('🔑 Migrated stillRelevant: $key → $_stillRelevantKey');
            return val;
          }
        }
      }
      return false;
    } catch (e) {
      AppLogger.d('⚠️ _loadStillRelevant error: $e');
      return false;
    }
  }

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
    if (api.isNotEmpty && api.toLowerCase() != 'rotation') return api;
    final tc = (tireComment ?? '').trim();
    if (tc.isNotEmpty && tc.toLowerCase() != 'rotation') return tc;
    return '';
  }

  // =========================================================
  // onInit
  // =========================================================
  @override
  void onInit() async {
    super.onInit();
    // Load noOfTreadDepthReadings from SecureStorage (set by Web Portal → Manage Location)
    noOfTreadDepthReadings.value = SecureStorage.getNoOfTreadDepthReadings();
    tire = Get.arguments as InstalledTire;
    // ✅ FIX: Agar tyre offline-created tha (negative tempId), sync ke baad
    // real ID mil sakti hai — SP keys migrate karo taaki comment/image/hotcold milein
    await _migrateTempIdKeysIfNeeded();
    _loadPreferences();
    await _loadHotColdPref();
    await _setInitialValuesFromTire();
    await loadMasterData();
    await loadTireData();
    await _loadSavedImages();
    _preselectConditions();
  }

  /// Agar tire.tireId negative hai (temp), check karo SP mein real ID hai kya.
  /// Agar hai, toh purani temp keys ka data real keys pe copy karo.
  Future<void> _migrateTempIdKeysIfNeeded() async {
    try {
      final tempId = tire.tireId;
      if (tempId == null || tempId >= 0) return; // sirf negative temp IDs ke liye

      final prefs = await SharedPreferences.getInstance();
      final realId = prefs.getInt('tyre_real_id_$tempId');
      if (realId == null || realId <= 0) return;

      // Real ID mili — tire ko update karo
      AppLogger.d('🔑 InspectTyre: Migrating temp=$tempId → real=$realId');
      tire = InstalledTire(
        tireId: realId,
        tireSerialNo: tire.tireSerialNo,
        wheelPosition: tire.wheelPosition,
        vehicleId: tire.vehicleId,
        currentHours: tire.currentHours,
        currentMiles: tire.currentMiles,
        currentTreadDepth: tire.currentTreadDepth,
        percentageWorn: tire.percentageWorn,
        outsideTread: tire.outsideTread,
        middleTread: tire.middleTread,
        insideTread: tire.insideTread,
        currentPressure: tire.currentPressure,
        originalTread: tire.originalTread,
        removeAt: tire.removeAt,
        wearConditionId: tire.wearConditionId,
        casingConditionId: tire.casingConditionId,
        comments: tire.comments,
        brandNo: tire.brandNo,
        inspectionDate: tire.inspectionDate,
        isFromSearch: tire.isFromSearch,
        sizeName: tire.sizeName,
        typeName: tire.typeName,
        manufacturerName: tire.manufacturerName,
        dispositionId: tire.dispositionId,
        imagesLocation: tire.imagesLocation,
        locationId: tire.locationId,
        parentAccountId: tire.parentAccountId,
        mileageType: tire.mileageType,
        registeredDate: tire.registeredDate,
        manufacturerId: tire.manufacturerId,
        typeId: tire.typeId,
        sizeId: tire.sizeId,
        mountedRimId: tire.mountedRimId,
        pressureType: tire.pressureType,
        wearNonSkid: tire.wearNonSkid,
        removalReasonId: tire.removalReasonId,
        createdBy: tire.createdBy,
      );

      // ✅ Purani temp keys ka data real keys pe copy karo (comment, hotcold, images, stillRelevant)
      final tempCommentKey      = 'inspect_tire_comment_$tempId';
      final tempHotColdKey      = 'inspect_tire_hotcold_$tempId';
      final tempImagesKey       = 'inspect_tire_images_$tempId';
      final tempStillRelKey     = 'inspect_tire_still_relevant_$tempId';

      final realCommentKey      = 'inspect_tire_comment_$realId';
      final realHotColdKey      = 'inspect_tire_hotcold_$realId';
      final realImagesKey       = 'inspect_tire_images_$realId';
      final realStillRelKey     = 'inspect_tire_still_relevant_$realId';

      // Comment migrate
      if (!prefs.containsKey(realCommentKey)) {
        final oldComment = prefs.getString(tempCommentKey);
        if (oldComment != null && oldComment.isNotEmpty) {
          await prefs.setString(realCommentKey, oldComment);
          AppLogger.d('🔑 Migrated comment: $tempCommentKey → $realCommentKey');
        }
      }
      // HotCold migrate
      if (!prefs.containsKey(realHotColdKey)) {
        final oldHot = prefs.getBool(tempHotColdKey);
        if (oldHot != null) {
          await prefs.setBool(realHotColdKey, oldHot);
        }
      }
      // stillRelevant migrate
      if (!prefs.containsKey(realStillRelKey)) {
        final oldStillRel = prefs.getBool(tempStillRelKey);
        if (oldStillRel != null) {
          await prefs.setBool(realStillRelKey, oldStillRel);
          AppLogger.d('🔑 Migrated stillRelevant: $tempStillRelKey → $realStillRelKey');
        }
      }
      // Images migrate
      if (!prefs.containsKey(realImagesKey)) {
        final oldImages = prefs.getStringList(tempImagesKey);
        if (oldImages != null && oldImages.isNotEmpty) {
          await prefs.setStringList(realImagesKey, oldImages);
          AppLogger.d('🔑 Migrated images: $tempImagesKey → $realImagesKey');
        }
      }

      // Also update vehicleId if vehicle was also a temp
      if (tire.vehicleId != null && tire.vehicleId! < 0) {
        final realVehicleId = prefs.getInt('vehicle_real_id_${tire.vehicleId}');
        if (realVehicleId != null && realVehicleId > 0) {
          tire = InstalledTire(
            tireId: realId,
            tireSerialNo: tire.tireSerialNo,
            wheelPosition: tire.wheelPosition,
            vehicleId: realVehicleId,
            currentHours: tire.currentHours,
            currentMiles: tire.currentMiles,
            currentTreadDepth: tire.currentTreadDepth,
            percentageWorn: tire.percentageWorn,
            outsideTread: tire.outsideTread,
            middleTread: tire.middleTread,
            insideTread: tire.insideTread,
            currentPressure: tire.currentPressure,
            originalTread: tire.originalTread,
            removeAt: tire.removeAt,
            wearConditionId: tire.wearConditionId,
            casingConditionId: tire.casingConditionId,
            comments: tire.comments,
            brandNo: tire.brandNo,
            inspectionDate: tire.inspectionDate,
            isFromSearch: tire.isFromSearch,
            sizeName: tire.sizeName,
            typeName: tire.typeName,
            manufacturerName: tire.manufacturerName,
            dispositionId: tire.dispositionId,
            imagesLocation: tire.imagesLocation,
            locationId: tire.locationId,
            parentAccountId: tire.parentAccountId,
            mileageType: tire.mileageType,
            registeredDate: tire.registeredDate,
            manufacturerId: tire.manufacturerId,
            typeId: tire.typeId,
            sizeId: tire.sizeId,
            mountedRimId: tire.mountedRimId,
            pressureType: tire.pressureType,
            wearNonSkid: tire.wearNonSkid,
            removalReasonId: tire.removalReasonId,
            createdBy: tire.createdBy,
          );
        }
      }
    } catch (e) {
      AppLogger.d('⚠️ _migrateTempIdKeysIfNeeded error: $e');
    }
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

  // =========================================================
  // _setInitialValuesFromTire
  // =========================================================
  Future<void> _setInitialValuesFromTire() async {
    final persistedComment = await _loadPersistedComment();
    // ✅ stillRelevant pichli baar ka state load karo
    final savedStillRelevant = await _loadStillRelevant();

    final rawTireComment = (tire.comments ?? '').trim();
    final tireComment =
    rawTireComment.toLowerCase() == 'rotation' ? '' : rawTireComment;

    final resolvedComment = _resolveComment(
      tireComment: tireComment,
      apiComment: null,
      persistedComment: persistedComment,
    );

    commentCtrl.addListener(() {
      _userEditedComment = true;
      model.update((m) => m!.comments = commentCtrl.text);
    });

    // ✅ OLD APP behaviour:
    //    - previousCommentsCtrl = purana comment (readonly box, sirf dekhne ke liye)
    //    - stillRelevant = pichli baar jo save kiya tha woh load karo
    //    - stillRelevant true tha → commentCtrl mein prevComment copy karo
    //    - stillRelevant false tha → commentCtrl blank rakho
    previousCommentsCtrl.text = resolvedComment;
    stillRelevant.value = savedStillRelevant;
    if (savedStillRelevant) {
      // Checked tha → comments box mein prevComment dikhao (same as old app)
      commentCtrl.text = resolvedComment;
    } else {
      // Unchecked tha → blank box
      commentCtrl.text = '';
    }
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

    // ✅ Tread TextControllers initial values
    outsideTreadController.text = clean(tire.outsideTread ?? 0.0);
    middleTreadController.text = clean(tire.middleTread ?? 0.0);
    insideTreadController.text = clean(tire.insideTread ?? 0.0);

    double initialDisplayValue =
    convertFromPsi(tire.currentPressure ?? 0.0, pressureUnit.value);
    airPressureController.text = cleanPressure(initialDisplayValue);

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
      lastInspectionDateStr.value = _formatDate(DateTime.now());
    }
  }

  // =========================================================
  // _preselectConditions
  // =========================================================
  void _preselectConditions() {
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

    if (selectedCasingConditionId.value > 0 &&
        casingConditionIdList.isNotEmpty) {
      final idx =
      casingConditionIdList.indexOf(selectedCasingConditionId.value);
      if (idx >= 0 && idx < casingConditionList.length) {
        casingConditionsId.text = casingConditionList[idx];
      } else {
        casingConditionsId.clear();
      }
    } else {
      casingConditionsId.clear();
    }

    update();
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
      lastInspectionDateStr.value = _formatDate(DateTime.now());
    }

    if (tire.tireId != null && tire.tireId != 0) {
      final saved = await _loadConditionIds(tire.tireId!);
      AppLogger.d('📦 SP conditions: wear=$saved wear=${saved['wearId']}');

      final argOutside = tire.outsideTread ?? 0.0;
      final argMiddle = tire.middleTread ?? 0.0;
      final argInside = tire.insideTread ?? 0.0;
      final argPressure = tire.currentPressure ?? 0.0;

      try {
        final data = await service.getTireById(tire.tireId!);
        if (_isDisposed) return;
        final apiModel = InspectTyreModel.fromJson(data);

        if (apiModel.imagesLocation != null &&
            apiModel.imagesLocation!.isNotEmpty) {
          try {
            final List<String> serverPaths = await service.fetchTireImages(
              tire.tireId!,
              vehicleId: int.tryParse(tire.vehicleId?.toString() ?? '0'),
            );
            if (serverPaths.isNotEmpty && localImages.isEmpty) {
              for (var remoteUrl in serverPaths) {
                _injectRemoteImageUrl(remoteUrl);
              }
            }
          } catch (_) {}
        }

        model.update((m) {
          final apiOutside = apiModel.outsideTread ?? 0.0;
          final apiMiddle = apiModel.middleTread ?? 0.0;
          final apiInside = apiModel.insideTread ?? 0.0;
          final apiPressure =
              apiModel.airPressure ?? apiModel.currentPressure ?? 0.0;

          m!.outsideTread = apiOutside > argOutside ? apiOutside : argOutside;
          m.middleTread = apiMiddle > argMiddle ? apiMiddle : argMiddle;
          m.insideTread = apiInside > argInside ? apiInside : argInside;
          m.airPressure = apiPressure > argPressure ? apiPressure : argPressure;
          m.currentPressure = m.airPressure!;

          selectedWearConditionsId.value = saved['wearId']! > 0
              ? saved['wearId']!
              : (apiModel.wearConditionId ?? tire.wearConditionId ?? 0);
          selectedCasingConditionId.value = saved['casingId']! > 0
              ? saved['casingId']!
              : (apiModel.casingConditionId ?? tire.casingConditionId ?? 0);

          _calcAverage(m);
        });

        // ✅ API load ke baad tread controllers update karo
        outsideTreadController.text = clean(model.value.outsideTread);
        middleTreadController.text = clean(model.value.middleTread);
        insideTreadController.text = clean(model.value.insideTread);

        double apiDisplayValue =
        convertFromPsi(model.value.airPressure ?? 0.0, pressureUnit.value);
        airPressureController.text = cleanPressure(apiDisplayValue);
      } catch (e) {
        AppLogger.d('❌ API load failed — arg/Hive se values use kar rahe hain');
        final hiveTyre = (tire.tireId != null && tire.tireId! > 0)
            ? OfflineHiveService.getTyreById(tire.tireId!)
            : null;

        model.update((m) {
          if (hiveTyre != null) {
            final hiveOutside = hiveTyre.outsideTread ?? 0.0;
            final hiveMiddle = hiveTyre.middleTread ?? 0.0;
            final hiveInside = hiveTyre.insideTread ?? 0.0;
            final hivePressure = hiveTyre.currentPressure ?? 0.0;

            m!.outsideTread =
            hiveOutside > argOutside ? hiveOutside : argOutside;
            m.middleTread = hiveMiddle > argMiddle ? hiveMiddle : argMiddle;
            m.insideTread = hiveInside > argInside ? hiveInside : argInside;
            m.airPressure =
            hivePressure > argPressure ? hivePressure : argPressure;
            m.currentPressure = m.airPressure!;
          } else {
            m!.outsideTread = argOutside;
            m.middleTread = argMiddle;
            m.insideTread = argInside;
            m.airPressure = argPressure;
            m.currentPressure = argPressure;
          }
          _calcAverage(m);
        });

        // ✅ Offline/Hive load ke baad bhi controllers update karo
        outsideTreadController.text = clean(model.value.outsideTread);
        middleTreadController.text = clean(model.value.middleTread);
        insideTreadController.text = clean(model.value.insideTread);

        if (model.value.airPressure != null && model.value.airPressure! > 0) {
          double localDisplayValue = convertFromPsi(
              model.value.airPressure!, pressureUnit.value);
          airPressureController.text = cleanPressure(localDisplayValue);
        }
      }
    }
    _preselectConditions();
  }

  void _injectRemoteImageUrl(String url) {
    final remoteFile = File(url);
    if (!localImages.any((f) => f.path == url)) {
      localImages.add(remoteFile);
    }
  }

  // =========================================================
  // IMAGE helpers
  // =========================================================
  Future<void> _loadSavedImages() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      List<String> paths = prefs.getStringList(_prefsKey) ?? [];

      // ✅ FIX Bug-3: SP mein realId key nahi hai — tempId se migrate karo
      if (paths.isEmpty) {
        final realId = tire.tireId;
        if (realId != null && realId > 0) {
          for (final key in prefs.getKeys()) {
            if (!key.startsWith('inspect_tire_images_-')) continue;
            final tempIdStr = key.replaceFirst('inspect_tire_images_', '');
            final tempId = int.tryParse(tempIdStr);
            if (tempId == null || tempId >= 0) continue;
            final mapped = prefs.getInt('tyre_real_id_$tempId');
            if (mapped == realId) {
              paths = prefs.getStringList(key) ?? [];
              if (paths.isNotEmpty) {
                await prefs.setStringList(_prefsKey, paths);
                AppLogger.d('🔑 Migrated images SP: $key → $_prefsKey');
              }
              break;
            }
          }
        }
      }

      final existing = paths
          .map((p) => File(p))
          .where((f) => f.path.startsWith('http') || f.existsSync())
          .toList();

      if (existing.isNotEmpty) {
        localImages.assignAll(existing);
        return;
      }

      // ✅ FIX Bug-3: SP mein local paths nahi hain (sync ke baad clear ho gayi).
      // TireDetailCache mein imagesLocation check karo — sync ke baad server URL wahan hoti hai.
      final tireId = tire.tireId;
      if (tireId != null && tireId > 0) {
        final cached = OfflineHiveService.getTireDetailCache(tireId);
        if (cached != null) {
          try {
            final decoded = jsonDecode(cached) as Map<String, dynamic>;
            final innerModel = decoded['model'] as Map<String, dynamic>?;
            final loc = innerModel?['imagesLocation']?.toString() ?? '';
            if (loc.isNotEmpty) {
              final urls = loc
                  .split(',')
                  .map((e) => e.trim())
                  .where((e) => e.startsWith('http'))
                  .toList();
              if (urls.isNotEmpty) {
                localImages.assignAll(urls.map((u) => File(u)).toList());
                // SP mein bhi save karo taaki agli baar fast load ho
                try {
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setStringList(_prefsKey, urls);
                } catch (_) {}
                AppLogger.d('✅ _loadSavedImages: loaded ${urls.length} image(s) from TireDetailCache for tireId=$tireId');
                return;
              }
            }
          } catch (e) {
            AppLogger.d('⚠️ _loadSavedImages TireDetailCache parse error: $e');
          }
        }
      }
    } catch (e) {
      AppLogger.d('⚠️ _loadSavedImages error: $e');
    }
  }

  Future<void> _saveImagePaths() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final paths = localImages.map((f) => f.path).toList();
      await prefs.setStringList(_prefsKey, paths);
    } catch (e) {
      AppLogger.d('⚠️ _saveImagePaths error: $e');
    }
  }

  // =========================================================
  // AIR PRESSURE
  // =========================================================
  void onAirPressureChanged(String value) {
    final parsed = double.tryParse(value);
    if (parsed != null) {
      double displayValue = double.parse(cleanPressure(parsed));
      double originalPsi = convertToPsi(displayValue, pressureUnit.value);
      model.value.airPressure = originalPsi;
      model.value.currentPressure = originalPsi;
    }
  }

  void incAir() {
    double nativeStep = 0.5;
    if (pressureUnit.value.toUpperCase() == 'KPA') {
      nativeStep = 5.0;
    } else if (pressureUnit.value.toUpperCase() == 'BAR') {
      nativeStep = 0.05;
    }
    if (isHotPressure.value) nativeStep = nativeStep * 2;

    double currentDisplayValue =
    convertFromPsi(model.value.airPressure ?? 0.0, pressureUnit.value);
    double targetedDisplayValue = currentDisplayValue + nativeStep;

    targetedDisplayValue = double.parse(cleanPressure(targetedDisplayValue));
    double transformedPsiValue =
    convertToPsi(targetedDisplayValue, pressureUnit.value);

    model.update((m) {
      m!.airPressure = transformedPsiValue;
      m.currentPressure = m.airPressure!;
    });
    airPressureController.text = cleanPressure(targetedDisplayValue);
  }

  void decAir() {
    double nativeStep = 0.5;
    if (pressureUnit.value.toUpperCase() == 'KPA') {
      nativeStep = 5.0;
    } else if (pressureUnit.value.toUpperCase() == 'BAR') {
      nativeStep = 0.05;
    }
    if (isHotPressure.value) nativeStep = nativeStep * 2;

    double currentDisplayValue =
    convertFromPsi(model.value.airPressure ?? 0.0, pressureUnit.value);
    double targetedDisplayValue =
    (currentDisplayValue - nativeStep).clamp(0.0, double.infinity);

    targetedDisplayValue = double.parse(cleanPressure(targetedDisplayValue));
    double transformedPsiValue =
    convertToPsi(targetedDisplayValue, pressureUnit.value);

    model.update((m) {
      m!.airPressure = transformedPsiValue;
      m.currentPressure = m.airPressure!;
    });
    airPressureController.text = cleanPressure(targetedDisplayValue);
  }

  // =========================================================
  // ✅ TREAD onChange HANDLERS — user type kare toh model update ho
  // =========================================================
  void onOutsideTreadChanged(String value) {
    final val = double.tryParse(value) ?? 0.0;
    model.update((m) {
      m!.outsideTread = val;
      _calcAverage(m);
    });
  }

  void onMiddleTreadChanged(String value) {
    final val = double.tryParse(value) ?? 0.0;
    model.update((m) {
      m!.middleTread = val;
      _calcAverage(m);
    });
  }

  void onInsideTreadChanged(String value) {
    final val = double.tryParse(value) ?? 0.0;
    model.update((m) {
      m!.insideTread = val;
      _calcAverage(m);
    });
  }

  // =========================================================
  // ✅ INC/DEC — button press pe controller text bhi sync ho
  // =========================================================
  void incOutside() => model.update((m) {
    m!.outsideTread++;
    outsideTreadController.text = clean(m.outsideTread);
    _calcAverage(m);
  });

  void decOutside() => model.update((m) {
    if (m!.outsideTread > 0) m.outsideTread--;
    outsideTreadController.text = clean(m.outsideTread);
    _calcAverage(m);
  });

  void incMiddle() => model.update((m) {
    m!.middleTread++;
    middleTreadController.text = clean(m.middleTread);
    _calcAverage(m);
  });

  void decMiddle() => model.update((m) {
    if (m!.middleTread > 0) m.middleTread--;
    middleTreadController.text = clean(m.middleTread);
    _calcAverage(m);
  });

  void incInside() => model.update((m) {
    m!.insideTread++;
    insideTreadController.text = clean(m.insideTread);
    _calcAverage(m);
  });

  void decInside() => model.update((m) {
    if (m!.insideTread > 0) m.insideTread--;
    insideTreadController.text = clean(m.insideTread);
    _calcAverage(m);
  });

  void _calcAverage(InspectTyreModel m) {
    final int readingCount = noOfTreadDepthReadings.value;
    double avg;

    // ✅ Old app se exact match — showAndHideTreadDepth() logic:
    // count=1: Only Middle
    // count=2: Outside + Inside
    // count=3: Outside + Middle + Inside (ALWAYS divide by 3)
    if (readingCount == 1) {
      avg = m.middleTread;
    } else if (readingCount == 2) {
      avg = (m.outsideTread + m.insideTread) / 2;
    } else {
      // count==3: always (outside + inside + middle) / 3
      avg = (m.outsideTread + m.insideTread + m.middleTread) / 3;
    }

    String formatted = avg.toStringAsFixed(2);
    m.averageTread = formatted.replaceAll(RegExp(r"([.]*0+)(?!.*\d)"), "");
    m.currentTreadDepth = avg;

    // ✅ % Worn — same formula as old Ionic app's showAndHideTreadDepth()
    final removeAt   = tire.removeAt    ?? 0.0;
    final origTread  = tire.originalTread ?? 0.0;
    final denominator = origTread - removeAt;

    if (denominator != 0) {
      double usd1 = 0, usd2 = 0, usd3 = 0;
      if (readingCount == 1) {
        usd1 = ((1 - (m.middleTread - removeAt) / denominator) * 100).roundToDouble();
        m.percentageWorn = usd1;
      } else if (readingCount == 2) {
        usd3 = ((1 - (m.outsideTread - removeAt) / denominator) * 100).roundToDouble();
        usd2 = ((1 - (m.insideTread  - removeAt) / denominator) * 100).roundToDouble();
        m.percentageWorn = (usd3 + usd2) / 2;
      } else {
        usd3 = ((1 - (m.outsideTread - removeAt) / denominator) * 100).roundToDouble();
        usd2 = ((1 - (m.insideTread  - removeAt) / denominator) * 100).roundToDouble();
        usd1 = ((1 - (m.middleTread  - removeAt) / denominator) * 100).roundToDouble();
        m.percentageWorn = (usd1 + usd2 + usd3) / 3;
      }
    }
  }  // =========================================================
  // IMAGE PICK
  // =========================================================
  Future<void> pickImage(ImageSource source) async {
    try {
      final img = await picker.pickImage(source: source, imageQuality: 80);
      if (img != null) {
        final permanentFile = await _copyToPermanentStorage(img.path);
        localImages.add(permanentFile);
        await _saveImagePaths();
      }
    } catch (e) {
      AppLogger.d('⚠️ pickImage error: $e');
    }
  }

  Future<File> _copyToPermanentStorage(String tempPath) async {
    final docsDir = await getApplicationDocumentsDirectory();
    final imagesDir = Directory(p.join(docsDir.path, 'inspect_images'));
    if (!imagesDir.existsSync()) {
      imagesDir.createSync(recursive: true);
    }
    final tireId = tire.tireId ?? 0;
    final fileName =
        'tire_${tireId}_${DateTime.now().millisecondsSinceEpoch}.jpg';
    final destPath = p.join(imagesDir.path, fileName);
    final copiedFile = await File(tempPath).copy(destPath);
    AppLogger.d('📷 Image permanently saved: $destPath');
    return copiedFile;
  }

  Future<void> removeLocalImage(int index) async {
    if (index >= 0 && index < localImages.length) {
      final file = localImages[index];
      localImages.removeAt(index);
      await _saveImagePaths();
      try {
        if (file.existsSync() && !file.path.startsWith('http')) {
          file.deleteSync();
        }
      } catch (e) {
        AppLogger.d('⚠️ Image delete error: $e');
      }
    }
  }

  void removeTyre(int tireId) {
    model.value = InspectTyreModel(tireId: tireId);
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
        'middleTread': (tire.middleTread ?? 0).toDouble(),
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
      final realPhysicalFiles =
      localImages.where((f) => !f.path.startsWith('http')).toList();
      if (realPhysicalFiles.isNotEmpty) {
        imagesLocation = await service.uploadTireImages(
          images: realPhysicalFiles,
          tireId: resolvedTireId,
        );
      }

      final outside = model.value.outsideTread ?? 0;
      final inside = model.value.insideTread ?? 0;
      final middle = model.value.middleTread ?? 0;
      final pressure = model.value.airPressure ?? 0.0;
      final _treadCount = noOfTreadDepthReadings.value;
      // ✅ Old app exact match — showAndHideTreadDepth():
      // count=1: middle only
      // count=2: (outside + inside) / 2
      // count=3: (outside + inside + middle) / 3 — always
      final double avgTread = _treadCount == 1
          ? middle.toDouble()
          : _treadCount == 2
          ? (outside + inside) / 2
          : (outside + inside + middle) / 3;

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

      if (resolvedVehicleId == null || resolvedVehicleId == 0) {
        try {
          if (resolvedTireId > 0) {
            final hiveTyre = OfflineHiveService.getTyreById(resolvedTireId);
            if (hiveTyre?.vehicleId != null && hiveTyre!.vehicleId! > 0) {
              resolvedVehicleId = hiveTyre.vehicleId;
            } else {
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
                      .value as List?;
                  if (tires != null &&
                      tires.any(
                            (t) =>
                        t is Map &&
                            t['tireId']?.toString() ==
                                resolvedTireId.toString(),
                      )) {
                    resolvedVehicleId = int.tryParse(key);
                    break;
                  }
                } catch (_) {}
              }
            }
          }
        } catch (e) {
          AppLogger.d('⚠️ vehicleId resolution error: $e');
        }
      }

      // ✅ Old app style: stillRelevant checked ho toh prevComments use karo, warna typed comment
      final finalComment = stillRelevant.value
          ? previousCommentsCtrl.text.trim()
          : commentCtrl.text.trim();
      await _savePersistedComment(finalComment);
      // ✅ stillRelevant checkbox state bhi persist karo — dobara kholne par same state mile
      await _saveStillRelevant(stillRelevant.value);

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
        'imagesLocation': imagesLocation.isNotEmpty
            ? imagesLocation
            : tire.imagesLocation ?? '',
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
        'percentageWorn': model.value?.percentageWorn ?? tire.percentageWorn ?? 0.0,
        'originalTread': tire.originalTread ?? 0.0,
        'removeAt': tire.removeAt ?? 0.0,
        'pressureType': isHotPressure.value ? 'H' : 'C',
      };

      Future<void> patchInspectionCache() async {
        if (resolvedVehicleId == null || resolvedVehicleId == 0) return;
        try {
          final cachedJson = OfflineHiveService.getInspectionCache(
            resolvedVehicleId.toString(),
          );
          if (cachedJson == null) return;
          final jsonData = jsonDecode(cachedJson) as Map<String, dynamic>;
          final modelMap = jsonData['model'] as Map<String, dynamic>?;
          if (modelMap == null) return;
          final tireList = modelMap['installedTires'] as List? ?? [];
          for (final t in tireList) {
            final ct = t as Map<String, dynamic>;
            if (ct['tireId'] == resolvedTireId) {
              ct['outsideTread'] = outside.toDouble();
              ct['middleTread'] = middle.toDouble();
              ct['insideTread'] = inside.toDouble();
              ct['currentTreadDepth'] = avgTread.toDouble();
              ct['currentPressure'] = pressure;
              ct['wearConditionId'] = selectedWearConditionsId.value;
              ct['casingConditionId'] = selectedCasingConditionId.value;
              ct['comments'] = finalComment;
              ct['inspectionDate'] = DateTime.now().toIso8601String();
              ct['pressureType'] = isHotPressure.value ? 'H' : 'C';
              if (imagesLocation.isNotEmpty) {
                ct['imagesLocation'] = imagesLocation;
              }
              break;
            }
          }
          modelMap['installedTires'] = tireList;
          jsonData['model'] = modelMap;
          await OfflineHiveService.saveInspectionCache(
            resolvedVehicleId.toString(),
            jsonEncode(jsonData),
          );
          AppLogger.d(
            '✅ InspectionCache patched: tireId=$resolvedTireId vehicleId=$resolvedVehicleId',
          );
        } catch (e) {
          AppLogger.d('⚠️ patchInspectionCache error: $e');
        }
      }

      try {
        await service.submitInspection(payload);

        await _saveConditionIds(
          tireId: resolvedTireId,
          wearId: selectedWearConditionsId.value,
          casingId: selectedCasingConditionId.value,
        );

        await OfflineHiveService.updateTyreInBox(resolvedTireId, {
          'outsideTread': outside.toDouble(),
          'middleTread': middle.toDouble(),
          'insideTread': inside.toDouble(),
          'currentPressure': pressure,
          'wearConditionId': selectedWearConditionsId.value,
          'casingConditionId': selectedCasingConditionId.value,
          'comments': finalComment,                           // ✅ FIX: comment save
          'inspectionDate': DateTime.now().toIso8601String(), // ✅ FIX: date save
        });

        await _updateTireDetailCache(
          tireId: resolvedTireId,
          outsideTread: outside.toDouble(),
          middleTread: middle.toDouble(),
          insideTread: inside.toDouble(),
          currentPressure: pressure,
          wearConditionId: selectedWearConditionsId.value,
          casingConditionId: selectedCasingConditionId.value,
          comments: finalComment,       // ✅ FIX: comment save in detail cache
          imagesLocation: imagesLocation, // ✅ FIX: images save in detail cache
        );

        await patchInspectionCache();

        _updateParentTireLocally(
          wheelPosition: tire.wheelPosition ?? '',
          outsideTread: outside.toDouble(),
          insideTread: inside.toDouble(),
          currentTreadDepth: avgTread.toDouble(),
          currentPressure: pressure,
          wear: selectedWearConditionsId.value,
          casing: selectedCasingConditionId.value,
          comments: finalComment,
          imagesLocation: imagesLocation,
          pressureType: isHotPressure.value ? 'H' : 'C',
        );

        lastInspectionDateStr.value = _formatDate(DateTime.now());
        await SecureStorage.saveLastInspectionDate(
            DateTime.now().toIso8601String());

        if (resolvedVehicleId != null && resolvedVehicleId != 0) {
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

        if (tire.isFromSearch &&
            resolvedVehicleId != null &&
            resolvedVehicleId != 0) {
          if (Get.isRegistered<VehicleInspeController>()) {
            Get.delete<VehicleInspeController>(force: true);
          }
          Get.off(
                () => VehicleInspeView(),
            arguments: resolvedVehicleId,
            preventDuplicates: false,
          );
        } else {
          Get.back(result: true);
        }

        AppSnackbar.success(
          'Tire Serial: ${tire.tireSerialNo} inspected successfully on Vehicle $displayVehicleNo',
          title: 'Inspection Successful',
        );
      } catch (e) {
        await _saveConditionIds(
          tireId: resolvedTireId,
          wearId: selectedWearConditionsId.value,
          casingId: selectedCasingConditionId.value,
        );

        await OfflineHiveService.updateTyreInBox(resolvedTireId, {
          'outsideTread': outside.toDouble(),
          'middleTread': middle.toDouble(),
          'insideTread': inside.toDouble(),
          'currentPressure': pressure,
          'wearConditionId': selectedWearConditionsId.value,
          'casingConditionId': selectedCasingConditionId.value,
          'comments': finalComment,                           // ✅ FIX: comment save
          'inspectionDate': DateTime.now().toIso8601String(), // ✅ FIX: date save
        });

        await _updateTireDetailCache(
          tireId: resolvedTireId,
          outsideTread: outside.toDouble(),
          middleTread: middle.toDouble(),
          insideTread: inside.toDouble(),
          currentPressure: pressure,
          wearConditionId: selectedWearConditionsId.value,
          casingConditionId: selectedCasingConditionId.value,
          comments: finalComment,       // ✅ FIX: comment save in detail cache
          imagesLocation: imagesLocation, // ✅ FIX: images save in detail cache
        );

        await patchInspectionCache();

        _updateParentTireLocally(
          wheelPosition: tire.wheelPosition ?? '',
          outsideTread: outside.toDouble(),
          insideTread: inside.toDouble(),
          currentTreadDepth: avgTread.toDouble(),
          currentPressure: pressure,
          wear: selectedWearConditionsId.value,
          casing: selectedCasingConditionId.value,
          comments: finalComment,
          imagesLocation: imagesLocation,
          pressureType: isHotPressure.value ? 'H' : 'C',
        );

        await SecureStorage.saveLastInspectionDate(
            DateTime.now().toIso8601String());

        if (resolvedVehicleId != null && resolvedVehicleId != 0) {
          await OfflineHiveService.updateTireInInspectionCache(
            resolvedVehicleId.toString(),
            {
              'tireId': resolvedTireId,
              'wheelPosition': tire.wheelPosition ?? '',
              'inspectionDate': DateTime.now().toIso8601String(),
              'pressureType': isHotPressure.value ? 'H' : 'C',
            },
          );
        }
        lastInspectionDateStr.value = _formatDate(DateTime.now());

        if (tire.isFromSearch &&
            resolvedVehicleId != null &&
            resolvedVehicleId != 0) {
          Get.off(
                () => VehicleInspeView(),
            arguments: resolvedVehicleId,
            preventDuplicates: false,
          );
        } else {
          Get.back(result: true);
        }

        if (e.toString().contains('Saved offline')) {
          AppSnackbar.offlineSuccess(
            'Tire Serial: ${tire.tireSerialNo} inspected successfully on Vehicle $displayVehicleNo',
            title: 'Inspection Successful',
          );
        } else {
          Get.snackbar(
              'Sync Note', 'Data updated locally. Server sync will retry.');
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
    String? imagesLocation,
    String? pressureType,
  }) {
    try {
      if (!Get.isRegistered<VehicleInspeController>()) return;

      final vehicleCtrl = Get.find<VehicleInspeController>();
      final idx = vehicleCtrl.tires
          .indexWhere((t) => t.wheelPosition == wheelPosition);

      if (idx == -1) return;

      final existing = vehicleCtrl.tires[idx];

      // ✅ FIX: percentageWorn recompute — old app formula:
      // round( (1 - (currentTread - removeAt) / (originalTread - removeAt)) × 100 )
      final origTread = existing.originalTread ?? 0.0;
      final removeAt = existing.removeAt ?? 0.0;
      final denominator = origTread - removeAt;
      double computedPercent = existing.percentageWorn ?? 0.0;
      if (denominator > 0) {
        computedPercent = ((1 - (currentTreadDepth - removeAt) / denominator) * 100)
            .clamp(0.0, 100.0);
      }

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
        middleTread: existing.middleTread,
        currentHours: existing.currentHours,
        currentMiles: existing.currentMiles,
        brandNo: existing.brandNo,
        sizeName: existing.sizeName,
        typeName: existing.typeName,
        manufacturerName: existing.manufacturerName,
        mountedRimId: existing.mountedRimId,
        percentageWorn: computedPercent,
        originalTread: existing.originalTread,
        removeAt: existing.removeAt,
        dispositionId: existing.dispositionId,
        removalReasonId: existing.removalReasonId,
        pressureType: pressureType ?? existing.pressureType,
        locationId: existing.locationId,
        parentAccountId: existing.parentAccountId,
        mileageType: existing.mileageType,
        imagesLocation: imagesLocation != null && imagesLocation.isNotEmpty
            ? imagesLocation
            : existing.imagesLocation,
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
      vehicleCtrl.patchTireInCache(updated);
    } catch (e) {
      AppLogger.d('⚠️ Local update error: $e');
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
      AppLogger.d('⚠️ _saveHotColdPref error: $e');
    }
  }

  Future<void> _updateTireDetailCache({
    required int tireId,
    required double outsideTread,
    required double insideTread,
    required double currentPressure,
    required int wearConditionId,
    required int casingConditionId,
    double middleTread = 0.0,
    String? comments,          // ✅ FIX: comment param
    String? imagesLocation,    // ✅ FIX: imagesLocation param
  }) async {
    try {
      final cached = OfflineHiveService.getTireDetailCache(tireId);
      if (cached == null) return;

      final decoded = jsonDecode(cached) as Map<String, dynamic>;
      final innerModel = decoded['model'] as Map<String, dynamic>?;
      if (innerModel == null) return;

      innerModel['outsideTread'] = outsideTread;
      innerModel['middleTread'] = middleTread;
      innerModel['insideTread'] = insideTread;
      innerModel['airPressure'] = currentPressure;
      innerModel['currentPressure'] = currentPressure;
      innerModel['wearConditionId'] = wearConditionId;
      innerModel['casingConditionId'] = casingConditionId;
      innerModel['pressureType'] = isHotPressure.value ? 'H' : 'C';
      // ✅ FIX: comment aur image bhi update karo
      if (comments != null) innerModel['comments'] = comments;
      if (imagesLocation != null && imagesLocation.isNotEmpty) {
        innerModel['imagesLocation'] = imagesLocation;
      }
      decoded['model'] = innerModel;

      await OfflineHiveService.saveTireDetailCache(
          tireId, jsonEncode(decoded));
    } catch (e) {
      AppLogger.d('⚠️ _updateTireDetailCache error: $e');
    }
  }

  Future<void> _loadHotColdPref() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.containsKey(_hotColdKey)) {
        isHotPressure.value = prefs.getBool(_hotColdKey) ?? false;
        return;
      }
      // ✅ FIX Bug-3: Sync ke baad realId SP mein nahi hoti — tempId se migrate karo
      // Scan karo ki koi tempId hai jo is realId pe resolve hota ho
      final realId = tire.tireId;
      if (realId != null && realId > 0) {
        for (final key in prefs.getKeys()) {
          if (!key.startsWith('inspect_tire_hotcold_-')) continue;
          final tempIdStr = key.replaceFirst('inspect_tire_hotcold_', '');
          final tempId = int.tryParse(tempIdStr);
          if (tempId == null || tempId >= 0) continue;
          final mapped = prefs.getInt('tyre_real_id_$tempId');
          if (mapped == realId) {
            final val = prefs.getBool(key);
            if (val != null) {
              isHotPressure.value = val;
              await prefs.setBool(_hotColdKey, val);
              AppLogger.d('🔑 Migrated hotcold: $key → $_hotColdKey');
            }
            break;
          }
        }
      }
    } catch (e) {
      AppLogger.d('⚠️ _loadHotColdPref error: $e');
    }
  }

  @override
  void onClose() {
    _isDisposed = true;
    airPressureController.dispose();
    outsideTreadController.dispose();
    middleTreadController.dispose();
    insideTreadController.dispose();
    commentCtrl.dispose();
    wearConditionsId.dispose();
    casingConditionsId.dispose();
    previousCommentsCtrl.dispose();
    super.onClose();
  }
}