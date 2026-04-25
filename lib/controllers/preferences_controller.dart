import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:emtrack/routes/app_pages.dart';
import 'package:emtrack/utils/secure_storage.dart';
import '../models/preferences_model.dart';
import '../services/preferences_service.dart';
import '../services/master_data_service.dart';
import '../utils/hive_prefe.dart';

class PreferencesController extends GetxController {
  final PreferencesService service = PreferencesService();
  final MasterDataService masterDataService = MasterDataService();

  // ─── Loading State ───
  final RxBool isLoading = false.obs;
  final RxBool isListsLoading = false.obs;

  // ─── Dynamic lists from MasterDataService ───
  RxList<String> measurementSystems = <String>[].obs;
  RxList<String> pressureUnits = <String>[].obs;
  RxList<String> languages = <String>[].obs;

  // ─── Selected reactive values ───
  RxString selectedLanguage = 'English (US/Canada)'.obs;
  RxString selectedMeasurement = 'Imperial'.obs;
  RxString selectedPressure = 'PSI'.obs;

  String _mapLanguageDisplayToCode(String displayName) {
    switch (displayName) {

      case 'English (US/Canada)':
        return 'en';
      case 'Español':
        return 'es';
      case 'English(uk/Australia)':
        return 'en-uk';
      case 'Deutsche':
        return 'de';
      case 'Italiano':
        return 'it';
      case 'français':
        return 'fr';
      case '中文':
        return 'zh';
      case 'русский':
        return 'ru';
      case 'português':
        return 'pt';
      case 'polski':
        return 'pl';
      case 'serbian':
        return 'ser';
      default:
        return 'en';
    }
  }

  String _mapCodeToDisplayName(String code) {
    switch (code) {
      case 'en':
      case 'en-us':
      case 'enus':
        return 'English (US/Canada)';
      case 'es':
        return 'Español';
      case 'en-uk':
        return 'English(uk/Australia)';
      case 'de':
        return 'Deutsche';
      case 'it':
        return 'Italiano';
      case 'fr':
        return 'français';
      case 'zh':
        return '中文';
      case 'ru':
        return 'русский';
      case 'pt':
        return 'português';
      case 'pl':
        return 'polski';
      case 'ser':
        return 'serbian';
      default:
        return 'English (US/Canada)';
    }
  }

  // ─── Language → Flutter Locale mapper ───
  Locale _mapLanguageToLocale(String displayName) {
    switch (displayName) {
      case 'Español':
        return const Locale('es');
      case 'Deutsche':
        return const Locale('de');
      case 'Italiano':
        return const Locale('it');
      case 'français':
        return const Locale('fr');
      case '中文':
        return const Locale('zh');
      case 'русский':
        return const Locale('ru');
      case 'português':
        return const Locale('pt');
      case 'polski':
        return const Locale('pl');
      default:
        return const Locale('en');
    }
  }

  // ─── Update Methods ───
  void updateLanguage(String value) {
    selectedLanguage.value = value;
    WidgetsBinding.instance.addPostFrameCallback((_) {  // ✅ build error fix
      Get.updateLocale(_mapLanguageToLocale(value));
    });
    HivePref.set('pref_language_display', value);
    HivePref.set('pref_language_code', _mapLanguageDisplayToCode(value));
  }
  void updateMeasurement(String value) {
    selectedMeasurement.value = value;
    WidgetsBinding.instance.addPostFrameCallback((_) {  // ✅ build error fix
      Get.updateLocale(_mapLanguageToLocale(value));
    });
    HivePref.set('pref_measurement', value);
  }

  void updatePressure(String value) {
    selectedPressure.value = value;
    WidgetsBinding.instance.addPostFrameCallback((_) {  // ✅ build error fix
      Get.updateLocale(_mapLanguageToLocale(value));
    });
    HivePref.set('pref_pressure', value);
  }

  // ─── Load saved preferences on open ───
  Future<void> _loadSavedPreferences() async {
    isLoading.value = true;
    try {
      final langDisplay = HivePref.get<String>('pref_language_display');
      final langCode = HivePref.get<String>('pref_language_code');

      if (langDisplay != null) {
        selectedLanguage.value = langDisplay;
        Get.updateLocale(_mapLanguageToLocale(langDisplay));
      } else if (langCode != null) {
        final display = _mapCodeToDisplayName(langCode);
        selectedLanguage.value = display;
        Get.updateLocale(_mapLanguageToLocale(display));
      }

      final measurement = HivePref.get<String>('pref_measurement');
      if (measurement != null) {
        selectedMeasurement.value = measurement;
      }

      final pressure = HivePref.get<String>('pref_pressure');
      if (pressure != null) {
        selectedPressure.value = pressure;
      }
    } catch (e) {
      print("Hive load error: $e");
    } finally {
      isLoading.value = false;
    }
  }
  // ─── Load lists from MasterDataService ───
  Future<void> _loadMasterLists() async {
    isListsLoading.value = true;
    try {
      final results = await Future.wait([
        masterDataService.fetchLanguageList(),
        masterDataService.fetchMeasurementSystems(),
        masterDataService.fetchPressureUnits(),
      ]);

      languages.assignAll(results[0]);
      measurementSystems.assignAll(results[1]);
      pressureUnits.assignAll(results[2]);

      print('✅ PreferencesController: lists loaded from MasterDataService');
      print('   Languages: \${languages.length}');
      print('   Measurements: \${measurementSystems.length}');
      print('   PressureUnits: \${pressureUnits.length}');
    } catch (e) {
      debugPrint('⚠️ _loadMasterLists error: \$e');
      // Fallback defaults
      if (languages.isEmpty) {
        languages.assignAll([
          'English (US/Canada)', 'Español', 'English(uk/Australia)',
          'Deutsche', 'Italiano', 'français', '中文', 'русский',
          'português', 'polski', 'serbian',
        ]);
      }
      if (measurementSystems.isEmpty) {
        measurementSystems.assignAll(['Metric', 'Imperial']);
      }
      if (pressureUnits.isEmpty) {
        pressureUnits.assignAll(['PSI', 'KPA', 'BAR']);
      }
    } finally {
      isListsLoading.value = false;
    }
  }

  @override
  void onInit() {
    super.onInit();
    _loadMasterLists();
    _loadSavedPreferences();
  }

  // ─── Save to API + local (same flow as old Ionic app) ───
  Future<void> updatePre() async {
    isLoading.value = true;
    try {
      final username = await SecureStorage.getUserName();

      final model = PreferencesModel(
        userId: username ?? '',
        updatedBy: username ?? '',
        language: _mapLanguageDisplayToCode(selectedLanguage.value),
        measurementSystem: selectedMeasurement.value,
        pressureUnit: selectedPressure.value,
        logoLocation: '',
        updatedDate: DateTime.now(),
        lastAccessedAccountId: 0,
        lastAccessedLocationId: 0,
        lastAccessedAccountName: '',
        lastAccessedLocationName: '',
      );

      /// 🔥 1. API CALL (backend storage)
      await service.updatePreferences(model);

      /// 🔥 2. LOCAL SAVE (Hive)
      HivePref.set('pref_language_display', selectedLanguage.value);
      HivePref.set('pref_language_code', model.language);
      HivePref.set('pref_measurement', selectedMeasurement.value);
      HivePref.set('pref_pressure', selectedPressure.value);

      Get.snackbar(
        'Success',
        'User Preference Updated Successfully.',
        snackPosition: SnackPosition.BOTTOM,
      );

      Get.offAllNamed(AppPages.HOME);

    } catch (e) {
      Get.snackbar('Error', e.toString());
    } finally {
      isLoading.value = false;
    }
  }
  void cancelPreferences() {
    Get.back();
  }
}