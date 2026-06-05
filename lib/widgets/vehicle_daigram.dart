import 'package:emtrack/controllers/home_controller.dart';
import 'package:emtrack/inspection/vehicle_inspe_controller.dart';
import 'package:emtrack/inspection/vehicle_inspe_model.dart';
import 'package:emtrack/services/role_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:emtrack/views/inspect_tyre_view.dart';
import 'package:emtrack/views/search_install_view.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/preferences_controller.dart'; // ✅ Preferences link check
import '../utils/local_helper.dart';
import '../utils/mesurment_helper_class.dart';
import '../utils/secure_storage.dart'; // ✅ noOfTreadDepthReadings ke liye

// ─────────────────────────────────────────────────────────────────────────────
//  Design tokens
// ─────────────────────────────────────────────────────────────────────────────
const _kShaftColor = Color(0xFF4A4A5A);
const _kShaftW = 8.0;
const _kAxleCircleD = 44.0;
const _kAxleLineMaxW = 90.0;
const _kAxleGap = 6.0;
const _kSegH = 52.0;

// Single tyre — wider & taller
const _kTyreW = 88.0;
const _kTyreH = 170.0;
const _kTyreR = 16.0;
const _kBorderW = 4.5;

// Dual tyre — wider
const _kDualW = 68.0;
const _kDualH = 130.0;
const _kDualR = 12.0;
const _kDualBW = 3.5;

// ─────────────────────────────────────────────────────────────────────────────
//  Helpers
// ─────────────────────────────────────────────────────────────────────────────
Color _wornColor(int pct) {
  if (pct >= 75) return const Color(0xFFEF4444);
  if (pct >= 50) return const Color(0xFFF97316);
  if (pct >= 25) return const Color(0xFFEAB308);
  return const Color(0xFF22C55E);
}

// ✅ NEW HELPER: Universal Pressure Conversion Formula Engine
double _convertPressure(double psiValue, String unit) {
  switch (unit.toUpperCase()) {
    case 'KPA':
      return psiValue * 6.89476;
    case 'BAR':
      return psiValue * 0.0689476;
    case 'PSI':
    default:
      return psiValue;
  }
}

String _fmt(dynamic val, {String? unitType}) {
  if (val == null) return '';
  final d = double.tryParse(val.toString());
  if (d == null) return val.toString();

  if (d == d.truncateToDouble()) return d.toInt().toString();

  // BAR fields require fine decimals (2 decimal places), others look better with 1
  final int fractionDigits = (unitType?.toUpperCase() == 'BAR') ? 2 : 1;
  final s = d.toStringAsFixed(fractionDigits);
  return s.contains('.')
      ? s.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '')
      : s;
}

// ─────────────────────────────────────────────────────────────────────────────
//  VehicleDiagram
// ─────────────────────────────────────────────────────────────────────────────
class VehicleDiagram extends StatefulWidget {
  final RxList<InstalledTire> tires;
  final int vehicleId;
  final String vehicleNumber;
  final String axleConfig;
  final bool isEditMode; // ✅ NEW

  const VehicleDiagram({
    super.key,
    required this.tires,
    required this.vehicleId,
    required this.vehicleNumber,
    this.axleConfig = '22',
    this.isEditMode = false, // ✅ default false — existing screens unaffected
  });

  @override
  State<VehicleDiagram> createState() => _VehicleDiagramState();
}

class _VehicleDiagramState extends State<VehicleDiagram> {
  String? _userRole;
  int _noOfTreadDepthReadings = 3; // default: Outside + Middle + Inside

  @override
  void initState() {
    super.initState();
    _loadUserRole();
    // ✅ FIX: noOfTreadDepthReadings load karo — same as InspectTyreController
    _noOfTreadDepthReadings = SecureStorage.getNoOfTreadDepthReadings();
  }

  Future<void> _loadUserRole() async {
    final role = await SecureStorage.getUserProfileRole();
    if (mounted) setState(() => _userRole = role ?? '');
  }

  bool get _canInstall {
    if (_userRole == null) return true;
    if (_userRole!.isEmpty) return true;
    return _userRole != RoleService.emtVo;
  }

  bool get _canInspect {
    if (_userRole == null) return true;
    if (_userRole!.isEmpty) return true;
    return _userRole != RoleService.emtVo;
  }

  List<int> get _axleDigits {
    final safe = widget.axleConfig.trim().isNotEmpty ? widget.axleConfig : '22';
    return safe
        .split('')
        .where((c) => RegExp(r'[0-9]').hasMatch(c))
        .map((c) => int.tryParse(c) ?? 2)
        .toList();
  }

  Future<void> _goInspect(InstalledTire tire) async {
    final result = await Get.to(() => InspectTyreView(), arguments: tire);
    if (result == true) {
      if (Get.isRegistered<HomeController>()) {
        Get.find<HomeController>().refreshCounts();
      }
      if (Get.isRegistered<VehicleInspeController>()) {
        Get.find<VehicleInspeController>().fetchInspectionData();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final tires = widget.tires.toList();
      final digits = _axleDigits;
      final axleCount = digits.length.clamp(1, 10);
      final distLabel = MeasurementHelper.distanceLabel;

      InstalledTire? find(String pos) =>
          tires.firstWhereOrNull((t) => t.wheelPosition == pos);

      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const _LRHeader(),
          const SizedBox(height: 8),
          for (int i = 0; i < axleCount; i++) ...[
            _buildRow(axleNo: i + 1, tireCount: digits[i], find: find, noOfTreadDepthReadings: _noOfTreadDepthReadings),
            if (i < axleCount - 1) const _ShaftSegment(),
          ],
          const SizedBox(height: 16),
          const _WornLegend(),
        ],
      );
    });
  }

  Widget _buildRow({
    required int axleNo,
    required int tireCount,
    required InstalledTire? Function(String) find,
    required int noOfTreadDepthReadings, // ✅ FIX: conditional tread display
  }) {
    if (tireCount == 4) {
      return _DualAxleRow(
        axleNo: axleNo,
        find: find,
        canInstall: _canInstall,
        canInspect: _canInspect,
        userRole: _userRole,
        vehicleId: widget.vehicleId,
        vehicleNumber: widget.vehicleNumber,
        onInspect: _goInspect,
        isEditMode: widget.isEditMode, // ✅ NEW
        noOfTreadDepthReadings: noOfTreadDepthReadings, // ✅ FIX
      );
    }
    return _SingleAxleRow(
      axleNo: axleNo,
      find: find,
      canInstall: _canInstall,
      canInspect: _canInspect,
      userRole: _userRole,
      vehicleId: widget.vehicleId,
      vehicleNumber: widget.vehicleNumber,
      onInspect: _goInspect,
      isEditMode: widget.isEditMode, // ✅ NEW
      noOfTreadDepthReadings: noOfTreadDepthReadings, // ✅ FIX
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  L / R header
// ─────────────────────────────────────────────────────────────────────────────
class _LRHeader extends StatelessWidget {
  const _LRHeader();

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w700,
      color: Colors.black,
      letterSpacing: 1,
    );
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text('L', style: style),
          Text('R', style: style),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Vertical shaft segment
// ─────────────────────────────────────────────────────────────────────────────
class _ShaftSegment extends StatelessWidget {
  const _ShaftSegment();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: _kShaftW,
        height: _kSegH,
        decoration: BoxDecoration(
          color: _kShaftColor,
          borderRadius: BorderRadius.circular(4),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Worn % legend
// ─────────────────────────────────────────────────────────────────────────────
class _WornLegend extends StatelessWidget {
  const _WornLegend();

  @override
  Widget build(BuildContext context) {
    const items = [
      (Color(0xFF22C55E), '< 25%'),
      (Color(0xFFEAB308), '25–50%'),
      (Color(0xFFF97316), '50–75%'),
      (Color(0xFFEF4444), '> 75%'),
    ];
    return Wrap(
      spacing: 14,
      runSpacing: 6,
      alignment: WrapAlignment.center,
      children: items
          .map(
            (e) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: e.$1,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 4),
            Text(
              e.$2,
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
            ),
          ],
        ),
      )
          .toList(),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Axle circle
// ─────────────────────────────────────────────────────────────────────────────
class _AxleCircle extends StatelessWidget {
  final int axleNo;
  const _AxleCircle(this.axleNo);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: _kAxleCircleD,
      height: _kAxleCircleD,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: _kShaftColor,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.22),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Text(
        '$axleNo',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Horizontal axle bar
// ─────────────────────────────────────────────────────────────────────────────
class _AxleBar extends StatelessWidget {
  const _AxleBar();

  @override
  Widget build(BuildContext context) {
    return Flexible(
      child: Container(
        constraints: const BoxConstraints(maxWidth: _kAxleLineMaxW),
        height: _kShaftW,
        decoration: BoxDecoration(
          color: _kShaftColor,
          borderRadius: BorderRadius.circular(4),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  SINGLE AXLE ROW
// ─────────────────────────────────────────────────────────────────────────────
class _SingleAxleRow extends StatelessWidget {
  final int axleNo;
  final InstalledTire? Function(String) find;
  final bool canInstall, canInspect;
  final String? userRole;
  final int vehicleId;
  final String vehicleNumber;
  final Future<void> Function(InstalledTire) onInspect;
  final bool isEditMode; // ✅ NEW
  final int noOfTreadDepthReadings; // ✅ FIX

  const _SingleAxleRow({
    required this.axleNo,
    required this.find,
    required this.canInstall,
    required this.canInspect,
    required this.userRole,
    required this.vehicleId,
    required this.vehicleNumber,
    required this.onInspect,
    this.isEditMode = false, // ✅ NEW
    this.noOfTreadDepthReadings = 3, // ✅ FIX
  });

  @override
  Widget build(BuildContext context) {
    final L = find('${axleNo}L');
    final R = find('${axleNo}R');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          L != null
              ? _FilledTyre(
            tire: L,
            canInspect: canInspect,
            userRole: userRole,
            onTap: () => onInspect(L),
            noOfTreadDepthReadings: noOfTreadDepthReadings, // ✅ FIX
          )
              : _EmptyTyre(
            position: '${axleNo}L',
            canInstall: canInstall,
            userRole: userRole,
            vehicleId: vehicleId,
            vehicleNumber: vehicleNumber,
            isEditMode: isEditMode, // ✅ NEW
          ),
          const SizedBox(width: _kAxleGap),
          const _AxleBar(),
          _AxleCircle(axleNo),
          const _AxleBar(),
          const SizedBox(width: _kAxleGap),
          R != null
              ? _FilledTyre(
            tire: R,
            canInspect: canInspect,
            userRole: userRole,
            onTap: () => onInspect(R),
            noOfTreadDepthReadings: noOfTreadDepthReadings, // ✅ FIX
          )
              : _EmptyTyre(
            position: '${axleNo}R',
            canInstall: canInstall,
            userRole: userRole,
            vehicleId: vehicleId,
            vehicleNumber: vehicleNumber,
            isEditMode: isEditMode, // ✅ NEW
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  DUAL AXLE ROW
// ─────────────────────────────────────────────────────────────────────────────
class _DualAxleRow extends StatelessWidget {
  final int axleNo;
  final InstalledTire? Function(String) find;
  final bool canInstall, canInspect;
  final String? userRole;
  final int vehicleId;
  final String vehicleNumber;
  final Future<void> Function(InstalledTire) onInspect;
  final bool isEditMode; // ✅ NEW
  final int noOfTreadDepthReadings; // ✅ FIX

  const _DualAxleRow({
    required this.axleNo,
    required this.find,
    required this.canInstall,
    required this.canInspect,
    required this.userRole,
    required this.vehicleId,
    required this.vehicleNumber,
    required this.onInspect,
    this.isEditMode = false, // ✅ NEW
    this.noOfTreadDepthReadings = 3, // ✅ FIX
  });

  @override
  Widget build(BuildContext context) {
    final LO = find('${axleNo}LO');
    final LI = find('${axleNo}LI');
    final RI = find('${axleNo}RI');
    final RO = find('${axleNo}RO');

    Widget dualSlot(String pos, InstalledTire? t) => t != null
        ? _FilledTyreDual(
      tire: t,
      canInspect: canInspect,
      userRole: userRole,
      onTap: () => onInspect(t),
      noOfTreadDepthReadings: noOfTreadDepthReadings, // ✅ FIX
    )
        : _EmptyTyreDual(
      position: pos,
      canInstall: canInstall,
      userRole: userRole,
      vehicleId: vehicleId,
      vehicleNumber: vehicleNumber,
      isEditMode: isEditMode, // ✅ NEW
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              dualSlot('${axleNo}LO', LO),
              const SizedBox(width: 3),
              dualSlot('${axleNo}LI', LI),
            ],
          ),
          const SizedBox(width: _kAxleGap),
          const _AxleBar(),
          _AxleCircle(axleNo),
          const _AxleBar(),
          const SizedBox(width: _kAxleGap),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              dualSlot('${axleNo}RI', RI),
              const SizedBox(width: 3),
              dualSlot('${axleNo}RO', RO),
            ],
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  FILLED TYRE — single
// ─────────────────────────────────────────────────────────────────────────────
class _FilledTyre extends StatelessWidget {
  final InstalledTire tire;
  final bool canInspect;
  final String? userRole;
  final VoidCallback onTap;
  final int noOfTreadDepthReadings; // ✅ FIX

  const _FilledTyre({
    required this.tire,
    required this.canInspect,
    required this.userRole,
    required this.onTap,
    this.noOfTreadDepthReadings = 3, // ✅ FIX
  });

  @override
  Widget build(BuildContext context) {
    final pct = (tire.percentageWorn ?? 0).toInt();
    final bc = _wornColor(pct);
    final locked = userRole != null && !canInspect;
    final distLabel = MeasurementHelper.distanceLabel;

    // ✅ DYNAMIC UNIT BINDING: PreferencesController se target active pressure fetch karo
    String activeUnit = 'PSI';
    if (Get.isRegistered<PreferencesController>()) {
      activeUnit = Get.find<PreferencesController>().selectedPressure.value;
    }

    double convertedPressure = _convertPressure(
      tire.currentPressure ?? 0.0,
      activeUnit,
    );

    // ✅ FIX: Old app jaise conditional — noOfTreadDepthReadings ke basis pe
    // 1 = Only Middle (Tm)
    // 2 = Outside (To) + Inside (Ti)
    // 3 = Outside (To) + Middle (Tm) + Inside (Ti)
    final showOutside = noOfTreadDepthReadings == 2 || noOfTreadDepthReadings == 3;
    final showMiddle  = noOfTreadDepthReadings == 1 || noOfTreadDepthReadings == 3;
    final showInside  = noOfTreadDepthReadings == 2 || noOfTreadDepthReadings == 3;

    return GestureDetector(
      onTap: canInspect ? onTap : null,
      child: SizedBox(
        width: _kTyreW,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _SerialBadge(
              text: tire.tireSerialNo ?? '',
              maxWidth: _kTyreW,
              fontSize: 10,
            ),
            const SizedBox(height: 6),
            Container(
              width: _kTyreW,
              height: _kTyreH,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(_kTyreR),
                border: Border.all(color: bc, width: _kBorderW),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(_kTyreR - _kBorderW),
                child: Stack(
                  children: [
                    Container(
                      color: const Color(0xFF1A1A2E),
                      child: CustomPaint(
                        painter: _TyreTexture(),
                        size: const Size(_kTyreW, _kTyreH),
                      ),
                    ),
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            _PctChip(pct: pct, color: bc, fontSize: 12),
                            const SizedBox(height: 8),
                            _DataRow(
                              label: 'P',
                              value: _fmt(
                                convertedPressure,
                                unitType: activeUnit,
                              ), // ✅ CALCULATION FIX BINDED
                              fontSize: 11,
                            ),
                            const SizedBox(height: 4),
                            // ✅ FIX: Conditional tread display (same as old app)
                            if (showOutside) _DataRow(
                              label: 'To',
                              value: _fmt(tire.outsideTread),
                              fontSize: 11,
                            ),
                            if (showMiddle) _DataRow(
                              label: 'Tm',
                              value: _fmt(tire.middleTread),
                              fontSize: 11,
                            ),
                            if (showInside) ...[
                              const SizedBox(height: 4),
                              _DataRow(
                                label: 'Ti',
                                value: _fmt(tire.insideTread),
                                fontSize: 11,
                              ),
                            ],
                            if (locked) ...[
                              const SizedBox(height: 8),
                              const Icon(
                                Icons.lock,
                                size: 13,
                                color: Colors.white54,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${_fmt(tire.currentMiles)} $distLabel\n${_fmt(tire.currentHours)} hrs',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 10,
                color: Colors.black,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  FILLED TYRE — dual
// ─────────────────────────────────────────────────────────────────────────────
class _FilledTyreDual extends StatelessWidget {
  final InstalledTire tire;
  final bool canInspect;
  final String? userRole;
  final VoidCallback onTap;
  final int noOfTreadDepthReadings; // ✅ FIX

  const _FilledTyreDual({
    required this.tire,
    required this.canInspect,
    required this.userRole,
    required this.onTap,
    this.noOfTreadDepthReadings = 3, // ✅ FIX
  });

  @override
  Widget build(BuildContext context) {
    final pct = (tire.percentageWorn ?? 0).toInt();
    final bc = _wornColor(pct);
    final locked = userRole != null && !canInspect;
    final label = MeasurementHelper.distanceLabel; // 'KM' ya 'Miles'

    // ✅ DYNAMIC UNIT BINDING: PreferencesController se target active pressure fetch karo
    String activeUnit = 'PSI';
    if (Get.isRegistered<PreferencesController>()) {
      activeUnit = Get.find<PreferencesController>().selectedPressure.value;
    }

    double convertedPressure = _convertPressure(
      tire.currentPressure ?? 0.0,
      activeUnit,
    );

    // ✅ FIX: Old app jaise conditional (same logic as _FilledTyre)
    final showOutside = noOfTreadDepthReadings == 2 || noOfTreadDepthReadings == 3;
    final showMiddle  = noOfTreadDepthReadings == 1 || noOfTreadDepthReadings == 3;
    final showInside  = noOfTreadDepthReadings == 2 || noOfTreadDepthReadings == 3;

    return GestureDetector(
      onTap: canInspect ? onTap : null,
      child: SizedBox(
        width: _kDualW,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _SerialBadge(
              text: tire.tireSerialNo ?? '',
              maxWidth: _kDualW,
              fontSize: 8,
            ),
            const SizedBox(height: 4),
            Container(
              width: _kDualW,
              height: _kDualH,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(_kDualR),
                border: Border.all(color: bc, width: _kDualBW),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(_kDualR - _kDualBW),
                child: Stack(
                  children: [
                    Container(
                      color: const Color(0xFF1A1A2E),
                      child: CustomPaint(
                        painter: _TyreTexture(),
                        size: const Size(_kDualW, _kDualH),
                      ),
                    ),
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            _PctChip(pct: pct, color: bc, fontSize: 9),
                            const SizedBox(height: 5),
                            _DataRow(
                              label: 'P',
                              value: _fmt(
                                convertedPressure,
                                unitType: activeUnit,
                              ), // ✅ CALCULATION FIX BINDED
                              fontSize: 9,
                            ),
                            // ✅ FIX: Conditional tread — duplicate 'Ti' bug bhi fix hua
                            if (showOutside) ...[
                              const SizedBox(height: 3),
                              _DataRow(
                                label: 'To',
                                value: _fmt(tire.outsideTread),
                                fontSize: 9,
                              ),
                            ],
                            if (showMiddle) ...[
                              const SizedBox(height: 3),
                              _DataRow(
                                label: 'Tm',
                                value: _fmt(tire.middleTread),
                                fontSize: 9,
                              ),
                            ],
                            if (showInside) ...[
                              const SizedBox(height: 3),
                              _DataRow(
                                label: 'Ti',
                                value: _fmt(tire.insideTread),
                                fontSize: 9,
                              ),
                            ],
                            if (locked) ...[
                              const SizedBox(height: 4),
                              const Icon(
                                Icons.lock,
                                size: 10,
                                color: Colors.white54,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${_fmt(tire.currentMiles)} $label\n${_fmt(tire.currentHours)} hrs',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 8.5,
                color: Colors.grey.shade600,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  EMPTY TYRE — single
// ─────────────────────────────────────────────────────────────────────────────
class _EmptyTyre extends StatelessWidget {
  final String position;
  final bool canInstall;
  final String? userRole;
  final int vehicleId;
  final String vehicleNumber;
  final bool isEditMode; // ✅ NEW

  const _EmptyTyre({
    required this.position,
    required this.canInstall,
    required this.userRole,
    required this.vehicleId,
    required this.vehicleNumber,
    this.isEditMode = false, // ✅ NEW
  });

  @override
  Widget build(BuildContext context) {
    final locked = userRole != null && !canInstall;

    // ✅ Edit mode mein grey color, normal mode mein original logic
    final accentColor = isEditMode
        ? Colors.grey.shade400
        : (canInstall ? Colors.black.withOpacity(0.55) : Colors.grey.shade300);

    return GestureDetector(
      // ✅ Edit mode mein tap disable — install screen nahi jayega
      onTap: (!isEditMode && canInstall)
          ? () => Get.to(
            () => SearchInstallView(),
        arguments: {
          'vehicleNumber': vehicleNumber,
          'vehicleId': vehicleId,
          'wheelPosition': position,
        },
      )
          : null,
      child: SizedBox(
        width: _kTyreW,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              height: 22,
              child: Center(
                child: Text(
                  position,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: accentColor,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Container(
              width: _kTyreW,
              height: _kTyreH,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(_kTyreR),
                border: Border.all(color: accentColor, width: 1.8),
                color: isEditMode
                    ? Colors
                    .grey
                    .shade100 // ✅ Edit mode mein light grey bg
                    : Colors.white,
              ),
              child: Padding(
                padding: const EdgeInsets.all(4.0),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Icon(
                          // ✅ Edit mode mein alag icon
                          isEditMode
                              ? Icons.do_not_disturb_alt_outlined
                              : (locked
                              ? Icons.lock_outline
                              : Icons.add_circle_outline),
                          size: 28,
                          color: accentColor,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          // ✅ Edit mode mein "No Installed\nTyre"
                          isEditMode
                              ? 'No ${LocaleHelper.tyreName(context)}\nInstalled'
                              : (locked ? 'Locked' : ''),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: accentColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '— mi\n— h',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 10,
                color: Colors.transparent,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  EMPTY TYRE — dual
// ─────────────────────────────────────────────────────────────────────────────
class _EmptyTyreDual extends StatelessWidget {
  final String position;
  final bool canInstall;
  final String? userRole;
  final int vehicleId;
  final String vehicleNumber;
  final bool isEditMode; // ✅ NEW

  const _EmptyTyreDual({
    required this.position,
    required this.canInstall,
    required this.userRole,
    required this.vehicleId,
    required this.vehicleNumber,
    this.isEditMode = false, // ✅ NEW
  });

  @override
  Widget build(BuildContext context) {
    final locked = userRole != null && !canInstall;

    // ✅ Edit mode mein grey color
    final accentColor = isEditMode
        ? Colors.grey.shade400
        : Colors.black.withOpacity(0.55);

    return GestureDetector(
      // ✅ Edit mode mein tap disable
      onTap: (!isEditMode && canInstall)
          ? () => Get.to(
            () => SearchInstallView(),
        arguments: {
          'vehicleNumber': vehicleNumber,
          'vehicleId': vehicleId,
          'wheelPosition': position,
        },
      )
          : null,
      child: SizedBox(
        width: _kDualW,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              height: 20,
              child: Center(
                child: Text(
                  position,
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    color: accentColor,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Container(
              width: _kDualW,
              height: _kDualH,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(_kDualR),
                border: Border.all(color: accentColor, width: 1.5),
                color: isEditMode
                    ? Colors
                    .grey
                    .shade100 // ✅ Edit mode mein light grey bg
                    : accentColor.withOpacity(0.05),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2.0),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Icon(
                          // ✅ Edit mode mein alag icon
                          isEditMode
                              ? Icons.do_not_disturb_alt_outlined
                              : (locked
                              ? Icons.lock_outline
                              : Icons.add_circle_outline),
                          size: 20,
                          color: accentColor,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          // ✅ Edit mode mein "No Installed\nTyre"
                          isEditMode ? 'No ${LocaleHelper.tyreName(context)}\nInstalled' : (locked ? 'Locked' : ''),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                            color: accentColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '— mi\n— h',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 8.5,
                color: Colors.transparent,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Shared small widgets
// ─────────────────────────────────────────────────────────────────────────────

class _SerialBadge extends StatelessWidget {
  final String text;
  final double maxWidth;
  final double fontSize;
  const _SerialBadge({
    required this.text,
    required this.maxWidth,
    required this.fontSize,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: maxWidth,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.black, width: 1),
      ),
      child: Text(
        text,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w600,
          color: Colors.black,
        ),
      ),
    );
  }
}

class _PctChip extends StatelessWidget {
  final int pct;
  final Color color;
  final double fontSize;
  const _PctChip({
    required this.pct,
    required this.color,
    required this.fontSize,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: fontSize < 10 ? 6 : 10,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '$pct%',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: Colors.white,
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _DataRow extends StatelessWidget {
  final String label, value;
  final double fontSize;

  const _DataRow({
    required this.label,
    required this.value,
    required this.fontSize,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.white,
            fontSize: fontSize,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(width: 10),
        Text(
          value,
          style: TextStyle(
            color: Colors.white,
            fontSize: fontSize,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Tyre texture
// ─────────────────────────────────────────────────────────────────────────────
class _TyreTexture extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withOpacity(0.04)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    const step = 10.0;
    for (double d = -size.height; d < size.width + size.height; d += step) {
      canvas.drawLine(
        Offset(d, 0),
        Offset(d + size.height, size.height),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}