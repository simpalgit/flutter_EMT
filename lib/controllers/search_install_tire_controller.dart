import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:emtrack/routes/app_pages.dart';
import 'package:emtrack/utils/local_db.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../models/tyre_model.dart';
import '../services/tyre_service.dart';
import '../views/tyre_view.dart';

class SearchInstallTireController extends GetxController {
  final TyreService service = TyreService();

  final RxBool isLoading = false.obs;
  final RxBool isOffline = false.obs;

  final RxList<TyreModel> allTyres     = <TyreModel>[].obs;
  final RxList<TyreModel> visibleTyres = <TyreModel>[].obs;

  final RxString searchText = ''.obs;

  @override
  void onInit() {
    super.onInit();
    fetchInventoryTyres();
  }

  // ════════════════════════════════════════════════════════════════════════════
  // 📡 FETCH INVENTORY — Local pehle, phir network
  // ════════════════════════════════════════════════════════════════════════════

  Future<void> fetchInventoryTyres() async {
    isLoading.value = true;
    try {
      final parentAccountId = await SecureStorage.getParentAccountId();
      if (parentAccountId == null || parentAccountId.isEmpty) {
        Get.snackbar("Error", "Parent account not selected");
        return;
      }

      final parentId = int.tryParse(parentAccountId);

      // ── STEP 1: SQLite se inventory tyres lo instantly ───────────────────
      await _loadInventoryFromLocal(parentId);
      if (allTyres.isNotEmpty) {
        visibleTyres.assignAll(allTyres);
        isLoading.value = false; // UI instantly
      }

      // ── STEP 2: Internet check ────────────────────────────────────────────
      final conn = await Connectivity().checkConnectivity();
      if (conn == ConnectivityResult.none) {
        isOffline.value = true;
        print("📴 Offline — inventory from local: ${allTyres.length}");
        if (allTyres.isEmpty) {
          Get.snackbar(
            "Offline",
            "No internet. Showing cached inventory.",
            backgroundColor: Colors.orange,
            colorText: Colors.white,
            snackPosition: SnackPosition.BOTTOM,
          );
        }
        return;
      }

      isOffline.value = false;

      // ── STEP 3: API se fresh tyres lo ─────────────────────────────────────
      isLoading.value = true;
      final tyres = await service.getTyresByAccount(int.parse(parentAccountId));

      // ── STEP 4: Inventory filter ──────────────────────────────────────────
      final inventoryTyres = tyres
          .where((t) => (t.dispositionName ?? '').toLowerCase().trim() == 'inventory')
          .toList();

      print("✅ API inventory tyres: ${inventoryTyres.length}");

      // ── STEP 5: Save karo ─────────────────────────────────────────────────
      if (tyres.isNotEmpty) {
        final rawList = tyres.map((t) => _tyreToMap(t)).toList();
        await LocalDatabaseService.saveTires(rawList);
      }

      allTyres.assignAll(inventoryTyres);
      visibleTyres.assignAll(inventoryTyres);
    } catch (e) {
      print("❌ fetchInventoryTyres error: $e");
      // Error pe local se dikhao
      if (allTyres.isEmpty) {
        final parentAccountId = await SecureStorage.getParentAccountId();
        final parentId        = int.tryParse(parentAccountId ?? '');
        await _loadInventoryFromLocal(parentId);
        visibleTyres.assignAll(allTyres);
      }
    } finally {
      isLoading.value = false;
    }
  }

  // ── Local SQLite se inventory tyres ─────────────────────────────────────
  Future<void> _loadInventoryFromLocal(int? parentId) async {
    try {
      final rows = await LocalDatabaseService.getInventoryTires(
        parentAccountId: parentId,
      );

      if (rows.isNotEmpty) {
        final tyres = rows.map((r) => _mapToTyre(r)).toList();
        allTyres.assignAll(tyres);
        print("📦 Local inventory tyres: ${tyres.length}");
      }
    } catch (e) {
      print("⚠️ Local inventory load error: $e");
    }
  }

  // ════════════════════════════════════════════════════════════════════════════
  // 🔍 SEARCH — Local DB se bhi search hoga offline mein
  // ════════════════════════════════════════════════════════════════════════════

  void onSearch(String value) async {
    searchText.value = value;

    if (value.trim().isEmpty) {
      visibleTyres.assignAll(allTyres);
      return;
    }

    // Agar offline hai toh local DB se search karo
    if (isOffline.value) {
      await _searchFromLocal(value);
      return;
    }

    // Online — in-memory search
    final query = value.toLowerCase();
    visibleTyres.assignAll(
      allTyres.where((t) {
        return (t.tireSerialNo     ?? '').toLowerCase().contains(query) ||
            (t.sizeName         ?? '').toLowerCase().contains(query) ||
            (t.vehicleNumber    ?? '').toLowerCase().contains(query) ||
            (t.manufacturerName ?? '').toLowerCase().contains(query);
      }).toList(),
    );
  }

  Future<void> _searchFromLocal(String query) async {
    try {
      final parentAccountId = await SecureStorage.getParentAccountId();
      final parentId        = int.tryParse(parentAccountId ?? '');

      final rows = await LocalDatabaseService.searchInventoryTires(
        query:           query,
        parentAccountId: parentId,
      );

      visibleTyres.assignAll(rows.map((r) => _mapToTyre(r)).toList());
      print("🔎 Local search '${query}': ${visibleTyres.length} results");
    } catch (e) {
      print("⚠️ Local search error: $e");
    }
  }

  // ════════════════════════════════════════════════════════════════════════════
  // 📌 BOTTOM SHEET
  // ════════════════════════════════════════════════════════════════════════════

  void openBottomSheet(TyreModel tyre) {
    Get.bottomSheet(
      Container(
        padding: const EdgeInsets.all(20),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: const Center(child: Text('View')),
              onTap: () {
                Get.back();
                Get.to(() => TyreView(), arguments: tyre.tireId);
              },
            ),
            ListTile(
              title: const Center(child: Text('Edit')),
              onTap: () {
                Get.back();
                Get.toNamed(AppPages.EDIT_TIRE_SCREEN, arguments: tyre.tireId);
              },
            ),
            ListTile(
              title: const Center(child: Text('Clone')),
              onTap: () {
                Get.back();
                Get.toNamed(AppPages.CREATE_TYRE);
              },
            ),
          ],
        ),
      ),
    );
  }

  // ════════════════════════════════════════════════════════════════════════════
  // 🔧 HELPERS
  // ════════════════════════════════════════════════════════════════════════════

  Map<String, dynamic> _tyreToMap(TyreModel t) => {
    'tireId':            t.tireId,
    'tireSerialNo':      t.tireSerialNo,
    'sizeName':          t.sizeName,
    'typeName':          t.typeName,
    'manufacturerName':  t.manufacturerName,
    'dispositionId':     t.dispositionId,
    'dispositionName':   t.dispositionName,
    'vehicleNumber':     t.vehicleNumber,
    'wheelPosition':     t.wheelPosition,
    'currentTreadDepth': t.currentTreadDepth,
    'outsideTread':      t.outsideTread,
    'insideTread':       t.insideTread,
    'currentPressure':   t.currentPressure,
    'currentHours':      t.currentHours,
    'currentMiles':      t.currentMiles,
    'originalTread':     t.originalTread,
    'removeAt':          t.removeAt,
    'locationId':        t.locationId,
    'parentAccountId':   t.parentAccountId,
    'tireStatusName':    t.tireStatusName,
    'percentageWorn':    t.percentageWorn,
  };

  TyreModel _mapToTyre(Map<String, dynamic> r) => TyreModel(
    tireId:            r['tireId'] as int?,
    tireSerialNo:      r['tireSerialNo'] as String?,
    sizeName:          r['sizeName'] as String?,
    typeName:          r['typeName'] as String?,
    manufacturerName:  r['manufacturerName'] as String?,
    dispositionId:     r['dispositionId'] as int?,
    dispositionName:   r['dispositionName'] as String?,
    vehicleNumber:     r['vehicleNumber'] as String?,
    wheelPosition:     r['wheelPosition'] as String?,
    currentTreadDepth: (r['currentTreadDepth'] as num?)?.toDouble(),
    outsideTread:      (r['outsideTread'] as num?)?.toDouble(),
    insideTread:       (r['insideTread'] as num?)?.toDouble(),
    currentPressure:   (r['currentPressure'] as num?)?.toDouble(),
    currentHours:      (r['currentHours'] as num?)?.toDouble(),
    currentMiles:      (r['currentMiles'] as num?)?.toDouble(),
    originalTread:     (r['originalTread'] as num?)?.toDouble(),
    removeAt:          (r['removeAt'] as num?)?.toDouble(),
    locationId:        r['locationId'] as int?,
    parentAccountId:   r['parentAccountId'] as int?,
    tireStatusName:    r['tireStatusName'] as String?,
    percentageWorn:    (r['percentageWorn'] as num?)?.toDouble(),
  );
}