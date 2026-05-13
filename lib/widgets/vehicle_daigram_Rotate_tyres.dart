import 'package:flutter/material.dart';

import '../create_tyre/tyre_rotation_controller.dart';
import '../models/tyre_drag_data.dart';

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
    final controller = TyreRotationController.instance;
    final totalSlots = controller.tyres.length;
    final axleCount = (totalSlots / 2).ceil();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const SizedBox(height: 24),

        // L R labels
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'L',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.blue,
              ),
            ),
            Text(
              'R',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.blue,
              ),
            ),
          ],
        ),

        const SizedBox(height: 14),

        // ✅ Dynamic axles
        for (int i = 0; i < axleCount; i++) ...[
          _axle(
            axleNo: '${i + 1}',
            leftIndex: i * 2,
            rightIndex: i * 2 + 1,
            totalSlots: totalSlots,
          ),
          if (i < axleCount - 1) const SizedBox(height: 26),
        ],
      ],
    );
  }

  Widget _axle({
    required String axleNo,
    required int leftIndex,
    required int rightIndex,
    required int totalSlots,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        leftIndex < totalSlots ? _tyreSlot(leftIndex) : _emptyTyre(),
        _axleCenter(axleNo),
        rightIndex < totalSlots ? _tyreSlot(rightIndex) : _emptyTyre(),
      ],
    );
  }

  Widget _tyreSlot(int index) {
    final controller = TyreRotationController.instance;

    // ✅ Bounds check
    if (index >= controller.tyres.length) return _emptyTyre();

    final data = controller.tyres[index];

    // ✅ OLD APP LOGIC: Pending install check
    // Old app: approvalStatus === 'approved' toh drag allow, warna block
    // Flutter: isTirePendingApproval(index) toh block
    final isPending = controller.isTirePendingApproval(index);

    return DragTarget<TyreDragData>(
      onWillAccept: (drag) {
        if (drag == null) return false;

        // ✅ OLD APP LOGIC: Jo tire drag ho raha hai, kya uski Install pending hai?
        // Old app: event.previousContainer.data[event.previousIndex].approvalStatus === 'approved'
        // Flutter: isTirePendingApproval(drag.slotIndex)
        final isDraggedTirePending = drag.slotIndex != -1 &&
            controller.isTirePendingApproval(drag.slotIndex);

        if (isDraggedTirePending) {
          // ❌ ROTATE BLOCKED — same message as old app
          ScaffoldMessenger.of(context).clearSnackBars();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: Colors.orange.shade700,
              duration: const Duration(seconds: 3),
              content: const Row(
                children: [
                  Icon(Icons.lock_outline, color: Colors.white),
                  SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Tire Rotation Not Possible',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          'Since Approval for this tire is still pending, so it can\'t move.',
                          style: TextStyle(color: Colors.white, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
          return false; // ❌ DRAG BLOCKED
        }

        return drag.slotIndex != index; // ✅ Normal rotate allow
      },
      onAccept: (drag) {
        setState(() {
          final c = TyreRotationController.instance;

          // From buffer
          if (drag.slotIndex == -1) {
            c.placeFromBuffer(index);
            return;
          }

          // Swap or Move
          if (c.tyres[index] != null) {
            c.swapTyres(drag.slotIndex, index);
          } else {
            c.moveTyre(drag.slotIndex, index);
          }
        });
      },
      builder: (context, candidateData, rejectedData) {
        if (data == null) return _emptyTyre();

        // ✅ Pending tire ko lock icon aur orange border se dikhao
        return Draggable<TyreDragData>(
          data: TyreDragData(diagramIndex: 0, slotIndex: index),
          // ✅ Pending tire drag start hi nahi hona chahiye - canDrag = !isPending
          maxSimultaneousDrags: isPending ? 0 : 1,
          feedback: Material(
            color: Colors.transparent,
            child: _tyreUI(data, dragging: true, isPending: false),
          ),
          childWhenDragging: _emptyTyre(),
          child: _tyreUI(data, isPending: isPending),
        );
      },
    );
  }

  Widget _tyreUI(d, {bool dragging = false, bool isPending = false}) {
    // ✅ OLD APP LOGIC: Pending tire ko visually alag dikhao
    // Old app mein pending tire drag nahi ho sakta tha
    // Flutter: isPending = true → orange border + lock icon
    final borderColor = isPending ? Colors.orange.shade600 : d.borderColor;
    final bgColor     = dragging ? Colors.blue : Colors.black;

    return Column(
      children: [
        // ✅ Pending indicator - serial ke upar lock badge
        if (isPending)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            margin: const EdgeInsets.only(bottom: 4),
            decoration: BoxDecoration(
              color: Colors.orange.shade700,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock_outline, color: Colors.white, size: 12),
                SizedBox(width: 4),
                Text(
                  'Pending',
                  style: TextStyle(color: Colors.white, fontSize: 11),
                ),
              ],
            ),
          ),
        _serial(d.serial),
        const SizedBox(height: 8),
        Container(
          width: 95,
          height: 160,
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor, width: isPending ? 3 : 4),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              children: [
                _percent(d.percent, d.percentColor),
                const SizedBox(height: 8),
                _value('P', d.p),
                _value('To', d.to),
                _value('Ti', d.ti),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          d.miles,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12),
        ),
      ],
    );
  }

  Widget _emptyTyre() {
    return Container(
      width: 95,
      height: 160,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey, width: 2),
      ),
      child: const Center(
        child: Icon(Icons.open_with, color: Colors.grey),
      ),
    );
  }

  Widget _serial(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.blue),
      ),
      child: Text(
        text,
        style: const TextStyle(color: Colors.blue, fontSize: 12),
      ),
    );
  }

  Widget _percent(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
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

  Widget _value(String l, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Text(
        '$l   $v',
        style: const TextStyle(color: Colors.white, fontSize: 14),
      ),
    );
  }

  Widget _axleCenter(String no) {
    return Column(
      children: [
        Container(width: 4, height: 60, color: Colors.grey.shade700),
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.grey.shade700,
          ),
          child: Center(
            child: Text(no, style: const TextStyle(color: Colors.white)),
          ),
        ),
        Container(width: 4, height: 60, color: Colors.grey.shade700),
      ],
    );
  }
}