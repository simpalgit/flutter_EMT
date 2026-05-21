import 'package:emtrack/color/app_color.dart';
import 'package:emtrack/inspection/vehicle_inspe_controller.dart';
import 'package:emtrack/utils/app_loader.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:emtrack/widgets/vehicle_daigram_Rotate_tyres.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../create_tyre/tyre_rotation_controller.dart';
import '../l10n/app_localizations.dart';
import '../models/tyre_data.dart';
import '../models/tyre_drag_data.dart';
import '../utils/app_snackbar.dart';
import '../utils/local_helper.dart';
import '../utils/reusable_dialog.dart';

class RotateTyresView extends StatefulWidget {
  const RotateTyresView({super.key});

  @override
  State<RotateTyresView> createState() => _RotateTyresViewState();
}

class _RotateTyresViewState extends State<RotateTyresView> {
  String _parentAccountName = '';
  String _vehicleId = '';

  // Buffer box ka top position track karne ke liye GlobalKey
  // Hum RotateBufferBox ko diagram ke saath render karte hain (scroll content mein),
  // lekin ek duplicate Overlay/Stack pin se usse fixed rakhte hain.
  // Approach: CustomScrollView + SliverToBoxAdapter + StickyHeader nahi chahiye.
  // Simplest correct fix: body ko Stack mein rakhna —
  //   - Scrollable content mein buffer ki jagah sirf SizedBox placeholder
  //   - Actual RotateBufferBox ko Stack ke upar Positioned mein fix karna
  // Lekin buffer ka exact Y position screen pe depend karta hai axle count pe.
  // Sabse reliable: RotateBufferBox ko _SingleAxleRotateRow mein hi rakho (jaise abhi hai),
  // lekin poori screen ke liye Stack + scrollable child use karo, aur buffer wali
  // row ko non-scrollable overlay mein NAHI rakhenge — woh layout tod dega.
  //
  // ✅ ACTUAL CLEAN FIX:
  // body = Stack:
  //   child 1 = SingleChildScrollView (saara content — diagram, buttons sab)
  //   child 2 = Positioned(right, top) = RotateBufferBox (always visible)
  //
  // _SingleAxleRotateRow mein axleNo==1 ke liye buffer HATA do (Spacer + RotateBufferBox remove),
  // woh ab Stack ke upar float karega.
  // Buffer ka vertical position: AppBar + account card + header + row1 center tak.
  // Isko dynamic rakhne ke liye GlobalKey + WidgetsBinding use karo.

  final GlobalKey _bufferAnchorKey = GlobalKey();
  double _bufferTop = 160.0; // fallback default
  double _bufferRight = 16.0;

  @override
  void initState() {
    super.initState();
    _loadInfo();
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureBufferPosition());
  }

  void _measureBufferPosition() {
    final ctx = _bufferAnchorKey.currentContext;
    if (ctx == null) return;
    final box = ctx.findRenderObject() as RenderBox?;
    if (box == null) return;
    final pos = box.localToGlobal(Offset.zero);
    setState(() {
      _bufferTop = pos.dy;
    });
  }

  Future<void> _loadInfo() async {
    try {
      final inspeController = Get.find<VehicleInspeController>();
      final parentName = await SecureStorage.getParentAccountName();
      final locationName = await SecureStorage.getLocationId();

      setState(() {
        _parentAccountName =
        '${parentName ?? ''}${locationName != null && locationName.isNotEmpty ? '-$locationName' : ''}';
        _vehicleId = inspeController.vehicleNumberCtrl.text.isNotEmpty
            ? inspeController.vehicleNumberCtrl.text
            : inspeController.vehicleId.value;
      });
    } catch (e) {
      print('⚠️ _loadInfo error: $e');
    }
  }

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
    final t = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          "Rotate Tyres",
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),

      // ── Stack: scrollable content neeche, buffer pin upar ──────────────────
      body: Stack(
        children: [

          // ── LAYER 1: poora scrollable content ────────────────────────────
          SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [

                // Account & Vehicle card
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 20),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF9F9F6),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t.selectedAccountLocation,
                          style: const TextStyle(color: Colors.grey, fontSize: 13)),
                      const SizedBox(height: 4),
                      Text(
                        _parentAccountName.isNotEmpty ? _parentAccountName : '—',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 18, color: Colors.black),
                      ),
                      const Divider(height: 24, color: Colors.black12, thickness: 1.5),
                      Text("${t.vehicleId}:",
                          style: const TextStyle(color: Colors.grey, fontSize: 13)),
                      const SizedBox(height: 4),
                      Text(
                        _vehicleId.isNotEmpty ? _vehicleId : '—',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 18, color: Colors.black),
                      ),
                    ],
                  ),
                ),

                // ── Vehicle diagram
                // Buffer ka anchor yahan measure hoga (axle-1 row ki height ke beech mein)
                // VehicleDiagramRotateTyres ab buffer NAHI dikhayega (uska axleNo==1 block
                // mein Spacer+RotateBufferBox hata diya gaya hai — vehicle_diagram_rotate_tyres.dart
                // mein _SingleAxleRotateRow ka axleNo==1 block ab sirf anchor SizedBox deta hai)
                NotificationListener<ScrollNotification>(
                  onNotification: (_) {
                    // Scroll hone pe buffer position re-measure karo
                    WidgetsBinding.instance
                        .addPostFrameCallback((_) => _measureBufferPosition());
                    return false;
                  },
                  child: Center(
                    child: VehicleDiagramRotateTyres(
                      bufferAnchorKey: _bufferAnchorKey,
                    ),
                  ),
                ),

                const SizedBox(height: 25),

                // Color legend
                Row(children: [
                  _colorBox('N/I', Colors.grey.shade300),
                  _colorBox('<25', Colors.greenAccent),
                  _colorBox('<50', Colors.yellow),
                  _colorBox('<75', Colors.orange),
                  _colorBox('>75', Colors.redAccent),
                ]),

                const SizedBox(height: 12),
                Center(
                  child: Text(
                    "${t.treadDepth}: (To) ${t.outside} (Ti) ${t.inside} (Tm) Middle\n${t.airPressure} (P) ${LocaleHelper.tyreName(context)} ${t.airPressure}",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: Colors.grey.shade800, fontSize: 13, height: 1.4),
                  ),
                ),
                const SizedBox(height: 30),

                // Save button
                InkWell(
                  onTap: () async {
                    final inspeController = Get.find<VehicleInspeController>();
                    final controller = TyreRotationController.instance;

                    if (controller.bufferTyre != null) {
                      _showSnackbar(
                        title: t.loading,
                        message: t.placementError,
                        backgroundColor: Colors.red,
                      );
                      return;
                    }

                    if (!controller.hasRotationChanged()) {
                      Get.back();
                      return;
                    }

                    if (!mounted) return;

                    final String tyreName = LocaleHelper.tyreName(context);
                    final String vehicleIdCopy = _vehicleId;

                    TyreRotationController.instance.applyRotationToInspection();

                    showDialog(
                      context: context,
                      barrierDismissible: false,
                      builder: (_) => const AppLoader1(isLoading: true),
                    );

                    bool submitSuccess = false;
                    bool anyOffline = false;

                    try {
                      final rotResult =
                      await inspeController.submitRotationOnly();
                      submitSuccess = rotResult['success'] ?? false;
                      final savedOff = rotResult['savedOffline'] ?? false;
                      if (savedOff) {
                        submitSuccess = true;
                        anyOffline = true;
                      }
                      await inspeController.refreshAfterTireInspection();
                    } catch (e) {
                      print("⚠️ Rotation submit error: $e");
                    }

                    if (mounted) Navigator.of(context).pop();

                    if (submitSuccess) {
                      Get.back(result: true);
                      await Future.delayed(const Duration(milliseconds: 300));
                      if (anyOffline) {
                        AppSnackbar.offlineSuccess(
                          vehicleIdCopy.isNotEmpty
                              ? '$tyreName rotation updated and saved successful on Vehicle $vehicleIdCopy.\nWill be synced when you are back online.'
                              : '$tyreName rotation successful.\nWill be synced when you are back online.',
                          title: '$tyreName Rotation Successful',
                        );
                      } else {
                        AppSnackbar.success(
                          vehicleIdCopy.isNotEmpty
                              ? '$tyreName rotation updated and saved successful on Vehicle $vehicleIdCopy.'
                              : '$tyreName rotation successful.',
                          title: '$tyreName Rotation Successful',
                        );
                      }
                    } else {
                      _showSnackbar(
                        title: t.save,
                        message: t.noDataAvailable,
                        backgroundColor: Colors.red,
                        duration: const Duration(seconds: 3),
                      );
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: AppColors.buttonDanger,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Center(
                      child: Text(t.save,
                          style: TextStyle(
                            color: AppColors.textWhite,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          )),
                    ),
                  ),
                ),

                const SizedBox(height: 11),

                // Cancel button
                Center(
                  child: TextButton(
                    onPressed: () {
                      DialogHelper.showConfirm(
                        title: t.cancelRequestTitle,
                        message: t.cancelRequestMessage,
                        onConfirm: () {
                          Get.back(closeOverlays: true);
                          Future.delayed(
                            const Duration(milliseconds: 200),
                                () => Get.back(),
                          );
                        },
                      );
                    },
                    child: Text(t.cancel,
                        style:
                        TextStyle(color: AppColors.buttonDanger, fontSize: 15)),
                  ),
                ),
              ],
            ),
          ),

          // ── LAYER 2: RotateBufferBox — scroll ke saath move karta hai ──────
          // Positioned.fill ke andar IgnorePointer se events pass through hote hain
          // sirf buffer hit area pe touch kaam karta hai
          AnimatedPositioned(
            duration: const Duration(milliseconds: 50),
            top: _bufferTop,
            right: _bufferRight,
            child: const RotateBufferBox(),
          ),
        ],
      ),
    );
  }

  static Widget _colorBox(String text, Color color) {
    return Expanded(
      child: Container(
        height: 40,
        alignment: Alignment.center,
        color: color,
        child: Text(text,
            style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 12)),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  _SnackbarCard — unchanged
// ─────────────────────────────────────────────────────────────────────────────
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
        vsync: this, duration: const Duration(milliseconds: 400));
    _slideAnim =
        Tween<Offset>(begin: const Offset(0, -1.5), end: Offset.zero).animate(
            CurvedAnimation(
                parent: _animController, curve: Curves.easeOutBack));
    _fadeAnim =
        CurvedAnimation(parent: _animController, curve: Curves.easeIn);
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
                  )
                ],
              ),
              child: Stack(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 40, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(widget.title,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      Text(widget.message,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 14, height: 1.4)),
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
                                  horizontal: 28, vertical: 10),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10)),
                            ),
                            child: Text(widget.actionLabel!,
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15)),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Positioned(
                  top: 6,
                  right: 6,
                  child: GestureDetector(
                    onTap: _dismiss,
                    child: const Icon(Icons.close,
                        color: Colors.white70, size: 20),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}