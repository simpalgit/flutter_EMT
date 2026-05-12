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

  // ─── Loading States ──────────────────────────────────────
  final RxBool isLoading = false.obs;
  final RxBool isListsLoading = false.obs;

  // ─── Dynamic lists from MasterDataService ───────────────
  RxList<String> measurementSystems = <String>[].obs;
  RxList<String> pressureUnits = <String>[].obs;
  RxList<String> languages = <String>[].obs;

  // ─── Selected reactive values ────────────────────────────
  RxString selectedLanguage = 'English (US/Canada)'.obs;
  RxString selectedMeasurement = 'Imperial'.obs;
  RxString selectedPressure = 'PSI'.obs;

  // ─── Locale-aware helpers ─────────────────────────────────
  String get tyreName =>
      selectedLanguage.value == 'English(uk/Australia)' ? 'Tyre' : 'Tire';

  bool get isDayFirst =>
      selectedLanguage.value == 'English(uk/Australia)';

  String formatDate(DateTime date) {
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    final y = date.year.toString();
    return isDayFirst ? '$d/$m/$y' : '$m/$d/$y';
  }

  String formatApiDate(String? apiDate) {
    if (apiDate == null || apiDate.isEmpty) return '-';
    try {
      final raw      = apiDate.trim();
      final datePart = raw.contains('T') ? raw.split('T')[0] : raw.split(' ')[0];
      final parts    = datePart.split('-');
      if (parts.length < 3) return raw;
      return isDayFirst
          ? '${parts[2]}/${parts[1]}/${parts[0]}'
          : '${parts[1]}/${parts[2]}/${parts[0]}';
    } catch (_) {
      return '-';
    }
  }

  // ─── Language display ↔ code mappers ─────────────────────
  String _mapDisplayToCode(String displayName) {
    const map = {
      'English (US/Canada)': 'en',
      'Español': 'es',
      'English(uk/Australia)': 'en-uk',
      'Deutsche': 'de',
      'Italiano': 'it',
      'français': 'fr',
      '中文': 'zh',
      'русский': 'ru',
      'português': 'pt',
      'polski': 'pl',
      'serbian': 'ser',
      'Arabic': 'ar',
    };
    return map[displayName] ?? 'en';
  }

  String _mapCodeToDisplay(String code) {
    const map = {
      'en': 'English (US/Canada)',
      'en-us': 'English (US/Canada)',
      'enus': 'English (US/Canada)',
      'es': 'Español',
      'en-uk': 'English(uk/Australia)',
      'de': 'Deutsche',
      'it': 'Italiano',
      'fr': 'français',
      'zh': '中文',
      'ru': 'русский',
      'pt': 'português',
      'pl': 'polski',
      'ser': 'serbian',
      'ar': 'Arabic',
    };
    return map[code.toLowerCase()] ?? 'English (US/Canada)';
  }

  // Display name → Flutter Locale
  // Hindi (hi) removed. serbian (ser) → en fallback. en-uk → en fallback.
  Locale _mapDisplayToLocale(String displayName) {
    const map = {
      'English (US/Canada)'    : Locale('en'),
      'English(uk/Australia)'  : Locale('en'),
      'Español'                : Locale('es'),
      'Deutsche'               : Locale('de'),
      'Italiano'               : Locale('it'),
      'français'               : Locale('fr'),
      '中文'                   : Locale('zh'),
      'русский'                : Locale('ru'),
      'português'              : Locale('pt'),
      'polski'                 : Locale('pl'),
      'serbian'                : Locale('en'),
      'Arabic'                 : Locale('ar'),
    };
    return map[displayName] ?? const Locale('en');
  }

  // ─── Helpers: km/miles label from measurement ────────────
  String get kmMilesLabel =>
      selectedMeasurement.value.toLowerCase() == 'metric' ? 'KM' : 'Miles';

  // ─── Update methods (UI interaction) ─────────────────────
  void updateLanguage(String value) {
    selectedLanguage.value = value;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Get.updateLocale(_mapDisplayToLocale(value));
    });
    HivePref.set('pref_language_display', value);
    HivePref.set('pref_language_code', _mapDisplayToCode(value));
  }

  void updateMeasurement(String value) {
    selectedMeasurement.value = value;
    HivePref.set('pref_measurement', value);
  }

  void updatePressure(String value) {
    selectedPressure.value = value;
    HivePref.set('pref_pressure', value);
  }

  // ─── Load from Hive (fast, instant) ──────────────────────
  void _applyFromHive() {
    final langDisplay = HivePref.get<String>('pref_language_display');
    final langCode = HivePref.get<String>('pref_language_code');
    final measurement = HivePref.get<String>('pref_measurement');
    final pressure = HivePref.get<String>('pref_pressure');

    if (langDisplay != null && langDisplay.isNotEmpty) {
      selectedLanguage.value = langDisplay;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Get.updateLocale(_mapDisplayToLocale(langDisplay));
      });
    } else if (langCode != null && langCode.isNotEmpty) {
      final display = _mapCodeToDisplay(langCode);
      selectedLanguage.value = display;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Get.updateLocale(_mapDisplayToLocale(display));
      });
    }

    if (measurement != null && measurement.isNotEmpty) {
      selectedMeasurement.value = measurement;
    }
    if (pressure != null && pressure.isNotEmpty) {
      selectedPressure.value = pressure;
    }

    print('✅ Hive preferences loaded: lang=${selectedLanguage.value}, '
        'measure=${selectedMeasurement.value}, pressure=${selectedPressure.value}');
  }

  // ─── Sync from API, then save to Hive ────────────────────
  Future<void> syncFromApi() async {
    try {
      final username = await SecureStorage.getUserName();
      if (username == null || username.isEmpty) return;

      final prefs = await service.fetchPreferences(username);
      if (prefs == null) {
        print('ℹ️ No preferences on server — keeping defaults');
        return;
      }

      final langDisplay = _mapCodeToDisplay(prefs.language);

      HivePref.set('pref_language_display', langDisplay);
      HivePref.set('pref_language_code', prefs.language);
      HivePref.set('pref_measurement', prefs.measurementSystem);
      HivePref.set('pref_pressure', prefs.pressureUnit);

      selectedLanguage.value = langDisplay;
      selectedMeasurement.value = prefs.measurementSystem;
      selectedPressure.value = prefs.pressureUnit;

      final locale = _mapDisplayToLocale(langDisplay);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Get.updateLocale(locale);
      });

      print('✅ Preferences synced from API: lang=${prefs.language}, '
          'measure=${prefs.measurementSystem}, pressure=${prefs.pressureUnit}');
    } catch (e) {
      print('⚠️ syncFromApi failed (using Hive cache): $e');
    }
  }

  // ─── Load dropdown lists ──────────────────────────────────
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
    } catch (e) {
      debugPrint('⚠️ _loadMasterLists error: $e');
      if (languages.isEmpty) {
        languages.assignAll([
          'English (US/Canada)', 'Español', 'English(uk/Australia)',
          'Deutsche', 'Italiano', 'français', '中文', 'русский',
          'português', 'polski', 'serbian', 'Arabic',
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
    _applyFromHive();
  }

  // ─── Save: API call + Hive update ────────────────────────
  Future<void> updatePre() async {
    isLoading.value = true;
    try {
      final username = await SecureStorage.getUserName();

      final model = PreferencesModel(
        userId: username ?? '',
        updatedBy: username ?? '',
        language: _mapDisplayToCode(selectedLanguage.value),
        measurementSystem: selectedMeasurement.value,
        pressureUnit: selectedPressure.value,
        logoLocation: '',
        updatedDate: DateTime.now(),
        lastAccessedAccountId: 0,
        lastAccessedLocationId: 0,
        lastAccessedAccountName: '',
        lastAccessedLocationName: '',
      );

      HivePref.set('pref_language_display', selectedLanguage.value);
      HivePref.set('pref_language_code', model.language);
      HivePref.set('pref_measurement', selectedMeasurement.value);
      HivePref.set('pref_pressure', selectedPressure.value);

      bool savedToServer = false;
      try {
        await service.updatePreferences(model);
        savedToServer = true;
      } catch (e) {
        print('⚠️ Preferences API failed (offline?) — saved locally: $e');
      }

      if (savedToServer) {
        Get.snackbar(
          'Success',
          'User Preference Updated Successfully.',
          snackPosition: SnackPosition.TOP,
          backgroundColor: const Color(0xFF4CAF50),
          colorText: const Color(0xFFFFFFFF),
          duration: const Duration(seconds: 2),
        );
      } else {
        Get.snackbar(
          'Saved Offline',
          'Preferences saved locally. Will sync when internet is available.',
          snackPosition: SnackPosition.TOP,
          backgroundColor: Colors.orange.shade700,
          colorText: Colors.white,
          duration: const Duration(seconds: 3),
        );
      }

      Get.offAllNamed(AppPages.HOME);
    } catch (e) {
      Get.snackbar(
        'Error',
        e.toString(),
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      isLoading.value = false;
    }
  }

  void cancelPreferences() => Get.back();
}