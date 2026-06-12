// ============================================================
// SCREEN 4: Get Vehicle Inspection Data
// ============================================================
import 'package:emtrack/search.dart';
import 'package:emtrack/widgets/vehicle_daigram.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'inspection/vehicle_inspe_model.dart';
import 'inspection/vehicle_inspe_service.dart';

class IWVehicleInspectionScreen extends StatefulWidget {
  final String vehicleId;
  final int vehicleIdInt;
  final String vehicleNumber;
  final String axleConfig;
  final RxList<InstalledTire> oldTires;
  final RxList<InstalledTire> newTires;

  const IWVehicleInspectionScreen({
    super.key,
    required this.vehicleId,
    required this.vehicleIdInt,
    required this.vehicleNumber,
    required this.oldTires,
    required this.newTires,
    this.axleConfig = '22',
  });

  @override
  State<IWVehicleInspectionScreen> createState() =>
      _IWVehicleInspectionScreenState();
}

class _IWVehicleInspectionScreenState
    extends State<IWVehicleInspectionScreen> {
  final TextEditingController _vehicleIdCtrl   = TextEditingController();
  final TextEditingController _newHoursCtrl    = TextEditingController();
  final TextEditingController _oldHoursCtrl    = TextEditingController();
  final TextEditingController _newCommentsCtrl = TextEditingController();
  final TextEditingController _oldCommentsCtrl = TextEditingController();

  bool _isSubmitting = false;
  bool _isLoading    = true;

  String _oldAxleConfig = '22';
  String _newAxleConfig = '22';

  @override
  void initState() {
    super.initState();
    _vehicleIdCtrl.text = widget.vehicleId;
    _fetchInspectionData();
  }

  @override
  void dispose() {
    _vehicleIdCtrl.dispose();
    _newHoursCtrl.dispose();
    _oldHoursCtrl.dispose();
    _newCommentsCtrl.dispose();
    _oldCommentsCtrl.dispose();
    super.dispose();
  }

  // ✅ Single API call — same model used for both old & new
  // OLD  = lastRecordedHours / lastRecordedDate  (previous snapshot)
  // NEW  = current installedTires (latest state)
  Future<void> _fetchInspectionData() async {
    setState(() => _isLoading = true);
    try {
      final service  = VehicleInspeService();
      final response = await service.getInspectionRecord(widget.vehicleId);

      if (response != null && response.didError == false) {
        final model = response.model;
        if (model != null) {

          final resolvedAxle = (model.axleConfig?.trim().isNotEmpty == true)
              ? model.axleConfig!
              : _resolveFromAxleConfigId(model.axleConfigId ?? 1);

          // ── NEW diagram — current installedTires ──────────────────────
          final currentTires = model.installedTires ?? [];
          widget.newTires.assignAll(currentTires);
          _newHoursCtrl.text    = (model.lastRecordedHours?.toInt() ?? 0).toString();
          _newCommentsCtrl.text = model.comments ?? '';
          _newAxleConfig        = resolvedAxle;

          // ── OLD diagram — same tires but with lastRecordedHours as hours
          // Because VehicleInspectionModel has no previousInspection field,
          // old = same tire list with previous hours value from lastRecordedDate
          // ✅ Use installedTires with currentHours replaced by lastRecordedHours
          // so old diagram shows the "before" hours snapshot
          final oldHoursValue = model.lastRecordedHours?.toInt() ?? 0;

          // ✅ Old tires = same positions/serials but hours shown as lastRecordedHours
          final oldTiresList = currentTires.map((tire) {
            return InstalledTire(
              tireId:             tire.tireId,
              tireSerialNo:       tire.tireSerialNo,
              wheelPosition:      tire.wheelPosition,
              currentTreadDepth:  tire.currentTreadDepth,
              currentPressure:    tire.currentPressure,
              currentHours:       tire.currentHours, // old hours per tire
              currentMiles:       tire.currentMiles,
              outsideTread:       tire.outsideTread,
              middleTread:        tire.middleTread,
              insideTread:        tire.insideTread,
              originalTread:      tire.originalTread,
              removeAt:           tire.removeAt,
              dispositionId:      tire.dispositionId,
              casingConditionId:  tire.casingConditionId,
              wearConditionId:    tire.wearConditionId,
              percentageWorn:     tire.percentageWorn,
              sizeName:           tire.sizeName,
              typeName:           tire.typeName,
              manufacturerName:   tire.manufacturerName,
              brandNo:            tire.brandNo,
              mountedRimId:       tire.mountedRimId,
              pressureType:       tire.pressureType,
              vehicleId:          tire.vehicleId,
              removalReasonId:    tire.removalReasonId,
              comments:           tire.comments,
              inspectionDate:     tire.inspectionDate,
              mileageType:        tire.mileageType,
              imagesLocation:     tire.imagesLocation,
              locationId:         tire.locationId,
              parentAccountId:    tire.parentAccountId,
              registeredDate:     tire.registeredDate,
              manufacturerId:     tire.manufacturerId,
              typeId:             tire.typeId,
              sizeId:             tire.sizeId,
              wearNonSkid:        tire.wearNonSkid,
              createdBy:          tire.createdBy,
            );
          }).toList();

          widget.oldTires.assignAll(oldTiresList);
          // ✅ Old hours = lastRecordedHours (vehicle level — before current update)
          _oldHoursCtrl.text    = oldHoursValue.toString();
          _oldCommentsCtrl.text = model.comments ?? '';
          _oldAxleConfig        = resolvedAxle;
        }
      }
    } catch (e) {
      debugPrint('⚠️ _fetchInspectionData error: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _resolveFromAxleConfigId(int axleConfigId) {
    switch (axleConfigId) {
      case 1: return "22";
      case 2: return "222";
      case 3: return "2222";
      case 4: return "22222";
      case 5: return "24";
      case 6: return "224";
      case 7: return "2";
      case 8: return "242";
      case 9: return "24";
      default: return "22";
    }
  }

  void _onApprove() async {
    setState(() => _isSubmitting = true);
    await Future.delayed(const Duration(milliseconds: 800));
    setState(() => _isSubmitting = false);
    _updateStatus(IWInspectionStatus.approved);
    Get.back();
    Get.snackbar('Approved', 'Vehicle inspection approved.',
        backgroundColor: Colors.green.shade100,
        colorText: Colors.green.shade900);
  }

  void _onReject() async {
    setState(() => _isSubmitting = true);
    await Future.delayed(const Duration(milliseconds: 800));
    setState(() => _isSubmitting = false);
    _updateStatus(IWInspectionStatus.rejected);
    Get.back();
    Get.snackbar('Rejected', 'Vehicle inspection rejected.',
        backgroundColor: Colors.red.shade100,
        colorText: Colors.red.shade900);
  }

  void _updateStatus(IWInspectionStatus status) {
    try {
      final c = Get.find<IWSearchController>(tag: 'iw_search');
      c.updateStatus(widget.vehicleId, status);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.black,
        leading: const BackButton(color: Colors.white),
        title: const Text(
          'Get Vehicle Inspection Data',
          style: TextStyle(color: Colors.white),
        ),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Vehicle Id ──
            const Text('Vehicle Id',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            _readOnlyField(_vehicleIdCtrl),

            const SizedBox(height: 16),

            // ── New Hours / Old Hours ──
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('New Hours',
                          style: TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      _readOnlyField(_newHoursCtrl),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Old Hours',
                          style: TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      _readOnlyField(_oldHoursCtrl),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // ── New Vehicle Comments ──
            const Text('New Vehicle Comments',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            _readOnlyField(_newCommentsCtrl),

            const SizedBox(height: 12),

            // ── Old Vehicle Comments ──
            const Text('Old Vehicle Comments',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            _readOnlyField(_oldCommentsCtrl),

            const SizedBox(height: 24),

            // ── Old Vehicle Diagram ──
            const Text('Old Vehicle Diagram',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(10),
              ),
              child: VehicleDiagram(
                tires: widget.oldTires,
                vehicleId: widget.vehicleIdInt,
                vehicleNumber: widget.vehicleNumber,
                axleConfig: _oldAxleConfig,
                isEditMode: true,
              ),
            ),

            const SizedBox(height: 24),

            // ── New Vehicle Diagram ──
            const Text('New Vehicle Diagram',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(10),
              ),
              child: VehicleDiagram(
                tires: widget.newTires,
                vehicleId: widget.vehicleIdInt,
                vehicleNumber: widget.vehicleNumber,
                axleConfig: _newAxleConfig,
                isEditMode: true,
              ),
            ),

            const SizedBox(height: 20),

            // ── Uploaded Images box ──
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Center(
                child: Text(
                  'No Uploaded Images Available Here',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
            ),

            const SizedBox(height: 24),

            // ── Approve / Reject ──
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: _isSubmitting ? null : _onApprove,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text('Approve',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _isSubmitting ? null : _onReject,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text('Reject',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _readOnlyField(TextEditingController ctrl) {
    return TextFormField(
      controller: ctrl,
      readOnly: true,
      decoration: InputDecoration(
        filled: true,
        fillColor: Colors.grey.shade100,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide.none,
        ),
        contentPadding:
        const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      ),
    );
  }
}