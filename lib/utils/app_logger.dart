import 'package:flutter/foundation.dart';

/// VAPT Fix #12: Remove debug statements from production code.
/// Use AppLogger instead of print() — logs only in debug builds.
class AppLogger {
  static void d(dynamic message) {
    if (kDebugMode) {
      // ignore: avoid_print
      print(message.toString());
    }
  }

  static void w(dynamic message) {
    if (kDebugMode) {
      // ignore: avoid_print
      print('⚠️ ${message.toString()}');
    }
  }

  static void e(dynamic message, [dynamic error]) {
    if (kDebugMode) {
      // ignore: avoid_print
      print('❌ ${message.toString()}${error != null ? ': $error' : ''}');
    }
    // In production: integrate crash reporting (e.g., Firebase Crashlytics)
  }
}
