import 'dart:convert';

import 'package:emtrack/models/grand_parent_account_model/assign_grand_parent_model.dart';
import 'package:emtrack/models/grand_parent_account_model/grand_parent_account_model.dart';
import 'package:emtrack/routes/app_pages.dart';
import 'package:emtrack/services/api_constants.dart';
import 'package:emtrack/services/api_service.dart';
import 'package:emtrack/services/grand_parent_account_service/grand_parent_account_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../views/grand_parent_account_view/grandparent_account_list_view.dart';
import 'package:emtrack/utils/app_logger.dart';

class GrandparentAccountController extends GetxController {
  final service = GrandparentAccountService();

  /// Stepper
  RxInt currentStep = 0.obs;
  final int totalSteps = 2;

  final isloading = false.obs;

  final selectedParentName = ''.obs;
  final selectedGrandparentName = ''.obs;

  final accountTypeController = TextEditingController();
  final RxString accountType = ''.obs;

  @override
  void onClose() {
    accountTypeController.dispose();
    super.onClose();
  }

  /// Validation
  final createFormKey = GlobalKey<FormState>();

  /// Step-1 fields
  RxString grandparentName = ''.obs;

  /// Step-2 dropdown selections
  RxInt selectedParentId = 0.obs;
  RxInt selectedGrandparentId = 0.obs;

  RxList<Map<String, dynamic>> parentAccounts = <Map<String, dynamic>>[].obs;
  RxList<Map<String, dynamic>> grandparentAccounts = <Map<String, dynamic>>[].obs;

  /// Navigation
  void next() {
    if (currentStep.value < totalSteps - 1) {
      currentStep.value++;
    }
  }

  @override
  void onInit() {
    super.onInit();
    fetchParentAccounts();
    fetchGrandParentAccounts();
  }

  void previous() {
    if (currentStep.value > 0) {
      currentStep.value--;
      grandparentName.value = '';
    }
  }

  /// Submit Step-1
  Future<void> createGrandparent() async {
    isloading.value = true;
    final userName = await SecureStorage.getUserName();

    final model = GrandparentAccountModel(
      createdBy: userName.toString(),
      createdDate: DateTime.now().toIso8601String(),
      grandParentAccountName: grandparentName.value,
      isActive: true,
      ownedBy: accountType.value,
      updatedBy: userName.toString(),
      updatedDate: DateTime.now().toIso8601String(),
    );

    try {
      final isCreated = await service.createGrandparent(model);
      if (isCreated) {
        Get.snackbar(
          "Success",
          "Grandparent Account Created Successfully!",
          backgroundColor: Colors.green,
          colorText: Colors.white,
        );
        await Future.delayed(const Duration(seconds: 1));
        Get.offAllNamed(AppPages.HOME);
      } else {
        // 🔴 isCreated == false case
        Get.snackbar(
          "Failed",
          "Could not create account. Please check your network.",
          backgroundColor: Colors.red,
          colorText: Colors.white,
          icon: const Icon(Icons.wifi_off, color: Colors.white),
          duration: const Duration(seconds: 4),
        );
      }
    } catch (e) {
      AppLogger.d("Create Error: $e");
      // 🔴 Exception case
      Get.snackbar(
        "Error",
        "Failed to create grandparent account. Please check your network.",
        backgroundColor: Colors.red,
        colorText: Colors.white,
        icon: const Icon(Icons.wifi_off, color: Colors.white),
        duration: const Duration(seconds: 4),
      );
    } finally {
      isloading.value = false;
    }
  }

  /// Submit Step-2
  Future<void> assignGrandparent() async {
    if (selectedParentId.value == 0 || selectedGrandparentId.value == 0) {
      Get.snackbar(
        "Required",
        "Please select both Parent and Grandparent accounts",
        backgroundColor: Colors.green,
        colorText: Colors.white,
      );
      return;
    }

    isloading.value = true;

    final model = AssignGrandparentModel(
      userId: selectedParentId.value,
      parentAccountId: selectedParentId.value,
      grandparentAccountId: selectedGrandparentId.value,
    );

    try {
      final success = await service.assignGrandparent(model);

      if (success) {
        Get.snackbar(
          "Success",
          "Grandparent assigned successfully!",
          backgroundColor: Colors.green,
          colorText: Colors.white,
          duration: const Duration(seconds: 2),
        );
        await Future.delayed(const Duration(seconds: 1));
        Get.offAllNamed(AppPages.HOME);
      } else {
        // 🔴 success == false case
        Get.snackbar(
          "Failed",
          "Could not assign account. Please check your network.",
          backgroundColor: Colors.red,
          colorText: Colors.white,
          icon: const Icon(Icons.wifi_off, color: Colors.white),
          duration: const Duration(seconds: 4),
        );
      }
    } catch (e) {
      AppLogger.d("Assign Error: $e");
      // 🔴 Exception case
      Get.snackbar(
        "Error",
        "Failed to assign grandparent. Please check your network.",
        backgroundColor: Colors.red,
        colorText: Colors.white,
        icon: const Icon(Icons.wifi_off, color: Colors.white),
        duration: const Duration(seconds: 4),
      );
    } finally {
      isloading.value = false;
    }
  }

  Future<void> fetchParentAccounts() async {
    try {
      final response = await ApiService.getApi(
        endpoint: ApiConstants.getParentAccountList,
      );

      if (response['model'] != null && response['model'].length > 0) {
        final List data = response['model'];
        parentAccounts.value = data.map<Map<String, dynamic>>((item) {
          return {"id": item["parentAccountId"], "name": item["accountName"]};
        }).toList();
      } else {
        // 🔴 Empty/null response
        Get.snackbar(
          "Error",
          "Failed to load parent accounts. Please check your network.",
          backgroundColor: Colors.red,
          colorText: Colors.white,
          icon: const Icon(Icons.wifi_off, color: Colors.white),
          duration: const Duration(seconds: 4),
        );
      }
    } catch (e) {
      AppLogger.d("Exception: $e");
      // 🔴 Exception case
      Get.snackbar(
        "Error",
        "Failed to fetch parent accounts. Please check your network.",
        backgroundColor: Colors.red,
        colorText: Colors.white,
        icon: const Icon(Icons.wifi_off, color: Colors.white),
        duration: const Duration(seconds: 4),
      );
    }
  }

  Future<void> fetchGrandParentAccounts() async {
    try {
      final response = await ApiService.getApi(
        endpoint: ApiConstants.getGrandparentAccountList,
      );

      if (response['model'] != null && response['model'].length > 0) {
        final List data = response['model'];
        grandparentAccounts.value = data.map<Map<String, dynamic>>((item) {
          return {
            "id": item["grandParentAccountId"],
            "name": item["grandParentAccountName"],
          };
        }).toList();
      } else {
        // 🔴 Empty/null response
        Get.snackbar(
          "Error",
          "Failed to load grandparent accounts. Please check your network.",
          backgroundColor: Colors.red,
          colorText: Colors.white,
          icon: const Icon(Icons.wifi_off, color: Colors.white),
          duration: const Duration(seconds: 4),
        );
      }
    } catch (e) {
      AppLogger.d("Exception: $e");
      // 🔴 Exception case
      Get.snackbar(
        "Error",
        "Failed to fetch grandparent accounts. Please check your network.",
        backgroundColor: Colors.red,
        colorText: Colors.white,
        icon: const Icon(Icons.wifi_off, color: Colors.white),
        duration: const Duration(seconds: 4),
      );
    }
  }
}