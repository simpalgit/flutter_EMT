import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:emtrack/services/auth_service.dart';
import 'package:emtrack/services/network_sync_servives.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:emtrack/routes/app_pages.dart';

/// ─────────────────────────────────────────────────────────────────────────────
/// AppLifecycleService
///
/// Kya karta hai:
///   1. App background → foreground aane par SILENTLY cookie refresh karta hai.
///      - Agar 30+ min baad aaya → re-login (cookie expire ho sakti hai)
///      - Agar network nahi tha → kuch nahi karta (logout nahi)
///      - Agar server ne reject kiya → tab logout
///
///   2. App resume hone par pending offline data sync trigger karta hai.
///
/// Usage (main.dart mein runApp se pehle):
///   Get.put(AppLifecycleService(), permanent: true);
/// ─────────────────────────────────────────────────────────────────────────────
class AppLifecycleService extends GetxService with WidgetsBindingObserver {

  /// Kitne minutes baad wapas aane par re-login trigger ho?
  static const int _refreshAfterMinutes = 30;

  DateTime? _backgroundedAt;
  bool _isRefreshing = false;

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    print('✅ AppLifecycleService: Started');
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
    final bg = _backgroundedAt;
    if (bg == null) return;

    final minutesAway = now.difference(bg).inMinutes;
    print('📱 App resumed — was away for $minutesAway minutes');
    _backgroundedAt = null;

    // ── Cookie refresh (sirf long absence pe) ────────────────────────────
    if (minutesAway >= _refreshAfterMinutes) {
      print('🔄 ${minutesAway}m away — triggering silent cookie refresh');
      _silentRefreshCookie();
    } else {
      print('ℹ️ ${minutesAway}m away — cookie still valid, skipping refresh');
    }

    // ── Offline sync (hamesha check karo resume pe) ───────────────────────
    _triggerSyncIfNeeded();
  }

  // ─── Silent cookie refresh ────────────────────────────────────────────────
  Future<void> _silentRefreshCookie() async {
    if (_isRefreshing) return;
    _isRefreshing = true;

    try {
      final username = await SecureStorage.getUserName();
      final password = await SecureStorage.getPassword();

      // Credentials nahi hain — login page pe bhejo
      if (username == null || username.isEmpty ||
          password == null || password.isEmpty) {
        print('⚠️ No credentials found — redirecting to login');
        _safeGoToLogin();
        return;
      }

      print('🔄 Silent cookie refresh for user: $username');

      final result = await AuthService.login(username, password)
          .timeout(const Duration(seconds: 15));

      if (result != null) {
        // ✅ Cookie refreshed silently
        await SecureStorage.saveToken(result.token ?? 'session_active');
        print('✅ Silent cookie refresh SUCCESS — user stays logged in');
      } else {
        // Server ne reject kiya — password change / account locked
        // Tab hi logout karo
        print('❌ Silent refresh FAILED (server rejected) — logging out');
        _safeGoToLogin();
      }
    } on Exception catch (e) {
      // Network error / timeout — LOGOUT NAHI KARNA
      // User offline tha. Agle API call pe ApiService ka retry handle karega.
      print('📡 Silent refresh skipped (no network) — keeping session: $e');
    } finally {
      _isRefreshing = false;
    }
  }

  // ─── Sync trigger on resume ───────────────────────────────────────────────
  void _triggerSyncIfNeeded() {
    Future.delayed(const Duration(seconds: 2), () async {
      try {
        final pending = ManualSyncService.pendingCount();
        if (pending > 0) {
          print('🔄 AppResume: $pending pending items — triggering sync');
          final result = await ManualSyncService.syncNow();
          if (result.successCount > 0) {
            try {
              Get.snackbar(
                result.isSuccess ? 'Sync Complete ✅' : 'Sync ⚠️',
                result.message,
                backgroundColor: result.isSuccess
                    ? const Color(0xFF4CAF50)
                    : const Color(0xFFFF9800),
                colorText: const Color(0xFFFFFFFF),
                snackPosition: SnackPosition.TOP,
                margin: const EdgeInsets.all(10),
                duration: const Duration(seconds: 3),
              );
            } catch (_) {}
          }
        } else {
          print('ℹ️ AppResume: No pending sync items');
        }
      } catch (e) {
        print('⚠️ AppResume sync error: $e');
      }
    });
  }

  // ─── Safe navigate to login ───────────────────────────────────────────────
  void _safeGoToLogin() {
    try {
      final current = Get.currentRoute;
      if (current == AppPages.LOGIN || current == AppPages.SPLASH) return;
    } catch (_) {}
    Get.offAllNamed(AppPages.LOGIN);
  }
}