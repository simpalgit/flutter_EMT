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

/// ─── AppRefreshService ───────────────────────────────────────────────────────
/// Web portal pe koi bhi change kare — bina logout ke app mein reflect ho.
///
/// Kab refresh hota hai:
///   1. App background se foreground aaye (WidgetsBindingObserver → resumed)
///   2. Periodic timer — har [_kPeriodicMinutes] minutes mein
///   3. Manual call: AppRefreshService.triggerNow()
///
/// Kya refresh hota hai:
///   • Location settings (noOfTreadDepthReadings, defaultRemovalTreadDepth)
///   • User preferences (language, measurement system, pressure unit)
///   • Master data (manufacturers, sizes, types, wear/casing conditions etc.)
///   • Vehicle list (Hive cache update)
///   • Registered controllers ko instantly notify karo
/// ─────────────────────────────────────────────────────────────────────────────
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
    AppLogger.d('✅ AppRefreshService: initialized');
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
    AppLogger.d('🛑 AppRefreshService: disposed');
  }

  // ─── Lifecycle Observer ──────────────────────────────────────────────────────
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      AppLogger.d('📱 AppRefreshService: App resumed → triggering refresh');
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
    AppLogger.d('⏱️ AppRefreshService: periodic timer started (${_kPeriodicMinutes}min)');
  }

  // ─── Manual trigger ──────────────────────────────────────────────────────────
  /// Kahi se bhi call karo: AppRefreshService.triggerNow()
  static Future<void> triggerNow({String reason = 'manual'}) async {
    await _instance._doRefresh(reason: reason);
  }

  // ─── Core refresh logic ──────────────────────────────────────────────────────
  Future<void> _doRefresh({required String reason}) async {
    if (_isRefreshing) {
      AppLogger.d('⏭️ AppRefreshService: skip ($reason) — already refreshing');
      return;
    }
    final now = DateTime.now();
    if (_lastRefreshAt != null &&
        now.difference(_lastRefreshAt!).inSeconds < _kDebounceSeconds) {
      AppLogger.d('⏭️ AppRefreshService: skip ($reason) — debounce');
      return;
    }

    // Online check
    final connectivity = await Connectivity().checkConnectivity();
    final isOnline = connectivity.any((r) => r != ConnectivityResult.none);
    if (!isOnline) {
      AppLogger.d('📵 AppRefreshService: skip ($reason) — offline');
      return;
    }

    // Cookie check — sirf logged-in users ke liye
    final cookie = await SecureStorage.getCookie();
    if (cookie == null || cookie.isEmpty) {
      AppLogger.d('🔑 AppRefreshService: skip ($reason) — no cookie (not logged in)');
      return;
    }

    _isRefreshing = true;
    _lastRefreshAt = now;
    AppLogger.d('🔄 AppRefreshService: START ($reason)');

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

      AppLogger.d('✅ AppRefreshService: DONE ($reason)');
    } catch (e) {
      AppLogger.d('⚠️ AppRefreshService: error ($reason): $e');
    } finally {
      _isRefreshing = false;
    }
  }

  // ─── 1. Location Settings ────────────────────────────────────────────────────
  /// noOfTreadDepthReadings aur defaultRemovalTreadDepth web portal se fresh fetch karo
  /// Web portal → Manage Location → Edit → yahan change kare → bina logout instantly reflect ho
  Future<void> _refreshLocationSettings() async {
    try {
      final locationIdStr = await SecureStorage.getLocationId();
      final locationId = int.tryParse(locationIdStr ?? '');
      if (locationId == null || locationId <= 0) return;

      final svc = ChangeAccountService();
      final newCount = await svc.fetchAndSaveNoOfTreadDepthReadings(locationId);

      AppLogger.d('✅ LocationSettings refreshed: noOfTreadDepthReadings=$newCount');

      // Registered controllers mein turant update karo
      _updateTreadDepthInControllers(newCount);
    } catch (e) {
      AppLogger.d('⚠️ _refreshLocationSettings error: $e');
    }
  }

  /// noOfTreadDepthReadings — sabhi registered controllers mein instantly update karo
  void _updateTreadDepthInControllers(int newCount) {
    // TyreViewController (tyre detail screen)
    try {
      if (Get.isRegistered<TyreViewController>()) {
        Get.find<TyreViewController>().noOfTreadDepthReadings.value = newCount;
        AppLogger.d('✅ TyreViewController.noOfTreadDepthReadings = $newCount');
      }
    } catch (_) {}

    // InspectTyreController (inspect screen open hai toh instantly update)
    try {
      if (Get.isRegistered<InspectTyreController>()) {
        Get.find<InspectTyreController>().noOfTreadDepthReadings.value = newCount;
        AppLogger.d('✅ InspectTyreController.noOfTreadDepthReadings = $newCount');
      }
    } catch (_) {}

    // InstallTyreController (install screen open hai toh instantly update)
    try {
      if (Get.isRegistered<InstallTyreController>()) {
        Get.find<InstallTyreController>().noOfTreadDepthReadings.value = newCount;
        AppLogger.d('✅ InstallTyreController.noOfTreadDepthReadings = $newCount');
      }
    } catch (_) {}
  }

  // ─── 2. User Preferences (Language / Measurement / Pressure) ─────────────────
  /// Web portal pe user apni preferences change kare → bina logout instantly reflect ho
  /// In-app preferences screen se change kare tab bhi same flow
  Future<void> _refreshUserPreferences() async {
    try {
      final username = await SecureStorage.getUserName();
      if (username == null || username.isEmpty) return;

      final svc = PreferencesService();
      final prefs = await svc.fetchPreferences(username);
      if (prefs == null) {
        AppLogger.d('ℹ️ _refreshUserPreferences: no server record — keeping local');
        return;
      }

      // HivePref mein save karo (InspectTyre/Install controllers yahan se padhte hain)
      HivePref.set('pref_language_display', _mapCodeToDisplay(prefs.language));
      HivePref.set('pref_language_code', prefs.language);
      HivePref.set('pref_measurement', prefs.measurementSystem);
      HivePref.set('pref_pressure', prefs.pressureUnit);

      AppLogger.d('✅ UserPreferences refreshed: lang=${prefs.language}, '
          'measure=${prefs.measurementSystem}, pressure=${prefs.pressureUnit}');

      // PreferencesController registered hai toh instantly update karo
      _updatePreferencesInControllers(prefs.language, prefs.measurementSystem, prefs.pressureUnit);
    } catch (e) {
      AppLogger.d('⚠️ _refreshUserPreferences error: $e');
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
        AppLogger.d('✅ PreferencesController updated: lang=$langDisplay, '
            'measure=$measurement, pressure=$pressure');
      }
    } catch (_) {}

    // InspectTyreController — pressure unit aur measurement unit update karo
    try {
      if (Get.isRegistered<InspectTyreController>()) {
        final c = Get.find<InspectTyreController>();
        c.pressureUnit.value = pressure.toUpperCase();
        c.measurementUnit.value = measurement.toLowerCase() == 'metric' ? 'mm' : '/32nds';
        c.kmMilesLabel.value = measurement.toLowerCase() == 'metric' ? 'KM' : 'Miles';
        AppLogger.d('✅ InspectTyreController preferences updated');
      }
    } catch (_) {}

    // InstallTyreController — pressure unit aur measurement unit update karo
    try {
      if (Get.isRegistered<InstallTyreController>()) {
        final c = Get.find<InstallTyreController>();
        c.pressureUnit.value = pressure.toUpperCase();
        c.measurementUnit.value = measurement.toLowerCase() == 'metric' ? 'mm' : '/32nds';
        c.kmMilesLabel.value = measurement.toLowerCase() == 'metric' ? 'KM' : 'Miles';
        AppLogger.d('✅ InstallTyreController preferences updated');
      }
    } catch (_) {}
  }

  // ─── 3. Master Data ──────────────────────────────────────────────────────────
  /// Manufacturers, sizes, types, wear/casing conditions etc. web portal se fresh fetch
  Future<void> _refreshMasterData() async {
    try {
      await MasterDataService().fetchMasterData(forceRefresh: true);
      AppLogger.d('✅ MasterData refreshed');
    } catch (e) {
      AppLogger.d('⚠️ _refreshMasterData error: $e');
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

      AppLogger.d('✅ Vehicles refreshed: ${vehicles.length}');
    } catch (e) {
      AppLogger.d('⚠️ _refreshVehicles error: $e');
    }
  }

  // ─── 5. Notify Registered Controllers ────────────────────────────────────────
  void _notifyControllers() {
    // AllVehicleController — vehicle list reload karo
    try {
      if (Get.isRegistered<AllVehicleController>()) {
        Get.find<AllVehicleController>().loadVehicles();
        AppLogger.d('✅ AllVehicleController.loadVehicles() called');
      }
    } catch (e) {
      AppLogger.d('⚠️ AllVehicleController notify error: $e');
    }

    // AllTyreController — tyre list reload karo
    try {
      if (Get.isRegistered<AllTyreController>()) {
        Get.find<AllTyreController>().fetchData();
        AppLogger.d('✅ AllTyreController.fetchData() called');
      }
    } catch (e) {
      AppLogger.d('⚠️ AllTyreController notify error: $e');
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