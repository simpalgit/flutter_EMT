import 'dart:convert';
import 'package:emtrack/create_tyre/app_loader.dart';
import 'package:emtrack/create_tyre/create_tyre_model.dart';
import 'package:emtrack/create_tyre/create_tyre_service.dart';
import 'package:emtrack/models/view_tyre_response.dart' as viewtyre;
import 'package:emtrack/services/offline_hive_service.dart';
import 'package:emtrack/services/master_data_service.dart';
import 'package:emtrack/controllers/home_controller.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:emtrack/views/home/home_view.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/preferences_controller.dart';
import '../models/tyre_model.dart';
import '../routes/app_pages.dart';
import '../services/tyre_service.dart';
import '../utils/app_dialog.dart';
import '../controllers/all_tyre_controller.dart';
import '../utils/app_snackbar.dart';
import '../utils/local_helper.dart';
import '../utils/network_helper.dart';

class CreateTyreController extends GetxController {
  // ================= STEPPER =================
  final RxInt currentStep = 0.obs;
  final GlobalKey<FormState> formKey = GlobalKey<FormState>();
  final MasterDataService _masterService = MasterDataService();
  final ScrollController pageScrollController = ScrollController();
  RxString tireSerialNoError = ''.obs;

  final Map<String, int> manufacturerMap = {};
  RxString get measurementUnit {
    final pref = Get.find<PreferencesController>();
    return (pref.selectedMeasurement.value == "Imperial" ? "/32" : "mm").obs;
  }

  final statusIdList = <int>[].obs;
  final manufacturerIdList = <int>[].obs;
  final tireSizeIdList = <int>[].obs;
  final typeIdList = <int>[].obs;
  final indCodeIdList = <int>[].obs;
  final compoundIdList = <int>[].obs;
  final loadRatingIdList = <int>[].obs;
  final speedRatingIdList = <int>[].obs;
  final fillTypeIdList = <int>[].obs;

  // ✅ NEW: Ply Rating lists
  final plyRatingList = <String>[].obs;
  final plyRatingIdList = <int>[].obs;

  final RxInt selectedStatusId = 0.obs;
  final RxInt selectedManufacturerId = 0.obs;
  final RxInt selectedSizeId = 0.obs;
  final RxInt selectedTypeId = 0.obs;
  final RxInt selectedIndCodeId = 0.obs;
  final RxInt selectedCompoundId = 0.obs;
  final RxInt selectedLoadRatingId = 0.obs;
  final RxInt selectedSpeedRatingId = 0.obs;
  final RxInt selectedFillTypeId = 0.obs;

  // ✅ NEW: Ply Rating selected id
  final RxInt selectedPlyId = 0.obs;

  final tireStatusId = TextEditingController();

  // STEP 1
  final statusList = <String>[].obs;
  String? registeredDateApi;
  RxString selectedstatus = "".obs;
  RxString selectedTrackingMethod = "Hours".obs;

  // STEP 2
  final manufacturerList = <String>[].obs;
  final tireSizeList = <String>[].obs;
  final typeList = <String>[].obs;
  final indCodeList = <String>[].obs;
  final compoundList = <String>[].obs;
  final loadRatingList = <String>[].obs;
  final speedRatingList = <String>[].obs;

  List allTireSizes = [];
  List allTypeList = [];
  final isPageLoading = true.obs;

  // STEP 4
  final fillTypeList = <String>[].obs;

  // ✅ NEW: Controls whether Star Rating or Ply Rating is shown
  // true  → size name contains "R" → show Star Rating
  // false → size name has no "R"   → show Ply Rating
  final RxBool showStarRating = true.obs;

  String formatNum(num? v) {
    if (v == null) return "0";
    return v % 1 == 0 ? v.toInt().toString() : v.toString();
  }

  void setStatusList(List<String> list) {
    statusList.assignAll(list);
    if (statusList.isNotEmpty) {
      selectedstatus.value = statusList.last;
    }
  }

  void nextStep() {
    final isValid = formKey.currentState?.validate() ?? false;
    if (!isValid) return;
    if (currentStep.value < 3) currentStep.value++;
  }

  void previousStep() {
    if (currentStep.value > 0) currentStep.value--;
  }

  final CreateTyreModel model = CreateTyreModel();

  // ================= STEP 1 =================
  final tireSerialNo = TextEditingController();
  final brandNo = TextEditingController();
  final registeredDate = TextEditingController();
  final evaluationNo = TextEditingController();
  final lotNo = TextEditingController();
  final poNo = TextEditingController();
  final dispositionText = "Inventory".obs;
  final trackingMethodText = "Hours".obs;
  final currentHours = TextEditingController();
  final currentKm = TextEditingController();

  // ================= STEP 2 =================
  final RxInt starRating = 0.obs;
  final manufacturerId = TextEditingController();
  final sizeId = TextEditingController();
  final starRatingId = TextEditingController();
  final typeId = TextEditingController();
  final indCodeId = TextEditingController();
  final compoundId = TextEditingController();
  final loadRatingId = TextEditingController();
  final speedRatingId = TextEditingController();

  // ✅ NEW: Ply Rating controller
  final plyId = TextEditingController();

  // ================= STEP 3 =================
  final originalTread = TextEditingController();
  final removeAt = TextEditingController(text: "0");
  final purchasedTread = TextEditingController();
  final outsideTread = TextEditingController(text: "0");
  final insideTread = TextEditingController(text: "0");

  // ================= STEP 4 =================
  final purchaseCost = TextEditingController(text: "0");
  final casingValue = TextEditingController(text: "0");
  final fillTypeId = TextEditingController();
  final fillCost = TextEditingController(text: "0");
  final repairCost = TextEditingController(text: "0");
  final retreadCost = TextEditingController(text: "0");
  final numberOfRetreadsVal = 0.obs;
  final warrantyAdjustment = TextEditingController(text: "0");
  final costAdjustment = TextEditingController(text: "0");
  final soldAmount = TextEditingController(text: "0");
  final netCost = TextEditingController(text: "0");
  int? tireId;

  final RxBool isStarEnabled = false.obs;
  final RxBool autoValidateFields = false.obs;

  void checkStarEnable() {
    isStarEnabled.value =
        manufacturerId.text.trim().isNotEmpty &&
        sizeId.text.trim().isNotEmpty &&
        selectedSizeId.value > 0;
    update();
  }

  // ✅ NEW: Core logic — tire size name contains "R" → Star Rating, else Ply Rating
  void _updateRatingVisibility(String? sizeName) {
    if (sizeName == null || sizeName.trim().isEmpty) {
      showStarRating.value = true;
      return;
    }
    final hasR = sizeName.toUpperCase().contains('R');
    showStarRating.value = hasR;

    if (!hasR) {
      // Switching to Ply → clear Star Rating
      starRating.value = 0;
      starRatingId.text = '';
    } else {
      // Switching to Star → clear Ply Rating
      plyId.clear();
      selectedPlyId.value = 0;
    }
    print('📐 Size "$sizeName" → showStarRating=$hasR');
  }

  @override
  void onInit() {
    super.onInit();
    _initScreen();
  }

  Future<void> _initScreen() async {
    try {
      isPageLoading.value = true;
      await loadMasterData();

      final arg = Get.arguments;
      print("📦 CREATE_TYRE arguments: $arg");

      if (arg is Map) {
        final id = arg['tireId'];
        final cloneModel = arg['cloneModel'];

        if (id is int && id < 0 && cloneModel != null) {
          print(
            "📦 Offline tire clone (negative id=$id): cloneModel se prefill",
          );

          final hiveModel = OfflineHiveService.getTyreById(id);
          if (hiveModel != null) {
            final fullModel = TyreModel(
              tireId: hiveModel.tireId,
              tireSerialNo: hiveModel.serialNumber,
              brandNo: hiveModel.brandNo,
              sizeName: hiveModel.tireSizeName,
              sizeId: hiveModel.tireSizeId,
              typeName: hiveModel.tireTypeName ?? hiveModel.typeName,
              typeId: hiveModel.tireTypeId,
              tireStatusName:
                  hiveModel.tireStatusName ?? hiveModel.dispositionName,
              manufacturerName: hiveModel.manufacturerName,
              manufacturerId: hiveModel.manufacturerId,
              dispositionId: hiveModel.dispositionId,
              dispositionName: hiveModel.dispositionName,
              outsideTread: hiveModel.outsideTread,
              insideTread: hiveModel.insideTread,
              currentTreadDepth: hiveModel.currentTreadDepth,
              currentPressure: hiveModel.currentPressure,
              originalTread: hiveModel.originalTread,
              purchasedTread: hiveModel.purchasedTread,
              removeAt: hiveModel.removeAt,
              currentHours: hiveModel.currentHours,
              currentMiles: hiveModel.currentMiles,
              mileageType: hiveModel.mileageType,
              starRatingId: hiveModel.starRatingId,
              compoundId: hiveModel.compoundId,
              loadRatingId: hiveModel.loadRatingId,
              speedRatingId: hiveModel.speedRatingId,
              fillTypeId: hiveModel.fillTypeId,
              purchaseCost: hiveModel.purchaseCost,
              casingValue: hiveModel.casingValue,
              fillCost: hiveModel.fillCost,
              repairCost: hiveModel.repairCost,
              retreadCost: hiveModel.retreadCost,
              costAdjustment: hiveModel.costAdjustment,
              netCost: hiveModel.netCost,
              evaluationNo: hiveModel.evaluationNo,
              lotNo: hiveModel.lotNo,
              poNo: hiveModel.poNo,
              inspectionDate: null,
            );
            await _assignCloneFromTyreModel(fullModel);
          } else {
            await _assignCloneFromTyreModel(cloneModel);
          }
          _setDefaultsAfterClone();
        } else if (id is int && id > 0) {
          tireId = id;
          final online = await NetworkHelper.hasInternet();
          print("🌐 Online: $online | Clone tireId: $id");

          if (online) {
            await loadTyreForClone(tireId!);
          } else {
            final detailJson = OfflineHiveService.getTireDetailCache(id);
            if (detailJson != null) {
              try {
                print(
                  "📦 Offline clone: detail cache se full prefill (tireId=$id)",
                );
                final jsonMap = jsonDecode(detailJson);
                final model = jsonMap['model'] as Map<String, dynamic>;
                final vm = viewtyre.ViewModel.fromJson(model);
                await _assignCloneData(vm);
              } catch (e) {
                print(
                  "⚠️ Detail cache parse failed: $e — fallback to TyreModel",
                );
                if (cloneModel != null) {
                  await _assignCloneFromTyreModel(cloneModel);
                } else {
                  _setDefaultValues();
                }
              }
            } else if (cloneModel != null) {
              print(
                "⚠️ Offline clone: no detail cache, using TyreModel fallback",
              );
              await _assignCloneFromTyreModel(cloneModel);
            } else {
              print("⚠️ Offline clone: no data at all, using defaults");
              _setDefaultValues();
            }
          }
          _setDefaultsAfterClone();
        } else {
          _setDefaultValues();
        }
      } else if (arg is int && arg > 0) {
        tireId = arg;
        final online = await NetworkHelper.hasInternet();

        if (online) {
          await loadTyreForClone(tireId!);
        } else {
          final detailJson = OfflineHiveService.getTireDetailCache(arg);
          if (detailJson != null) {
            try {
              final jsonMap = jsonDecode(detailJson);
              final model = jsonMap['model'] as Map<String, dynamic>;
              await _assignCloneData(viewtyre.ViewModel.fromJson(model));
            } catch (e) {
              print("⚠️ Old format offline cache failed: $e");
              _setDefaultValues();
            }
          } else {
            print("⚠️ Offline + old format: no cache, sirf defaults");
            _setDefaultValues();
          }
        }
        _setDefaultsAfterClone();
      } else {
        _setDefaultValues();
      }
    } catch (e) {
      print("❌ Init Screen Error $e");
      _setDefaultValues();
    } finally {
      isPageLoading.value = false;
    }
  }

  void _setDefaultValues() {
    manufacturerId.addListener(checkStarEnable);
    sizeId.addListener(checkStarEnable);

    final now = DateTime.now();
    registeredDate.text = LocaleHelper.formatDate(now);
    registeredDateApi =
        "${now.year}-${now.month.toString().padLeft(2, '0')}"
        "-${now.day.toString().padLeft(2, '0')}T00:00:00";

    model.dispositionId = 8;
    dispositionText.value = "Inventory";
    model.tireStatusId = 7;
    model.trackingMethod = "Hours";
    trackingMethodText.value = "Hours";
    selectedTrackingMethod.value = "Hours";
    model.mountStatus = "Not Mounted";
    model.isMountToRim = false;
    model.numberOfRetreads = 0;
    numberOfRetreadsVal.value = 0;
    currentHours.text = "0";
    currentKm.text = "0";

    // ✅ Default: show Star Rating until a size without "R" is selected
    showStarRating.value = true;
  }

  void _setDefaultsAfterClone() {
    manufacturerId.addListener(checkStarEnable);
    sizeId.addListener(checkStarEnable);

    model.dispositionId = 8;
    dispositionText.value = "Inventory";
    model.mountStatus = "Not Mounted";
    model.isMountToRim = false;
    model.numberOfRetreads = 0;
    numberOfRetreadsVal.value = 0;

    if (currentHours.text.isEmpty) currentHours.text = "0";
    if (currentKm.text.isEmpty) currentKm.text = "0";

    if (registeredDate.text.isEmpty) {
      final now = DateTime.now();
      registeredDate.text =
          "${now.day.toString().padLeft(2, '0')}/"
          "${now.month.toString().padLeft(2, '0')}/"
          "${now.year}";
      registeredDateApi =
          "${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}T00:00:00";
    }
    if (trackingMethodText.value.isEmpty) trackingMethodText.value = "Hours";
  }

  void calculateNetCost() {
    double a = double.tryParse(purchaseCost.text) ?? 0;
    double b = double.tryParse(casingValue.text) ?? 0;
    double c = double.tryParse(fillCost.text) ?? 0;
    double d = double.tryParse(repairCost.text) ?? 0;
    double e = double.tryParse(retreadCost.text) ?? 0;
    double f = double.tryParse(warrantyAdjustment.text) ?? 0;
    double g = double.tryParse(costAdjustment.text) ?? 0;
    double h = double.tryParse(soldAmount.text) ?? 0;

    double totalAdded = a + d + c + e;
    double totalSubtracted = b + g + h + f;
    double result = totalAdded - totalSubtracted;
    netCost.text = formatNum(result);
  }

  Future<void> bindToModel() async {
    // ================= BASIC =================
    model.tireStatusId = selectedStatusId.value > 0
        ? selectedStatusId.value
        : 7;

    model.tireSerialNo = tireSerialNo.text.trim();
    model.brandNo = brandNo.text.trim().isEmpty ? null : brandNo.text.trim();

    model.registeredDate = registeredDateApi != null
        ? DateTime.parse(registeredDateApi!)
        : DateTime.now();

    model.evaluationNo = evaluationNo.text.trim().isEmpty
        ? null
        : evaluationNo.text.trim();
    model.lotNo = lotNo.text.trim().isEmpty ? null : lotNo.text.trim();
    model.poNo = poNo.text.trim().isEmpty ? null : poNo.text.trim();

    // ================= TRACKING =================
    final method = selectedTrackingMethod.value;

    if (method == "Hours") {
      model.currentHours = double.tryParse(currentHours.text) ?? 0;
      model.currentMiles = 0;
    } else if (method == "Distance") {
      model.currentHours = 0;
      model.currentMiles = double.tryParse(currentKm.text) ?? 0;
    } else {
      model.currentHours = double.tryParse(currentHours.text) ?? 0;
      model.currentMiles = double.tryParse(currentKm.text) ?? 0;
    }

    // ================= MASTER DATA =================
    model.manufacturerId = selectedManufacturerId.value;
    model.sizeId = selectedSizeId.value;

    // ✅ Star Rating vs Ply Rating
    if (showStarRating.value) {
      model.starRatingId = starRating.value;
      model.plyId = 0;
    } else {
      model.starRatingId = 0;
      model.plyId = selectedPlyId.value;
    }

    model.typeId = selectedTypeId.value;
    model.indCodeId = selectedIndCodeId.value;
    model.compoundId = selectedCompoundId.value;
    model.loadRatingId = selectedLoadRatingId.value;
    model.speedRatingId = selectedSpeedRatingId.value;
    model.fillTypeId = selectedFillTypeId.value;

    // ================= TREAD INPUT =================
    final original = double.tryParse(originalTread.text) ?? 0;
    final removeAtValue = double.tryParse(removeAt.text) ?? 0;
    final outside = double.tryParse(outsideTread.text) ?? 0;
    final inside = double.tryParse(insideTread.text) ?? 0;

    model.originalTread = original;
    model.removeAt = removeAtValue;
    model.purchasedTread = double.tryParse(purchasedTread.text) ?? 0;
    model.outsideTread = outside;
    model.middleTread = 0.0;
    model.insideTread = inside;

    final avgTread = (outside + inside) / 2;
    final denom = (original - removeAtValue);
    double percent = 0;
    if (denom > 0) {
      percent = (1 - (avgTread - removeAtValue) / denom) * 100;
    }
    percent = percent.clamp(0, 100);
    model.averageTreadDepth = avgTread;
    model.currentTreadDepth = avgTread;
    model.percentageWorn = percent;

    // ================= COST =================
    model.purchaseCost = double.tryParse(purchaseCost.text) ?? 0;
    model.casingValue = double.tryParse(casingValue.text) ?? 0;
    model.fillCost = double.tryParse(fillCost.text) ?? 0;
    model.repairCount = 0;
    model.repairCost = double.tryParse(repairCost.text) ?? 0;
    model.retreadCount = 0;
    model.retreadCost = double.tryParse(retreadCost.text) ?? 0;
    model.warrantyAdjustment = double.tryParse(warrantyAdjustment.text) ?? 0;
    model.costAdjustment = double.tryParse(costAdjustment.text) ?? 0;
    model.soldAmount = double.tryParse(soldAmount.text) ?? 0;
    model.netCost = double.tryParse(netCost.text) ?? 0;

    switch (selectedTrackingMethod.value) {
      case "Hours":
        model.mileageType = "1";
        break;
      case "Distance":
        model.mileageType = "2";
        break;
      case "Both":
        model.mileageType = "3";
        break;
      default:
        model.mileageType = "1";
    }

    model.dispositionId = 8;
    model.mountedRimId = 0;
    model.isMountToRim = false;
    model.isEditable = false;
    model.tireId = 0;
    model.vehicleId = 0;
    model.recommendedPressure = 0;
    model.currentPressure = 0;

    model.mountStatus = "Not Mounted";
    model.wheelPosition = "N/A";
    model.mountedRimSerialNo = "N/A";

    model.createdBy = "Sachin";

    model.tireGraphData = TireGraphData(
      treadDepthList: [],
      pressureList: [],
      costPerHourList: [],
      hoursPerTreadDepthList: [],
      milesPerTreadDepthList: [],
    );

    model.vehicleNumber = "";
    model.tireHistory = [];
    model.tireHistory1 = [];
    model.imagesLocation = "";

    // ================= STORAGE =================
    final parentId = await SecureStorage.getParentAccountId();
    model.parentAccountId = int.tryParse(parentId ?? "0") ?? 0;

    final storedLocation = await SecureStorage.getLocationId();
    model.locationId = int.tryParse(storedLocation!) ?? 0;
  }

  Future<void> submitTyre() async {
    if (!formKey.currentState!.validate()) {
      Get.snackbar(
        "Invalid Form",
        "PLEASE fix the errors before submitting.",
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    try {
      AppLoader.show();
      final String? parentAccountId = await SecureStorage.getParentAccountId();
      if (parentAccountId == null || parentAccountId.isEmpty) {
        AppLoader.hide();
        Get.snackbar("Error", "PARENT Account not selected.");
        return;
      }

      await bindToModel();
      model.parentAccountId = int.parse(parentAccountId);

      final bool savedOnline = await CreateTyreService.saveTyre(
        model,
        manufacturerName: manufacturerId.text.trim().isNotEmpty
            ? manufacturerId.text.trim()
            : null,
        tireSizeName: sizeId.text.trim().isNotEmpty ? sizeId.text.trim() : null,
        tireStatusName: selectedstatus.value.isNotEmpty
            ? selectedstatus.value
            : null,
        tireTypeName: typeId.text.trim().isNotEmpty ? typeId.text.trim() : null,
      );

      final bool savedOffline = !savedOnline;
      final String serial = tireSerialNo.text;
      AppLoader.hide();

      if (Get.isRegistered<HomeController>()) {
        Get.find<HomeController>().incrementTyreCount();
      }
      if (Get.isRegistered<AllTyreController>()) {
        await Get.find<AllTyreController>().refresh();
      }

      Get.offAll(
        () => const HomeView(),
        arguments: {
          "triggerSnackbar": true,
          "isOffline": savedOffline,
          "serialNo": serial,
          "module": "tyre",
          "type": "create",
          "title": savedOffline
              ? "${LocaleHelper.tyreName(Get.context!)} Saved Offline"
              : "${LocaleHelper.tyreName(Get.context!)} Created Successfully",
          "message":
              "${LocaleHelper.tyreName(Get.context!)} with serial no: $serial created successfully.",
        },
      );
    } catch (e) {
      AppLoader.hide();
      Get.snackbar("Error", e.toString(), snackPosition: SnackPosition.BOTTOM);
    }
  }

  void cancelDialog() {
    AppDialog.showConfirmDialog(
      title: 'Cancel Request',
      message:
          'Are you sure you want to cancel? You will \n lose unsaved data.',
      onOk: () {
        Get.back();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          Get.offAllNamed(AppPages.HOME);
        });
      },
    );
  }

  Future<void> loadMasterData() async {
    try {
      final data = await _masterService.fetchMasterData();

      allTireSizes = data['tireSizes'];
      allTypeList = data['tireTypes'];

      final rawStatuses = (data['tireStatus'] as List);
      statusList.assignAll(
        rawStatuses.map((e) => e['statusName'].toString()).toList(),
      );
      statusIdList.assignAll(
        rawStatuses.map((e) => e['statusId'] as int).toList(),
      );
      if (statusList.isNotEmpty && selectedstatus.value.isEmpty) {
        selectedstatus.value = statusList.last;
        selectedStatusId.value = statusIdList.last;
      }

      manufacturerList.assignAll(
        (data['tireManufacturers'] as List)
            .map((e) => e['manufacturerName'].toString().toUpperCase())
            .toSet()
            .toList(),
      );
      manufacturerIdList.assignAll(
        (data['tireManufacturers'] as List)
            .map((e) => e['manufacturerId'] as int)
            .toSet()
            .toList(),
      );

      indCodeList.assignAll(
        (data['tireIndCodes'] as List)
            .map((e) => e['codeName'].toString())
            .toSet()
            .toList(),
      );
      indCodeIdList.assignAll(
        (data['tireIndCodes'] as List)
            .map((e) => e['codeId'] as int)
            .toSet()
            .toList(),
      );

      compoundList.assignAll(
        (data['tireCompounds'] as List)
            .map((e) => e['compoundName'].toString())
            .toSet()
            .toList(),
      );
      compoundIdList.assignAll(
        (data['tireCompounds'] as List)
            .map((e) => e['compoundId'] as int)
            .toSet()
            .toList(),
      );

      loadRatingList.assignAll(
        (data['tireLoadRatings'] as List)
            .map((e) => e['ratingName'].toString())
            .toSet()
            .toList(),
      );
      loadRatingIdList.assignAll(
        (data['tireLoadRatings'] as List)
            .map((e) => e['ratingId'] as int)
            .toSet()
            .toList(),
      );

      speedRatingList.assignAll(
        (data['tireSpeedRatings'] as List)
            .map((e) => e['speedRatingName'].toString())
            .toSet()
            .toList(),
      );
      speedRatingIdList.assignAll(
        (data['tireSpeedRatings'] as List)
            .map((e) => e['speedRatingId'] as int)
            .toSet()
            .toList(),
      );

      fillTypeList.assignAll(
        (data['tireFillTypes'] as List)
            .map((e) => e['fillTypeName'].toString())
            .toSet()
            .toList(),
      );
      fillTypeIdList.assignAll(
        (data['tireFillTypes'] as List)
            .map((e) => e['fillTypeId'] as int)
            .toSet()
            .toList(),
      );

      // ✅ NEW: Load Ply Ratings from master data
      final rawPly = data['plyRatings'] as List? ?? [];
      if (rawPly.isNotEmpty) {
        plyRatingList.assignAll(
          rawPly
              .map(
                (e) => e['plyName']?.toString() ?? e['name']?.toString() ?? '',
              )
              .toSet()
              .toList(),
        );
        plyRatingIdList.assignAll(
          rawPly
              .map((e) => (e['plyId'] ?? e['id'] ?? 0) as int)
              .toSet()
              .toList(),
        );
      } else {
        // Fallback static list if API does not return ply ratings
        plyRatingList.assignAll([
          "4PR",
          "6PR",
          "8PR",
          "10PR",
          "12PR",
          "14PR",
          "16PR",
        ]);
        plyRatingIdList.assignAll([1, 2, 3, 4, 5, 6, 7]);
      }
    } catch (e) {
      Get.snackbar("Error", e.toString());
    }
  }

  void filterTireSizesByManufacturer(int mfgId) {
    final filtered = allTireSizes
        .where((e) => e['tireManufacturerId'] == mfgId)
        .toList();
    tireSizeList.assignAll(
      filtered.map((e) => e['tireSizeName'].toString()).toList(),
    );
    tireSizeIdList.assignAll(
      filtered.map((e) => e['tireSizeId'] as int).toList(),
    );

    sizeId.clear();
    selectedSizeId.value = 0;
    typeList.clear();
    typeIdList.clear();
    typeId.clear();
    selectedTypeId.value = 0;
    starRating.value = 0;
    isStarEnabled.value = false;

    // ✅ Reset rating fields on manufacturer change
    plyId.clear();
    selectedPlyId.value = 0;
    showStarRating.value = true; // default until a size is picked
  }

  Future<void> getTireTypes(int tireSizeId) async {
    typeList.clear();
    typeIdList.clear();
    typeId.clear();
    selectedTypeId.value = 0;

    if (tireSizeId == 0) return;

    // ✅ FIX: orElse ko sahi Map return karna chahiye ya null handle karna chahiye
    final matchedSize = allTireSizes.firstWhere(
          (e) => e['tireSizeId'] == tireSizeId,
      orElse: () => <String, dynamic>{}, // Empty map return karein Null ki jagah
    );

    if (matchedSize.isNotEmpty) {
      _updateRatingVisibility(matchedSize['tireSizeName']?.toString());
    }

    final filtered = allTypeList
        .where((e) => e["tireSizeId"] == tireSizeId)
        .toList();

    typeList.assignAll(filtered.map((e) => e['typeName'].toString()).toList());
    typeIdList.assignAll(filtered.map((e) => e['typeId'] as int).toList());
  }
  void setStarRating(int value) {
    starRating.value = value;
    starRatingId.text = value.toString();
    update();
  }

  @override
  void onClose() {
    manufacturerId.dispose();
    sizeId.dispose();
    starRatingId.dispose();
    currentHours.dispose();
    currentKm.dispose();
    plyId.dispose(); // ✅ NEW
    super.onClose();
  }

  Future<void> saveAndClone() async {
    if (!formKey.currentState!.validate()) {
      Get.snackbar(
        "Invalid Form",
        "PLEASE fix the errors before saving.",
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    try {
      AppLoader.show();
      final String? parentAccountId = await SecureStorage.getParentAccountId();
      if (parentAccountId == null || parentAccountId.isEmpty) {
        AppLoader.hide();
        Get.snackbar("Error", "PARENT Account not selected.");
        return;
      }

      await bindToModel();
      model.parentAccountId = int.parse(parentAccountId);

      final bool savedOnline = await CreateTyreService.saveTyre(
        model,
        manufacturerName: manufacturerId.text.trim().isNotEmpty
            ? manufacturerId.text.trim()
            : null,
        tireSizeName: sizeId.text.trim().isNotEmpty ? sizeId.text.trim() : null,
        tireStatusName: selectedstatus.value.isNotEmpty
            ? selectedstatus.value
            : null,
        tireTypeName: typeId.text.trim().isNotEmpty ? typeId.text.trim() : null,
      );

      final bool savedOffline = !savedOnline;
      final String serial = tireSerialNo.text;
      AppLoader.hide();

      if (Get.isRegistered<HomeController>()) {
        Get.find<HomeController>().incrementTyreCount();
      }
      if (Get.isRegistered<AllTyreController>()) {
        await Get.find<AllTyreController>().refresh();
      }

      tireSerialNo.clear();
      brandNo.clear();
      autoValidateFields.value = true;
      tireSerialNoError.value = 'Tire serial number is required.';
      currentStep.value = 0;

      if (pageScrollController.hasClients) {
        pageScrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOut,
        );
      }

      Future.delayed(const Duration(milliseconds: 600), () {
        String title =
            "${LocaleHelper.tyreName(Get.context!)} Cloned Successfully";
        String message =
            "Serial no: $serial created and fields reset for next tyre.";

        if (savedOffline) {
          AppSnackbar.offlineSuccess(
            "Will be synced when you are back online.\n$message",
            title: title,
          );
        } else {
          AppSnackbar.success(message, title: title);
        }
      });
    } catch (e) {
      AppLoader.hide();
      Get.snackbar(
        "Error",
        e.toString(),
        backgroundColor: Colors.red.withOpacity(0.8),
        colorText: Colors.white,
      );
    }
  }

  // ========================== CLONE LOAD ==========================
  Future<void> loadTyreForClone(int tyreId) async {
    try {
      final tyre = await TyreService().cloneTyresById(tyreId);
      await _assignCloneData(tyre);
      autoValidateFields.value = true;
      tireSerialNoError.value = "Tire serial number is required.";
    } catch (e) {
      print("❌ Clone Load Error $e");
    }
  }

  Future<void> _assignCloneData(viewtyre.ViewModel tyre) async {
    // Step 1: Manufacturer filter
    filterTireSizesByManufacturer(tyre.manufacturerId ?? 0);

    // Step 2: Size ke basis pe types load (also triggers _updateRatingVisibility)
    await getTireTypes(tyre.sizeId ?? 0);

    model.vehicleId = tyre.vehicleId;
    model.vehicleNumber = tyre.vehicleNumber;

    selectedManufacturerId.value = tyre.manufacturerId ?? 0;
    selectedSizeId.value = tyre.sizeId ?? 0;
    selectedTypeId.value = tyre.typeId ?? 0;
    selectedCompoundId.value = tyre.compoundId ?? 0;
    selectedStatusId.value = tyre.tireStatusId ?? 0;

    // Clone: Serial No. aur Brand No. blank
    tireSerialNo.clear();
    brandNo.clear();

    evaluationNo.text = tyre.evaluationNo ?? '';
    lotNo.text = tyre.lotNo ?? '';
    poNo.text = tyre.poNo ?? '';

    currentHours.text = formatNum(tyre.currentHours);
    currentKm.text = formatNum(tyre.currentMiles);

    // ================= DATE =================
    try {
      final raw = tyre.registeredDate.toString();
      DateTime? parsedDate =
          LocaleHelper.parseDisplayDate(raw) ?? DateTime.tryParse(raw);
      if (parsedDate != null) {
        registeredDate.text = LocaleHelper.formatDate(parsedDate);
        registeredDateApi =
            "${parsedDate.year}-${parsedDate.month.toString().padLeft(2, '0')}"
            "-${parsedDate.day.toString().padLeft(2, '0')}T00:00:00";
      } else {
        throw Exception("Date parse failed");
      }
    } catch (_) {
      final now = DateTime.now();
      registeredDate.text = LocaleHelper.formatDate(now);
      registeredDateApi =
          "${now.year}-${now.month.toString().padLeft(2, '0')}"
          "-${now.day.toString().padLeft(2, '0')}T00:00:00";
    }

    // ================= TRACKING METHOD =================
    final mileage = tyre.mileageType?.toString() ?? "1";
    switch (mileage) {
      case "2":
      case "distance":
        selectedTrackingMethod.value = "Distance";
        trackingMethodText.value = "Distance";
        break;
      case "3":
      case "both":
        selectedTrackingMethod.value = "Both";
        trackingMethodText.value = "Both";
        break;
      default:
        selectedTrackingMethod.value = "Hours";
        trackingMethodText.value = "Hours";
    }

    // ================= DROPDOWNS =================
    setDropdownById(
      id: tyre.tireStatusId,
      idList: statusIdList,
      nameList: statusList,
      controller: tireStatusId,
      selectedId: selectedStatusId,
    );
    if (tireStatusId.text.isNotEmpty) selectedstatus.value = tireStatusId.text;

    setDropdownById(
      id: tyre.manufacturerId,
      idList: manufacturerIdList.toList(),
      nameList: manufacturerList.toList(),
      controller: manufacturerId,
      selectedId: selectedManufacturerId,
    );

    setDropdownById(
      id: tyre.sizeId,
      idList: tireSizeIdList.toList(),
      nameList: tireSizeList.toList(),
      controller: sizeId,
      selectedId: selectedSizeId,
    );

    checkStarEnable();

    // ✅ Star Rating or Ply Rating based on showStarRating
    if (showStarRating.value) {
      isStarEnabled.value = true;
      starRatingId.text = (tyre.starRatingId ?? 0).toString();
      starRating.value = tyre.starRatingId ?? 0;
    } else {
      // Restore ply rating if available
      setDropdownById(
        id: tyre.plyId,
        idList: plyRatingIdList.toList(),
        nameList: plyRatingList.toList(),
        controller: plyId,
        selectedId: selectedPlyId,
      );
    }

    setDropdownById(
      id: tyre.indCodeId,
      idList: indCodeIdList.toList(),
      nameList: indCodeList.toList(),
      controller: indCodeId,
      selectedId: selectedIndCodeId,
    );

    setDropdownById(
      id: tyre.compoundId,
      idList: compoundIdList.toList(),
      nameList: compoundList.toList(),
      controller: compoundId,
      selectedId: selectedCompoundId,
    );

    setDropdownById(
      id: tyre.loadRatingId,
      idList: loadRatingIdList.toList(),
      nameList: loadRatingList.toList(),
      controller: loadRatingId,
      selectedId: selectedLoadRatingId,
    );

    setDropdownById(
      id: tyre.speedRatingId,
      idList: speedRatingIdList.toList(),
      nameList: speedRatingList.toList(),
      controller: speedRatingId,
      selectedId: selectedSpeedRatingId,
    );

    setDropdownById(
      id: tyre.typeId,
      idList: typeIdList.toList(),
      nameList: typeList.toList(),
      controller: typeId,
      selectedId: selectedTypeId,
    );

    // ================= TREAD =================
    originalTread.text = formatNum(tyre.originalTread);
    purchasedTread.text = formatNum(tyre.purchasedTread);
    removeAt.text = formatNum(tyre.removeAt);
    outsideTread.text = formatNum(tyre.outsideTread);
    insideTread.text = formatNum(tyre.insideTread);

    // ================= COST =================
    purchaseCost.text = formatNum(tyre.purchaseCost);
    casingValue.text = formatNum(tyre.casingValue);

    setDropdownById(
      id: tyre.fillTypeId,
      idList: fillTypeIdList.toList(),
      nameList: fillTypeList.toList(),
      controller: fillTypeId,
      selectedId: selectedFillTypeId,
    );

    fillCost.text = formatNum(tyre.fillCost);
    repairCost.text = formatNum(tyre.repairCost);
    retreadCost.text = formatNum(tyre.retreadCost);
    warrantyAdjustment.text = formatNum(tyre.warrantyAdjustment);
    costAdjustment.text = formatNum(tyre.costAdjustment);
    soldAmount.text = formatNum(tyre.soldAmount);
    netCost.text = formatNum(tyre.netCost);

    update();
  }

  /// Offline clone — TyreModel se directly prefill
  Future<void> _assignCloneFromTyreModel(TyreModel tyre) async {
    try {
      print("✅ Offline clone prefill start: ${tyre.tireSerialNo}");

      tireSerialNo.clear();
      brandNo.clear();

      // ── Manufacturer ──────────────────────────────────────────
      final mfgName = (tyre.manufacturerName ?? '').toUpperCase().trim();
      if (mfgName.isNotEmpty) {
        final mfgIndex = manufacturerList.indexWhere(
          (m) => m.toUpperCase().trim() == mfgName,
        );
        if (mfgIndex != -1) {
          manufacturerId.text = manufacturerList[mfgIndex];
          selectedManufacturerId.value = manufacturerIdList[mfgIndex];
          filterTireSizesByManufacturer(manufacturerIdList[mfgIndex]);
          print("✅ Manufacturer set: ${manufacturerList[mfgIndex]}");
        } else {
          print("⚠️ Manufacturer not found: $mfgName");
        }
      }

      // ── Size ──────────────────────────────────────────────────
      final sizeName = (tyre.sizeName ?? '').trim();
      if (sizeName.isNotEmpty) {
        final sizeIndex = tireSizeList.indexWhere(
          (s) => s.trim().toLowerCase() == sizeName.toLowerCase(),
        );
        if (sizeIndex != -1) {
          sizeId.text = tireSizeList[sizeIndex];
          selectedSizeId.value = tireSizeIdList[sizeIndex];
          await getTireTypes(tireSizeIdList[sizeIndex]);
          // ✅ _updateRatingVisibility is called inside getTireTypes
          // but also call explicitly with sizeName for safety
          _updateRatingVisibility(sizeName);
          print("✅ Size set: ${tireSizeList[sizeIndex]}");
        } else {
          print("⚠️ Size not found: $sizeName in ${tireSizeList}");
        }
      }

      // ── Type ──────────────────────────────────────────────────
      final typeName = (tyre.typeName ?? '').trim();
      if (typeName.isNotEmpty) {
        final typeIndex = typeList.indexWhere(
          (tp) => tp.trim().toLowerCase() == typeName.toLowerCase(),
        );
        if (typeIndex != -1) {
          typeId.text = typeList[typeIndex];
          selectedTypeId.value = typeIdList[typeIndex];
          print("✅ Type set: ${typeList[typeIndex]}");
        } else {
          print("⚠️ Type not found: $typeName in $typeList");
        }
      }

      // ── Status ────────────────────────────────────────────────
      final statusName = (tyre.tireStatusName ?? '').trim();
      if (statusName.isNotEmpty) {
        final statusIndex = statusList.indexWhere(
          (s) => s.trim().toLowerCase() == statusName.toLowerCase(),
        );
        if (statusIndex != -1) {
          tireStatusId.text = statusList[statusIndex];
          selectedstatus.value = statusList[statusIndex];
          selectedStatusId.value = statusIdList[statusIndex];
          print("✅ Status set: ${statusList[statusIndex]}");
        } else {
          print("⚠️ Status not found: $statusName");
        }
      }

      // ── Evaluation No, Lot No, Purchase No ────────────────────
      evaluationNo.text = tyre.evaluationNo ?? '';
      lotNo.text = tyre.lotNo ?? '';
      poNo.text = tyre.poNo ?? '';

      // ── Tracking Method ────────────────────────────────────────
      final mileage = (tyre.mileageType ?? '').toLowerCase();
      if (mileage == '2' || mileage == 'distance') {
        selectedTrackingMethod.value = 'Distance';
        trackingMethodText.value = 'Distance';
      } else if (mileage == '3' || mileage == 'both') {
        selectedTrackingMethod.value = 'Both';
        trackingMethodText.value = 'Both';
      } else {
        selectedTrackingMethod.value = 'Hours';
        trackingMethodText.value = 'Hours';
      }
      currentHours.text = formatNum(tyre.currentHours);
      currentKm.text = formatNum(tyre.currentMiles);

      // ── Star Rating OR Ply Rating ─────────────────────────────
      if (showStarRating.value) {
        // Star Rating
        starRating.value = tyre.starRatingId ?? 0;
        starRatingId.text = (tyre.starRatingId ?? 0).toString();
        plyId.clear();
        selectedPlyId.value = 0;
      } else {
        // Ply Rating
        starRating.value = 0;
        starRatingId.text = '0';
        setDropdownById(
          id: tyre.plyId,
          idList: plyRatingIdList.toList(),
          nameList: plyRatingList.toList(),
          controller: plyId,
          selectedId: selectedPlyId,
        );
      }

      // ── Ind Code ──────────────────────────────────────────────
      setDropdownById(
        id: tyre.indCodeId,
        idList: indCodeIdList.toList(),
        nameList: indCodeList.toList(),
        controller: indCodeId,
        selectedId: selectedIndCodeId,
      );

      // ── Compound ──────────────────────────────────────────────
      setDropdownById(
        id: tyre.compoundId,
        idList: compoundIdList.toList(),
        nameList: compoundList.toList(),
        controller: compoundId,
        selectedId: selectedCompoundId,
      );

      // ── Load Rating ────────────────────────────────────────────
      setDropdownById(
        id: tyre.loadRatingId,
        idList: loadRatingIdList.toList(),
        nameList: loadRatingList.toList(),
        controller: loadRatingId,
        selectedId: selectedLoadRatingId,
      );

      // ── Speed Rating ───────────────────────────────────────────
      setDropdownById(
        id: tyre.speedRatingId,
        idList: speedRatingIdList.toList(),
        nameList: speedRatingList.toList(),
        controller: speedRatingId,
        selectedId: selectedSpeedRatingId,
      );

      // ── Fill Type ──────────────────────────────────────────────
      setDropdownById(
        id: tyre.fillTypeId,
        idList: fillTypeIdList.toList(),
        nameList: fillTypeList.toList(),
        controller: fillTypeId,
        selectedId: selectedFillTypeId,
      );

      // ── Tread ─────────────────────────────────────────────────
      outsideTread.text = formatNum(tyre.outsideTread);
      insideTread.text = formatNum(tyre.insideTread);
      final avg = ((tyre.outsideTread ?? 0) + (tyre.insideTread ?? 0)) / 2;
      originalTread.text = formatNum(
        tyre.originalTread ?? tyre.currentTreadDepth ?? avg,
      );
      purchasedTread.text = formatNum(
        tyre.purchasedTread ?? tyre.currentTreadDepth ?? avg,
      );
      removeAt.text = formatNum(tyre.removeAt);

      // ── Cost Fields ────────────────────────────────────────────
      purchaseCost.text = formatNum(tyre.purchaseCost);
      casingValue.text = formatNum(tyre.casingValue);
      fillCost.text = formatNum(tyre.fillCost);
      repairCost.text = formatNum(tyre.repairCost);
      retreadCost.text = formatNum(tyre.retreadCost);
      warrantyAdjustment.text = '0';
      costAdjustment.text = formatNum(tyre.costAdjustment);
      soldAmount.text = '0';
      netCost.text = formatNum(tyre.netCost);

      // ── Date — aaj ki ─────────────────────────────────────────
      final now = DateTime.now();
      registeredDate.text = LocaleHelper.formatDate(now);
      registeredDateApi =
          "${now.year}-${now.month.toString().padLeft(2, '0')}"
          "-${now.day.toString().padLeft(2, '0')}T00:00:00";

      checkStarEnable();
      autoValidateFields.value = true;
      tireSerialNoError.value = "Tire serial number is required.";
      update();

      print("✅ Offline clone prefill complete");

      Get.snackbar(
        "Offline Mode",
        "Data prefilled. Serial No. aur Brand No. enter karein.",
        backgroundColor: Colors.orange.shade700,
        colorText: Colors.white,
        duration: const Duration(seconds: 3),
      );
    } catch (e) {
      print("❌ _assignCloneFromTyreModel error: $e");
    }
  }

  void setDropdownById({
    required int? id,
    required List<int> idList,
    required List<String> nameList,
    required TextEditingController controller,
    RxInt? selectedId,
  }) {
    if (id == null || id == 0) {
      controller.clear();
      if (selectedId != null) selectedId.value = 0;
      return;
    }
    final index = idList.indexOf(id);
    if (index == -1) {
      controller.clear();
      print("⚠️ setDropdownById: ID $id not found in idList");
      return;
    }
    if (index >= nameList.length) {
      controller.clear();
      if (selectedId != null) selectedId.value = 0;
      return;
    }
    controller.text = nameList[index];
    if (selectedId != null) selectedId.value = idList[index];
  }
}
