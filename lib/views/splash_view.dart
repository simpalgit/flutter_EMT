// ============================================================
//  splash_view.dart  (UPDATED — Offline-First Instant Load)
//
//  FLOW:
//    App reopen → SecureStorage.loadAll() [~1ms, in-memory]
//      ↓
//    Cookie + Credentials exist?
//      YES → Hive data exist? → HOME instantly (cached data)
//             + Background silent re-login (cookie refresh)
//      NO  → LOGIN screen
//
//  KABHI LOGOUT NAHI HOGA jab tak:
//    - User khud logout kare
//    - Server credentials explicitly reject kare (password changed)
// ============================================================

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../routes/app_pages.dart';
import '../services/auth_service.dart';
import '../services/offline_hive_service.dart';
import '../utils/secure_storage.dart';
import 'package:emtrack/utils/app_logger.dart';

class SplashView extends StatefulWidget {
  const SplashView({super.key});

  @override
  State<SplashView> createState() => _SplashViewState();
}

class _SplashViewState extends State<SplashView>
    with SingleTickerProviderStateMixin {
  late AnimationController _anim;
  late Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
        vsync: this, duration: const Duration(seconds: 2));
    _fade = Tween<double>(begin: 0, end: 1).animate(_anim);
    _anim.forward();

    // Splash animation ke saath parallel mein navigate check shuru
    Future.delayed(const Duration(seconds: 2), _navigateWithHiveCheck);
  }

  /// ─────────────────────────────────────────────────────────
  /// MAIN NAVIGATION LOGIC
  ///
  /// Priority order:
  ///   1. Credentials check (SecureStorage — instant, in-memory)
  ///   2. Hive cache check (koi bhi data saved hai?)
  ///   3. Navigate HOME (instant) + background cookie refresh
  ///   4. Agar credentials nahi → LOGIN
  /// ─────────────────────────────────────────────────────────
  Future<void> _navigateWithHiveCheck() async {
    // Step 1: SecureStorage in-memory cache load karo (~1ms)
    await SecureStorage.loadAll();

    final cookie = await SecureStorage.getCookie();
    final user   = await SecureStorage.getUserName();
    final pass   = await SecureStorage.getPassword();

    final hasCredentials =
        cookie != null && cookie.isNotEmpty &&
            user   != null && user.isNotEmpty   &&
            pass   != null && pass.isNotEmpty;

    AppLogger.d('🚀 Splash: hasCredentials=$hasCredentials, user=$user');

    if (!hasCredentials) {
      // Credentials nahi hain → fresh login
      AppLogger.d('ℹ️ Splash: No credentials — going to LOGIN');
      Get.offAllNamed(AppPages.LOGIN);
      return;
    }

    // Step 2: Hive mein koi data hai?
    final hiveHasData = _checkHiveHasData();
    AppLogger.d('🚀 Splash: hiveHasData=$hiveHasData');

    if (hiveHasData) {
      // ✅ INSTANT: Cached data se seedha HOME
      AppLogger.d('⚡ Splash: Hive data found — going HOME instantly');
      Get.offAllNamed(AppPages.HOME);

      // Background mein silently cookie refresh + fresh data sync
      // User ko koi loading nahi dikhegi — HOME already open hai
      _silentBackgroundRefresh(user!, pass!);
    } else {
      // Hive empty hai (fresh install ya clear) — Download screen
      // Silent login pehle karo, phir download
      AppLogger.d('📥 Splash: No Hive data — going to DOWNLOAD screen');
      _navigateToDownloadWithLogin(user!, pass!);
    }
  }

  /// ─────────────────────────────────────────────────────────
  /// Hive mein koi useful data hai?
  /// (Vehicles ya Master data saved hai to enough hai)
  /// ─────────────────────────────────────────────────────────
  bool _checkHiveHasData() {
    try {
      final vehicles = OfflineHiveService.getVehicles();
      final master   = OfflineHiveService.getMasterData();
      return vehicles.isNotEmpty || master != null;
    } catch (e) {
      AppLogger.d('⚠️ Splash: Hive check error: $e');
      return false;
    }
  }

  /// ─────────────────────────────────────────────────────────
  /// SILENT BACKGROUND REFRESH
  ///
  /// User HOME screen dekh raha hai — background mein:
  ///   1. Cookie silently refresh karo
  ///   2. DownloadController via HOME handle karega fresh sync
  ///
  /// KABHI LOGOUT NAHI KARTA agar:
  ///   - Network nahi hai (offline)
  ///   - Server timeout
  ///   Sirf logout karta hai agar server 401/403 de
  ///   (matlab password change hua ya account locked)
  /// ─────────────────────────────────────────────────────────
  void _silentBackgroundRefresh(String username, String password) {
    Future.delayed(const Duration(seconds: 3), () async {
      try {
        AppLogger.d('🔄 Background: Silent cookie refresh for $username');
        final result = await AuthService.login(username, password)
            .timeout(const Duration(seconds: 20));

        if (result != null) {
          await SecureStorage.saveToken(result.token ?? 'session_active');
          AppLogger.d('✅ Background: Cookie refreshed silently — user stays logged in');
          // Note: HomeController apna data refresh khud manage karta hai
          // Ya DownloadController trigger karo agar fresh data chahiye:
          // Get.find<HomeController>().refreshDashboard(); // optional
        } else {
          // Server ne reject kiya — 401/403 case
          // Ye tab hoga jab password change hua ya account locked
          AppLogger.d('❌ Background: Server rejected credentials — logging out');
          _safeLogout();
        }
      } catch (e) {
        // Network error / timeout — LOGOUT NAHI
        // User offline tha — session valid rehta hai
        AppLogger.d('📡 Background: Refresh skipped (no network) — session kept: $e');
      }
    });
  }

  /// ─────────────────────────────────────────────────────────
  /// Download screen pe navigate karo (Hive empty case)
  /// Pehle silent login try karo
  /// ─────────────────────────────────────────────────────────
  Future<void> _navigateToDownloadWithLogin(
      String username, String password) async {
    try {
      // Try silent login (network available ho to)
      final result = await AuthService.login(username, password)
          .timeout(const Duration(seconds: 15));

      if (result != null) {
        await SecureStorage.saveToken(result.token ?? 'session_active');
        AppLogger.d('✅ Splash: Pre-login success — going to DOWNLOAD');
      } else {
        // Server reject — but phir bhi download try karo
        // (download controller apna error handle karega)
        AppLogger.d('⚠️ Splash: Login returned null — going to DOWNLOAD anyway');
      }
    } catch (e) {
      // Network nahi → download screen dikhao (wahan bhi retry option hoga)
      AppLogger.d('📡 Splash: No network for pre-login — going to DOWNLOAD: $e');
    }

    Get.offAllNamed(AppPages.DOWNLOAD);
  }

  /// Safe logout — sirf tab jab server explicitly reject kare
  void _safeLogout() {
    try {
      final current = Get.currentRoute;
      if (current == AppPages.LOGIN || current == AppPages.SPLASH) return;
      Get.offAllNamed(AppPages.LOGIN);
    } catch (_) {
      Get.offAllNamed(AppPages.LOGIN);
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: FadeTransition(
          opacity: _fade,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset('assets/images/logo.png', width: 180),
              const SizedBox(height: 15),
              Image.asset('assets/images/apk_logo.png', width: 150),
            ],
          ),
        ),
      ),
    );
  }
}