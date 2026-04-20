import 'package:emtrack/inspection/vehicle_inspe_model.dart';
import 'package:emtrack/views/inspect_tyre_view.dart';
import 'package:emtrack/views/search_install_view.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'dart:math';

class VehicleDiagram extends StatefulWidget {
  final RxList<InstalledTire> tires;
  final int vehicleId;
  final String vehicleNumber;
  final String axleConfig;

  const VehicleDiagram({
    super.key,
    required this.tires,
    required this.vehicleId,
    required this.vehicleNumber,
    this.axleConfig = "22",
  });

  @override
  State<VehicleDiagram> createState() => _VehicleDiagramState();

  static Widget _value(String l, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Text(
        '$l   $v',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  static Widget _percent(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  static Widget _serial(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.blue, width: 1.4),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.blue,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _VehicleDiagramState extends State<VehicleDiagram> {
  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final tires = widget.tires;

      InstalledTire? findTire(String position) {
        return tires.firstWhereOrNull((t) => t.wheelPosition == position);
      }

      // ✅ empty axleConfig ke liye "22" fallback
      final String safeConfig = widget.axleConfig.trim().isNotEmpty
          ? widget.axleConfig
          : "22";

      // axleConfig ke digits — "24" = [2, 4], "222" = [2, 2, 2]
      final List<int> axleDigits = safeConfig
          .split('')
          .where((c) => RegExp(r'[0-9]').hasMatch(c))
          .map((c) => int.tryParse(c) ?? 2)
          .toList();

      final int axleCount = axleDigits.length.clamp(1, 6);

      // ✅ dual axle (4 tires) ke liye height zyada chahiye
      double totalHeight = 0;
      for (int i = 0; i < axleCount; i++) {
        totalHeight += axleDigits[i] == 4 ? 300 : 250;
        if (i < axleCount - 1) totalHeight += 48;
      }

      return Stack(
        children: [
          // ── Center vertical axle line ──
          Padding(
            padding: const EdgeInsets.only(top: 110.0),
            child: Align(
              alignment: Alignment.center,
              child: Container(
                width: 10,
                height: totalHeight,
                decoration: BoxDecoration(
                  color: Colors.grey.shade600,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),

          // ── Axle rows ──
          Column(
            children: [
              const SizedBox(height: 15),
              for (int i = 0; i < axleCount; i++) ...[
                _buildAxleRow(
                  axleNo: "${i + 1}",
                  tireCount: axleDigits[i],
                  findTire: findTire,
                ),
                if (i < axleCount - 1) const SizedBox(height: 48),
              ],
            ],
          ),
        ],
      );
    });
  }

  // ✅ axle digit ke hisaab se single ya dual row banao
  Widget _buildAxleRow({
    required String axleNo,
    required int tireCount,
    required InstalledTire? Function(String) findTire,
  }) {
    if (tireCount == 4) {
      // Dual tires: LO, LI | RI, RO
      return _dualAxleRow(axleNo: axleNo, findTire: findTire);
    } else {
      // Single tires: L | R
      return _singleAxleRow(axleNo: axleNo, findTire: findTire);
    }
  }

  // ── Single axle row: 1L, 1R ──────────────────────────────────────────────
  Widget _singleAxleRow({
    required String axleNo,
    required InstalledTire? Function(String) findTire,
  }) {
    final left  = findTire("${axleNo}L");
    final right = findTire("${axleNo}R");

    return SizedBox(
      height: 250,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // horizontal axle bar
          Align(
            alignment: Alignment.center,
            child: Container(
              width: MediaQuery.of(context).size.width * 0.5,
              height: 10,
              decoration: BoxDecoration(
                color: Colors.grey.shade600,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              left != null
                  ? _tyre(left)
                  : _emptyTyreBox(axleNo: axleNo, side: 'L'),
              _axleCircle(axleNo),
              right != null
                  ? _tyre(right)
                  : _emptyTyreBox(axleNo: axleNo, side: 'R'),
            ],
          ),
        ],
      ),
    );
  }

  // ── Dual axle row: 2LO, 2LI | 2RI, 2RO ─────────────────────────────────
  Widget _dualAxleRow({
    required String axleNo,
    required InstalledTire? Function(String) findTire,
  }) {
    final lo = findTire("${axleNo}LO");
    final li = findTire("${axleNo}LI");
    final ri = findTire("${axleNo}RI");
    final ro = findTire("${axleNo}RO");

    return SizedBox(
      height: 300,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // horizontal axle bar
          Align(
            alignment: Alignment.center,
            child: Container(
              width: MediaQuery.of(context).size.width * 0.5,
              height: 10,
              decoration: BoxDecoration(
                color: Colors.grey.shade600,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Left side: LO + LI
              Row(
                children: [
                  lo != null
                      ? _tyre(lo)
                      : _emptyTyreBox(axleNo: axleNo, side: 'LO'),
                  const SizedBox(width: 4),
                  li != null
                      ? _tyre(li)
                      : _emptyTyreBox(axleNo: axleNo, side: 'LI'),
                ],
              ),
              _axleCircle(axleNo),
              // Right side: RI + RO
              Row(
                children: [
                  ri != null
                      ? _tyre(ri)
                      : _emptyTyreBox(axleNo: axleNo, side: 'RI'),
                  const SizedBox(width: 4),
                  ro != null
                      ? _tyre(ro)
                      : _emptyTyreBox(axleNo: axleNo, side: 'RO'),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Axle center circle ───────────────────────────────────────────────────
  Widget _axleCircle(String axleNo) {
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.grey.shade800,
      ),
      alignment: Alignment.center,
      child: Text(
        axleNo,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  // ── Empty tire box ───────────────────────────────────────────────────────
  Widget _emptyTyreBox({required String axleNo, required String side}) {
    return InkWell(
      onTap: () {
        Get.to(
              () => SearchInstallView(),
          arguments: {
            "vehicleNumber": widget.vehicleNumber,
            "vehicleId":     widget.vehicleId,
            "wheelPosition": "$axleNo$side", // ✅ "1L", "2LO", "2LI" etc
          },
        );
      },
      child: Container(
        width: 72, // ✅ dual mein thoda chota
        height: 160,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade500, width: 2),
        ),
        alignment: Alignment.center,
        child: Text(
          side, // ✅ position label dikhao — L, R, LO, LI, RI, RO
          style: TextStyle(
            color: Colors.grey.shade600,
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  // ── Installed tire widget ─────────────────────────────────────────────────
  Widget _tyre(InstalledTire tire) {
    final percent = (tire.percentageWorn ?? 0).toInt();

    Color borderColor;
    if (percent >= 75) {
      borderColor = Colors.red;
    } else if (percent >= 50) {
      borderColor = Colors.orange;
    } else if (percent >= 25) {
      borderColor = Colors.yellow;
    } else {
      borderColor = Colors.green;
    }

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => Get.to(() => InspectTyreView(), arguments: tire),
      child: Column(
        children: [
          VehicleDiagram._serial(tire.tireSerialNo ?? ""),
          const SizedBox(height: 10),
          Container(
            width: 92,
            height: 160,
            decoration: BoxDecoration(
              image: const DecorationImage(
                image: AssetImage("assets/images/tirebackground.jpg"),
                fit: BoxFit.cover,
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor, width: 4),
            ),
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Column(
              children: [
                VehicleDiagram._percent("$percent%", borderColor),
                const SizedBox(height: 10),
                VehicleDiagram._value('P',  tire.currentPressure?.toString() ?? ''),
                VehicleDiagram._value('To', tire.outsideTread?.toString() ?? ''),
                VehicleDiagram._value('Ti', tire.insideTread?.toString() ?? ''),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            "${tire.currentMiles ?? ''} Miles\n${tire.currentHours ?? ''} hrs",
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
          ),
        ],
      ),
    );
  }
}