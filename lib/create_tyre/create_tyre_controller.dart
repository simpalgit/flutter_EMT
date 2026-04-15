import 'package:emtrack/create_tyre/app_loader.dart';
import 'package:emtrack/create_tyre/create_tyre_model.dart';
import 'package:emtrack/create_tyre/create_tyre_service.dart';
import 'package:emtrack/models/view_tyre_response.dart' as viewtyre;
import 'package:emtrack/services/master_data_service.dart';
import 'package:emtrack/controllers/home_controller.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:emtrack/views/home/home_view.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../routes/app_pages.dart';
import '../services/tyre_service.dart';
import '../utils/app_dialog.dart';

class CreateTyreController extends GetxController {
  // ================= STEPPER =================
  final RxInt currentStep = 0.obs;
  final GlobalKey<FormState> formKey = GlobalKey<FormState>();
  final MasterDataService _masterService = MasterDataService();
  final ScrollController pageScrollController = ScrollController();
  RxString tireSerialNoError = ''.obs;

  final Map<String, int> manufacturerMap = {};

  final statusIdList = <int>[].obs;
  final manufacturerIdList = <int>[].obs;
  final tireSizeIdList = <int>[].obs;
  final typeIdList = <int>[].obs;
  final indCodeIdList = <int>[].obs;
  final compoundIdList = <int>[].obs;
  final loadRatingIdList = <int>[].obs;
  final speedRatingIdList = <int>[].obs;
  final fillTypeIdList = <int>[].obs;

  final RxInt selectedStatusId = 0.obs;
  final RxInt selectedManufacturerId = 0.obs;
  final RxInt selectedSizeId = 0.obs;
  final RxInt selectedTypeId = 0.obs;
  final RxInt selectedIndCodeId = 0.obs;
  final RxInt selectedCompoundId = 0.obs;
  final RxInt selectedLoadRatingId = 0.obs;
  final RxInt selectedSpeedRatingId = 0.obs;

  // ✅ FIX: RxInt instead of int? so setDropdownById works properly
  final RxInt selectedFillTypeId = 0.obs;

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

      if (arg is int && arg > 0) {
        // ── CLONE MODE ──
        tireId = arg;
        await loadTyreForClone(tireId!);
        // Set defaults AFTER clone so we don't overwrite clone data
        _setDefaultsAfterClone();
      } else {
        // ── CREATE NEW MODE ──
        _setDefaultValues();
      }
    } catch (e) {
      print("❌ Init Screen Error $e");
    } finally {
      isPageLoading.value = false;
    }
  }

  /// Called only for CREATE NEW — sets everything to default
  void _setDefaultValues() {
    manufacturerId.addListener(checkStarEnable);
    sizeId.addListener(checkStarEnable);

    final now = DateTime.now();
    registeredDate.text =
    "${now.day.toString().padLeft(2, '0')}/"
        "${now.month.toString().padLeft(2, '0')}/"
        "${now.year}";
    registeredDateApi = now.toUtc().toIso8601String();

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
  }

  /// Called after clone — only sets listeners & defaults that clone didn't fill
  void _setDefaultsAfterClone() {
    manufacturerId.addListener(checkStarEnable);
    sizeId.addListener(checkStarEnable);

    model.dispositionId = 8;
    dispositionText.value = "Inventory";
    model.mountStatus = "Not Mounted";
    model.isMountToRim = false;
    model.numberOfRetreads = 0;
    numberOfRetreadsVal.value = 0;

    // Only set if clone didn't fill them
    if (currentHours.text.isEmpty) currentHours.text = "0";
    if (registeredDate.text.isEmpty) {
      final now = DateTime.now();
      registeredDate.text =
      "${now.day.toString().padLeft(2, '0')}/"
          "${now.month.toString().padLeft(2, '0')}/"
          "${now.year}";
      registeredDateApi = now.toUtc().toIso8601String();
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
    netCost.text = (a - b + c + d + e + f - g - h).toStringAsFixed(2);
  }

  Future<void> bindToModel() async {
    // Use selected status from dropdown; fallback to 7 if nothing chosen
    model.tireStatusId = selectedStatusId.value > 0 ? selectedStatusId.value : 7;
    model.tireSerialNo = tireSerialNo.text.trim();
    model.brandNo = brandNo.text.trim().isEmpty ? null : brandNo.text.trim();
    model.registeredDate = registeredDateApi != null
        ? DateTime.parse(registeredDateApi!).toUtc()
        : DateTime.now().toUtc();
    model.evaluationNo = evaluationNo.text.trim().isEmpty
        ? null
        : evaluationNo.text.trim();
    model.lotNo = lotNo.text.trim().isEmpty ? null : lotNo.text.trim();
    model.poNo = poNo.text.trim().isEmpty ? null : poNo.text.trim();
    model.currentHours = double.tryParse(currentHours.text) ?? 0;
    model.currentMiles = 0;

    model.manufacturerId = selectedManufacturerId.value;
    model.sizeId = selectedSizeId.value;
    model.starRatingId = starRating.value;
    model.plyId = 1123;
    model.typeId = selectedTypeId.value;
    model.indCodeId = selectedIndCodeId.value;
    model.compoundId = selectedCompoundId.value;
    model.loadRatingId = selectedLoadRatingId.value;
    model.speedRatingId = selectedSpeedRatingId.value;
    // ✅ FIX: use .value from RxInt
    model.fillTypeId = selectedFillTypeId.value;

    model.originalTread = double.tryParse(originalTread.text) ?? 0;
    model.removeAt = double.tryParse(removeAt.text) ?? 0;
    model.purchasedTread = double.tryParse(purchasedTread.text) ?? 0;
    model.outsideTread = double.tryParse(outsideTread.text) ?? 0;
    model.middleTread = 0.0;
    model.insideTread = double.tryParse(insideTread.text) ?? 0;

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

    model.mileageType = selectedTrackingMethod.value;
    model.dispositionId = 8;
    model.mountedRimId = 0;
    model.isMountToRim = false;
    model.isEditable = false;
    model.tireId = 0;
    model.vehicleId = 0;
    model.recommendedPressure = 0;
    model.currentPressure = 0;
    model.averageTreadDepth = 0;
    model.currentTreadDepth = 0;
    model.percentageWorn = 0;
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

    final parentId = await SecureStorage.getParentAccountId();
    model.parentAccountId = int.tryParse(parentId ?? "0") ?? 0;
    final storedLocation = await SecureStorage.getLocationId();
    model.locationId = int.tryParse(storedLocation!) ?? 0;
  }

  Future<void> submitTyre() async {
    print("DEBUG: Form key state: ${formKey.currentState}");
    print("DEBUG: Form validation result: ${formKey.currentState!.validate()}");

    if (!formKey.currentState!.validate()) {
      Get.snackbar(
        "Invalid Form",
        "PLEASE fix the errors before submitting.",
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    if (Get.isRegistered<HomeController>()) {
      Get.find<HomeController>().incrementTyreCount();
    } else {
      final curV = SecureStorage.getLastVehicleCount() ?? 0;
      final curT = SecureStorage.getLastTyreCount() ?? 0;
      await SecureStorage.saveDashboardCounts(
        vehicleCount: curV,
        tyreCount: curT + 1,
      );
    }

    try {
      AppLoader.show();
      final String? parentAccountId = await SecureStorage.getParentAccountId();
      if (parentAccountId == null || parentAccountId.isEmpty) {
        AppLoader.hide();
        Get.snackbar(
          "Error",
          "PARENT Account not selected.",
          snackPosition: SnackPosition.BOTTOM,
        );
        return;
      }

      await bindToModel();
      model.parentAccountId = int.parse(parentAccountId);
      final bool savedOnline = await CreateTyreService.saveTyre(model);
      final bool savedOffline = !savedOnline;
      AppLoader.hide();

      if (Get.isRegistered<HomeController>()) {
        final hc = Get.find<HomeController>();
        hc.tyreCount.value = hc.tyreCount.value + 1;
        await SecureStorage.saveDashboardCounts(
          vehicleCount: hc.vehicleCount.value,
          tyreCount: hc.tyreCount.value,
        );
      }

      Get.offAll(
            () => HomeView(),
        arguments: {
          "showSuccess": true,
          "serialNo": tireSerialNo.text,
          "module": "tyre",
          "type": "Create",
          "savedOffline": savedOffline,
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
  }

  Future<void> getTireTypes(int tireSizeId) async {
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
    super.onClose();
  }

  // ========================== SAVE AND CLONE ==========================
// ========================== SAVE AND CLONE ==========================
  Future<void> saveAndClone() async {
    // 1. Pehle current form validate karein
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

      // 2. Parent Account ID check karein
      final String? parentAccountId = await SecureStorage.getParentAccountId();
      if (parentAccountId == null || parentAccountId.isEmpty) {
        AppLoader.hide();
        Get.snackbar(
          "Error",
          "PARENT Account not selected.",
          snackPosition: SnackPosition.BOTTOM,
        );
        return;
      }

      // 3. Data ko model mein bind karein aur save karein
      await bindToModel();
      model.parentAccountId = int.parse(parentAccountId);

      // API call to save tyre
      await CreateTyreService.saveTyre(model);

      // 4. Dashboard count update karein (Optional but recommended)
      if (Get.isRegistered<HomeController>()) {
        final hc = Get.find<HomeController>();
        hc.tyreCount.value = hc.tyreCount.value + 1;
        await SecureStorage.saveDashboardCounts(
          vehicleCount: hc.vehicleCount.value,
          tyreCount: hc.tyreCount.value,
        );
      }

      AppLoader.hide();

      // 5. Success Message dikhayein
      Get.snackbar(
        "Tire cloned successfully.",
        "Tire with serial no: ${tireSerialNo.text} created successfully.",
        backgroundColor: Colors.green,
        colorText: Colors.white,
        snackPosition: SnackPosition.TOP,
        margin: const EdgeInsets.all(10),
        borderRadius: 8,
        duration: const Duration(seconds: 3),
      );

      // 6. ✅ UI CLEANUP: Serial aur Brand dono ko clear karein
      // Taki next clone entry fresh ho
      tireSerialNo.clear();
      brandNo.clear();

      // 7. Validation logic reset karein taaki user ko empty serial dikhe
      autoValidateFields.value = true;
      tireSerialNoError.value = 'Tire serial number is required.';

      // 8. Step 1 par wapas le jayein aur scroll top karein
      currentStep.value = 0;

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (pageScrollController.hasClients) {
          pageScrollController.animateTo(
            0,
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOut,
          );
        }
      });

    } catch (e) {
      AppLoader.hide();
      Get.snackbar(
        "Error",
        e.toString(),
        snackPosition: SnackPosition.BOTTOM,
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

// final RxBool autoValidateFields = false.obs;
// RxString tireSerialNoError = ''.obs;
  Future<void> _assignCloneData(viewtyre.ViewModel tyre) async {
    filterTireSizesByManufacturer(tyre.manufacturerId!);
    await getTireTypes(tyre.sizeId!);

    model.vehicleId = tyre.vehicleId;
    model.vehicleNumber = tyre.vehicleNumber;

    // ── RxInt selected values ──
    selectedManufacturerId.value = tyre.manufacturerId ?? 0;
    selectedSizeId.value = tyre.sizeId ?? 0;
    selectedTypeId.value = tyre.typeId ?? 0;
    selectedCompoundId.value = tyre.compoundId ?? 0;
    selectedStatusId.value = tyre.tireStatusId ?? 0;

    // ── Step 1 text fields ──
    // NOTE: tireSerialNo intentionally left empty — user must enter new serial
    brandNo.text = tyre.brandNo ?? '';
    evaluationNo.text = tyre.evaluationNo ?? '';
    lotNo.text = tyre.lotNo ?? '';
    poNo.text = tyre.poNo ?? '';
    currentHours.text = tyre.currentHours?.toString() ?? '0';

    // ── Registered Date from clone source ──
    final dt = DateTime.parse(tyre.registeredDate.toString());
    registeredDate.text =
    "${dt.day.toString().padLeft(2, '0')}/"
        "${dt.month.toString().padLeft(2, '0')}/"
        "${dt.year}";
    registeredDateApi = dt.toUtc().toIso8601String();

    // ── Tracking Method ──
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

    // ── Status dropdown ──
    setDropdownById(
      id: tyre.tireStatusId,
      idList: statusIdList,
      nameList: statusList,
      controller: tireStatusId,
      selectedId: selectedStatusId,
    );
    // ✅ Sync RxString selectedstatus used by Step1 UI
    if (tireStatusId.text.isNotEmpty) {
      selectedstatus.value = tireStatusId.text;
    }

    // ── Manufacturer ──
    setDropdownById(
      id: tyre.manufacturerId,
      idList: manufacturerIdList.toList(),
      nameList: manufacturerList.toList(),
      controller: manufacturerId,
      selectedId: selectedManufacturerId,
    );

    // ── Size (list now populated by filterTireSizesByManufacturer above) ──
    // ── Size (list now populated by filterTireSizesByManufacturer above) ──
    setDropdownById(
      id: tyre.sizeId,
      idList: tireSizeIdList.toList(),
      nameList: tireSizeList.toList(),
      controller: sizeId,
      selectedId: selectedSizeId,
    );

    checkStarEnable();

    // ── Star Rating ──

    // ── Star Rating ──
    isStarEnabled.value = true; // ✅ clone mein size already set hai
    starRatingId.text = (tyre.starRatingId ?? 0).toString();
    starRating.value = tyre.starRatingId ?? 0;
    starRatingId.text = (tyre.starRatingId ?? 0).toString();
    starRating.value = tyre.starRatingId ?? 0;

    // ── Ind. Code ──
    setDropdownById(
      id: tyre.indCodeId,
      idList: indCodeIdList.toList(),
      nameList: indCodeList.toList(),
      controller: indCodeId,
      selectedId: selectedIndCodeId,
    );

    // ── Compound ──
    setDropdownById(
      id: tyre.compoundId,
      idList: compoundIdList.toList(),
      nameList: compoundList.toList(),
      controller: compoundId,
      selectedId: selectedCompoundId,
    );

    // ── Load Rating ──
    setDropdownById(
      id: tyre.loadRatingId,
      idList: loadRatingIdList.toList(),
      nameList: loadRatingList.toList(),
      controller: loadRatingId,
      selectedId: selectedLoadRatingId,
    );

    // ── Speed Rating ──
    setDropdownById(
      id: tyre.speedRatingId,
      idList: speedRatingIdList.toList(),
      nameList: speedRatingList.toList(),
      controller: speedRatingId,
      selectedId: selectedSpeedRatingId,
    );

    // ── Type (list now populated by getTireTypes above) ──
    setDropdownById(
      id: tyre.typeId,
      idList: typeIdList.toList(),
      nameList: typeList.toList(),
      controller: typeId,
      selectedId: selectedTypeId,
    );

    // ── Step 3 ──
    originalTread.text = tyre.originalTread?.toString() ?? '0';
    purchasedTread.text = tyre.purchasedTread?.toString() ?? '0';
    removeAt.text = tyre.removeAt?.toString() ?? '0';
    outsideTread.text = tyre.outsideTread?.toString() ?? '0';
    insideTread.text = tyre.insideTread?.toString() ?? '0';

    // ── Step 4 ──
    purchaseCost.text = tyre.purchaseCost?.toString() ?? '0';
    casingValue.text = tyre.casingValue?.toString() ?? '0';

    // ✅ FIX: selectedFillTypeId is now RxInt
    setDropdownById(
      id: tyre.fillTypeId,
      idList: fillTypeIdList.toList(),
      nameList: fillTypeList.toList(),
      controller: fillTypeId,
      selectedId: selectedFillTypeId,
    );

    fillCost.text = tyre.fillCost?.toString() ?? '0';
    repairCost.text = tyre.repairCost?.toString() ?? '0';
    retreadCost.text = tyre.retreadCost?.toString() ?? '0';
    warrantyAdjustment.text = tyre.warrantyAdjustment?.toString() ?? '0';
    costAdjustment.text = tyre.costAdjustment?.toString() ?? '0';
    soldAmount.text = tyre.soldAmount?.toString() ?? '0';
    netCost.text = tyre.netCost?.toString() ?? '0';

    update();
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