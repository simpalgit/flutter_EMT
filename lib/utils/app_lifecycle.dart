// ============================================================
//  app_lifecycle.dart  (UPDATED — Never Auto-Logout)
//
//  RULES:
//    ✅ Network nahi → KABHI logout nahi
//    ✅ App kill/background → KABHI logout nahi
//    ✅ Sirf logout jab: server 401/403 (password changed/locked)
//    ✅ 15min+ baad resume → silent cookie refresh (background)
//    ✅ Resume pe pending offline sync trigger
//    ✅ Fresh data background mein sync (HomeController notify)
// ============================================================

import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:emtrack/services/auth_service.dart';
import 'package:emtrack/services/network_sync_servives.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:emtrack/routes/app_pages.dart';

class AppLifecycleService extends GetxService with WidgetsBindingObserver {

  /// Kitne minutes baad background se aane par refresh karo?
  /// 15 min = cookie usually ~30min expire hoti hai, safe margin
  static const int _refreshAfterMinutes = 15;

  DateTime? _backgroundedAt;
  bool _isRefreshing = false;

  // Background mein kitni baar refresh ho chuka hai (debug ke liye)
  int _refreshCount = 0;

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    print('✅ AppLifecycleService: Started — Never-Logout mode ON');
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.inactive:
        _backgroundedAt = DateTime.now();
        print('📱 App backgrounded at: $_backgroundedAt');
        break;

      case AppLifecycleState.resumed:
        _onAppResumed();
        break;

      default:
        break;
    }
  }

  void _onAppResumed() {
    final now = DateTime.now();
    final bg  = _backgroundedAt;
    if (bg == null) return;

    final minutesAway = now.difference(bg).inMinutes;
    print('📱 App resumed — was away for $minutesAway minutes');
    _backgroundedAt = null;

    // ── Offline sync (hamesha check karo resume pe) ──────────
    _triggerSyncIfNeeded();

    // ── Cookie refresh (sirf tab jab kaafi time baad aaya ho) ──
    if (minutesAway >= _refreshAfterMinutes) {
      print('🔄 ${minutesAway}m away — triggering silent cookie refresh');
      _silentRefreshCookie();
    } else {
      print('ℹ️ ${minutesAway}m away — cookie still valid, no refresh needed');
    }
  }

  // ─── Silent cookie refresh ─────────────────────────────────
  //
  //  IMPORTANT RULES:
  //    - Network nahi → catch karo, DO NOTHING (no logout)
  //    - Server 401/403 → logout (credentials invalid)
  //    - Timeout → DO NOTHING (no logout)
  //    - Success → token save, session continue
  // ──────────────────────────────────────────────────────────
  Future<void> _silentRefreshCookie() async {
    if (_isRefreshing) {
      print('⏳ Refresh already in progress — skipping');
      return;
    }
    _isRefreshing = true;

    try {
      final username = await SecureStorage.getUserName();
      final password = await SecureStorage.getPassword();

      if (username == null || username.isEmpty ||
          password == null || password.isEmpty) {
        // Credentials hi nahi hain — login screen pe jaana chahiye tha
        // Lekin sirf tab redirect karo jab user HOME mein ho
        print('⚠️ No credentials found — cannot refresh');
        // Note: Login screen pe nahi bhejna — credentials missing edge case
        // User already logged in tha to ye state possible nahi honi chahiye
        return;
      }

      print('🔄 Silent refresh #${++_refreshCount} for: $username');

      final result = await AuthService.login(username, password)
          .timeout(const Duration(seconds: 20));

      if (result != null) {
        // ✅ Cookie refresh success — kuch nahi karna user ko
        await SecureStorage.saveToken(result.token ?? 'session_active');
        print('✅ Silent refresh #$_refreshCount SUCCESS — user stays logged in');
      } else {
        // Server ne null return kiya = 401/403 = credentials invalid
        // Ye real logout case hai (password changed, account locked/deleted)
        print('❌ Silent refresh FAILED — server rejected credentials');
        print('   → Logging out (password changed or account locked)');
        _safeGoToLogin();
      }

    } on TimeoutException {
      // Timeout = network slow/offline — LOGOUT NAHI
      print('⏰ Silent refresh timeout — keeping session (offline/slow network)');
    } catch (e) {
      // Any other error (network, socket) — LOGOUT NAHI
      print('📡 Silent refresh error — keeping session: ${e.runtimeType}');
    } finally {
      _isRefreshing = false;
    }
  }

  // ─── Offline sync on resume ────────────────────────────────
  void _triggerSyncIfNeeded() {
    // Thoda delay do — screen render hone do pehle
    Future.delayed(const Duration(seconds: 2), () async {
      try {
        final pending = ManualSyncService.pendingCount();
        if (pending > 0) {
          print('🔄 AppResume: $pending pending items — syncing silently');
          final result = await ManualSyncService.syncNow();
          // // Silent sync — user ko toast nahi dikhana (old app style)
          // print('✅ AppResume sync: ${result.successCount} synced, '
          //     '${result.failedCount} failed');
        } else {
          print('ℹ️ AppResume: Nothing to sync');
        }
      } catch (e) {
        print('⚠️ AppResume sync error: $e');
        // Sync fail → sirf log karo, logout mat karo
      }
    });
  }

  // ─── Safe navigate to login ────────────────────────────────
  void _safeGoToLogin() {
    try {
      final current = Get.currentRoute;
      if (current == AppPages.LOGIN || current == AppPages.SPLASH) return;
      print('🚪 Navigating to LOGIN (credentials rejected by server)');
    } catch (_) {}
    Get.offAllNamed(AppPages.LOGIN);
  }

  // ─── Public: Manual refresh trigger ───────────────────────
  /// HomeController ya jab bhi manually cookie refresh karna ho
  Future<void> forceRefresh() async {
    _isRefreshing = false; // Reset flag
    await _silentRefreshCookie();
  }
}