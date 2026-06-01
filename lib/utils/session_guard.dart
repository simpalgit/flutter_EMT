// ============================================================
//  session_guard.dart  (NEW FILE)
//
//  Centralized session check utility.
//  Har API call se pehle ya jab bhi session validate karna ho.
//
//  Usage:
//    final isValid = await SessionGuard.validateSession();
//    if (!isValid) return; // already redirected to login
//
//  KABHI AUTO-LOGOUT NAHI ye cases mein:
//    ❌ Network nahi
//    ❌ API timeout
//    ❌ App kill / background
//    ❌ Offline work
//
//  AUTO-LOGOUT sirf ye case mein:
//    ✅ Server 401/403 (password changed, account locked/deleted)
// ============================================================

import 'dart:async';

import 'package:emtrack/services/auth_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:emtrack/routes/app_pages.dart';
import 'package:get/get.dart';
import 'package:emtrack/utils/app_logger.dart';

class SessionGuard {

  static bool _isValidating = false;
  static DateTime? _lastValidated;

  /// ─────────────────────────────────────────────────────────
  /// Session valid hai? (Silently check karo)
  ///
  /// Returns:
  ///   true  → session valid, proceed
  ///   false → session invalid (server rejected), user logged out
  ///
  /// Network nahi → true return karta hai (offline work allowed)
  /// ─────────────────────────────────────────────────────────
  static Future<bool> validateSession({
    bool forceRefresh = false,
  }) async {
    if (_isValidating) return true; // Already validating

    // Last 5 min mein already validate kiya → skip (throttle)
    if (!forceRefresh && _lastValidated != null) {
      final elapsed = DateTime.now().difference(_lastValidated!).inMinutes;
      if (elapsed < 5) {
        AppLogger.d('⚡ SessionGuard: Throttled — last validated ${elapsed}m ago');
        return true;
      }
    }

    _isValidating = true;
    try {
      final username = await SecureStorage.getUserName();
      final password = await SecureStorage.getPassword();
      final cookie   = await SecureStorage.getCookie();

      // Credentials hi nahi → login pe bhejo
      if (username == null || username.isEmpty ||
          password == null || password.isEmpty) {
        AppLogger.d('⚠️ SessionGuard: No credentials found');
        _goToLogin();
        return false;
      }

      // Cookie nahi → try refresh
      if (cookie == null || cookie.isEmpty) {
        AppLogger.d('🔄 SessionGuard: No cookie — attempting refresh');
        return await _refreshAndValidate(username, password);
      }

      // Cookie hai → assume valid (server call avoid karo jab tak zaruri nahi)
      _lastValidated = DateTime.now();
      AppLogger.d('✅ SessionGuard: Cookie present — session assumed valid');
      return true;

    } catch (e) {
      // Any error → assume valid (offline safety)
      AppLogger.d('📡 SessionGuard: Error checking session (kept): $e');
      return true;
    } finally {
      _isValidating = false;
    }
  }

  /// ─────────────────────────────────────────────────────────
  /// Cookie refresh attempt
  ///
  /// Network nahi → true (offline work allow karo)
  /// Server reject → false + logout
  /// Success → true
  /// ─────────────────────────────────────────────────────────
  static Future<bool> _refreshAndValidate(
      String username, String password) async {
    try {
      final result = await AuthService.login(username, password)
          .timeout(const Duration(seconds: 15));

      if (result != null) {
        await SecureStorage.saveToken(result.token ?? 'session_active');
        _lastValidated = DateTime.now();
        AppLogger.d('✅ SessionGuard: Cookie refreshed successfully');
        return true;
      } else {
        // 401/403 — real logout case
        AppLogger.d('❌ SessionGuard: Server rejected — logging out');
        _goToLogin();
        return false;
      }
    } on TimeoutException {
      AppLogger.d('⏰ SessionGuard: Timeout — keeping session (offline)');
      return true; // Offline → session valid mano
    } catch (e) {
      AppLogger.d('📡 SessionGuard: Network error — keeping session: $e');
      return true; // Network nahi → session valid mano
    }
  }

  /// ─────────────────────────────────────────────────────────
  /// Session expire hua? (SecureStorage check — no network call)
  /// Fast sync check — no network involved
  /// ─────────────────────────────────────────────────────────
  static Future<bool> hasValidLocalSession() async {
    final cookie = await SecureStorage.getCookie();
    final user   = await SecureStorage.getUserName();
    final pass   = await SecureStorage.getPassword();

    return cookie != null && cookie.isNotEmpty &&
        user   != null && user.isNotEmpty   &&
        pass   != null && pass.isNotEmpty;
  }

  /// ─────────────────────────────────────────────────────────
  /// Manual logout (user ne khud click kiya)
  /// ─────────────────────────────────────────────────────────
  static Future<void> manualLogout() async {
    AppLogger.d('🚪 SessionGuard: Manual logout by user');
    _lastValidated = null;

    await SecureStorage.clearToken();
    await SecureStorage.clearCookie();
    await SecureStorage.clearUserName();
    // Note: Password bhi clear karo manual logout pe
    // (Agar chahte ho password yaad rakhe to ye line comment karo)
    await SecureStorage.clearPassword();
    await SecureStorage.saveUserProfileRole('');
    await SecureStorage.saveUserProfileName('');
    await SecureStorage.saveParentAccount(id: '', name: '');
    await SecureStorage.saveLocation(id: '', name: '');

    _goToLogin();
  }

  /// ─────────────────────────────────────────────────────────
  /// Validate timer reset karo (login ke baad call karo)
  /// ─────────────────────────────────────────────────────────
  static void resetValidationTimer() {
    _lastValidated = DateTime.now();
  }

  // ─── Safe navigate to login ──────────────────────────────
  static void _goToLogin() {
    try {
      final current = Get.currentRoute;
      if (current == AppPages.LOGIN || current == AppPages.SPLASH) return;
    } catch (_) {}
    Get.offAllNamed(AppPages.LOGIN);
  }
}

// ─────────────────────────────────────────────────────────────
//  USAGE EXAMPLES:
//
//  1. App start pe (main.dart ya splash):
//     await SecureStorage.loadAll();
//     final valid = await SessionGuard.hasValidLocalSession();
//
//  2. Sensitive API call se pehle:
//     final ok = await SessionGuard.validateSession();
//     if (!ok) return;
//     // ... API call karo
//
//  3. Logout button:
//     await SessionGuard.manualLogout();
//
//  4. Login success ke baad:
//     SessionGuard.resetValidationTimer();
//
//  5. Force refresh (e.g., settings screen):
//     await SessionGuard.validateSession(forceRefresh: true);
// ─────────────────────────────────────────────────────────────