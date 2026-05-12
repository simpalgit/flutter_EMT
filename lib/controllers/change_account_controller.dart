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

  RxString accountSearchQuery = ''.obs;
  RxString locationSearchQuery = ''.obs;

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
      final parent = accounts.firstWhereOrNull(
              (e) => e.parentAccountId.toString() == savedParentId);
      if (parent != null) {
        selectedAccount.value = parent;
        await loadLocations(parent.parentAccountId);
      }
    }
    final savedLocationId = await SecureStorage.getLocationId();
    if (savedLocationId != null && locations.isNotEmpty) {
      selectedLocation.value = locations.firstWhereOrNull(
              (e) => e.locationId.toString() == savedLocationId);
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

  Future<void> submit() async {
    if (selectedAccount.value == null || selectedLocation.value == null) {
      Get.snackbar('Error', 'Please select both account and location',
          backgroundColor: Colors.red, colorText: Colors.white);
      return;
    }

    isLoading.value = true;

    try {
      final newAccountId =
      selectedAccount.value!.parentAccountId.toString();
      final newLocationId =
      selectedLocation.value!.locationId.toString();
      final newAccountName = selectedAccount.value!.accountName;
      final newLocationName = selectedLocation.value!.locationName;

      // ✅ Currency: pehle model se lo, nahi toh API se fetch karo
      String newCurrency = selectedLocation.value!.currency ?? '';
      if (newCurrency.isEmpty) {
        final fetched = await service.fetchLocationCurrency(
            selectedLocation.value!.locationId);
        newCurrency = fetched ?? '';
      }
      final username = await SecureStorage.getUserName() ?? '';

      await Future.wait([
        SecureStorage.saveParentAccount(id: newAccountId, name: newAccountName),
        SecureStorage.saveLocation(id: newLocationId, name: newLocationName),
        // ✅ User-specific location bhi save karo
        if (username.isNotEmpty)
          SecureStorage.saveLocationForUser(
            username: username,
            id: newLocationId,
            name: newLocationName,
          ),
        SecureStorage.saveBool('own_selected', ownSelected.value),
        SecureStorage.saveBool('shared_selected', sharedSelected.value),
        if (newCurrency.isNotEmpty) SecureStorage.saveCurrency(newCurrency),
      ]);


      // ✅ FIX 3: Pehle back jao — taaki AllVehicle/AllTyre controllers
      //    onInit() se purana data load na kare
      Get.back(result: true);

      // ✅ FIX 4: Naye IDs directly pass karo — SecureStorage race avoid
      _refreshAllForNewAccount(
        newAccountId: newAccountId,
        newLocationId: newLocationId,
        newAccountName: newAccountName,
        newLocationName: newLocationName,
      );
      //
      // Get.snackbar('Success', 'Account updated',
      //     backgroundColor: Colors.green, colorText: Colors.white);
    } catch (e) {
      Get.snackbar('Error', 'Failed: $e', backgroundColor: Colors.red);
    } finally {
      isLoading.value = false;
    }
  }

  void _refreshAllForNewAccount({
    required String newAccountId,
    required String newLocationId,
    required String newAccountName,
    required String newLocationName,
  }) {
    if (Get.isRegistered<HomeController>()) {
      Get.find<HomeController>().refreshForNewAccount(
        newAccountId: newAccountId,
        newLocationId: newLocationId,
        newAccountName: newAccountName,
        newLocationName: newLocationName,
      );
    }

    Future.delayed(const Duration(milliseconds: 400), () {
      if (Get.isRegistered<AllVehicleController>()) {
        Get.find<AllVehicleController>().loadVehicles();
      }
      if (Get.isRegistered<AllTyreController>()) {
        final t = Get.find<AllTyreController>();
        t.fetchData(); // ✅ No argument
      }
    });
  }
}