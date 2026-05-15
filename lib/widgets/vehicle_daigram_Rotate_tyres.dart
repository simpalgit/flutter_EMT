import 'package:flutter/material.dart';

import '../create_tyre/tyre_rotation_controller.dart';
import '../models/tyre_drag_data.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  Design tokens  (shared with vehicle_diagram.dart)
// ─────────────────────────────────────────────────────────────────────────────
const _kShaftColor   = Color(0xFF4A4A5A);
const _kShaftW       = 8.0;
const _kAxleCircleD  = 40.0;
const _kAxleLineMaxW = 110.0;
const _kAxleGap      = 8.0;
const _kSegH         = 52.0;

// Single tyre
const _kTyreW   = 72.0;
const _kTyreH   = 158.0;
const _kTyreR   = 14.0;
const _kBorderW = 4.0;

Color _wornColor(Color c) => c; // already resolved in model

// ─────────────────────────────────────────────────────────────────────────────
//  VehicleDiagramRotateTyres
// ─────────────────────────────────────────────────────────────────────────────
class VehicleDiagramRotateTyres extends StatefulWidget {
  const VehicleDiagramRotateTyres({super.key});

  @override
  State<VehicleDiagramRotateTyres> createState() =>
      _VehicleDiagramRotateTyresState();
}

class _VehicleDiagramRotateTyresState
    extends State<VehicleDiagramRotateTyres> {
  @override
  Widget build(BuildContext context) {
    final ctrl       = TyreRotationController.instance;
    final totalSlots = ctrl.tyres.length;
    final axleCount  = (totalSlots / 2).ceil();

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // ── L / R header ──────────────────────────────────────────────
        const _LRHeader(),
        const SizedBox(height: 8),

        // ── Axle rows ─────────────────────────────────────────────────
        for (int i = 0; i < axleCount; i++) ...[
          _axleRow(
            axleNo    : i + 1,
            leftIndex : i * 2,
            rightIndex: i * 2 + 1,
            totalSlots: totalSlots,
          ),
          if (i < axleCount - 1) const _ShaftSegment(),
        ],

        const SizedBox(height: 16),
        const _WornLegend(),
      ],
    );
  }

  // ── One axle row ──────────────────────────────────────────────────────────
  Widget _axleRow({
    required int axleNo,
    required int leftIndex,
    required int rightIndex,
    required int totalSlots,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          leftIndex  < totalSlots ? _tyreSlot(leftIndex)  : _emptySlot(),
          const SizedBox(width: _kAxleGap),
          const _AxleBar(),
          _AxleCircle(axleNo),
          const _AxleBar(),
          const SizedBox(width: _kAxleGap),
          rightIndex < totalSlots ? _tyreSlot(rightIndex) : _emptySlot(),
        ],
      ),
    );
  }

  // ── Drag-and-drop tyre slot ───────────────────────────────────────────────
  Widget _tyreSlot(int index) {
    final ctrl = TyreRotationController.instance;
    if (index >= ctrl.tyres.length) return _emptySlot();

    final data      = ctrl.tyres[index];
    final isPending = ctrl.isTirePendingApproval(index);

    return DragTarget<TyreDragData>(
      onWillAccept: (drag) {
        if (drag == null) return false;

        final isDraggedPending = drag.slotIndex != -1 &&
            ctrl.isTirePendingApproval(drag.slotIndex);

        if (isDraggedPending) {
          ScaffoldMessenger.of(context)
            ..clearSnackBars()
            ..showSnackBar(SnackBar(
              backgroundColor: Colors.orange.shade700,
              duration: const Duration(seconds: 3),
              content: const Row(children: [
                Icon(Icons.lock_outline, color: Colors.white),
                SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Tire Rotation Not Possible',
                          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                      Text("Since approval for this tire is still pending, it can't move.",
                          style: TextStyle(color: Colors.white, fontSize: 12)),
                    ],
                  ),
                ),
              ]),
            ));
          return false;
        }
        return drag.slotIndex != index;
      },
      onAccept: (drag) {
        setState(() {
          final c = TyreRotationController.instance;
          if (drag.slotIndex == -1) { c.placeFromBuffer(index); return; }
          c.tyres[index] != null ? c.swapTyres(drag.slotIndex, index) : c.moveTyre(drag.slotIndex, index);
        });
      },
      builder: (context, _, __) {
        if (data == null) return _emptySlot();

        return Draggable<TyreDragData>(
          data: TyreDragData(diagramIndex: 0, slotIndex: index),
          maxSimultaneousDrags: isPending ? 0 : 1,
          feedback: Material(
            color: Colors.transparent,
            child: _TyreCard(data: data, isPending: false, dragging: true),
          ),
          childWhenDragging: _emptySlot(),
          child: _TyreCard(data: data, isPending: isPending),
        );
      },
    );
  }

  Widget _emptySlot() => _EmptyRotateSlot();
}

// ─────────────────────────────────────────────────────────────────────────────
//  Tyre card — used in rotation diagram
// ─────────────────────────────────────────────────────────────────────────────
class _TyreCard extends StatelessWidget {
  final dynamic data;
  final bool isPending;
  final bool dragging;

  const _TyreCard({required this.data, required this.isPending, this.dragging = false});

  @override
  Widget build(BuildContext context) {
    final Color borderColor = isPending ? Colors.orange.shade600 : (data.borderColor as Color);
    final Color bodyColor   = dragging ? const Color(0xFF1E3A5F) : const Color(0xFF1A1A2E);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Pending badge
        if (isPending)
          Container(
            margin: const EdgeInsets.only(bottom: 4),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.orange.shade700,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock_outline, color: Colors.white, size: 11),
                SizedBox(width: 3),
                Text('Pending', style: TextStyle(color: Colors.white, fontSize: 10)),
              ],
            ),
          ),

        // Serial badge
        _SerialBadge(text: data.serial as String, fontSize: 10),
        const SizedBox(height: 6),

        // Tyre body
        Container(
          width: _kTyreW, height: _kTyreH,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(_kTyreR),
            border: Border.all(color: borderColor, width: isPending ? 3 : _kBorderW),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(_kTyreR - _kBorderW),
            child: Stack(children: [
              Container(
                color: bodyColor,
                child: CustomPaint(painter: _TyreTexture(), size: const Size(_kTyreW, _kTyreH)),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _PctChip(text: data.percent as String, color: data.percentColor as Color),
                    const SizedBox(height: 5),
                    _Val('P',  data.p  as String),
                    _Val('To', data.to as String),
                    _Val('Ti', data.ti as String),
                  ],
                ),
              ),
            ]),
          ),
        ),

        const SizedBox(height: 6),
        Text(
          data.miles as String,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 10, color: Colors.grey.shade600, height: 1.5),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Empty rotate slot (drag target placeholder)
// ─────────────────────────────────────────────────────────────────────────────
class _EmptyRotateSlot extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: _kTyreW, height: _kTyreH,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(_kTyreR),
        border: Border.all(
          color: const Color(0xFF3B82F6).withOpacity(0.35),
          width: 1.8,
        ),
      ),
      child: Center(
        child: Icon(
          Icons.swap_vert_rounded,
          size: 24,
          color: const Color(0xFF3B82F6).withOpacity(0.4),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Shared small widgets (same as vehicle_diagram.dart)
// ─────────────────────────────────────────────────────────────────────────────

class _LRHeader extends StatelessWidget {
  const _LRHeader();

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(
      fontSize: 15, fontWeight: FontWeight.w700,
      color: Color(0xFF3B82F6), letterSpacing: 1,
    );
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [Text('L', style: style), Text('R', style: style)],
      ),
    );
  }
}

class _ShaftSegment extends StatelessWidget {
  const _ShaftSegment();

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: _kShaftW, height: _kSegH,
      decoration: BoxDecoration(
        color: _kShaftColor,
        borderRadius: BorderRadius.circular(4),
      ),
    ),
  );
}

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
      spacing: 14, runSpacing: 6, alignment: WrapAlignment.center,
      children: items
          .map((e) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 10, height: 10,
          decoration: BoxDecoration(color: e.$1, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(e.$2, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
      ]))
          .toList(),
    );
  }
}

class _AxleCircle extends StatelessWidget {
  final int axleNo;
  const _AxleCircle(this.axleNo);

  @override
  Widget build(BuildContext context) => Container(
    width: _kAxleCircleD, height: _kAxleCircleD,
    decoration: BoxDecoration(
      shape: BoxShape.circle, color: _kShaftColor,
      boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.22), blurRadius: 6, offset: const Offset(0, 2))],
    ),
    alignment: Alignment.center,
    child: Text('$axleNo',
        style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
  );
}

class _AxleBar extends StatelessWidget {
  const _AxleBar();

  @override
  Widget build(BuildContext context) => Flexible(
    child: Container(
      constraints: const BoxConstraints(maxWidth: _kAxleLineMaxW),
      height: _kShaftW,
      decoration: BoxDecoration(color: _kShaftColor, borderRadius: BorderRadius.circular(4)),
    ),
  );
}

class _SerialBadge extends StatelessWidget {
  final String text;
  final double fontSize;
  const _SerialBadge({required this.text, required this.fontSize});

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(maxWidth: _kTyreW + 20),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: const Color(0xFF3B82F6), width: 1),
    ),
    child: Text(text,
        overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: fontSize, fontWeight: FontWeight.w600,
          color: const Color(0xFF3B82F6),
        )),
  );
}

class _PctChip extends StatelessWidget {
  final String text;
  final Color color;
  const _PctChip({required this.text, required this.color});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)),
    child: Text(text,
        style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
  );
}

class _Val extends StatelessWidget {
  final String label, value;
  const _Val(this.label, this.value);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 1.5),
    child: Text('$label  $value',
        style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w500)),
  );
}

class _TyreTexture extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withOpacity(0.04)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    const step = 10.0;
    for (double d = -size.height; d < size.width + size.height; d += step) {
      canvas.drawLine(Offset(d, 0), Offset(d + size.height, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}