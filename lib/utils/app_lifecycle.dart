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
import 'package:emtrack/utils/app_logger.dart';

class AppLifecycleService extends GetxService with WidgetsBindingObserver {


  static const int _refreshAfterMinutes = 15;

  DateTime? _backgroundedAt;
  bool _isRefreshing = false;

  int _refreshCount = 0;

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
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
    _backgroundedAt = null;

    // ── Offline sync (hamesha check karo resume pe) ──────────
    _triggerSyncIfNeeded();

    // ── Cookie refresh (sirf tab jab kaafi time baad aaya ho) ──
    if (minutesAway >= _refreshAfterMinutes) {
      _silentRefreshCookie();
    } else {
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
      return;
    }
    _isRefreshing = true;

    try {
      final username = await SecureStorage.getUserName();
      final password = await SecureStorage.getPassword();

      if (username == null || username.isEmpty ||
          password == null || password.isEmpty) {

        return;
      }


      final result = await AuthService.login(username, password)
          .timeout(const Duration(seconds: 20));

      if (result != null) {
        // ✅ Cookie refresh success — kuch nahi karna user ko
        await SecureStorage.saveToken(result.token ?? 'session_active');
      } else {
        // Server ne null return kiya = 401/403 = credentials invalid
        // Ye real logout case hai (password changed, account locked/deleted)
        _safeGoToLogin();
      }

    } on TimeoutException {
      // Timeout = network slow/offline — LOGOUT NAHI
    } catch (e) {
      // Any other error (network, socket) — LOGOUT NAHI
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
          final result = await ManualSyncService.syncNow();

        } else {
        }
      } catch (e) {
      }
    });
  }

  // ─── Safe navigate to login ────────────────────────────────
  void _safeGoToLogin() {
    try {
      final current = Get.currentRoute;
      if (current == AppPages.LOGIN || current == AppPages.SPLASH) return;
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