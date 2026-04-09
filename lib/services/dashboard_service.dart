import 'package:emtrack/services/api_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import '../models/statical_model.dart';

class DashboardService {
  /// Fetch dashboard statistics for website and mobile
  static Future<DashboardModel?> fetchDashboardStats() async {
    try {
      final parentAccountId = await SecureStorage.getParentAccountId();
      final getLocationId = await SecureStorage.getLocationId();

      if (parentAccountId == null || parentAccountId.isEmpty) {
        throw Exception("Parent Account ID not found");
      }

      final resp = await ApiService.postApi(
        endpoint: "/api/Report/GetReportDashboardData",
        body: {
          "accountIds": parentAccountId,
          "locationIds": getLocationId ?? "",
        },
      );

      if (resp['model'] != null) {
        return DashboardModel.fromJson(resp["model"]);
      }

      return null;
    } catch (e) {
      print('DashboardService.fetchDashboardStats error: $e');
      return null;
    }
  }

  /// Get summary data for quick display
  static Future<Map<String, int>> getSummaryCounts() async {
    final dashboard = await fetchDashboardStats();
    
    if (dashboard == null) {
      return {
        'totalTires': 0,
        'totalVehicles': 0,
        'tiresInService': 0,
        'tiresInInventory': 0,
        'scrapTires': 0,
      };
    }

    return {
      'totalTires': dashboard.totalTiresCount ?? 0,
      'totalVehicles': dashboard.vehicleCount ?? 0,
      'tiresInService': dashboard.tiresInServiceCount ?? 0,
      'tiresInInventory': dashboard.tiresInInventoryCount ?? 0,
      'scrapTires': dashboard.scrapTireCount ?? 0,
      'lowInflation': dashboard.tiresBelowInflationCount ?? 0,
      'lowTreadDepth': dashboard.tiresWithLowTreadDepthCount ?? 0,
      'rimCount': dashboard.rimCount ?? 0,
    };
  }

  /// Get formatted data for website display
  static Future<Map<String, dynamic>> getWebsiteData() async {
    final dashboard = await fetchDashboardStats();
    
    if (dashboard == null) {
      return {
        'status': 'error',
        'message': 'Unable to fetch dashboard data',
        'data': {},
      };
    }

    return {
      'status': 'success',
      'message': 'Dashboard data fetched successfully',
      'data': {
        'totalTires': dashboard.totalTiresCount ?? 0,
        'totalVehicles': dashboard.vehicleCount ?? 0,
        'tiresInService': dashboard.tiresInServiceCount ?? 0,
        'tiresInInventory': dashboard.tiresInInventoryCount ?? 0,
        'scrapTires': dashboard.scrapTireCount ?? 0,
        'removedTires': dashboard.removedTireCount ?? 0,
        'tiresBelowInflation': dashboard.tiresBelowInflationCount ?? 0,
        'tiresWithLowTreadDepth': dashboard.tiresWithLowTreadDepthCount ?? 0,
        'tireCondition': dashboard.tireConditionCount ?? 0,
        'rimCount': dashboard.rimCount ?? 0,
        'lastUpdated': DateTime.now().toIso8601String(),
      },
    };
  }

  /// Get mobile-friendly data
  static Future<Map<String, dynamic>> getMobileData() async {
    final summary = await getSummaryCounts();
    
    return {
      'status': 'success',
      'summary': summary,
      'lastUpdated': DateTime.now().toIso8601String(),
      'refreshAvailable': true,
    };
  }
}
