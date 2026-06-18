import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:emtrack/utils/app_logger.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:emtrack/utils/hive_prefe.dart';
import 'package:emtrack/services/master_data_service.dart';
import 'package:emtrack/services/change_account_service.dart';
import 'package:emtrack/services/offline_hive_service.dart';
import 'package:emtrack/services/all_vehicles_services.dart';
import 'package:emtrack/services/preferences_service.dart';
import 'package:emtrack/controllers/all_vehicles_controller.dart';
import 'package:emtrack/controllers/all_tyre_controller.dart';
import 'package:emtrack/controllers/preferences_controller.dart';
import 'package:emtrack/controllers/tyre_view_controller.dart';
import 'package:emtrack/controllers/inspect_tyre_controller.dart';
import 'package:emtrack/controllers/install_tyre_controller.dart';

class AppRefreshService with WidgetsBindingObserver {
  AppRefreshService._();
  static final AppRefreshService _instance = AppRefreshService._();
  static AppRefreshService get instance => _instance;

  // Periodic refresh interval — 5 minutes
  static const _kPeriodicMinutes = 5;

  // Minimum gap between two refreshes (debounce) — 60 seconds
  static const _kDebounceSeconds = 60;

  Timer? _periodicTimer;
  DateTime? _lastRefreshAt;
  bool _isRefreshing = false;
  bool _initialized = false;

  // ─── init ────────────────────────────────────────────────────────────────────
  /// Call once after login (HomeController.onInit mein already call ho raha hai)
  static void init() {
    if (_instance._initialized) return;
    _instance._initialized = true;
    WidgetsBinding.instance.addObserver(_instance);
    _instance._startPeriodicTimer();
  }

  /// Call on logout to clean up
  static void dispose() {
    _instance._periodicTimer?.cancel();
    _instance._periodicTimer = null;
    if (_instance._initialized) {
      WidgetsBinding.instance.removeObserver(_instance);
    }
    _instance._initialized = false;
    _instance._lastRefreshAt = null;
  }

  // ─── Lifecycle Observer ──────────────────────────────────────────────────────
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      triggerNow(reason: 'app_resume');
    }
  }

  // ─── Periodic Timer ──────────────────────────────────────────────────────────
  void _startPeriodicTimer() {
    _periodicTimer?.cancel();
    _periodicTimer = Timer.periodic(
      Duration(minutes: _kPeriodicMinutes),
          (_) => triggerNow(reason: 'periodic_timer'),
    );
  }

  // ─── Manual trigger ──────────────────────────────────────────────────────────
  /// Kahi se bhi call karo: AppRefreshService.triggerNow()
  static Future<void> triggerNow({String reason = 'manual'}) async {
    await _instance._doRefresh(reason: reason);
  }

  // ─── Core refresh logic ──────────────────────────────────────────────────────
  Future<void> _doRefresh({required String reason}) async {
    if (_isRefreshing) {
      return;
    }
    final now = DateTime.now();
    if (_lastRefreshAt != null &&
        now.difference(_lastRefreshAt!).inSeconds < _kDebounceSeconds) {
      return;
    }

    // Online check
    final connectivity = await Connectivity().checkConnectivity();
    final isOnline = connectivity.any((r) => r != ConnectivityResult.none);
    if (!isOnline) {
      return;
    }

    // Cookie check — sirf logged-in users ke liye
    final cookie = await SecureStorage.getCookie();
    if (cookie == null || cookie.isEmpty) {
      return;
    }

    _isRefreshing = true;
    _lastRefreshAt = now;

    try {
      // Sab parallel mein refresh karo — fast
      await Future.wait([
        _refreshLocationSettings(),
        _refreshUserPreferences(),
        _refreshMasterData(),
        _refreshVehicles(),
      ]);

      // Registered controllers ko instantly update karo
      _notifyControllers();

    } catch (e) {
    } finally {
      _isRefreshing = false;
    }
  }


  Future<void> _refreshLocationSettings() async {
    try {
      final locationIdStr = await SecureStorage.getLocationId();
      final locationId = int.tryParse(locationIdStr ?? '');
      if (locationId == null || locationId <= 0) return;

      final svc = ChangeAccountService();
      final newCount = await svc.fetchAndSaveNoOfTreadDepthReadings(locationId);


      // Registered controllers mein turant update karo
      _updateTreadDepthInControllers(newCount);
    } catch (e) {
    }
  }

  /// noOfTreadDepthReadings — sabhi registered controllers mein instantly update karo
  void _updateTreadDepthInControllers(int newCount) {
    // TyreViewController (tyre detail screen)
    try {
      if (Get.isRegistered<TyreViewController>()) {
        Get.find<TyreViewController>().noOfTreadDepthReadings.value = newCount;
      }
    } catch (_) {}

    // InspectTyreController (inspect screen open hai toh instantly update)
    try {
      if (Get.isRegistered<InspectTyreController>()) {
        Get.find<InspectTyreController>().noOfTreadDepthReadings.value = newCount;
      }
    } catch (_) {}

    // InstallTyreController (install screen open hai toh instantly update)
    try {
      if (Get.isRegistered<InstallTyreController>()) {
        Get.find<InstallTyreController>().noOfTreadDepthReadings.value = newCount;
      }
    } catch (_) {}
  }


  Future<void> _refreshUserPreferences() async {
    try {
      final username = await SecureStorage.getUserName();
      if (username == null || username.isEmpty) return;

      final svc = PreferencesService();
      final prefs = await svc.fetchPreferences(username);
      if (prefs == null) {
        return;
      }

      // HivePref mein save karo (InspectTyre/Install controllers yahan se padhte hain)
      HivePref.set('pref_language_display', _mapCodeToDisplay(prefs.language));
      HivePref.set('pref_language_code', prefs.language);
      HivePref.set('pref_measurement', prefs.measurementSystem);
      HivePref.set('pref_pressure', prefs.pressureUnit);



      // PreferencesController registered hai toh instantly update karo
      _updatePreferencesInControllers(prefs.language, prefs.measurementSystem, prefs.pressureUnit);
    } catch (e) {
    }
  }

  void _updatePreferencesInControllers(
      String langCode, String measurement, String pressure) {
    // PreferencesController — reactive values update karo
    try {
      if (Get.isRegistered<PreferencesController>()) {
        final pc = Get.find<PreferencesController>();
        final langDisplay = _mapCodeToDisplay(langCode);
        pc.selectedLanguage.value = langDisplay;
        pc.selectedMeasurement.value = measurement;
        pc.selectedPressure.value = pressure;

        // Locale bhi update karo
        final locale = _mapDisplayToLocale(langDisplay);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          Get.updateLocale(locale);
        });

      }
    } catch (_) {}

    // InspectTyreController — pressure unit aur measurement unit update karo
    try {
      if (Get.isRegistered<InspectTyreController>()) {
        final c = Get.find<InspectTyreController>();
        c.pressureUnit.value = pressure.toUpperCase();
        c.measurementUnit.value = measurement.toLowerCase() == 'metric' ? 'mm' : '/32nds';
        c.kmMilesLabel.value = measurement.toLowerCase() == 'metric' ? 'KM' : 'Miles';
      }
    } catch (_) {}

    // InstallTyreController — pressure unit aur measurement unit update karo
    try {
      if (Get.isRegistered<InstallTyreController>()) {
        final c = Get.find<InstallTyreController>();
        c.pressureUnit.value = pressure.toUpperCase();
        c.measurementUnit.value = measurement.toLowerCase() == 'metric' ? 'mm' : '/32nds';
        c.kmMilesLabel.value = measurement.toLowerCase() == 'metric' ? 'KM' : 'Miles';
      }
    } catch (_) {}
  }

  // ─── 3. Master Data ──────────────────────────────────────────────────────────
  /// Manufacturers, sizes, types, wear/casing conditions etc. web portal se fresh fetch
  Future<void> _refreshMasterData() async {
    try {
    } catch (e) {
    }
  }

  // ─── 4. Vehicles ─────────────────────────────────────────────────────────────
  /// Vehicle list Hive mein update karo — naye vehicles, updated data reflect ho
  Future<void> _refreshVehicles() async {
    try {
      final parentIdStr = await SecureStorage.getParentAccountId();
      final parentId = int.tryParse(parentIdStr ?? '');
      if (parentId == null || parentId <= 0) return;

      final vehicles = await AllVehicleService().getVehiclesByAccount(
        parentAccountId: parentId,
      );

      await OfflineHiveService.saveVehicles(
        vehicles.map((v) => v.toJson()..['parentAccountId'] = parentId).toList(),
      );

    } catch (e) {
    }
  }

  // ─── 5. Notify Registered Controllers ────────────────────────────────────────
  void _notifyControllers() {
    // AllVehicleController — vehicle list reload karo
    try {
      if (Get.isRegistered<AllVehicleController>()) {
        Get.find<AllVehicleController>().loadVehicles();
      }
    } catch (e) {
    }

    // AllTyreController — tyre list reload karo
    try {
      if (Get.isRegistered<AllTyreController>()) {
        Get.find<AllTyreController>().fetchData();
      }
    } catch (e) {
    }

    // HomeController — counts refresh karo (circular dependency avoid ke liye dynamic)
    try {
      final homeCtrl = Get.find(tag: 'HomeController');
      (homeCtrl as dynamic).refreshCountsFromHive();
    } catch (_) {
      // HomeController registered nahi — ignore
    }
  }

  // ─── Language code → display name mapper ─────────────────────────────────────
  String _mapCodeToDisplay(String code) {
    const map = {
      'en':  'English (US/Canada)',
      'es':  'Español',
      'en-uk': 'English(uk/Australia)',
      'de':  'Deutsche',
      'it':  'Italiano',
      'fr':  'français',
      'zh':  '中文',
      'ru':  'русский',
      'pt':  'português',
      'pl':  'polski',
      'ser': 'serbian',
      'ar':  'Arabic',
    };
    return map[code] ?? 'English (US/Canada)';
  }

  // ─── Language display → Locale mapper ────────────────────────────────────────
  Locale _mapDisplayToLocale(String displayName) {
    const map = {
      'English (US/Canada)':   Locale('en', 'US'),
      'Español':               Locale('es'),
      'English(uk/Australia)': Locale('en', 'GB'),
      'Deutsche':              Locale('de'),
      'Italiano':              Locale('it'),
      'français':              Locale('fr'),
      '中文':                  Locale('zh'),
      'русский':               Locale('ru'),
      'português':             Locale('pt'),
      'polski':                Locale('pl'),
      'serbian':               Locale('sr'),
      'Arabic':                Locale('ar'),
    };
    return map[displayName] ?? const Locale('en', 'US');
  }
}