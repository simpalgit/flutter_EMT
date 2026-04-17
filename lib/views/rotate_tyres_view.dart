import 'package:emtrack/color/app_color.dart';
import 'package:emtrack/inspection/vehicle_inspe_controller.dart';
import 'package:emtrack/widgets/vehicle_daigram_Rotate_tyres.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../create_tyre/tyre_rotation_controller.dart';
import '../models/tyre_data.dart';
import '../models/tyre_drag_data.dart';
import '../utils/app_snackbar.dart';
import '../inspection/vehicle_inspe_controller.dart';

class RotateTyresView extends StatefulWidget {
  const RotateTyresView({super.key});

  @override
  State<RotateTyresView> createState() => _RotateTyresViewState();
}

class _RotateTyresViewState extends State<RotateTyresView> {

  void _showSnackbar({
    required String title,
    required String message,
    Color backgroundColor = Colors.green,
    String? actionLabel,
    VoidCallback? onAction,
    Duration duration = const Duration(seconds: 4),
  }) {
    final overlay = Overlay.of(context);
    late OverlayEntry entry;

    entry = OverlayEntry(
      builder: (_) => _SnackbarCard(
        title: title,
        message: message,
        backgroundColor: backgroundColor,
        actionLabel: actionLabel,
        onAction: onAction,
        onDismiss: () => entry.remove(),
        duration: duration,
      ),
    );

    overlay.insert(entry);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.black,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          "Rotate Tyres",
          style: TextStyle(color: Colors.white),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        scrollDirection: Axis.vertical,
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(flex: 3, child: VehicleDiagramRotateTyres()),
                  const SizedBox(width: 12),
                  SizedBox(width: 100, child: _centerBuffer()),
                ],
              ),

              const SizedBox(height: 20),

              Row(
                children: [
                  _colorBox('N/I', Colors.grey.shade300),
                  _colorBox('<25', Colors.greenAccent),
                  _colorBox('<50', Colors.yellow),
                  _colorBox('<75', Colors.orange),
                  _colorBox('>75', Colors.redAccent),
                ],
              ),

              const SizedBox(height: 10),
              const Text(
                'Tread Depth: (To) Outside (Ti) Inside (Tm) Middle\nPressure (P) Tyre Pressure',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 30),

              // ── Save Button ────────────────────────────────────────────
              InkWell(
                onTap: () async {
                  final controller = TyreRotationController.instance;

                  // Buffer check
                  if (controller.bufferTyre != null) {
                    _showSnackbar(
                      title: "Cannot Save",
                      message:
                      "Please place the tyre in a slot before saving.",
                      backgroundColor: Colors.red,
                    );
                    return;
                  }

                  if (!mounted) return;

                  // Step 1: Apply rotation to in-memory tires list (update wheelPositions)
                  TyreRotationController.instance.applyRotationToInspection();

                  // Step 2: Show loading and submit to server
                  String vehicleId = '';
                  bool submitSuccess = false;

                  showDialog(
                    context: context,
                    barrierDismissible: false,
                    builder: (_) => const Center(
                      child: CircularProgressIndicator(color: Colors.white),
                    ),
                  );

                  try {
                    final inspeController = Get.find<VehicleInspeController>();
                    vehicleId = inspeController.model?.vehicleId?.toString() ?? '';

                    // submitRotationOnly: only API calls, no navigation
                    submitSuccess = await inspeController.submitRotationOnly();

                    // Step 3: Reload fresh data from server so UI shows updated positions
                    await inspeController.fetchInspectionData();
                  } catch (e) {
                    print("⚠️ Rotation submit error: $e");
                  }

                  if (mounted) Navigator.of(context).pop(); // close loader

                  _showSnackbar(
                    title: submitSuccess ? "Tire Rotation Successful." : "Rotation Save Failed",
                    message: vehicleId.isNotEmpty
                        ? submitSuccess
                        ? "Tire rotation saved successfully on Vehicle $vehicleId."
                        : "Could not save rotation to server. Please try again."
                        : submitSuccess
                        ? "Tire rotation saved successfully."
                        : "Could not save rotation to server.",
                    backgroundColor: submitSuccess ? Colors.green : Colors.red,
                    duration: const Duration(seconds: 3),
                  );

                  // Wait so user can see the snackbar, then go back
                  await Future.delayed(const Duration(seconds: 2));

                  if (mounted) {
                    Get.back(result: true);
                  }
                },
                child: Container(
                  padding: const EdgeInsets.all(8),
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: AppColors.buttonDanger,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Center(
                    child: Text(
                      "Save",
                      style: TextStyle(
                        color: AppColors.textWhite,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 11),

              Center(
                child: TextButton(
                  onPressed: () {
                    Get.back(result: false);
                  },
                  child: Text(
                    "Cancel",
                    style: TextStyle(color: AppColors.buttonDanger),
                  ),
                ),
              ),

              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  static Widget _colorBox(String text, Color color) {
    return Expanded(
      child: Container(
        height: 40,
        alignment: Alignment.center,
        color: color,
        child: Text(text),
      ),
    );
  }

  Widget _centerBuffer() {
    final controller = TyreRotationController.instance;

    return DragTarget<TyreDragData>(
      onWillAccept: (data) => controller.bufferTyre == null,
      onAccept: (data) {
        setState(() {
          controller.moveToBuffer(data.slotIndex);
        });
      },
      builder: (context, candidateData, rejectedData) {
        final tyre = controller.bufferTyre;

        return Container(
          width: 90,
          height: 230,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border.all(color: Colors.black),
            borderRadius: BorderRadius.circular(20),
            color: tyre != null ? Colors.white : Colors.transparent,
          ),
          child: tyre != null
              ? Draggable<TyreDragData>(
            data: TyreDragData(diagramIndex: -1, slotIndex: -1),
            feedback: Material(
              color: Colors.transparent,
              child: _bufferTyreUI(tyre, dragging: true),
            ),
            child: _bufferTyreUI(tyre),
          )
              : Text.rich(
            TextSpan(
              text: "Rotate \n",
              style: const TextStyle(fontSize: 14, color: Colors.black),
              children: const [
                TextSpan(
                  text: "Tire\n",
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                TextSpan(text: "Position"),
              ],
            ),
            textAlign: TextAlign.center,
          ),
        );
      },
    );
  }

  Widget _bufferTyreUI(TyreData d, {bool dragging = false}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.blue),
          ),
          child: Text(
            d.serial,
            style: const TextStyle(color: Colors.blue, fontSize: 12),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          width: 95,
          height: 150,
          decoration: BoxDecoration(
            color: dragging ? Colors.blue : Colors.black,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: d.borderColor, width: 4),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: d.percentColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    d.percent,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text('P   ${d.p}', style: const TextStyle(color: Colors.white)),
                Text(
                  'To  ${d.to}',
                  style: const TextStyle(color: Colors.white),
                ),
                Text(
                  'Ti  ${d.ti}',
                  style: const TextStyle(color: Colors.white),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          d.miles,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12),
        ),
      ],
    );
  }
}

// ── Snackbar Card Widget ─────────────────────────────────────────────────────
class _SnackbarCard extends StatefulWidget {
  final String title;
  final String message;
  final Color backgroundColor;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback onDismiss;
  final Duration duration;

  const _SnackbarCard({
    required this.title,
    required this.message,
    required this.backgroundColor,
    required this.onDismiss,
    required this.duration,
    this.actionLabel,
    this.onAction,
  });

  @override
  State<_SnackbarCard> createState() => _SnackbarCardState();
}

class _SnackbarCardState extends State<_SnackbarCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<Offset> _slideAnim;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );

    _slideAnim = Tween<Offset>(
      begin: const Offset(0, -1.5),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutBack,
    ));

    _fadeAnim = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeIn,
    );

    _animController.forward();
    Future.delayed(widget.duration, _dismiss);
  }

  void _dismiss() async {
    if (!mounted) return;
    await _animController.reverse();
    widget.onDismiss();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: MediaQuery.of(context).padding.top + 10,
      left: 12,
      right: 12,
      child: SlideTransition(
        position: _slideAnim,
        child: FadeTransition(
          opacity: _fadeAnim,
          child: Material(
            color: Colors.transparent,
            child: Container(
              decoration: BoxDecoration(
                color: widget.backgroundColor,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.2),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Stack(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 40, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Title
                        Text(
                          widget.title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        // Message
                        Text(
                          widget.message,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            height: 1.4,
                          ),
                        ),
                        // Action Button
                        if (widget.actionLabel != null) ...[
                          const SizedBox(height: 12),
                          Align(
                            alignment: Alignment.centerRight,
                            child: ElevatedButton(
                              onPressed: () {
                                widget.onAction?.call();
                                _dismiss();
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor:
                                Colors.white.withOpacity(0.25),
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 28,
                                  vertical: 10,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: Text(
                                widget.actionLabel!,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  // Close × button
                  Positioned(
                    top: 6,
                    right: 6,
                    child: GestureDetector(
                      onTap: _dismiss,
                      child: const Icon(
                        Icons.close,
                        color: Colors.white70,
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}