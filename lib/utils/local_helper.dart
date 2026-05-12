import 'package:emtrack/utils/hive_prefe.dart';
import 'package:flutter/cupertino.dart';

import '../l10n/app_localizations.dart';

class LocaleHelper {
  // ─── Private ─────────────────────────────────────────────
  static String get _lang =>
      HivePref.get<String>('pref_language_display') ?? '';

  static bool get _isUK => _lang == 'English(uk/Australia)';

  // ─── Public API ──────────────────────────────────────────

  /// 'Tyre' for UK/Australia, 'Tire' for everything else
  /// 'Tyre/Tire' based on region AND language translation
  static String tyreName(BuildContext context) {
    final t = AppLocalizations.of(context);
    // Agar English hai toh regional check karo, warna localized word uthao
    if (_lang.toLowerCase().contains('english')) {
      return _isUK ? 'Tyre' : 'Tire';
    }
    return t?.tyresLabel ?? (_isUK ? 'Tyre' : 'Tire');
  }  /// true  → DD/MM/YYYY  (UK)
  /// false → MM/DD/YYYY  (US/Canada and others)
  static bool get isDayFirst => _isUK;

  /// Format a DateTime → locale display string
  static String formatDate(DateTime date) {
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    final y = date.year.toString();
    return _isUK ? '$d/$m/$y' : '$m/$d/$y';
  }

  /// Format an ISO API date string → locale display string
  /// Input:  "2024-03-15T00:00:00" or "2024-03-15"
  /// UK out: "15/03/2024"
  /// US out: "03/15/2024"
  static String formatApiDate(String? apiDate) {
    if (apiDate == null || apiDate.isEmpty) return '-';
    try {
      final raw      = apiDate.trim();
      final datePart = raw.contains('T') ? raw.split('T')[0] : raw.split(' ')[0];
      final parts    = datePart.split('-');
      if (parts.length < 3) return raw;
      final year  = parts[0];
      final month = parts[1];
      final day   = parts[2];
      return _isUK ? '$day/$month/$year' : '$month/$day/$year';
    } catch (_) {
      return '-';
    }
  }

  /// Parse a display date string → DateTime
  /// Handles both DD/MM/YYYY and MM/DD/YYYY automatically
  static DateTime? parseDisplayDate(String text) {
    try {
      final parts = text.trim().split('/');
      if (parts.length != 3) return null;
      if (_isUK) {
        // DD/MM/YYYY
        return DateTime(
          int.parse(parts[2]),
          int.parse(parts[1]),
          int.parse(parts[0]),
        );
      } else {
        // MM/DD/YYYY
        return DateTime(
          int.parse(parts[2]),
          int.parse(parts[0]),
          int.parse(parts[1]),
        );
      }
    } catch (_) {
      return null;
    }
  }



}


extension StringExtension on String {
  String capitalize() {
    if (this.isEmpty) return this;
    return "${this[0].toUpperCase()}${this.substring(1).toLowerCase()}";
  }
}



