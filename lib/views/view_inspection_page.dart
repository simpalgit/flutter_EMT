import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../color/app_color.dart';
import '../controllers/inspection_controller.dart';
import '../models/inspection_hive_models.dart';

class ViewInspectionPage extends StatelessWidget {
  const ViewInspectionPage({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.put(InspectionController());

    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          'View Inspections',
          style: TextStyle(color: Colors.white),
        ),
        centerTitle: true,
        actions: [
          // Network indicator
          Obx(() => Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Icon(
              ctrl.isOnline.value ? Icons.wifi : Icons.wifi_off,
              color: ctrl.isOnline.value ? Colors.greenAccent : Colors.red.shade200,
            ),
          )),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Obx(() => Row(
            children: [
              _TabButton(
                label: 'Unsynced',
                count: ctrl.unsyncedCount,
                isSelected: ctrl.tabController.index == 0,
                onTap: () {
                  ctrl.tabController.animateTo(0);
                  (context as Element).markNeedsBuild();
                },
                activeColor: Colors.orange.shade800,
              ),
              _TabButton(
                label: 'Synced',
                count: ctrl.syncedCount,
                isSelected: ctrl.tabController.index == 1,
                onTap: () {
                  ctrl.tabController.animateTo(1);
                  (context as Element).markNeedsBuild();
                },
                activeColor: Colors.green.shade700,
              ),
            ],
          )),
        ),
      ),
      body: AnimatedBuilder(
        animation: ctrl.tabController,
        builder: (_, __) {
          return ctrl.tabController.index == 0
              ? _UnsyncedTab(ctrl: ctrl)
              : _SyncedTab(ctrl: ctrl);
        },
      ),
    );
  }
}

// ─── Tab Button ──────────────────────────────────────────────────────────────
class _TabButton extends StatelessWidget {
  final String label;
  final int count;
  final bool isSelected;
  final VoidCallback onTap;
  final Color activeColor;

  const _TabButton({
    required this.label,
    required this.count,
    required this.isSelected,
    required this.onTap,
    required this.activeColor,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? activeColor : Colors.white.withOpacity(0.15),
            border: Border(
              bottom: BorderSide(
                color: isSelected ? Colors.white : Colors.transparent,
                width: 3,
              ),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$count',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── UNSYNCED TAB ─────────────────────────────────────────────────────────────
class _UnsyncedTab extends StatelessWidget {
  final InspectionController ctrl;
  const _UnsyncedTab({required this.ctrl});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (ctrl.isLoading.value) {
        return const Center(child: CircularProgressIndicator());
      }

      if (ctrl.unsyncedList.isEmpty) {
        return _EmptyState(
          icon: Icons.cloud_done_outlined,
          message: 'All inspections are synced!',
          color: Colors.green,
        );
      }

      return Column(
        children: [
          // ── Sync All Banner ──
          Obx(() => _SyncAllBanner(
            count: ctrl.unsyncedCount,
            isSyncing: ctrl.isSyncingAll.value,
            isOnline: ctrl.isOnline.value,
            onSyncAll: ctrl.syncAll,
          )),
          // ── List ──
          Expanded(
            child: RefreshIndicator(
              onRefresh: ctrl.loadData,
              child: ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: ctrl.unsyncedList.length,
                itemBuilder: (_, i) {
                  final item = ctrl.unsyncedList[i];
                  return _UnsyncedCard(
                    item: item,
                    ctrl: ctrl,
                  );
                },
              ),
            ),
          ),
        ],
      );
    });
  }
}

// ─── Sync All Banner ─────────────────────────────────────────────────────────
class _SyncAllBanner extends StatelessWidget {
  final int count;
  final bool isSyncing;
  final bool isOnline;
  final VoidCallback onSyncAll;

  const _SyncAllBanner({
    required this.count,
    required this.isSyncing,
    required this.isOnline,
    required this.onSyncAll,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: isOnline ? Colors.orange.shade50 : Colors.grey.shade200,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isOnline ? Colors.orange.shade300 : Colors.grey.shade400,
        ),
      ),
      child: Row(
        children: [
          Icon(
            isOnline ? Icons.cloud_upload_outlined : Icons.cloud_off_outlined,
            color: isOnline ? Colors.orange.shade700 : Colors.grey.shade600,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              isOnline
                  ? '$count unsynced inspection(s) pending upload'
                  : 'Offline — connect internet to sync',
              style: TextStyle(
                color: isOnline ? Colors.orange.shade800 : Colors.grey.shade700,
                fontWeight: FontWeight.w500,
                fontSize: 13,
              ),
            ),
          ),
          if (isOnline)
            isSyncing
                ? const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
                : TextButton(
              onPressed: onSyncAll,
              style: TextButton.styleFrom(
                foregroundColor: Colors.orange.shade800,
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              child: const Text(
                'Sync All',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
        ],
      ),
    );
  }
}

// ─── Unsynced Card ───────────────────────────────────────────────────────────
class _UnsyncedCard extends StatelessWidget {
  final InspectionHiveModel item;
  final InspectionController ctrl;

  const _UnsyncedCard({required this.item, required this.ctrl});

  @override
  Widget build(BuildContext context) {
    final isSyncing = ctrl.syncingIds.contains(item.id);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 2,
      child: Column(
        children: [
          // ── Header ──
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.orange.shade600,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
            ),
            child: Row(
              children: [
                const Icon(Icons.directions_car, color: Colors.white, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    item.vehicleNumber.isNotEmpty ? item.vehicleNumber : 'Vehicle',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ),
                _StatusChip(status: item.status),
              ],
            ),
          ),
          // ── Body ──
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                _InfoRow(icon: Icons.business,       label: 'Account',  value: item.accountName.isNotEmpty ? item.accountName : '--'),
                _InfoRow(icon: Icons.location_on,    label: 'Location', value: item.locationName.isNotEmpty ? item.locationName : '--'),
                _InfoRow(icon: Icons.calendar_today, label: 'Date',     value: ctrl.formatDate(item.inspectionDate)),
                _InfoRow(icon: Icons.person,         label: 'Requestor',value: item.requestorName.isNotEmpty ? item.requestorName : '--'),
                if (item.comments.isNotEmpty)
                  _InfoRow(icon: Icons.comment, label: 'Comments', value: item.comments),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      '${item.inspectedTyreCount}/${item.totalTyreCount} tyres inspected',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // ── Action Buttons ──
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            child: Row(
              children: [
                // Delete button
                Obx(() => OutlinedButton.icon(
                  onPressed: ctrl.isLoading.value
                      ? null
                      : () => _confirmDelete(context, item),
                  icon: const Icon(Icons.delete_outline, size: 16),
                  label: const Text('Delete'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red.shade700,
                    side: BorderSide(color: Colors.red.shade300),
                  ),
                )),
                const Spacer(),
                // Sync button
                Obx(() => ElevatedButton.icon(
                  onPressed: (ctrl.isOnline.value && !ctrl.syncingIds.contains(item.id))
                      ? () => ctrl.syncSingle(item)
                      : null,
                  icon: ctrl.syncingIds.contains(item.id)
                      ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                      : const Icon(Icons.cloud_upload, size: 16),
                  label: Text(
                    ctrl.syncingIds.contains(item.id) ? 'Syncing...' : 'Sync',
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ctrl.isOnline.value
                        ? Colors.orange.shade700
                        : Colors.grey,
                    foregroundColor: Colors.white,
                  ),
                )),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _confirmDelete(BuildContext context, InspectionHiveModel item) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete Inspection?'),
        content: Text(
            'This will permanently delete inspection for ${item.vehicleNumber}.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              ctrl.deleteInspection(item);
            },
            style:
            ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}

// ─── SYNCED TAB (History) ─────────────────────────────────────────────────────
class _SyncedTab extends StatelessWidget {
  final InspectionController ctrl;
  const _SyncedTab({required this.ctrl});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (ctrl.isLoading.value) {
        return const Center(child: CircularProgressIndicator());
      }

      if (ctrl.syncedList.isEmpty) {
        return _EmptyState(
          icon: Icons.history,
          message: 'No synced inspections yet.\nSync will appear here as history.',
          color: Colors.grey,
        );
      }

      return RefreshIndicator(
        onRefresh: ctrl.loadData,
        child: ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: ctrl.syncedList.length,
          itemBuilder: (_, i) {
            final item = ctrl.syncedList[i];
            return _SyncedCard(item: item, ctrl: ctrl);
          },
        ),
      );
    });
  }
}

// ─── Synced History Card ──────────────────────────────────────────────────────
class _SyncedCard extends StatelessWidget {
  final InspectionHiveModel item;
  final InspectionController ctrl;

  const _SyncedCard({required this.item, required this.ctrl});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 2,
      child: Column(
        children: [
          // ── Header ──
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.green.shade600,
              borderRadius:
              const BorderRadius.vertical(top: Radius.circular(12)),
            ),
            child: Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.white, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    item.vehicleNumber.isNotEmpty ? item.vehicleNumber : 'Vehicle',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ),
                Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.25),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    'SYNCED',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          // ── Body ──
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                _InfoRow(icon: Icons.business,       label: 'Account',      value: item.accountName.isNotEmpty ? item.accountName : '--'),
                _InfoRow(icon: Icons.location_on,    label: 'Location',     value: item.locationName.isNotEmpty ? item.locationName : '--'),
                _InfoRow(icon: Icons.calendar_today, label: 'Inspected On', value: ctrl.formatDate(item.inspectionDate)),
                _InfoRow(
                  icon: Icons.cloud_done,
                  label: 'Synced At',
                  value: item.syncedAt != null
                      ? ctrl.formatDate(item.syncedAt!)
                      : '--',
                  valueColor: Colors.green.shade700,
                ),
                _InfoRow(icon: Icons.person, label: 'Requestor', value: item.requestorName.isNotEmpty ? item.requestorName : '--'),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      '${item.inspectedTyreCount}/${item.totalTyreCount} tyres',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Shared Widgets ───────────────────────────────────────────────────────────
class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 15, color: Colors.grey.shade500),
          const SizedBox(width: 6),
          SizedBox(
            width: 76,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: valueColor ?? Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String status;
  const _StatusChip({required this.status});

  @override
  Widget build(BuildContext context) {
    String label;
    Color color;
    switch (status) {
      case 'P':
        label = 'Pending';
        color = Colors.blue;
        break;
      case 'R':
        label = 'Rejected';
        color = Colors.red;
        break;
      case 'A':
      default:
        label = 'Approved';
        color = Colors.green;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.2),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withOpacity(0.5)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;
  final Color color;

  const _EmptyState(
      {required this.icon, required this.message, required this.color});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 80, color: color.withOpacity(0.4)),
          const SizedBox(height: 16),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              color: Colors.grey.shade600,
            ),
          ),
        ],
      ),
    );
  }
}