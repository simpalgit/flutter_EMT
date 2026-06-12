import 'package:emtrack/models/inspect_tyre_model.dart';
import 'package:emtrack/search.dart';
import 'package:emtrack/services/inspect_tyre_service.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class IWTyreInspectionScreen extends StatefulWidget {
  final String serialNo;
  final int? tireId;
  const IWTyreInspectionScreen({
    super.key,
    required this.serialNo,
    this.tireId,
  });

  @override
  State<IWTyreInspectionScreen> createState() =>
      _IWTyreInspectionScreenState();
}

class _IWTyreInspectionScreenState extends State<IWTyreInspectionScreen> {
  final InspectTyreService _service = InspectTyreService();

  bool _isLoading = true;
  bool _isSubmitting = false;

  // ── Info card data ──────────────────────────────────────────
  final String _parentAccountLocation = '';
  String _vehicleId = '';
  String _wheelPosition = '';
  String _lastInspection = '';

  // ── Pressure toggle ─────────────────────────────────────────
  bool _isCold = true;

  // ── OLD values (read-only from API) ─────────────────────────
  double _oldOutside = 0;
  double _oldMiddle = 0;
  double _oldInside = 0;
  double _oldAirPressure = 0;
  String _oldWearCondition = '';
  String _oldCasingCondition = '';
  String _oldComments = '';
  String _pressureUnit = 'PSI';

  // ── NEW values (editable) ────────────────────────────────────
  double _newOutside = 0;
  double _newMiddle = 0;
  double _newInside = 0;
  double _newAirPressure = 0;
  String _newWearCondition = '';
  String _newCasingCondition = '';

  int _noOfTreadDepthReadings = 3; // 1=Middle only, 2=Out+In, 3=Out+Mid+In

  final _oldCommentsCtrl = TextEditingController();
  final _newCommentsCtrl = TextEditingController();
  final _commentsCtrl = TextEditingController();
  bool _stillRelevant = false;

  // ── Condition dropdown options (from master data) ────────────
  List<String> _wearConditionsList = [];
  List<String> _casingConditionsList = [];

  // ── Raw model for tireId resolution ─────────────────────────
  InspectTyreModel? _apiModel;

  @override
  void initState() {
    super.initState();
    _fetchTireData();
  }

  @override
  void dispose() {
    _oldCommentsCtrl.dispose();
    _newCommentsCtrl.dispose();
    _commentsCtrl.dispose();
    super.dispose();
  }

  // ✅ Fetch tire data from API
  Future<void> _fetchTireData() async {
    setState(() => _isLoading = true);
    try {
      // ── Resolve tireId ────────────────────────────────────────
      int? tireId = widget.tireId;

      // ── Fetch tire detail by tireId ───────────────────────────
      if (tireId != null && tireId > 0) {
        final data = await _service.getTireById(tireId);
        _apiModel = InspectTyreModel.fromJson(data);

        // ── Info card ──
        _vehicleId = _apiModel?.vehicleId?.toString() ?? '';
        _wheelPosition = _apiModel?.wheelPosition ?? '';
        _lastInspection = _apiModel?.inspectionDate != null
            ? _formatDate(_apiModel!.inspectionDate!)
            : '';
        _pressureUnit = 'PSI'; // load from preferences if needed

        // ── OLD = current stored values (before new inspection) ──
        _oldOutside = _apiModel?.outsideTread ?? 0;
        _oldMiddle = _apiModel?.middleTread ?? 0;
        _oldInside = _apiModel?.insideTread ?? 0;
        _oldAirPressure = _apiModel?.airPressure ?? _apiModel?.currentPressure ?? 0;
        _oldWearCondition = _apiModel?.wearConditionId?.toString() ?? '';
        _oldCasingCondition = _apiModel?.casingConditionId?.toString() ?? '';
        _oldComments = (_apiModel?.comments ?? '').trim();
        if (_oldComments.toLowerCase() == 'rotation') _oldComments = '';

        // ── NEW = same initial values — user will edit ─────────
        _newOutside = _oldOutside;
        _newMiddle = _oldMiddle;
        _newInside = _oldInside;
        _newAirPressure = _oldAirPressure;
        _newWearCondition = _oldWearCondition;
        _newCasingCondition = _oldCasingCondition;

        // ── Comments ────────────────────────────────────────────
        _oldCommentsCtrl.text = _oldComments;
        _newCommentsCtrl.text = _oldComments;
        if (_stillRelevant) _commentsCtrl.text = _oldComments;

        // ── Pressure type (H = Hot, C = Cold) ───────────────────
        _isCold = (_apiModel?.pressureType ?? 'C').toUpperCase() != 'H';
      }

      // ── Load master data for conditions ───────────────────────
      await _loadMasterData();
    } catch (e) {
      debugPrint('⚠️ _fetchTireData error: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _loadMasterData() async {
    try {
      // ✅ Use same MasterDataService as InspectTyreController
      // wearConditions + casingConditions
      // Adjust import path if needed
      // final data = await MasterDataService().fetchMasterData();
      // _wearConditionsList = (data['wearConditions'] as List)
      //     .map((e) => e['wearConditionName'].toString()).toList();
      // _casingConditionsList = (data['casingCondition'] as List)
      //     .map((e) => e['casingConditionName'].toString()).toList();

      // ── Fallback static list if master not loaded ─────────────
      if (_wearConditionsList.isEmpty) {
        _wearConditionsList = ['CLEAN', 'WORN', 'DAMAGED', 'CRACKED', 'CUT'];
      }
      if (_casingConditionsList.isEmpty) {
        _casingConditionsList = ['CLEAN', 'WORN', 'DAMAGED', 'CRACKED', 'CUT'];
      }

      // ── Map IDs to names for old conditions ───────────────────
      // (if API returns IDs, not names — you'd resolve them here)
      if (mounted) setState(() {});
    } catch (e) {
      debugPrint('⚠️ _loadMasterData error: $e');
    }
  }

  String _formatDate(DateTime dt) =>
      "${dt.day.toString().padLeft(2, '0')}-"
          "${dt.month.toString().padLeft(2, '0')}-"
          "${dt.year}";

  void _updateStatus(IWInspectionStatus status) {
    try {
      final c = Get.find<IWSearchController>(tag: 'iw_search');
      c.updateStatus(widget.serialNo, status);
    } catch (_) {}
  }

  void _onApprove() async {
    setState(() => _isSubmitting = true);
    await Future.delayed(const Duration(milliseconds: 800));
    setState(() => _isSubmitting = false);
    _updateStatus(IWInspectionStatus.approved);
    Get.back();
    Get.snackbar('Approved', 'Tyre inspection approved.',
        backgroundColor: Colors.green.shade100,
        colorText: Colors.green.shade900);
  }

  void _onReject() async {
    setState(() => _isSubmitting = true);
    await Future.delayed(const Duration(milliseconds: 800));
    setState(() => _isSubmitting = false);
    _updateStatus(IWInspectionStatus.rejected);
    Get.back();
    Get.snackbar('Rejected', 'Tyre inspection rejected.',
        backgroundColor: Colors.red.shade100,
        colorText: Colors.red.shade900);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.black,
        leading: const BackButton(color: Colors.white),
        title: const Text(
          'Get Inspect Tire Data',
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
            // ── INFO CARD ── ✅ Dynamic
            _infoCard(),

            const SizedBox(height: 20),

            // ── OLD TREAD DEPTH ── ✅ Dynamic
            _sectionBox(
              title: 'Old Data of Tread Depth',
              children: [
                if (_noOfTreadDepthReadings == 2 ||
                    _noOfTreadDepthReadings == 3) ...[
                  _stepperRow(
                    label: 'Outside Tread Depth',
                    value: _oldOutside,
                    unit: '/32nds',
                    readOnly: true,
                    onDec: () {},
                    onInc: () {},
                  ),
                  const SizedBox(height: 12),
                ],
                if (_noOfTreadDepthReadings == 1 ||
                    _noOfTreadDepthReadings == 3) ...[
                  _stepperRow(
                    label: 'Middle Tread Depth',
                    value: _oldMiddle,
                    unit: '/32nds',
                    readOnly: true,
                    onDec: () {},
                    onInc: () {},
                  ),
                  const SizedBox(height: 12),
                ],
                if (_noOfTreadDepthReadings == 2 ||
                    _noOfTreadDepthReadings == 3) ...[
                  _stepperRow(
                    label: 'Inside Tread Depth',
                    value: _oldInside,
                    unit: '/32nds',
                    readOnly: true,
                    onDec: () {},
                    onInc: () {},
                  ),
                ],
              ],
            ),

            const SizedBox(height: 16),

            // ── NEW TREAD DEPTH ── ✅ Editable
            _sectionBox(
              title: 'New Data of Tread Depth',
              children: [
                if (_noOfTreadDepthReadings == 2 ||
                    _noOfTreadDepthReadings == 3) ...[
                  _stepperRow(
                    label: 'Outside Tread Depth',
                    value: _newOutside,
                    unit: '/32nds',
                    onDec: () => setState(
                            () => _newOutside = (_newOutside - 1).clamp(0, 99)),
                    onInc: () => setState(() => _newOutside++),
                  ),
                  const SizedBox(height: 12),
                ],
                if (_noOfTreadDepthReadings == 1 ||
                    _noOfTreadDepthReadings == 3) ...[
                  _stepperRow(
                    label: 'Middle Tread Depth',
                    value: _newMiddle,
                    unit: '/32nds',
                    onDec: () => setState(
                            () => _newMiddle = (_newMiddle - 1).clamp(0, 99)),
                    onInc: () => setState(() => _newMiddle++),
                  ),
                  const SizedBox(height: 12),
                ],
                if (_noOfTreadDepthReadings == 2 ||
                    _noOfTreadDepthReadings == 3) ...[
                  _stepperRow(
                    label: 'Inside Tread Depth',
                    value: _newInside,
                    unit: '/32nds',
                    onDec: () => setState(
                            () => _newInside = (_newInside - 1).clamp(0, 99)),
                    onInc: () => setState(() => _newInside++),
                  ),
                ],
              ],
            ),

            const SizedBox(height: 20),

            // ── AIR PRESSURE TYPE TOGGLE ── ✅ Dynamic
            const Text('Air Pressure Type:',
                style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Row(
              children: [
                Text('Cold',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: _isCold ? Colors.black : Colors.grey,
                    )),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => setState(() => _isCold = !_isCold),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    width: 52,
                    height: 28,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      color:
                      !_isCold ? Colors.red : Colors.grey.shade400,
                    ),
                    child: AnimatedAlign(
                      duration: const Duration(milliseconds: 250),
                      alignment: !_isCold
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.all(3),
                        width: 22,
                        height: 22,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text('Hot',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: !_isCold ? Colors.black : Colors.grey,
                    )),
              ],
            ),

            const SizedBox(height: 16),

            // ── OLD AIR PRESSURE ── ✅ Dynamic read-only
            _stepperRow(
              label: 'Old Air Pressure ($_pressureUnit)',
              value: _oldAirPressure,
              unit: _pressureUnit,
              readOnly: true,
              onDec: () {},
              onInc: () {},
            ),

            const SizedBox(height: 12),

            // ── NEW AIR PRESSURE ── ✅ Editable
            _stepperRow(
              label: 'New Air Pressure ($_pressureUnit)',
              value: _newAirPressure,
              unit: _pressureUnit,
              onDec: () => setState(() =>
              _newAirPressure = (_newAirPressure - 1).clamp(0, 999)),
              onInc: () => setState(() => _newAirPressure++),
            ),

            const SizedBox(height: 20),

            // ── OLD WEAR CONDITION ── ✅ Dynamic read-only
            _label('Old Wear Condition'),
            _readOnlyChip(_oldWearCondition),

            // ── NEW WEAR CONDITION ── ✅ Editable dropdown
            _label('New Wear Condition'),
            _dropdownField(
              value: _newWearCondition.isEmpty
                  ? null
                  : _newWearCondition,
              items: _wearConditionsList,
              onChanged: (v) =>
                  setState(() => _newWearCondition = v ?? ''),
            ),

            // ── OLD CASING CONDITION ── ✅ Dynamic read-only
            _label('Old Casing Condition'),
            _readOnlyChip(_oldCasingCondition),

            // ── NEW CASING CONDITION ── ✅ Editable dropdown
            _label('New Casing Condition'),
            _dropdownField(
              value: _newCasingCondition.isEmpty
                  ? null
                  : _newCasingCondition,
              items: _casingConditionsList,
              onChanged: (v) =>
                  setState(() => _newCasingCondition = v ?? ''),
            ),

            const SizedBox(height: 16),

            // ── OLD PREVIOUS COMMENTS ── ✅ Dynamic read-only
            _label('Old List Of Previous Comments'),
            TextField(
              controller: _oldCommentsCtrl,
              maxLines: 4,
              readOnly: true,
              decoration: InputDecoration(
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8)),
                contentPadding: const EdgeInsets.all(12),
                fillColor: Colors.grey.shade100,
                filled: true,
              ),
            ),

            const SizedBox(height: 12),

            // ── NEW PREVIOUS COMMENTS ── ✅ Dynamic read-only
            _label('New List Of Previous Comments'),
            TextField(
              controller: _newCommentsCtrl,
              maxLines: 4,
              readOnly: true,
              decoration: InputDecoration(
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8)),
                contentPadding: const EdgeInsets.all(12),
                fillColor: Colors.grey.shade100,
                filled: true,
              ),
            ),

            const SizedBox(height: 12),

            // ── STILL RELEVANT ── ✅ Same as InspectTyreController
            Row(
              children: [
                Checkbox(
                  value: _stillRelevant,
                  activeColor: Colors.red,
                  onChanged: (v) {
                    setState(() {
                      _stillRelevant = v ?? false;
                      if (_stillRelevant) {
                        // ✅ Old app: checked → copy prev comments to comment box
                        _commentsCtrl.text = _oldComments;
                      } else {
                        _commentsCtrl.clear();
                      }
                    });
                  },
                ),
                const Text('Still Relevant'),
              ],
            ),

            // ── COMMENTS ── ✅ Editable
            _label('Comments'),
            TextField(
              controller: _commentsCtrl,
              maxLines: 4,
              decoration: InputDecoration(
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8)),
                focusedBorder: const OutlineInputBorder(
                  borderSide: BorderSide(color: Colors.red, width: 2),
                ),
                contentPadding: const EdgeInsets.all(12),
              ),
            ),

            const SizedBox(height: 16),

            // ── UPLOAD IMAGES ──
            Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Upload Images'),
                  OutlinedButton.icon(
                    onPressed: () => Get.snackbar(
                        'Upload', 'Image picker would open here'),
                    icon: const Icon(Icons.camera_alt, color: Colors.red),
                    label: const Text('Upload',
                        style: TextStyle(color: Colors.red)),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Colors.red),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20)),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // ── REMOVE TIRE ──
            Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Remove Tire'),
                  OutlinedButton.icon(
                    onPressed: () {
                      Get.dialog(AlertDialog(
                        title: const Text('Remove Tire'),
                        content: const Text(
                            'Are you sure you want to remove this tire?'),
                        actions: [
                          TextButton(
                              onPressed: Get.back,
                              child: const Text('Cancel')),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.red),
                            onPressed: () {
                              Get.back();
                              Get.back();
                              Get.snackbar('Removed',
                                  'Tire ${widget.serialNo} removed.');
                            },
                            child: const Text('Remove',
                                style: TextStyle(color: Colors.white)),
                          ),
                        ],
                      ));
                    },
                    icon: const Icon(Icons.delete, color: Colors.red),
                    label: const Text('Remove',
                        style: TextStyle(color: Colors.red)),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Colors.red),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20)),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // ── APPROVE / REJECT ──
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: _isSubmitting ? null : _onApprove,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      padding:
                      const EdgeInsets.symmetric(vertical: 16),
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
                      padding:
                      const EdgeInsets.symmetric(vertical: 16),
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

  // ── INFO CARD ── ✅ Dynamic
  Widget _infoCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFAFAFF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Selected Parent Account and Location:',
              style: TextStyle(fontSize: 12, color: Colors.black54)),
          const SizedBox(height: 4),
          Text(
            _parentAccountLocation.isNotEmpty
                ? _parentAccountLocation
                : 'N/A',
            style: const TextStyle(
                fontWeight: FontWeight.bold, fontSize: 14),
          ),
          const Divider(),
          const Text('Vehicle ID:',
              style: TextStyle(color: Colors.black54, fontSize: 12)),
          Text(_vehicleId.isNotEmpty ? _vehicleId : 'N/A',
              style: const TextStyle(fontWeight: FontWeight.bold)),
          const Divider(),
          const Text('Tire Serial Number:',
              style: TextStyle(color: Colors.black54, fontSize: 12)),
          Text(widget.serialNo,
              style: const TextStyle(fontWeight: FontWeight.bold)),
          const Divider(),
          const Text('Wheel Position:',
              style: TextStyle(color: Colors.black54, fontSize: 12)),
          Text(
            _wheelPosition.isNotEmpty ? _wheelPosition : 'N/A',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          const Divider(),
          const Text('Last Inspection:',
              style: TextStyle(color: Colors.black54, fontSize: 12)),
          Text(
            _lastInspection.isNotEmpty ? _lastInspection : 'N/A',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _sectionBox(
      {required String title, required List<Widget> children}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(
                  fontWeight: FontWeight.bold, fontSize: 14)),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }

  // ✅ readOnly support added
  Widget _stepperRow({
    required String label,
    required double value,
    required String unit,
    required VoidCallback onDec,
    required VoidCallback onInc,
    bool readOnly = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 13)),
        const SizedBox(height: 6),
        Row(
          children: [
            GestureDetector(
              onTap: readOnly ? null : onDec,
              child: Container(
                width: 48,
                height: 48,
                color: readOnly ? Colors.grey.shade300 : Colors.red,
                child: Icon(Icons.remove,
                    color: readOnly ? Colors.grey : Colors.white),
              ),
            ),
            Expanded(
              child: Container(
                height: 48,
                color: readOnly ? Colors.grey.shade100 : Colors.white,
                child: Center(
                  child: Text(
                    '${value.toInt()} $unit',
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w500),
                  ),
                ),
              ),
            ),
            GestureDetector(
              onTap: readOnly ? null : onInc,
              child: Container(
                width: 48,
                height: 48,
                color: readOnly ? Colors.grey.shade300 : Colors.red,
                child: Icon(Icons.add,
                    color: readOnly ? Colors.grey : Colors.white),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ✅ Read-only chip for old conditions
  Widget _readOnlyChip(String value) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        value.isNotEmpty ? value : '—',
        style: const TextStyle(fontSize: 14),
      ),
    );
  }

  Widget _dropdownField({
    required String? value,
    required List<String> items,
    required void Function(String?) onChanged,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: DropdownButton<String>(
        value: (value != null && items.contains(value)) ? value : null,
        hint: const Text('Select...'),
        isExpanded: true,
        underline: const SizedBox(),
        icon: const Icon(Icons.search),
        items: items
            .map((e) => DropdownMenuItem(value: e, child: Text(e)))
            .toList(),
        onChanged: onChanged,
      ),
    );
  }

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 4),
      child: Text(text,
          style: const TextStyle(
              fontSize: 13, fontWeight: FontWeight.w600)),
    );
  }
}