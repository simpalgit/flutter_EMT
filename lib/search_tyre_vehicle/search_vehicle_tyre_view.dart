import 'package:emtrack/create_tyre/create_tyre_screen.dart';
import 'package:emtrack/inspection/vehicle_inspe_controller.dart';
import 'package:emtrack/inspection/vehicle_inspe_model.dart';
import 'package:emtrack/inspection/vehicle_inspe_view.dart';
import 'package:emtrack/routes/app_pages.dart';
import 'package:emtrack/search_tyre_vehicle/search_vehicle_tyre_controller.dart';
import 'package:emtrack/search_tyre_vehicle/tire_item_model.dart';
import 'package:emtrack/search_tyre_vehicle/vehicle_item_model.dart';
import 'package:emtrack/views/create_vehicle_view.dart';
import 'package:emtrack/views/inspect_tyre_view.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class SearchVehicleTyreView extends StatelessWidget {
  const SearchVehicleTyreView({super.key});

  @override
  Widget build(BuildContext context) {
    final SearchVehicleTyreController controller = Get.put(
      SearchVehicleTyreController(),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Search Vehicle / Tire')),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ─── MAIN SEARCH BAR ───────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.all(12),
              child: GestureDetector(
                onTap: () => _openSearchDialog(context, controller),
                child: AbsorbPointer(
                  child: TextField(
                    decoration: InputDecoration(
                      hintText: 'Search Vehicle / Tire',
                      prefixIcon: const Icon(Icons.search),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ),
            ),

            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                'Recent Search',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),

            // ─── RECENT LIST ───────────────────────────────────────────────
            Obx(
              () => Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ─── RECENT VEHICLES ───
                    const Text(
                      'Vehicles',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    controller.recentVehicles.isEmpty
                        ? const Text(
                            'No recent vehicle found',
                            style: TextStyle(color: Colors.grey),
                          )
                        : Column(
                            children: controller.recentVehicles
                                .map<Widget>(
                                  (VehicleItem e) => _recentTile(
                                    title:
                                        e.vehicleNumber ??
                                        e.vehicleId.toString(),
                                    onTap: () {
                                      if (Get.isRegistered<
                                        VehicleInspeController
                                      >()) {
                                        Get.delete<VehicleInspeController>(
                                          force: true,
                                        );
                                      }
                                      Get.to(
                                        () => VehicleInspeView(),
                                        arguments: e.vehicleId,
                                      );
                                    },
                                    onRemove: () async {
                                      final confirm =
                                          await _confirmRemoveDialog(context);
                                      if (confirm == true) {
                                        controller.removeRecentVehicle(e);
                                      }
                                    },
                                  ),
                                )
                                .toList(),
                          ),

                    const SizedBox(height: 16),

                    // ─── RECENT TYRES ───
                    const Text(
                      'Tires',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    controller.recentTyres.isEmpty
                        ? const Text(
                            'No recent tire found',
                            style: TextStyle(color: Colors.grey),
                          )
                        : Column(
                            children: controller.recentTyres
                                .map<Widget>(
                                  (TireItem e) => _recentTile(
                                    title:
                                        e.tireSerialNo ?? e.tireId.toString(),
                                    onTap: () {
                                      final installedTire = InstalledTire(
                                        tireId: e.tireId,
                                        tireSerialNo: e.tireSerialNo,
                                        wheelPosition: e.wheelPosition,
                                        currentHours: e.currentHours,
                                        currentMiles: e.currentMiles,
                                        currentTreadDepth: e.currentTreadDepth,
                                        percentageWorn: e.percentageWorn,
                                        vehicleId:
                                            e.vehicleId, // ✅ 0 → e.vehicleId
                                        inspectionDate:
                                            e.inspectionDate, // ✅ ADD
                                        outsideTread: e.outsideTread, // ✅ ADD
                                        insideTread: e.insideTread, // ✅ ADD
                                        currentPressure:
                                            e.currentPressure, // ✅ ADD
                                        originalTread: e.originalTread, // ✅ ADD
                                        removeAt: e.removeAt, // ✅ ADD
                                      );
                                      Get.to(
                                        () => InspectTyreView(),
                                        arguments: installedTire,
                                      );
                                    },
                                    onRemove: () =>
                                        controller.removeRecentTyre(e),
                                  ),
                                )
                                .toList(),
                          ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── SEARCH DIALOG ────────────────────────────────────────────────────────
  void _openSearchDialog(BuildContext context, SearchVehicleTyreController c) {
    c.clearSearch();
    c.switchTab(0);

    showDialog(
      context: context,
      builder: (_) => Scaffold(
        appBar: AppBar(
          title: const Text('Search Vehicle / Tire'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Get.back(),
          ),
        ),
        body: Obx(() {
          final hasResults = c.visibleList.isNotEmpty;
          final isSearching = c.searchText.value.isNotEmpty;
          final isVehicleTab = c.selectedTab.value == 0;

          return Column(
            children: [
              // ─── SEARCH INPUT ───
              Padding(
                padding: const EdgeInsets.all(12),
                child: TextField(
                  autofocus: true,
                  onChanged: c.onSearch,
                  decoration: const InputDecoration(
                    hintText: 'Type to search...',
                    prefixIcon: Icon(Icons.search),
                    border: OutlineInputBorder(),
                      focusedBorder: OutlineInputBorder(
                        borderSide: BorderSide(color: Colors.red, width: 2),
                      ),
                  ),
                ),
              ),

              // ─── TABS ───
              Row(children: [_tab(c, 'VEHICLES', 0), _tab(c, 'TIRES', 1)]),

              // ─── LOADING ───
              if (c.isLoading.value)
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: CircularProgressIndicator(color: Colors.red),
                )
              else
                Expanded(
                  child: Column(
                    children: [
                      // ─── RESULTS LIST ───
                      if (hasResults)
                        Expanded(
                          child: ListView.builder(
                            itemCount: c.visibleList.length,
                            itemBuilder: (_, i) {
                              final item = c.visibleList[i];
                              final isVehicle = c.selectedTab.value == 0;

                              String title = '';
                              String subtitle = '';

                              if (isVehicle) {
                                final v = item as VehicleItem;
                                title = v.vehicleNumber ?? 'ID: ${v.vehicleId}';
                                subtitle =
                                    '${v.manufacturer ?? ''} | ${v.typeName ?? ''} | ${v.modelName ?? ''}';
                              } else {
                                final t = item as TireItem;
                                title = t.tireSerialNo ?? 'ID: ${t.tireId}';
                                subtitle = t.wheelPosition ?? '';
                              }

                              return Container(
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.transparent,
                                  border: Border.all(
                                    color: Colors.red,
                                    width: 1,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: ListTile(
                                  title: Text(
                                    title,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  subtitle: subtitle.isNotEmpty
                                      ? Text(
                                          subtitle,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey,
                                          ),
                                        )
                                      : null,
                                  trailing: const Icon(
                                    Icons.arrow_forward_ios,
                                    size: 14,
                                    color: Colors.red,
                                  ),
                                  onTap: () => c.selectItem(item),
                                ),
                              );
                            },
                          ),
                        ),

                      // ─── NOT FOUND + CREATE NEW ───
                      if (!hasResults && isSearching)
                        Expanded(
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.search_off,
                                    size: 64,
                                    color: Colors.grey.shade400,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    isVehicleTab
                                        ? "No vehicles found for '${c.searchText.value}'"
                                        : "No tires found for '${c.searchText.value}'",
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      color: Colors.grey,
                                    ),
                                  ),
                                  const SizedBox(height: 24),
                                  Text(
                                    isVehicleTab
                                        ? "Couldn't find your Vehicle?"
                                        : "Couldn't find your Tire?",
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  // ✅ CREATE NEW BUTTON
                                  SizedBox(
                                    width: double.infinity,
                                    height: 50,
                                    child: ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.red,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.add,
                                        color: Colors.white,
                                      ),
                                      label: Text(
                                        isVehicleTab
                                            ? 'Create New Vehicle'
                                            : 'Create New Tire',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      onPressed: () {
                                        Get.back();
                                        if (isVehicleTab) {
                                          Get.to(() => CreateVehicleView());
                                        } else {
                                          Get.toNamed(AppPages.CREATE_TYRE);
                                        }
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),

                      // ─── EMPTY (no search yet) ───
                      if (!hasResults && !isSearching)
                        const Expanded(
                          child: Center(
                            child: Text(
                              'Type to search...',
                              style: TextStyle(color: Colors.grey),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          );
        }),
      ),
    );
  }

  // ─── TAB WIDGET ───────────────────────────────────────────────────────────
  static Widget _tab(SearchVehicleTyreController c, String title, int index) {
    return Expanded(
      child: Obx(
        () => GestureDetector(
          onTap: () => c.switchTab(index),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: c.selectedTab.value == index
                      ? Colors.red
                      : Colors.grey.shade300,
                  width: 3,
                ),
              ),
            ),
            child: Center(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: c.selectedTab.value == index
                      ? Colors.red
                      : Colors.black,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ─── RECENT TILE ──────────────────────────────────────────────────────────
  Widget _recentTile({
    required String title,
    required VoidCallback onRemove,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        border: Border.all(width: 1, color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 12,
                  horizontal: 12,
                ),
                child: Row(
                  children: [
                    const Icon(Icons.history, size: 16, color: Colors.grey),
                    const SizedBox(width: 8),
                    Text(title, style: const TextStyle(fontSize: 14)),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 18, color: Colors.red),
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }

  // ─── CONFIRM REMOVE DIALOG ────────────────────────────────────────────────
  Future<bool?> _confirmRemoveDialog(BuildContext context) {
    return showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Confirm Remove'),
        content: const Text('Are you sure you want to remove this item?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(
              'NO',

              style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'YES',
              style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}
