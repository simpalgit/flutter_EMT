import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:emtrack/controllers/all_vehicles_controller.dart';
import 'package:emtrack/controllers/install_tyre_controller.dart';
import 'package:emtrack/controllers/password_reset_controller.dart';
import 'package:emtrack/controllers/preferences_controller.dart';
import 'package:emtrack/controllers/remove_tyre_controller.dart';
import 'package:emtrack/controllers/selected_account_controller.dart';
import 'package:emtrack/controllers/all_tyre_controller.dart';
import 'package:emtrack/controllers/update_hours_controller.dart';
import 'package:emtrack/controllers/vehicles_tires_inscetion/tire_inspection_controller.dart';
import 'package:emtrack/create_tyre/create_tyre_controller.dart';
import 'package:emtrack/edit_tyre/edit_tyre_controller.dart';
import 'package:emtrack/controllers/vehicles_tires_inscetion/vehicle_inspection_controller.dart';
import 'package:emtrack/inspection/vehicle_inspe_controller.dart';
import 'package:emtrack/services/api_service.dart';
import 'package:emtrack/utils/local_db.dart';
import 'package:get/get.dart';

class AppBindings extends Bindings {
  @override
  void dependencies() {
    // ── Existing controllers — touch nahi kiya ─────────────────────────────
    Get.lazyPut(() => VehicleInspectionController());
    Get.lazyPut(() => CreateTyreController());
    Get.lazyPut(() => PreferencesController());
    Get.lazyPut(() => AllTyreController());
    Get.lazyPut(() => AllVehicleController());
    Get.lazyPut(() => SelectedAccountController());
    Get.lazyPut(() => UpdateHoursController());
    Get.lazyPut(() => EditTyreController());
    Get.lazyPut(() => TireInspectionController());
    Get.lazyPut(() => RemoveTyreController());
    Get.lazyPut(() => VehicleInspeController());
    Get.lazyPut(() => InstallTyreController());
    Get.lazyPut(() => ResetPasswordController());

    // ✅ Auto-sync listener — internet aate hi pending queue sync hogi
    _startConnectivityListener();
  }

  // ══════════════════════════════════════════════════════════════════════════
  // 🌐 CONNECTIVITY LISTENER
  // ══════════════════════════════════════════════════════════════════════════

  void _startConnectivityListener() {
    Connectivity().onConnectivityChanged.listen((result) {
      final isOnline = result != ConnectivityResult.none;

      if (isOnline) {
        print("🌐 Internet aaya — pending queue sync shuru...");
        _syncAllPending();
      } else {
        print("📴 Internet gaya — offline mode on");
      }
    });
  }

  // ══════════════════════════════════════════════════════════════════════════
  // 🔄 SYNC ALL PENDING
  // ══════════════════════════════════════════════════════════════════════════

  Future<void> _syncAllPending() async {
    try {
      final totalPending =
      await LocalDatabaseService.getTotalPendingCount();

      if (totalPending == 0) {
        print("✅ No pending operations — nothing to sync");
        return;
      }

      print("📤 Total pending: $totalPending — syncing...");

      // Dono queues sync karo
      await _syncPendingInstalls();
      await _syncPendingOperations();

      print("✅ All pending operations synced");
    } catch (e) {
      print("🔥 _syncAllPending error: $e");
    }
  }

  // ── 1. Pending Installs sync ───────────────────────────────────────────────
  // (tere existing pending_installs table ke liye)
  Future<void> _syncPendingInstalls() async {
    try {
      final pendingInstalls =
      await LocalDatabaseService.getPendingInstalls();

      if (pendingInstalls.isEmpty) return;

      print("📦 Pending installs to sync: ${pendingInstalls.length}");

      int synced = 0;
      int failed = 0;

      for (final install in pendingInstalls) {
        try {
          final payloadStr = install['payload'] as String;
          final payload    = _parseJson(payloadStr);

          if (payload.isEmpty) {
            failed++;
            continue;
          }

          final response = await ApiService.postApi(
            endpoint: '/api/Tire/InstallTire',
            body: payload,
          );

          if (response != null && response['didError'] != true) {
            await LocalDatabaseService.markInstallSynced(
                install['id'] as int);
            synced++;
            print("✅ Install synced: id=${install['id']}");
          } else {
            failed++;
            print(
                "❌ Install sync failed: id=${install['id']} — ${response?['errorMessage']}");
          }
        } catch (e) {
          failed++;
          print("❌ Install error id=${install['id']}: $e");
          // ek fail hua toh baki continue karo
        }
      }

      print(
          "📊 Installs — synced: $synced, failed: $failed");
    } catch (e) {
      print("🔥 _syncPendingInstalls error: $e");
    }
  }

  // ── 2. Pending Operations sync ─────────────────────────────────────────────
  // (generic queue — remove tire, inspection, etc)
  Future<void> _syncPendingOperations() async {
    try {
      final pending =
      await LocalDatabaseService.getPendingOperations();

      if (pending.isEmpty) return;

      print("📦 Pending operations to sync: ${pending.length}");

      int synced = 0;
      int failed = 0;

      for (final op in pending) {
        try {
          final payload  = _parseJson(op['payload'] as String);
          final endpoint = op['endpoint'] as String;
          final opType   = op['opType'] as String;

          if (payload.isEmpty || endpoint.isEmpty) {
            failed++;
            continue;
          }

          final response = await ApiService.postApi(
            endpoint: endpoint,
            body: payload,
          );

          if (response != null && response['didError'] != true) {
            await LocalDatabaseService.markOperationSynced(
                op['id'] as int);
            synced++;
            print("✅ Operation synced: $opType id=${op['id']}");
          } else {
            await LocalDatabaseService.incrementRetryCount(
                op['id'] as int);
            failed++;
            print(
                "❌ Operation failed: $opType — ${response?['errorMessage']}");
          }
        } catch (e) {
          failed++;
          await LocalDatabaseService.incrementRetryCount(
              op['id'] as int);
          print("❌ Operation error id=${op['id']}: $e");
        }
      }

      print(
          "📊 Operations — synced: $synced, failed: $failed");
    } catch (e) {
      print("🔥 _syncPendingOperations error: $e");
    }
  }

  // ── Helper: safe JSON parse ────────────────────────────────────────────────
  Map<String, dynamic> _parseJson(String raw) {
    try {
      if (raw.trim().startsWith('{')) {
        return jsonDecode(raw) as Map<String, dynamic>;
      }
      return {};
    } catch (e) {
      print("⚠️ JSON parse error: $e");
      return {};
    }
  }
}