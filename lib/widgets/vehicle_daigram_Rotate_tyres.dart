import 'package:emtrack/color/app_color.dart';
import 'package:flutter/material.dart';

import '../create_tyre/tyre_rotation_controller.dart';
import '../models/tyre_drag_data.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  Design tokens
// ─────────────────────────────────────────────────────────────────────────────
const _kShaftColor    = Color(0xFF4A4A5A);
const _kShaftW        = 8.0;
const _kAxleCircleD   = 44.0;
const _kAxleLineMaxW  = 90.0;
const _kAxleGap       = 6.0;
const _kSegH          = 52.0;

const _kTyreW   = 88.0;
const _kTyreH   = 170.0;
const _kTyreR   = 16.0;
const _kBorderW = 4.5;

const _kDualW  = 68.0;
const _kDualH  = 130.0;
const _kDualR  = 12.0;
const _kDualBW = 3.5;

// Buffer heights — FIXED, never grows beyond this
const _kBufferEmptyH  = 115.0;
const _kBufferFilledH = 170.0;

// ─────────────────────────────────────────────────────────────────────────────
//  Helpers
// ─────────────────────────────────────────────────────────────────────────────
Color _wornColor(int pct) {
  if (pct >= 75) return const Color(0xFFEF4444);
  if (pct >= 50) return const Color(0xFFF97316);
  if (pct >= 25) return const Color(0xFFEAB308);
  return const Color(0xFF22C55E);
}

// ─────────────────────────────────────────────────────────────────────────────
//  VehicleDiagramRotateTyres
// ─────────────────────────────────────────────────────────────────────────────
class VehicleDiagramRotateTyres extends StatefulWidget {
  final GlobalKey? bufferAnchorKey;
  const VehicleDiagramRotateTyres({super.key, this.bufferAnchorKey});

  @override
  State<VehicleDiagramRotateTyres> createState() =>
      _VehicleDiagramRotateTyresState();
}

class _VehicleDiagramRotateTyresState
    extends State<VehicleDiagramRotateTyres> {
  List<int> get _axleDigits {
    final ctrl = TyreRotationController.instance;
    final cfg  = ctrl.axleConfig;
    if (cfg.trim().isEmpty) {
      return List.filled((ctrl.tyres.length / 2).ceil(), 2);
    }
    return cfg
        .split('')
        .where((c) => RegExp(r'[0-9]').hasMatch(c))
        .map((c) => int.tryParse(c) ?? 2)
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final digits    = _axleDigits;
    final axleCount = digits.length.clamp(1, 10);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 40.0),
          child: _LRHeader(),
        ),
        const SizedBox(height: 8),
        for (int i = 0; i < axleCount; i++) ...[
          _buildRow(axleIndex: i, tireCount: digits[i]),
          if (i < axleCount - 1) const _ShaftSegment(),
        ],
        const SizedBox(height: 16),
        const _WornLegend(),
      ],
    );
  }

  Widget _buildRow({required int axleIndex, required int tireCount}) {
    if (tireCount == 4) {
      return _DualAxleRotateRow(
        axleNo: axleIndex + 1,
        onRefresh: () => setState(() {}),
      );
    }
    return _SingleAxleRotateRow(
      axleNo: axleIndex + 1,
      bufferAnchorKey: axleIndex == 0 ? widget.bufferAnchorKey : null,
      onRefresh: () => setState(() {}),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  SINGLE AXLE ROW
// ─────────────────────────────────────────────────────────────────────────────
class _SingleAxleRotateRow extends StatelessWidget {
  final int axleNo;
  final VoidCallback onRefresh;
  final GlobalKey? bufferAnchorKey;

  const _SingleAxleRotateRow({
    required this.axleNo,
    required this.onRefresh,
    this.bufferAnchorKey,
  });

  @override
  Widget build(BuildContext context) {
    final ctrl = TyreRotationController.instance;
    final iL   = ctrl.slotIndexForPosition('${axleNo}L');
    final iR   = ctrl.slotIndexForPosition('${axleNo}R');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const SizedBox(width: 84),
          _RotateTyreSlot(
            slotIndex: iL,
            width: _kDualW, height: _kDualH,
            radius: _kDualR, borderW: _kDualBW,
            isDual: true, onRefresh: onRefresh,
          ),
          const SizedBox(width: _kAxleGap),
          const _AxleBar(),
          _AxleCircle(axleNo),
          const _AxleBar(),
          const SizedBox(width: _kAxleGap),
          _RotateTyreSlot(
            slotIndex: iR,
            width: _kDualW, height: _kDualH,
            radius: _kDualR, borderW: _kDualBW,
            isDual: true, onRefresh: onRefresh,
          ),
          if (axleNo == 1) ...[
            const Spacer(),
            SizedBox(
              key: bufferAnchorKey,
              width: _kDualW,
              height: _kBufferFilledH,
            ),
            const SizedBox(width: 16),
          ],
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  DUAL AXLE ROW
// ─────────────────────────────────────────────────────────────────────────────
class _DualAxleRotateRow extends StatelessWidget {
  final int axleNo;
  final VoidCallback onRefresh;

  const _DualAxleRotateRow({required this.axleNo, required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    final ctrl = TyreRotationController.instance;
    final iLO  = ctrl.slotIndexForPosition('${axleNo}LO');
    final iLI  = ctrl.slotIndexForPosition('${axleNo}LI');
    final iRI  = ctrl.slotIndexForPosition('${axleNo}RI');
    final iRO  = ctrl.slotIndexForPosition('${axleNo}RO');

    Widget slot(int i) => _RotateTyreSlot(
      slotIndex: i,
      width: _kDualW, height: _kDualH,
      radius: _kDualR, borderW: _kDualBW,
      isDual: true, onRefresh: onRefresh,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const SizedBox(width: 10),
          Row(mainAxisSize: MainAxisSize.min,
              children: [slot(iLO), const SizedBox(width: 3), slot(iLI)]),
          const SizedBox(width: _kAxleGap),
          const _AxleBar(),
          _AxleCircle(axleNo),
          const _AxleBar(),
          const SizedBox(width: _kAxleGap),
          Row(mainAxisSize: MainAxisSize.min,
              children: [slot(iRI), const SizedBox(width: 3), slot(iRO)]),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  _RotateTyreSlot
// ─────────────────────────────────────────────────────────────────────────────
class _RotateTyreSlot extends StatelessWidget {
  final int slotIndex;
  final double width, height, radius, borderW;
  final bool isDual;
  final VoidCallback onRefresh;

  const _RotateTyreSlot({
    required this.slotIndex,
    required this.width, required this.height,
    required this.radius, required this.borderW,
    required this.isDual, required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final ctrl = TyreRotationController.instance;

    if (slotIndex < 0 || slotIndex >= ctrl.tyres.length) {
      return _EmptyRotateSlot(
          width: width, height: height, radius: radius, hovered: false);
    }

    final data      = ctrl.tyres[slotIndex];
    final isPending = ctrl.isTirePendingApproval(slotIndex);

    return DragTarget<TyreDragData>(
      onWillAccept: (drag) {
        if (drag == null) return false;
        final isDraggedPending =
            drag.slotIndex != -1 &&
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
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.white)),
                      Text(
                          "Since approval for this tire is still pending, it can't move.",
                          style:
                          TextStyle(color: Colors.white, fontSize: 12)),
                    ],
                  ),
                ),
              ]),
            ));
          return false;
        }
        return drag.slotIndex != slotIndex;
      },
      onAccept: (drag) {
        final c = TyreRotationController.instance;
        if (drag.slotIndex == -1) {
          c.placeFromBuffer(slotIndex);
        } else if (c.tyres[slotIndex] != null) {
          c.swapTyres(drag.slotIndex, slotIndex);
        } else {
          c.moveTyre(drag.slotIndex, slotIndex);
        }
        onRefresh();
      },
      builder: (ctx, candidateData, _) {
        final hovered = candidateData.isNotEmpty;
        if (data == null) {
          return _EmptyRotateSlot(
              width: width, height: height, radius: radius, hovered: hovered);
        }
        return Draggable<TyreDragData>(
          data: TyreDragData(diagramIndex: 0, slotIndex: slotIndex),
          maxSimultaneousDrags: isPending ? 0 : 1,
          feedback: Material(
            color: Colors.transparent,
            child: _FilledRotateTyre(
              data: data, isPending: isPending, dragging: true,
              width: width, height: height, radius: radius,
              borderW: borderW, isDual: isDual,
            ),
          ),
          childWhenDragging: _EmptyRotateSlot(
              width: width, height: height, radius: radius,
              hovered: false, placeholder: true),
          child: _FilledRotateTyre(
            data: data, isPending: isPending, dragging: false,
            width: width, height: height, radius: radius,
            borderW: borderW, isDual: isDual,
          ),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  _FilledRotateTyre
// ─────────────────────────────────────────────────────────────────────────────
class _FilledRotateTyre extends StatelessWidget {
  final dynamic data;
  final bool isPending, dragging;
  final double width, height, radius, borderW;
  final bool isDual;

  const _FilledRotateTyre({
    required this.data, required this.isPending, required this.dragging,
    required this.width, required this.height, required this.radius,
    required this.borderW, required this.isDual,
  });

  int get _wornPct {
    final s = (data.percent as String).replaceAll('%', '');
    return int.tryParse(s) ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    final pct       = _wornPct;
    final bc        = isPending ? Colors.orange.shade600 : _wornColor(pct);
    final bodyColor = dragging
        ? const Color(0xFF1E3A5F)
        : const Color(0xFF1A1A2E);
    final fontSize  = isDual ? 9.0 : 11.0;

    return SizedBox(
      width: width,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (isPending)
            Container(
              margin: const EdgeInsets.only(bottom: 3),
              padding:
              const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                  color: Colors.orange.shade700,
                  borderRadius: BorderRadius.circular(6)),
              child: const Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.lock_outline, color: Colors.white, size: 10),
                SizedBox(width: 2),
                Text('Pending',
                    style: TextStyle(color: Colors.white, fontSize: 9)),
              ]),
            )
          else
            const SizedBox.shrink(),
          _SerialBadge(
              text: data.serial as String,
              maxWidth: width,
              fontSize: isDual ? 8.0 : 10.0),
          const SizedBox(height: 6),
          Container(
            width: width,
            height: height,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              border:
              Border.all(color: bc, width: isPending ? 3.0 : borderW),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(radius - borderW),
              child: Stack(children: [
                Container(
                  color: bodyColor,
                  child: CustomPaint(
                      painter: _TyreTexture(),
                      size: Size(width, height)),
                ),
                Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                        horizontal: isDual ? 4 : 8),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _PctChip(
                            pct: pct,
                            color: bc,
                            fontSize: isDual ? 9.0 : 12.0),
                        SizedBox(height: isDual ? 4 : 8),
                        _DataRow(
                            label: 'P',
                            value: data.p as String,
                            fontSize: fontSize),
                        SizedBox(height: isDual ? 2 : 4),
                        _DataRow(
                            label: 'To',
                            value: data.to as String,
                            fontSize: fontSize),
                        SizedBox(height: isDual ? 2 : 4),
                        _DataRow(
                            label: 'Ti',
                            value: data.ti as String,
                            fontSize: fontSize),
                        if (isPending) ...[
                          SizedBox(height: isDual ? 4 : 8),
                          const Icon(Icons.lock,
                              size: 13, color: Colors.white54),
                        ],
                      ],
                    ),
                  ),
                ),
              ]),
            ),
          ),
          SizedBox(height: isDual ? 4 : 6),
          Text(
            data.miles as String,
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: isDual ? 8.0 : 10,
                color: Colors.grey.shade600,
                height: 1.5),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  _EmptyRotateSlot
// ─────────────────────────────────────────────────────────────────────────────
class _EmptyRotateSlot extends StatelessWidget {
  final double width, height, radius;
  final bool hovered;
  final bool placeholder;

  const _EmptyRotateSlot({
    required this.width, required this.height,
    required this.radius, required this.hovered,
    this.placeholder = false,
  });

  @override
  Widget build(BuildContext context) {
    final accent = hovered
        ? Colors.black.withOpacity(0.65)
        : Colors.black.withOpacity(0.25);

    return SizedBox(
      width: width,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 22 + 6),
          Container(
            width: width,
            height: height,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(color: accent, width: 1.8),
              color: hovered
                  ? Colors.black.withOpacity(0.04)
                  : Colors.white,
            ),
            child: Center(
              child: placeholder
                  ? Icon(Icons.swap_vert_rounded, size: 26, color: accent)
                  : Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.add_circle_outline,
                    size: 28, color: accent),
                const SizedBox(height: 6),
                Text('Drop\nHere',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 10,
                        color: accent,
                        height: 1.3)),
              ]),
            ),
          ),
          const SizedBox(height: 6),
          const Text('—\n—',
              style: TextStyle(
                  fontSize: 10,
                  color: Colors.transparent,
                  height: 1.5)),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  RotateBufferBox — PERFECT FIXED HEIGHT, ZERO OVERFLOW
//
//  Strategy:
//  • AnimatedContainer: 115 (empty) → 215 (filled) — FIXED MAX, never grows
//  • clipBehavior: Clip.hardEdge — safety net, kuch bhi overflow ho clip ho
//  • Filled content:
//      Column(mainAxisSize: max) inside fixed-size Container
//      ├─ Serial badge     : fixed ~26px
//      ├─ SizedBox(5)
//      ├─ Expanded()       : remaining space sab le leta hai ← KEY
//      │   └─ Inner tyre with FittedBox content (zero overflow)
//      ├─ SizedBox(5)
//      └─ Miles text       : fixed ~14px, ellipsis agar lamba ho
// ─────────────────────────────────────────────────────────────────────────────
class RotateBufferBox extends StatefulWidget {
  const RotateBufferBox({super.key});

  @override
  State<RotateBufferBox> createState() => _RotateBufferBoxState();
}

class _RotateBufferBoxState extends State<RotateBufferBox> {
  @override
  Widget build(BuildContext context) {
    final ctrl    = TyreRotationController.instance;
    final tyre    = ctrl.bufferTyre;
    final isEmpty = tyre == null;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeInOut,
      width: _kDualW,
      height: isEmpty ? _kBufferEmptyH : _kBufferFilledH,
      // Safety net — agar kuch bhi overflow kare toh clip ho jaye
      clipBehavior: Clip.hardEdge,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(_kDualR),
      ),
      child: DragTarget<TyreDragData>(
        onWillAccept: (data) => isEmpty,
        onAccept: (data) {
          if (data.slotIndex == -1) return;
          setState(() => ctrl.moveToBuffer(data.slotIndex));
        },
        builder: (context, candidateData, _) {
          final hovered = candidateData.isNotEmpty;

          // ── EMPTY STATE ──────────────────────────────────────────────────
          if (isEmpty) {
            return Container(
              width: _kDualW,
              height: _kBufferEmptyH,
              decoration: BoxDecoration(
                color: hovered
                    ? AppColors.primary.withOpacity(0.06)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(_kDualR),
                border: Border.all(color: AppColors.primary, width: 1.5),
              ),
              alignment: Alignment.center,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.swap_vert_rounded,
                      size: 18,
                      color: AppColors.primary.withOpacity(0.75)),
                  const SizedBox(height: 4),
                  Text(
                    'Rotate\nTire\nPosition',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                      color: AppColors.primary,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            );
          }

          // ── FILLED STATE ─────────────────────────────────────────────────
          final pct = () {
            final s = (tyre.percent).replaceAll('%', '');
            return int.tryParse(s) ?? 0;
          }();
          final wornColor = _wornColor(pct);

          Widget buildContent(bool dragging) {
            return Container(
              // Explicit fixed size — AnimatedContainer ke andar fixed rehta hai
              width: _kDualW,
              height: _kBufferFilledH,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(_kDualR),
                border: Border.all(color: AppColors.primary, width: 1.5),
                color: (hovered && !dragging)
                    ? AppColors.primary.withOpacity(0.04)
                    : Colors.transparent,
              ),
              padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
              child: Column(
                // KEY: mainAxisSize.max — puri fixed height fill karta hai
                mainAxisSize: MainAxisSize.max,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [

                  // 1. Serial badge — ~26px
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 4, vertical: 3),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.black87, width: 1),
                    ),
                    child: Text(
                      tyre.serial,
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 8,
                        fontWeight: FontWeight.w600,
                        color: Colors.black,
                      ),
                    ),
                  ),

                  const SizedBox(height: 5),

                  // 2. Inner tyre — Expanded grabs ALL remaining space
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        borderRadius:
                        BorderRadius.circular(_kDualR - 2),
                        border:
                        Border.all(color: wornColor, width: 1.5),
                      ),
                      child: ClipRRect(
                        borderRadius:
                        BorderRadius.circular(_kDualR - 3.5),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            // Background + diagonal texture
                            Container(
                              color: dragging
                                  ? const Color(0xFF1E3A5F)
                                  : const Color(0xFF1A1A2E),
                              child: CustomPaint(
                                painter: _TyreTexture(),
                              ),
                            ),
                            // FittedBox — content kabhi bhi overflow nahi karega
                            Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Padding(
                                  padding: const EdgeInsets.all(6),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _PctChip(
                                        pct: pct,
                                        color: wornColor,
                                        fontSize: 9,
                                      ),
                                      const SizedBox(height: 5),
                                      _DataRow(
                                        label: 'P',
                                        value: tyre.p as String,
                                        fontSize: 8.5,
                                      ),
                                      const SizedBox(height: 3),
                                      _DataRow(
                                        label: 'To',
                                        value: tyre.to,
                                        fontSize: 8.5,
                                      ),
                                      const SizedBox(height: 3),
                                      _DataRow(
                                        label: 'Ti',
                                        value: tyre.ti,
                                        fontSize: 8.5,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 5),

                  // 3. Miles — ~14px, ellipsis if too long
                  // Text(
                  //   tyre.miles,
                  //   textAlign: TextAlign.center,
                  //   maxLines: 1,
                  //   overflow: TextOverflow.ellipsis,
                  //   style: TextStyle(
                  //     fontSize: 8.0,
                  //     color: Colors.grey.shade600,
                  //     height: 1.3,
                  //   ),
                  // ),
                ],
              ),
            );
          }

          return Draggable<TyreDragData>(
            data: TyreDragData(diagramIndex: -1, slotIndex: -1),
            feedback: Material(
              color: Colors.transparent,
              // Feedback bhi same fixed size — drag preview perfect dikhega
              child: SizedBox(
                width: _kDualW,
                height: _kBufferFilledH,
                child: buildContent(true),
              ),
            ),
            onDragEnd: (_) => setState(() {}),
            child: buildContent(false),
          );
        },
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Shared small widgets
// ─────────────────────────────────────────────────────────────────────────────
class _LRHeader extends StatelessWidget {
  const _LRHeader();

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w800,
        color: Color(0xFF0045A2),
        letterSpacing: 1);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: const [Text('L', style: style), Text('R', style: style)],
    );
  }
}

class _ShaftSegment extends StatelessWidget {
  const _ShaftSegment();

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: _kShaftW,
      height: _kSegH,
      margin: const EdgeInsets.only(right: 90),
      decoration: BoxDecoration(
          color: _kShaftColor,
          borderRadius: BorderRadius.circular(4)),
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
    return Padding(
      padding: const EdgeInsets.only(right: 40.0),
      child: Wrap(
        spacing: 14,
        runSpacing: 6,
        alignment: WrapAlignment.center,
        children: items
            .map((e) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                    color: e.$1, shape: BoxShape.circle)),
            const SizedBox(width: 4),
            Text(e.$2,
                style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade600)),
          ],
        ))
            .toList(),
      ),
    );
  }
}

class _AxleCircle extends StatelessWidget {
  final int axleNo;
  const _AxleCircle(this.axleNo);

  @override
  Widget build(BuildContext context) => Container(
    width: _kAxleCircleD,
    height: _kAxleCircleD,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: _kShaftColor,
      boxShadow: [
        BoxShadow(
            color: Colors.black.withOpacity(0.22),
            blurRadius: 6,
            offset: const Offset(0, 2))
      ],
    ),
    alignment: Alignment.center,
    child: Text('$axleNo',
        style: const TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w700)),
  );
}

class _AxleBar extends StatelessWidget {
  const _AxleBar();

  @override
  Widget build(BuildContext context) => Flexible(
    child: Container(
      constraints:
      const BoxConstraints(maxWidth: _kAxleLineMaxW),
      height: _kShaftW,
      decoration: BoxDecoration(
          color: _kShaftColor,
          borderRadius: BorderRadius.circular(4)),
    ),
  );
}

class _SerialBadge extends StatelessWidget {
  final String text;
  final double maxWidth;
  final double fontSize;

  const _SerialBadge(
      {required this.text,
        required this.maxWidth,
        required this.fontSize});

  @override
  Widget build(BuildContext context) => Container(
    width: maxWidth,
    padding:
    const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
    decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.black, width: 1)),
    child: Text(text,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w600,
            color: Colors.black)),
  );
}

class _PctChip extends StatelessWidget {
  final int pct;
  final Color color;
  final double fontSize;

  const _PctChip(
      {required this.pct,
        required this.color,
        required this.fontSize});

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(
        horizontal: fontSize < 10 ? 6 : 10, vertical: 3),
    decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8)),
    child: Text('$pct%',
        textAlign: TextAlign.center,
        style: TextStyle(
            color: Colors.white,
            fontSize: fontSize,
            fontWeight: FontWeight.w700)),
  );
}

class _DataRow extends StatelessWidget {
  final String label, value;
  final double fontSize;

  const _DataRow(
      {required this.label,
        required this.value,
        required this.fontSize});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Text(label,
          style: TextStyle(
              color: Colors.white,
              fontSize: fontSize,
              fontWeight: FontWeight.w500)),
      const SizedBox(width: 10),
      Text(value,
          style: TextStyle(
              color: Colors.white,
              fontSize: fontSize,
              fontWeight: FontWeight.w600)),
    ],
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
    for (double d = -size.height;
    d < size.width + size.height;
    d += step) {
      canvas.drawLine(
          Offset(d, 0), Offset(d + size.height, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}