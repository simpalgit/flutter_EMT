import 'package:emtrack/controllers/all_vehicles_controller.dart';
import 'package:emtrack/controllers/home_controller.dart';
import 'package:emtrack/controllers/all_tyre_controller.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../models/change_account_model.dart';
import '../services/change_account_service.dart';

class ChangeAccountController extends GetxController {
  final service = ChangeAccountService();

  RxBool ownSelected = false.obs;
  RxBool sharedSelected = false.obs;
  RxBool isLoading = false.obs;
  RxnString accountType = RxnString();

  RxList<ParentAccountModel> accounts = <ParentAccountModel>[].obs;
  RxList<LocationModel> locations = <LocationModel>[].obs;

  Rx<ParentAccountModel?> selectedAccount = Rx<ParentAccountModel?>(null);
  Rx<LocationModel?> selectedLocation = Rx<LocationModel?>(null);

  // Search logic for dialogs
  RxString accountSearchQuery = "".obs;
  RxString locationSearchQuery = "".obs;

  @override
  void onInit() {
    super.onInit();
    _init();
  }

  Future<void> _init() async {
    await _restoreRadio();
    await loadParentAccounts();
    await _restoreParentAndLocation();
  }

  Future<void> _restoreRadio() async {
    final own = await SecureStorage.getBool('own_selected');
    final shared = await SecureStorage.getBool('shared_selected');
    ownSelected.value = own ?? false;
    sharedSelected.value = shared ?? false;
  }

  Future<void> loadParentAccounts() async {
    try {
      isLoading.value = true;
      accounts.value = await service.fetchParentAccounts();
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _restoreParentAndLocation() async {
    final savedParentId = await SecureStorage.getParentAccountId();
    if (savedParentId != null && accounts.isNotEmpty) {
      final parent = accounts.firstWhereOrNull((e) => e.parentAccountId.toString() == savedParentId);
      if (parent != null) {
        selectedAccount.value = parent;
        await loadLocations(parent.parentAccountId);
      }
    }
    final savedLocationId = await SecureStorage.getLocationId();
    if (savedLocationId != null && locations.isNotEmpty) {
      selectedLocation.value = locations.firstWhereOrNull((e) => e.locationId.toString() == savedLocationId);
    }
  }

  Future<void> loadLocations(int parentAccountId) async {
    locations.clear();
    selectedLocation.value = null;
    locations.value = await service.fetchLocations(parentAccountId);
  }

  void onAccountChanged(ParentAccountModel? account) async {
    selectedAccount.value = account;
    if (account != null) {
      selectedLocation.value = null;
      locations.clear();
      await loadLocations(account.parentAccountId);
    }
  }

  void submit() async {
    if (selectedAccount.value == null || selectedLocation.value == null) {
      Get.snackbar("Error", "Please select both account and location",
          backgroundColor: Colors.red, colorText: Colors.white);
      return;
    }

    isLoading.value = true;

    try {
      // Parallel saving for speed
      await Future.wait([
        SecureStorage.saveParentAccount(
          id: selectedAccount.value!.parentAccountId.toString(),
          name: selectedAccount.value!.accountName,
        ),
        SecureStorage.saveLocation(
          id: selectedLocation.value!.locationId.toString(),
          name: selectedLocation.value!.locationName,
        ),
        SecureStorage.saveBool('own_selected', ownSelected.value),
        SecureStorage.saveBool('shared_selected', sharedSelected.value),
      ]);

      Get.back(result: true);
      _refreshAllInBackground();

      Get.snackbar("Success", "Account updated", backgroundColor: Colors.green, colorText: Colors.white);
    } catch (e) {
      Get.snackbar("Error", "Failed: $e", backgroundColor: Colors.red);
    } finally {
      isLoading.value = false;
    }
  }

  void _refreshAllInBackground() {
    if (Get.isRegistered<HomeController>()) {
      final h = Get.find<HomeController>();
      h.updateSelectedAccount(
        parentAccountName: selectedAccount.value!.accountName,
        locationName: selectedLocation.value!.locationName,
      );
      h.refreshHome();
    }
    if (Get.isRegistered<AllVehicleController>()) Get.find<AllVehicleController>().loadVehicles();
    if (Get.isRegistered<AllTyreController>()) {
      final t = Get.find<AllTyreController>();
      if (t.tabController != null) t.fetchData(t.tabs[t.tabController!.index]);
    }
  }
}