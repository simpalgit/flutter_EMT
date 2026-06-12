
import 'package:emtrack/inspection/vehicle_inspe_model.dart';
import 'package:emtrack/search.dart';
import 'package:emtrack/search_tyre_vehicle/tire_item_model.dart';
import 'package:emtrack/search_tyre_vehicle/vehicle_item_model.dart';
import 'package:emtrack/tyre.dart';
import 'package:emtrack/vehicle.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class IWSearchScreen extends StatelessWidget {
  final int initialTab;
  const IWSearchScreen({super.key, this.initialTab = 0});

  @override
  Widget build(BuildContext context) {
    final IWSearchController c = Get.put(
      IWSearchController(initialTab: initialTab),
      tag: 'iw_search',
    );

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Inspection Vehicle / Tire'),
        leading: const BackButton(),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── MAIN SEARCH BAR ──
          Padding(
            padding: const EdgeInsets.all(12),
            child: GestureDetector(
              onTap: () => _openSearchDialog(context, c),
              child: AbsorbPointer(
                child: TextField(
                  decoration: InputDecoration(
                    hintText: 'Search Inspection Vehicle / Tire',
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
            child: Text('Recent Search',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
          ),

          // ── RECENT LISTS ──
          Expanded(
            child: Obx(
                  () => SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Inspection Vehicles ──
                    const Text('Inspection Vehicles',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    c.recentVehicles.isEmpty
                        ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 6),
                      child: Text('No vehicle selected',
                          style: TextStyle(color: Colors.grey)),
                    )
                        : Column(
                      children: c.recentVehicles
                          .map(
                            (v) => _recentTile(
                          title: v.vehicleNumber ??
                              v.vehicleId.toString(),
                          onTap: () => Get.to(
                                () => IWVehicleInspectionScreen(
                              vehicleId:
                              v.vehicleId?.toString() ?? '',
                              vehicleIdInt: v.vehicleId ?? 0,
                              vehicleNumber: v.vehicleNumber ?? '',
                              oldTires: <InstalledTire>[].obs,
                              newTires: <InstalledTire>[].obs,
                              axleConfig: '22',
                            ),
                          ),
                          onRemove: () =>
                              c.removeRecentVehicle(v),
                        ),
                      )
                          .toList(),
                    ),

                    const SizedBox(height: 16),

                    // ── Inspection Tires ──
                    const Text('Inspection Tires',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    c.recentTyres.isEmpty
                        ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 6),
                      child: Text('No tyre selected',
                          style: TextStyle(color: Colors.grey)),
                    )
                        : Column(
                      children: c.recentTyres
                          .map(
                            (t) => _recentTile(
                          title: t.tireSerialNo ??
                              t.tireId.toString(),
                          onTap: () => Get.to(
                                () => IWTyreInspectionScreen(
                              serialNo: t.tireSerialNo ?? '',
                              tireId: t.tireId,
                            ),
                          ),
                          onRemove: () => c.removeRecentTyre(t),
                        ),
                      )
                          .toList(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── SEARCH DIALOG ──
  void _openSearchDialog(BuildContext context, IWSearchController c) {
    c.clearSearch();
    Get.dialog(
      Scaffold(
        appBar: AppBar(
          title: const Text('Search Inspection Vehicle...'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: Get.back,
          ),
        ),
        body: Obx(
              () => Column(
            children: [
              // ── Search bar ──
              Padding(
                padding: const EdgeInsets.all(12),
                child: TextField(
                  autofocus: true,
                  onChanged: c.onSearch,
                  decoration: const InputDecoration(
                    hintText: 'Search Inspection Vehicle / Tire',
                    prefixIcon: Icon(Icons.search),
                    border: OutlineInputBorder(),
                  ),
                ),
              ),

              // ── TABS ──
              Row(
                children: [
                  _tab(c, 'VEHICLES', 0),
                  _tab(c, 'TIRES', 1),
                ],
              ),

              // ── LIST ──
              Expanded(
                child: c.isLoading.value
                    ? const Center(child: CircularProgressIndicator())
                    : c.visibleList.isEmpty
                    ? const Center(child: Text('No items found'))
                    : ListView.builder(
                  itemCount: c.visibleList.length,
                  itemBuilder: (_, i) {
                    final item = c.visibleList[i];
                    final isVehicle = c.selectedTab.value == 0;

                    // ✅ Dynamic title/subtitle from typed objects
                    String title = '';
                    String subtitle = '';
                    if (isVehicle) {
                      final v = item as VehicleItem;
                      title = v.vehicleNumber ??
                          'ID: ${v.vehicleId}';
                      subtitle =
                          '${v.manufacturer ?? ''} | ${v.typeName ?? ''}'
                              .trim();
                    } else {
                      final t = item as TireItem;
                      title = t.tireSerialNo ??
                          'ID: ${t.tireId}';
                      subtitle = t.wheelPosition ?? '';
                    }

                    // ✅ Status from typed ID
                    final status = c.getStatus(item);
                    final color = _statusColor(status);
                    final label = _statusLabel(status);

                    return InkWell(
                      onTap: () {
                        c.selectItem(item);
                        Get.back();
                        if (isVehicle) {
                          final v = item as VehicleItem;
                          Get.to(
                                () => IWVehicleInspectionScreen(
                              vehicleId: v.vehicleId?.toString() ?? '',
                              vehicleIdInt: v.vehicleId ?? 0,
                              vehicleNumber: v.vehicleNumber ?? '',
                              oldTires: <InstalledTire>[].obs,
                              newTires: <InstalledTire>[].obs,
                              axleConfig: '22',
                            ),
                          );
                        } else {
                          final t = item as TireItem;
                          Get.to(
                                () => IWTyreInspectionScreen(
                              serialNo: t.tireSerialNo ?? '',
                              tireId: t.tireId,
                            ),
                          );
                        }
                      },
                      child: Container(
                        margin: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                          border: Border.all(
                              color: Colors.grey.shade300),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: ListTile(
                          title: Text(title),
                          subtitle: subtitle.isNotEmpty
                              ? Text(subtitle,
                              style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey))
                              : null,
                          trailing: Text(
                            label,
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: color),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
      barrierDismissible: true,
    );
  }

  static Widget _tab(IWSearchController c, String title, int index) {
    return Expanded(
      child: Obx(
            () => GestureDetector(
          onTap: () => c.switchTab(index),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 14),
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

  static Color _statusColor(IWInspectionStatus s) {
    switch (s) {
      case IWInspectionStatus.approved:
        return Colors.green;
      case IWInspectionStatus.rejected:
        return Colors.red;
      default:
        return Colors.orange;
    }
  }

  static String _statusLabel(IWInspectionStatus s) {
    switch (s) {
      case IWInspectionStatus.approved:
        return 'Approved';
      case IWInspectionStatus.rejected:
        return 'Rejected';
      default:
        return 'Pending';
    }
  }

  static Widget _recentTile({
    required String title,
    required VoidCallback onTap,
    required VoidCallback onRemove,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 3),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(8),
      ),
      child: ListTile(
        onTap: onTap,
        title: Text(title),
        trailing: IconButton(
          icon: const Icon(Icons.close, color: Colors.red),
          onPressed: onRemove,
        ),
      ),
    );
  }
}