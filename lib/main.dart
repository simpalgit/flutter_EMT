import 'package:emtrack/bindings/app_binding.dart';
import 'package:emtrack/l10n/app_localizations.dart';
import 'package:emtrack/services/api_constants.dart';
import 'package:emtrack/services/global_logout_handler.dart';
import 'package:emtrack/services/network_sync_servives.dart';
import 'package:emtrack/services/offline_hive_service.dart';
import 'package:emtrack/utils/app_lifecycle.dart';
import 'package:emtrack/utils/hive_prefe.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:emtrack/utils/sync_service.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'routes/app_pages.dart';
import 'package:hive_flutter/hive_flutter.dart';

Locale _localeFromCode(String? code) {
  if (code == null || code.isEmpty) return const Locale('en');

  const supported = {
    'en',
    'es',
    'de',
    'fr',
    'it',
    'pt',
    'ru',
    'zh',
    'ar',
    'pl',
  };

  final normalized = code
      .toLowerCase()
      .replaceAll('en-us', 'en')
      .replaceAll('en-uk', 'en')
      .split('-')
      .first;

  return supported.contains(normalized)
      ? Locale(normalized)
      : const Locale('en');
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ── Hive initialize ──────────────────────────────────────
  await Hive.initFlutter();

  // 1. Preferences box
  await Hive.openBox('preferencesBox');

  // 2. Inspection sync box
  await SyncHiveService.init();

  // 3. Offline data boxes
  await OfflineHiveService.init();

  // ── Secure Storage ────────────────────────────────────────
  await SecureStorage.loadAll();

  // ── Network Sync ──────────────────────────────────────────
  ManualSyncService.setup(
    baseUrl: ApiConstants.baseUrl,
    getCookie: SecureStorage.getCookie,
    enableAutoSync: true,
  );

  // ── Global logout handler ─────────────────────────────────
  Get.put(GlobalLogoutHandler(), permanent: true);

  // ── App Lifecycle Service ─────────────────────────────────
  Get.put(AppLifecycleService(), permanent: true);

  final savedCode = HivePref.get<String>('pref_language_code');
  final initialLocale = _localeFromCode(savedCode);

  runApp(YokohamaApp(initialLocale: initialLocale));
}

class YokohamaApp extends StatelessWidget {
  final Locale initialLocale;

  const YokohamaApp({
    super.key,
    required this.initialLocale,
  });

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: 'EMTrack Mobile',
      debugShowCheckedModeBanner: false,

      // ✅ GLOBAL FIX
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(1.0),
          ),
          child: SafeArea(
            child: child ?? const SizedBox(),
          ),
        );
      },

      theme: ThemeData(
        scaffoldBackgroundColor: Colors.white,

        textSelectionTheme: const TextSelectionThemeData(
          cursorColor: Colors.red,
          selectionHandleColor: Colors.red,
          selectionColor: Colors.red,
        ),
      ),

      locale: initialLocale,
      fallbackLocale: const Locale('en'),

      localizationsDelegates:
      AppLocalizations.localizationsDelegates,

      supportedLocales:
      AppLocalizations.supportedLocales,

      initialRoute: AppPages.SPLASH,

      initialBinding: AppBindings(),

      getPages: AppPages.pages,
    );
  }
}