import 'package:emtrack/services/offline_hive_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:emtrack/utils/network_helper.dart';
import 'package:emtrack/services/tyre_service.dart';
import 'package:emtrack/utils/app_logger.dart';

class InspectionTireVehicleService {
  final TyreService _tyreService = TyreService();

  /// ✅ FIX: Real data — Hive cache se tyres load karo (offline bhi kaam kare)
  Future<List<String>> fetchTyres() async {
    try {
      final parentAccountId = await SecureStorage.getParentAccountId();
      if (parentAccountId == null || parentAccountId.isEmpty) return [];
      final int accId = int.parse(parentAccountId);

      final online = await NetworkHelper.hasInternet();

      if (online) {
        // Online: API se fetch karo
        try {
          final tyres = await _tyreService.getTyresByAccount(accId);
          return tyres
              .where((t) => t.tireSerialNo != null && t.tireSerialNo!.isNotEmpty)
              .map((t) => t.tireSerialNo!)
              .toList();
        } catch (_) {
          // API fail ho to Hive fallback
        }
      }

      // Offline ya API fail: Hive se load karo
      final cached = OfflineHiveService.getAllTyres(parentAccountId: accId);
      return cached
          .where((h) => h.serialNumber != null && h.serialNumber!.isNotEmpty)
          .map((h) => h.serialNumber!)
          .toSet()
          .toList();
    } catch (e) {
      AppLogger.d('InspectionTireVehicleService.fetchTyres error: $e');
      return [];
    }
  }

  /// ✅ FIX: Real data — Hive cache se vehicles load karo (offline bhi kaam kare)
  Future<List<String>> fetchVehicles() async {
    try {
      final parentAccountId = await SecureStorage.getParentAccountId();
      if (parentAccountId == null || parentAccountId.isEmpty) return [];
      final int accId = int.parse(parentAccountId);

      // Hive vehicles use karo (online/offline dono mein)
      final vehicles = OfflineHiveService.getVehicles(parentAccountId: accId);
      if (vehicles.isNotEmpty) {
        return vehicles
            .where((v) => v.vehicleNumber != null && v.vehicleNumber!.isNotEmpty)
            .map((v) => v.vehicleNumber!)
            .toSet()
            .toList();
      }
      return [];
    } catch (e) {
      AppLogger.d('InspectionTireVehicleService.fetchVehicles error: $e');
      return [];
    }
  }
}