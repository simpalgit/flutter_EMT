import 'dart:io';
import 'package:emtrack/inspection/update_hours_view.dart';
import 'package:emtrack/inspection/vehicle_inspe_controller.dart';
import 'package:emtrack/routes/app_pages.dart';
import 'package:emtrack/widgets/vehicle_daigram.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import '../create_tyre/tyre_rotation_controller.dart';
import '../views/rotate_tyres_view.dart';

class VehicleInspeView extends StatelessWidget {
  const VehicleInspeView({super.key});

  @override
  Widget build(BuildContext context) {
    final VehicleInspeController c = Get.put(VehicleInspeController());

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Get.offAllNamed(AppPages.HOME),
        ),
        title: const Text(
          'Vehicle Inspection',
          style: TextStyle(color: Colors.white),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [

            // ─── HOUR WARNING ──────────────────────────────────────────────
            Obx(() {
              if (!c.showHourWarning.value) return const SizedBox();
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF4FA),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFBFD7F2)),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        GestureDetector(
                          onTap: c.closeWarning,
                          child: const Icon(Icons.close, color: Colors.grey, size: 22),
                        ),
                      ],
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.info, size: 30, color: Colors.red),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(top: 4),
                            child: Text(
                              "You haven't updated the Hours",
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
                            ),
                          ),
                        ),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        ElevatedButton(
                          onPressed: () => c.goToUpdateHours(),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(30),
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                          ),
                          child: const Text('Update', style: TextStyle(color: Colors.white)),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),

            const SizedBox(height: 28),

            // ─── VEHICLE ID ────────────────────────────────────────────────
            const Text("Vehicle ID:", style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            TextField(
              controller: c.vehicleNumberCtrl,
              readOnly: true,
              decoration: _inputDecoration(),
            ),

            const SizedBox(height: 24),

            // ─── HOURS (conditional) ───────────────────────────────────────
            Obx(() {
              if (!c.showHours) return const SizedBox();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Hours',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: c.hoursCtrl,
                    readOnly: true,
                    decoration: _inputDecoration(),
                  ),
                  const SizedBox(height: 24),
                ],
              );
            }),

            // ─── KM (conditional) ─────────────────────────────────────────
            Obx(() {
              if (!c.showKm) return const SizedBox();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'KM',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: c.kmCtrl,
                    readOnly: true,
                    decoration: _inputDecoration(),
                  ),
                  const SizedBox(height: 24),
                ],
              );
            }),

            // ─── UPDATE HOURS BUTTON ───────────────────────────────────────
            const Text(
              'Update Hours / KM',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Colors.red, width: 1.5),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              ),
              onPressed: () => c.goToUpdateHours(),
              icon: const Icon(Icons.sync, color: Colors.red),
              label: const Text('Update', style: TextStyle(color: Colors.red)),
            ),

            const SizedBox(height: 20),

            // ─── COMMENTS ─────────────────────────────────────────────────
            const Text('Vehicle Comments'),
            const SizedBox(height: 8),
            TextField(
              controller: c.commentsCtrl,
              maxLength: 200,
              readOnly: true,
              decoration: InputDecoration(
                filled: true,
                fillColor: Colors.white,
                hintText: 'Comments go here (Max 200 characters)',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),

            // ─── VEHICLE DIAGRAM HEADER ────────────────────────────────────
            const Text(
              'Vehicle Diagram',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(8),
                color: Colors.white,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "Tire Serial Number",
                    style: TextStyle(color: Colors.black, fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: const [
                      Icon(Icons.circle, color: Colors.green, size: 10),
                      SizedBox(width: 4),
                      Text('Inspected Tire', style: TextStyle(fontSize: 12)),
                      SizedBox(width: 12),
                      Icon(Icons.circle, color: Colors.blue, size: 10),
                      SizedBox(width: 4),
                      Text('Not Inspected Tire', style: TextStyle(fontSize: 12)),
                    ],
                  ),
                ],
              ),
            ),

            // ─── DIAGRAM ──────────────────────────────────────────────────
            Obx(() {
              final response = c.inspectionResponse.value;
              if (response == null) return const Center(child: Text(""));

              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: const [
                        Text("L", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                        Text("R", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
// ✅ FIX: empty axleConfig handle karo
                  VehicleDiagram(
                    tires: c.tires,
                    vehicleId: int.tryParse(c.vehicleId.value) ?? 0,
                    vehicleNumber: c.vehicleNumberCtrl.text,
                    axleConfig: (c.model?.axleConfig?.trim().isNotEmpty == true)
                        ? c.model!.axleConfig!
                        : "22",
                  ),                ],
              );
            }),

            const SizedBox(height: 11),

            // ─── COLOR BAR + ROTATE ────────────────────────────────────────
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade400),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 15),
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
                  const SizedBox(height: 11),
                  Obx(() {
                    print("DEBUG: UI checking tires count: ${c.tires.length}");
                    return c.tires.isNotEmpty
                        ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Colors.red, width: 1.5),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                          onPressed: () async {
                            TyreRotationController.instance.loadFromInspection();
                            final result = await Get.to(() => const RotateTyresView());
                            if (result == true) {
                              await c.fetchInspectionData();
                            }
                          },
                          icon: const Icon(Icons.sync, color: Colors.red),
                          label: const Text(
                            'Rotate Tyres',
                            style: TextStyle(color: Colors.red),
                          ),
                        ),
                      ],
                    )
                        : const SizedBox.shrink();
                  }),
                  const SizedBox(height: 11),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // ─── UPLOAD IMAGES ─────────────────────────────────────────────
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade400),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Expanded(
                    child: Text('Upload Images', style: TextStyle(fontSize: 16)),
                  ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Colors.red, width: 1.5),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    ),
                    onPressed: () => openImagePicker(c),
                    icon: const Icon(Icons.camera_alt, color: Colors.red),
                    label: const Text('Upload', style: TextStyle(color: Colors.red)),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),
            const Text('Uploaded Images', style: TextStyle(fontSize: 16)),
            const SizedBox(height: 20),

            // ─── IMAGE LIST ────────────────────────────────────────────────
            Obx(() {
              if (c.uploadedImages.isEmpty) return const SizedBox();
              return SizedBox(
                height: 160,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: c.uploadedImages.length,
                  itemBuilder: (_, i) => Padding(
                    padding: const EdgeInsets.only(right: 8.0),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.black),
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 6)],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.file(
                              c.uploadedImages[i],
                              width: 200,
                              height: 120,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        Positioned(
                          top: 0,
                          right: -10,
                          child: GestureDetector(
                            onTap: () {
                              Get.dialog(
                                AlertDialog(
                                  title: const Text(
                                    'Confirm remove',
                                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
                                  ),
                                  content: const Text(
                                    'Are you sure to remove this image?',
                                    style: TextStyle(color: Colors.grey, fontSize: 15),
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () {
                                        Get.back();
                                        c.uploadedImages.removeAt(i);
                                      },
                                      child: const Text('YES',
                                          style: TextStyle(color: Colors.blue, fontWeight: FontWeight.bold)),
                                    ),
                                    TextButton(
                                      onPressed: () => Get.back(),
                                      child: const Text('NO',
                                          style: TextStyle(color: Colors.blue, fontWeight: FontWeight.bold)),
                                    ),
                                  ],
                                ),
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: const BoxDecoration(
                                color: Colors.red,
                                shape: BoxShape.circle,
                                boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 4)],
                              ),
                              child: const Icon(Icons.delete, size: 18, color: Colors.white),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),

            // ─── SERVER IMAGES ─────────────────────────────────────────────
            Obx(() {
              if (c.serverImages.isEmpty) return const SizedBox();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Previously Uploaded',
                    style: TextStyle(fontSize: 13, color: Colors.grey),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 140,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: c.serverImages.length,
                      itemBuilder: (_, i) => Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.network(
                            c.serverImages[i],
                            width: 160,
                            height: 130,
                            fit: BoxFit.cover,
                            loadingBuilder: (ctx, child, progress) {
                              if (progress == null) return child;
                              return Container(
                                width: 160, height: 130,
                                color: Colors.grey.shade200,
                                child: const Center(
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.red,
                                  ),
                                ),
                              );
                            },
                            errorBuilder: (_, __, ___) => Container(
                              width: 160, height: 130,
                              color: Colors.grey.shade200,
                              child: const Icon(Icons.broken_image, color: Colors.grey),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              );
            }),

            // ─── SUBMIT ────────────────────────────────────────────────────
            Obx(
                  () => Container(
                width: double.infinity,
                height: 50,
                decoration: BoxDecoration(
                  color: Colors.red,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: InkWell(
                  onTap: c.isSubmitting.value ? null : c.submit,
                  child: Center(
                    child: c.isSubmitting.value
                        ? const SizedBox(
                      height: 22,
                      width: 22,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                        : const Text(
                      'Submit',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 10),

            // ─── CANCEL ────────────────────────────────────────────────────
            Center(
              child: TextButton(
                onPressed: () {
                  showConfirmDialog(
                    title: "Cancel Request",
                    message: "Are you sure you want to cancel? we will lose unsaved data.",
                    onOk: () {
                      Get.back(closeOverlays: true);
                      Future.delayed(const Duration(milliseconds: 200), () {
                        Get.back();
                      });
                    },
                  );
                },
                child: const Text('Cancel', style: TextStyle(color: Colors.red)),
              ),
            ),
          ],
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

  static void openImagePicker(VehicleInspeController c) {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    Get.bottomSheet(
      backgroundColor: Colors.white,
      Container(
        padding: const EdgeInsets.all(16),
        child: Wrap(
          children: [
            ListTile(
              title: const Center(child: Text('Take Photo')),
              onTap: () {
                Get.back();
                c.pickImageMobile(ImageSource.camera);
              },
            ),
            ListTile(
              title: const Center(child: Text('Choose from Gallery')),
              onTap: () {
                Get.back();
                c.pickImageMobile(ImageSource.gallery);
              },
            ),
            ListTile(
              title: const Center(child: Text('Cancel')),
              onTap: () => Get.back(),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _inputDecoration() {
    return InputDecoration(
      filled: true,
      fillColor: const Color(0xFFF3F3F3),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide.none,
      ),
    );
  }

  void showConfirmDialog({
    required String title,
    required String message,
    required VoidCallback onOk,
  }) {
    Get.dialog(
      CupertinoAlertDialog(
        title: Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        content: Padding(
          padding: const EdgeInsets.only(top: 8.0),
          child: Text(message, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14)),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Get.back(),
            child: const Text("No", style: TextStyle(color: CupertinoColors.systemRed)),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: onOk,
            child: const Text("Yes", style: TextStyle(color: CupertinoColors.systemRed)),
          ),
        ],
      ),
      barrierDismissible: false,
    );
  }
}