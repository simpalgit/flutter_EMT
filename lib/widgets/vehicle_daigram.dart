import 'package:emtrack/inspection/vehicle_inspe_controller.dart';
import 'package:emtrack/inspection/vehicle_inspe_model.dart';
import 'package:emtrack/views/inspect_tyre_view.dart';
import 'package:emtrack/views/search_install_view.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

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

  String _clean(dynamic val) {
    if (val == null) return '';
    final d = double.tryParse(val.toString());
    if (d == null) return val.toString();
    return d == d.truncateToDouble() ? d.toInt().toString() : d.toString();
  }

  Color _borderColor(int percent) {
    if (percent >= 75) return Colors.red;
    if (percent >= 50) return Colors.orange;
    if (percent >= 25) return Colors.yellow;
    return Colors.green;
  }

  // =========================================================
  // Tire tap → InspectTyreView navigate karo
  //
  // result: true aane pe KUCH NAHI karna — kyunki InspectTyreController
  // submit() mein _updateParentTireLocally() already VehicleInspeController
  // ke tires[] mein directly update kar deta hai.
  // Obx() instantly re-render karta hai bina kisi server call ke.
  // =========================================================
  Future<void> _navigateToInspect(InstalledTire tire) async {
    await Get.to(
          () => InspectTyreView(),
      arguments: tire,
    );
    // No action needed — parent tires already updated locally in submit()
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final tires = widget.tires;

      InstalledTire? findTire(String position) {
        return tires.firstWhereOrNull((t) => t.wheelPosition == position);
      }

      final String safeConfig = widget.axleConfig.trim().isNotEmpty
          ? widget.axleConfig
          : "22";

      final List<int> axleDigits = safeConfig
          .split('')
          .where((c) => RegExp(r'[0-9]').hasMatch(c))
          .map((c) => int.tryParse(c) ?? 2)
          .toList();

      final int axleCount = axleDigits.length.clamp(1, 6);

      double totalBarHeight = 0;
      for (int i = 0; i < axleCount; i++) {
        final double rowH = axleDigits[i] == 4 ? 230.0 : 250.0;
        if (axleCount == 1) {
          totalBarHeight = 0;
        } else if (i == 0) {
          totalBarHeight += rowH / 2;
        } else if (i == axleCount - 1) {
          totalBarHeight += rowH / 2;
        } else {
          totalBarHeight += rowH;
        }
        if (i < axleCount - 1) totalBarHeight += 48;
      }

      final double firstRowH = axleDigits[0] == 4 ? 230.0 : 250.0;
      final double barTopOffset = 15.0 + (firstRowH / 2) - 5;

      return Stack(
        children: [
          if (axleCount > 1)
            Positioned(
              top: barTopOffset,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  width: 10,
                  height: totalBarHeight,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade600,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),

          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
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

  Widget _buildAxleRow({
    required String axleNo,
    required int tireCount,
    required InstalledTire? Function(String) findTire,
  }) {
    if (tireCount == 4) {
      return _dualAxleRow(axleNo: axleNo, findTire: findTire);
    } else {
      return _singleAxleRow(axleNo: axleNo, findTire: findTire);
    }
  }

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
          Center(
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
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              left  != null ? _tyre(left)  : _emptyTyreBox(axleNo: axleNo, side: 'L'),
              _axleCircle(axleNo),
              right != null ? _tyre(right) : _emptyTyreBox(axleNo: axleNo, side: 'R'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _dualAxleRow({
    required String axleNo,
    required InstalledTire? Function(String) findTire,
  }) {
    final lo = findTire("${axleNo}LO");
    final li = findTire("${axleNo}LI");
    final ri = findTire("${axleNo}RI");
    final ro = findTire("${axleNo}RO");

    return SizedBox(
      height: 230,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Center(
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
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  lo != null ? _tyreDual(lo) : _emptyTyreBoxDual(axleNo: axleNo, side: 'LO'),
                  const SizedBox(width: 4),
                  li != null ? _tyreDual(li) : _emptyTyreBoxDual(axleNo: axleNo, side: 'LI'),
                ],
              ),
              _axleCircle(axleNo),
              Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  ri != null ? _tyreDual(ri) : _emptyTyreBoxDual(axleNo: axleNo, side: 'RI'),
                  const SizedBox(width: 4),
                  ro != null ? _tyreDual(ro) : _emptyTyreBoxDual(axleNo: axleNo, side: 'RO'),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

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
        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _emptyTyreBox({required String axleNo, required String side}) {
    return InkWell(
      onTap: () => Get.to(
            () => SearchInstallView(),
        arguments: {
          "vehicleNumber": widget.vehicleNumber,
          "vehicleId":     widget.vehicleId,
          "wheelPosition": "$axleNo$side",
        },
      ),
      child: Container(
        width: 72,
        height: 160,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade500, width: 2),
        ),
        alignment: Alignment.center,
        child: Text(
          side,
          style: TextStyle(color: Colors.grey.shade600, fontWeight: FontWeight.bold, fontSize: 12),
        ),
      ),
    );
  }

  Widget _emptyTyreBoxDual({required String axleNo, required String side}) {
    return InkWell(
      onTap: () => Get.to(
            () => SearchInstallView(),
        arguments: {
          "vehicleNumber": widget.vehicleNumber,
          "vehicleId":     widget.vehicleId,
          "wheelPosition": "$axleNo$side",
        },
      ),
      child: Container(
        width: 60,
        height: 130,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.grey.shade500, width: 2),
        ),
        alignment: Alignment.center,
        child: Text(
          side,
          style: TextStyle(color: Colors.grey.shade600, fontWeight: FontWeight.bold, fontSize: 11),
        ),
      ),
    );
  }

  // =========================================================
  // _tyre: onTap → _navigateToInspect (async, result-aware)
  // =========================================================
  Widget _tyre(InstalledTire tire) {
    final percent     = (tire.percentageWorn ?? 0).toInt();
    final borderColor = _borderColor(percent);

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      // ✅ FIX: async onTap — result pakad ke parent controller refresh karo
      onTap: () => _navigateToInspect(tire),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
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
                VehicleDiagram._value('P',  _clean(tire.currentPressure)),
                VehicleDiagram._value('To', _clean(tire.outsideTread)),
                VehicleDiagram._value('Ti', _clean(tire.insideTread)),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            "${_clean(tire.currentMiles)} Miles\n${_clean(tire.currentHours)} hrs",
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // _tyreDual: onTap → _navigateToInspect (async, result-aware)
  // =========================================================
  Widget _tyreDual(InstalledTire tire) {
    final percent     = (tire.percentageWorn ?? 0).toInt();
    final borderColor = _borderColor(percent);

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      // ✅ FIX: async onTap — result pakad ke parent controller refresh karo
      onTap: () => _navigateToInspect(tire),
      child: SizedBox(
        width: 60,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 60,
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.blue, width: 1.2),
              ),
              child: Text(
                tire.tireSerialNo ?? "",
                style: const TextStyle(
                  color: Colors.blue,
                  fontSize: 8,
                  fontWeight: FontWeight.w600,
                ),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 5),
            Container(
              width: 60,
              height: 130,
              decoration: BoxDecoration(
                image: const DecorationImage(
                  image: AssetImage("assets/images/tirebackground.jpg"),
                  fit: BoxFit.cover,
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: borderColor, width: 3),
              ),
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                    decoration: BoxDecoration(
                      color: borderColor,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      "$percent%",
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 10,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  _dualValue('P',  _clean(tire.currentPressure)),
                  _dualValue('To', _clean(tire.outsideTread)),
                  _dualValue('Ti', _clean(tire.insideTread)),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              "${_clean(tire.currentMiles)} Miles\n${_clean(tire.currentHours)} hrs",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 9, color: Colors.grey.shade700),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dualValue(String label, String val) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Text(
        '$label $val',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}