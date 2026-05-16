import 'dart:async';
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

  RxBool ownSelected    = false.obs;
  RxBool sharedSelected = false.obs;
  RxBool isLoading      = false.obs;
  RxnString accountType = RxnString();

  RxList<ParentAccountModel> accounts  = <ParentAccountModel>[].obs;
  RxList<LocationModel>      locations = <LocationModel>[].obs;

  Rx<ParentAccountModel?> selectedAccount  = Rx<ParentAccountModel?>(null);
  Rx<LocationModel?>      selectedLocation = Rx<LocationModel?>(null);

  RxString accountSearchQuery  = ''.obs;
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
    final own    = await SecureStorage.getBool('own_selected');
    final shared = await SecureStorage.getBool('shared_selected');
    ownSelected.value    = own    ?? false;
    sharedSelected.value = shared ?? false;
  }

  Future<void> loadParentAccounts() async {
    try {
      isLoading.value = true;
      accounts.value  = await service.fetchParentAccounts();
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _restoreParentAndLocation() async {
    final savedParentId = await SecureStorage.getParentAccountId();
    if (savedParentId != null && savedParentId.isNotEmpty && accounts.isNotEmpty) {
      final parent = accounts.firstWhereOrNull(
              (e) => e.parentAccountId.toString() == savedParentId);
      if (parent != null) {
        selectedAccount.value = parent;
        await loadLocations(parent.parentAccountId);
      }
    }

    final savedLocationId = await SecureStorage.getLocationId();
    if (savedLocationId != null && savedLocationId.isNotEmpty && locations.isNotEmpty) {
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
      final newAccountId   = selectedAccount.value!.parentAccountId.toString();
      final newLocationId  = selectedLocation.value!.locationId.toString();
      final newAccountName = selectedAccount.value!.accountName;
      final newLocationName = selectedLocation.value!.locationName;

      String newCurrency = selectedLocation.value!.currency ?? '';
      if (newCurrency.isEmpty) {
        final fetched = await service.fetchLocationCurrency(
            selectedLocation.value!.locationId);
        newCurrency = fetched ?? '';
      }

      final username = await SecureStorage.getUserName() ?? '';
      // userId ke liye username use karo (web portal mein userId = logged-in user ka ID)
      final userId   = await SecureStorage.getUserProfileName() ?? username;

      // ✅ Web portal ke jaise: server ko notify karo ki account/location change hua
      // Web portal: postAccountLocationChangeRequest(parentAccId, locationId)
      // → PUT /UserPreferences/UpdateLastAccessed
      unawaited(
        service.postAccountLocationChange(
          parentAccountId: newAccountId,
          locationId:      newLocationId,
          userId:          userId,
        ).then((ok) => print(ok
            ? '✅ Account/Location change notified to server'
            : '⚠️ Account/Location change notify failed (non-critical)')),
      );

      // ✅ FIXED: locationId/Name aur parentAccountId/Name dono correctly save ho rahe hain
      await Future.wait([
        // Global session keys
        SecureStorage.saveParentAccount(id: newAccountId,  name: newAccountName),
        SecureStorage.saveLocation(id: newLocationId, name: newLocationName),

        // ✅ User-specific location — ab sahi locationId aur locationName save ho rahi hai
        if (username.isNotEmpty)
          SecureStorage.saveLocationForUser(
            username: username,
            id:   newLocationId,   // ✅ FIXED: pehle newAccountId ja raha tha (galat)
            name: newLocationName, // ✅ FIXED: pehle newAccountName ja raha tha (galat)
          ),

        // ✅ User-specific parent account — naya addition
        if (username.isNotEmpty)
          SecureStorage.saveParentAccountForUser(
            username: username,
            id:   newAccountId,
            name: newAccountName,
          ),

        SecureStorage.saveBool('own_selected',    ownSelected.value),
        SecureStorage.saveBool('shared_selected', sharedSelected.value),
        if (newCurrency.isNotEmpty) SecureStorage.saveCurrency(newCurrency),
      ]);

      // ✅ HomeController directly update karo
      if (Get.isRegistered<HomeController>()) {
        final home = Get.find<HomeController>();
        home.selectedParentAccountName.value = newAccountName;
        home.selectedLocationName.value      = newLocationName;

        home.refreshForNewAccount(
          newAccountId:   newAccountId,
          newLocationId:  newLocationId,
          newAccountName: newAccountName,
          newLocationName: newLocationName,
        );
      }

      isLoading.value = false;
      Get.back(result: true);
    } catch (e) {
      Get.snackbar('Error', 'Failed: $e', backgroundColor: Colors.red);
      isLoading.value = false;
    }
  }
}