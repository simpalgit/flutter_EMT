import 'dart:convert';
import 'package:emtrack/services/api_constants.dart';
import 'package:emtrack/services/global_logout_handler.dart';
import 'package:emtrack/services/offline_hive_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import '../models/change_account_model.dart';
import 'package:emtrack/utils/app_logger.dart';

class ChangeAccountService {

  // ─── Accounts: API first, Hive fallback ───────────────────
  Future<List<ParentAccountModel>> fetchParentAccounts() async {
    try {
      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) {
        return _accountsFromHive(); // Offline fallback
      }

      final res = await http.get(
        Uri.parse('${ApiConstants.baseUrl}/api/ParentAccount/GetAccountList/0?timeStamp=0'),
        headers: {"Accept": "application/json", "Cookie": cookie},
      ).timeout(const Duration(seconds: 12));

      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        final List list = decoded['model'] ?? [];
        final accounts = list.map((e) => ParentAccountModel.fromJson(e)).toList();

        // Fresh data aaya — Hive mein save karo future offline use ke liye
        if (accounts.isNotEmpty) {
          await OfflineHiveService.saveAccounts(
            accounts.map((a) => {
              'parentAccountId': a.parentAccountId,
              'accountName': a.accountName,
            }).toList(),
          );
          AppLogger.d('💾 Accounts saved to Hive: ${accounts.length}');
        }
        return accounts;
      }

      if (res.statusCode == 401 || res.statusCode == 403) {
        if (Get.isRegistered<GlobalLogoutHandler>()) {
          Get.find<GlobalLogoutHandler>().forceLogout();
        }
        return [];
      }

      // Other error — Hive se lo
      return _accountsFromHive();

    } catch (e) {
      // Network error / timeout — Hive fallback
      AppLogger.d("📡 fetchParentAccounts offline — using Hive cache: $e");
      return _accountsFromHive();
    }
  }

  // ─── Locations: API first, Hive fallback ──────────────────
  Future<List<LocationModel>> fetchLocations(int parentAccountId) async {
    try {
      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) {
        return _locationsFromHive(parentAccountId);
      }

      final res = await http.get(
        Uri.parse('${ApiConstants.baseUrl}/api/Location/GetLocationList/$parentAccountId'),
        headers: {"Accept": "application/json", "Cookie": cookie},
      ).timeout(const Duration(seconds: 12));

      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        final List list = decoded['model'] ?? [];
        final locations = list.map((e) => LocationModel.fromJson(e)).toList();

        // Fresh locations — Hive mein merge karo (clear nahi karo)
        if (locations.isNotEmpty) {
          await _mergeLocationsToHive(parentAccountId, locations);
          AppLogger.d('💾 Locations saved to Hive for account $parentAccountId: ${locations.length}');
        }
        return locations;
      }

      if (res.statusCode == 401 || res.statusCode == 403) {
        if (Get.isRegistered<GlobalLogoutHandler>()) {
          Get.find<GlobalLogoutHandler>().forceLogout();
        }
        return [];
      }

      return _locationsFromHive(parentAccountId);

    } catch (e) {
      AppLogger.d("📡 fetchLocations offline — using Hive cache: $e");
      return _locationsFromHive(parentAccountId);
    }
  }

  // ─── Hive helpers ──────────────────────────────────────────

  List<ParentAccountModel> _accountsFromHive() {
    final cached = OfflineHiveService.getAccounts();
    if (cached.isEmpty) {
      AppLogger.d('⚠️ No accounts in Hive cache');
      return [];
    }
    AppLogger.d('📦 Accounts from Hive: ${cached.length}');
    return cached.map((a) => ParentAccountModel(
      parentAccountId: a.parentAccountId,
      accountName: a.accountName,
      createdBy: '',
    )).toList();
  }

  List<LocationModel> _locationsFromHive(int parentAccountId) {
    final cached = OfflineHiveService.getLocations(parentAccountId: parentAccountId);
    if (cached.isEmpty) {
      AppLogger.d('⚠️ No locations in Hive for account $parentAccountId');
      return [];
    }
    AppLogger.d('📦 Locations from Hive for $parentAccountId: ${cached.length}');
    return cached.map((l) => LocationModel(
      locationId: l.locationId,
      locationName: l.locationName,
      // parentAccountId is not in LocationModel — stored in Hive only
    )).toList();
  }

  /// Existing Hive locations mein merge karo (clear nahi karo doosre accounts ke liye)
  Future<void> _mergeLocationsToHive(
      int parentAccountId, List<LocationModel> fresh) async {
    // Doosre accounts ke locations preserve karo
    final existing = OfflineHiveService.getLocations()
        .where((l) => l.parentAccountId != parentAccountId)
        .map((l) => {
      'locationId': l.locationId,
      'locationName': l.locationName,
      'parentAccountId': l.parentAccountId,
    })
        .toList();

    final newEntries = fresh.map((l) => {
      'locationId': l.locationId,
      'locationName': l.locationName,
      'parentAccountId': parentAccountId, // pass from param, not model
    }).toList();

    await OfflineHiveService.saveLocations([...existing, ...newEntries]);
  }

  // ─── noOfTreadDepthReadings (location setting) ─────────────
  /// Location ka noOfTreadDepthReadings fetch karo aur SecureStorage mein save karo
  /// Isi se decide hota hai ki Step3 mein konse thread fields dikhao:
  ///   1 = sirf Middle
  ///   2 = Outside + Inside
  ///   3 = Outside + Middle + Inside (default)
  Future<int> fetchAndSaveNoOfTreadDepthReadings(int locationId) async {
    try {
      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) {
        AppLogger.d('⚠️ No cookie — treadDepth default 3 use karega');
        return SecureStorage.getNoOfTreadDepthReadings();
      }

      final res = await http.get(
        Uri.parse('${ApiConstants.baseUrl}/api/Location/GetLocationById/$locationId'),
        headers: {"Accept": "application/json", "Cookie": cookie},
      ).timeout(const Duration(seconds: 10));

      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        final model = decoded['model'];
        if (model != null) {
          // Currency bhi save karo agar aaya
          if (model['currency'] != null) {
            await SecureStorage.saveCurrency(model['currency'].toString());
          }
          // noOfTreadDepthReadings fetch karo
          final int count =
              (model['noOfTreadDepthReadings'] as num?)?.toInt() ?? 3;
          await SecureStorage.saveNoOfTreadDepthReadings(count);
          AppLogger.d('✅ noOfTreadDepthReadings saved: $count (locationId: $locationId)');

          // defaultRemovalTreadDepth bhi save karo (web portal → Manage Location → removeAt default)
          final double defaultRemoveAt =
              (model['defaultRemovalTreadDepth'] as num?)?.toDouble() ?? 0.0;
          await SecureStorage.saveDefaultRemovalTreadDepth(defaultRemoveAt);
          AppLogger.d('✅ defaultRemovalTreadDepth saved: $defaultRemoveAt');

          return count;
        }
      }
    } catch (e) {
      AppLogger.d('❌ fetchAndSaveNoOfTreadDepthReadings error: $e');
    }
    // Fallback: jo pehle se saved hai wahi use karo
    return SecureStorage.getNoOfTreadDepthReadings();
  }

  // ─── Currency ──────────────────────────────────────────────
  Future<String?> fetchLocationCurrency(int locationId) async {
    try {
      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) return null;

      final res = await http.get(
        Uri.parse('${ApiConstants.baseUrl}/api/Location/GetLocationById/$locationId'),
        headers: {"Accept": "application/json", "Cookie": cookie},
      ).timeout(const Duration(seconds: 10));

      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        final model = decoded['model'];
        if (model != null && model['currency'] != null) {
          return model['currency'].toString();
        }
      }
      return null;
    } catch (e) {
      AppLogger.d("❌ fetchLocationCurrency error => $e");
      return null;
    }
  }

  // ─── Account/Location change notify server ─────────────────
  Future<bool> postAccountLocationChange({
    required String parentAccountId,
    required String locationId,
    required String userId,
  }) async {
    try {
      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) return false;

      final payload = {
        'userId': userId,
        'LastAccessedAccountId': int.tryParse(parentAccountId) ?? 0,
        'LastAccessedLocationId': int.tryParse(locationId) ?? 0,
        'updatedBy': userId,
        'updatedDate': DateTime.now().millisecondsSinceEpoch.toString(),
      };

      AppLogger.d('📤 postAccountLocationChange payload: $payload');

      final res = await http.put(
        Uri.parse('${ApiConstants.baseUrl}${ApiConstants.updateLastAccessed}'),
        headers: {
          "Content-Type": "application/json",
          "Accept": "application/json",
          "Cookie": cookie,
        },
        body: jsonEncode(payload),
      ).timeout(const Duration(seconds: 15));

      AppLogger.d('📡 postAccountLocationChange status: ${res.statusCode}');
      return res.statusCode == 200;
    } catch (e) {
      AppLogger.d("❌ postAccountLocationChange error => $e");
      return false;
    }
  }
}