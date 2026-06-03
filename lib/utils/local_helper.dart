import 'package:emtrack/utils/hive_prefe.dart';
import 'package:flutter/cupertino.dart';

import '../l10n/app_localizations.dart';

class LocaleHelper {
  static String get _lang =>
      HivePref.get<String>('pref_language_display') ?? '';

  static bool get _isUK => _lang == 'English(uk/Australia)';

  static String tyreName(BuildContext context) {
    final t = AppLocalizations.of(context);
    if (_lang.toLowerCase().contains('english')) {
      return _isUK ? 'Tyre' : 'Tire';
    }
    return t?.tyresLabel ?? (_isUK ? 'Tyre' : 'Tire');
  }
  static bool get isDayFirst => _isUK;

  static String formatDate(DateTime date) {
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    final y = date.year.toString();
    return _isUK ? '$d/$m/$y' : '$m/$d/$y';
  }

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



