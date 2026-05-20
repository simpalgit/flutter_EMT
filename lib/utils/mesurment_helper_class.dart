import 'hive_prefe.dart';

class MeasurementHelper {
  MeasurementHelper._(); // instantiate mat karo

  static String get distanceLabel {
    final measurement =
        HivePref.get<String>('pref_measurement') ?? 'Imperial';
    return measurement.toLowerCase() == 'metric' ? 'KM' : 'Miles';
  }

  static bool get isMetric {
    final measurement =
        HivePref.get<String>('pref_measurement') ?? 'Imperial';
    return measurement.toLowerCase() == 'metric';
  }

  static bool get isImperial => !isMetric;

  /// ✅ FIX: Pressure unit label — preference se read karo (PSI / KPA / BAR)
  static String get pressureLabel {
    final pressure = HivePref.get<String>('pref_pressure') ?? 'PSI';
    return pressure.toUpperCase();
  }
}