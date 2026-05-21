import 'dart:io';
import 'package:emtrack/inspection/update_hours_view.dart';
import 'package:emtrack/inspection/vehicle_inspe_controller.dart';
import 'package:emtrack/routes/app_pages.dart';
import 'package:emtrack/widgets/vehicle_daigram.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import '../controllers/auth_controller.dart';
import '../create_tyre/tyre_rotation_controller.dart';
import '../services/role_service.dart';
import '../utils/local_helper.dart';
import '../utils/reusable_dialog.dart';
import '../views/rotate_tyres_view.dart';
import '../l10n/app_localizations.dart';

class VehicleInspeView extends StatefulWidget {
  const VehicleInspeView({super.key});

  @override
  State<VehicleInspeView> createState() => _VehicleInspeViewState();
}

class _VehicleInspeViewState extends State<VehicleInspeView> {
  late VehicleInspeController c;

  @override
  void initState() {
    super.initState();

    final args = Get.arguments;
    final bool isFirstOpen = !Get.isRegistered<VehicleInspeController>();

    if (isFirstOpen) {
      c = Get.put(VehicleInspeController());
    } else {
      final existing = Get.find<VehicleInspeController>();
      if (existing.vehicleId.value == args.toString()) {
        c = existing;
        c.tires.refresh();
      } else {
        Get.delete<VehicleInspeController>(force: true);
        c = Get.put(VehicleInspeController());
      }
    }
  }


  @override
  void dispose() {
    if (Get.isRegistered<VehicleInspeController>()) {
      Get.delete<VehicleInspeController>(force: true);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Get.offAllNamed(AppPages.HOME),
        ),
        title: Text(
          t.vehicleInspection,
          style: const TextStyle(color: Colors.white),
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
                          child: const Icon(
                            Icons.close,
                            color: Colors.grey,
                            size: 22,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.info, size: 30, color: Colors.red),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              t.hourWarningMsg,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                              ),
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
                            padding: const EdgeInsets.symmetric(
                              horizontal: 22,
                              vertical: 12,
                            ),
                          ),
                          child: Text(
                            t.updateBtn,
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),

            const SizedBox(height: 28),

            // ─── VEHICLE ID ────────────────────────────────────────────────
            Text(
              "${t.vehicleId}:",
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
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
                  Text(
                    t.hours,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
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
                  Text(
                    t.km,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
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
            Text(
              t.updateHoursKm,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Colors.red, width: 1.5),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              onPressed: () => c.goToUpdateHours(),
              icon: const Icon(Icons.sync, color: Colors.red),
              label: Text(
                t.updateBtn,
                style: const TextStyle(color: Colors.red),
              ),
            ),

            const SizedBox(height: 20),

            // ─── COMMENTS ─────────────────────────────────────────────────
            Text(t.vehicleComments),
            const SizedBox(height: 8),
            TextField(
              controller: c.commentsCtrl,
              maxLength: 200,
              readOnly: true,
              maxLines: 3,
              decoration: InputDecoration(
                filled: true,
                fillColor: Colors.white,
                hintText: t.commentsHint,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                focusedErrorBorder: const OutlineInputBorder(
                  borderSide: BorderSide(color: Colors.red, width: 2),
                ),
                errorBorder: const OutlineInputBorder(
                  borderSide: BorderSide(color: Colors.red, width: 1),
                ),
                focusedBorder: const OutlineInputBorder(
                  borderSide: BorderSide(color: Colors.red, width: 2),
                ),
              ),
            ),

            // ─── VEHICLE DIAGRAM HEADER ────────────────────────────────────
            Text(
              t.vehicleDiagram,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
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
                  Text(
                    t.tireSerialNo,
                    style: const TextStyle(
                      color: Colors.black,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.circle, color: Colors.green, size: 10),
                      const SizedBox(width: 4),
                      Text(
                        t.inspectedTire,
                        style: const TextStyle(fontSize: 12),
                      ),
                      const SizedBox(width: 12),
                      const Icon(Icons.circle, color: Colors.blue, size: 10),
                      const SizedBox(width: 4),
                      Text(
                        t.notInspectedTire,
                        style: const TextStyle(fontSize: 12),
                      ),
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
                    padding: const EdgeInsets.symmetric(
                      horizontal: 40,
                      vertical: 10,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: const [
                        Text(
                          "L",
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          "R",
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  VehicleDiagram(
                    tires: c.tires,
                    vehicleId: int.tryParse(c.vehicleId.value) ?? 0,
                    vehicleNumber: c.vehicleNumberCtrl.text,
                    axleConfig: (c.model?.axleConfig?.trim().isNotEmpty == true)
                        ? c.model!.axleConfig!
                        : "22",
                  ),
                ],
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
                  Text(
                    'Tread Depth: (To) Outside (Ti) Inside (Tm) Middle\nPressure (P) ${LocaleHelper.tyreName(context)} Pressure',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 11),
                  Obx(() {
                    final role = Get.isRegistered<AuthController>()
                        ? Get.find<AuthController>().userRole.value
                        : '';
                    if (!RoleService.canEditVehicle(role)) {
                      return const SizedBox.shrink();
                    }
                    return c.tires.isNotEmpty
                        ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(
                              color: Colors.red,
                              width: 1.5,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                          onPressed: () async {
                            TyreRotationController.instance
                                .loadFromInspection();
                            final result = await Get.to(
                                  () => const RotateTyresView(),
                            );
                            if (result == true) {
                              c.tires.refresh();
                            }
                          },
                          icon: const Icon(Icons.sync, color: Colors.red),
                          label: Text(
                            'Rotate ${LocaleHelper.tyreName(context)}s',
                            style: const TextStyle(color: Colors.red),
                          ),                        ),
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
            Builder(
              builder: (context) {
                final role = Get.isRegistered<AuthController>()
                    ? Get.find<AuthController>().userRole.value
                    : '';
                final canUpload = RoleService.canEditVehicle(role);
                return Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade400),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          t.uploadImages,
                          style: const TextStyle(fontSize: 16),
                        ),
                      ),
                      if (canUpload)
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(
                              color: Colors.red,
                              width: 1.5,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                          onPressed: () => openImagePicker(c, t),
                          icon: const Icon(Icons.camera_alt, color: Colors.red),
                          label: Text(
                            t.updateBtn,
                            style: const TextStyle(color: Colors.red),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),

            const SizedBox(height: 20),
            Text(
              t.uploadedImages,
              style: const TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 20),

            // ─── IMAGE LIST (LOCAL Preview + Synced Cloud Network Image URLs safely parsed) ───
            Obx(() {
              if (c.uploadedImages.isEmpty) return const SizedBox();
              return SizedBox(
                height: 250,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: c.uploadedImages.length,
                  itemBuilder: (_, i) {
                    final imageFile = c.uploadedImages[i];
                    final isNetworkImage = imageFile.path.startsWith('http'); // ✅ Dynamic checking

                    return Padding(
                      padding: const EdgeInsets.only(right: 8.0),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              border: Border.all(color: Colors.black),
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              boxShadow: const [
                                BoxShadow(color: Colors.black12, blurRadius: 6),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: isNetworkImage
                                  ? Image.network(
                                imageFile.path, // ✅ Directly shows network images after sync
                                width: 200,
                                height: 250,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => const Icon(Icons.broken_image, size: 50),
                              )
                                  : Image.file(
                                imageFile, // ✅ Instantly shows offline uploaded images locally
                                width: 200,
                                height: 250,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => const Column( // ✅ FIX: error state for local files
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.image_not_supported_outlined, size: 40, color: Colors.grey),
                                    SizedBox(height: 8),
                                    Text('Image not found', style: TextStyle(fontSize: 11, color: Colors.grey)),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          if (!isNetworkImage)
                            Positioned(
                              top: 0,
                              right: -10,
                              child: GestureDetector(
                                onTap: () {
                                  DialogHelper.showConfirm(
                                    title: t.confirmRemoveTitle,
                                    message: t.confirmRemoveImg,
                                    confirmText: t.yes.toUpperCase(),
                                    cancelText: t.no.toUpperCase(),
                                    onConfirm: () {
                                      c.removeUploadedImage(i);
                                    },
                                  );
                                },
                                child: Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: const BoxDecoration(
                                    color: Colors.red,
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black26,
                                        blurRadius: 4,
                                      ),
                                    ],
                                  ),
                                  child: const Icon(
                                    Icons.delete,
                                    size: 18,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              );
            }),

            const SizedBox(height: 24),

            // ─── SUBMIT ────────────────────────────────────────────────────
            Builder(
              builder: (context) {
                final role = Get.isRegistered<AuthController>()
                    ? Get.find<AuthController>().userRole.value
                    : '';
                if (!RoleService.canEditVehicle(role)) {
                  return Container(
                    width: double.infinity,
                    height: 50,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade400,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Center(
                      child: Text(
                        t.viewOnlyDisabled,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  );
                }
                return Obx(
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
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                            : Text(
                          t.submit,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),

            const SizedBox(height: 10),

            Center(
              child: TextButton(
                onPressed: () {
                  DialogHelper.showConfirm(
                    title: t.cancelRequestTitle,
                    message: t.cancelRequestMsg,
                    onConfirm: () {
                      Get.back(closeOverlays: true);
                      Future.delayed(
                        const Duration(milliseconds: 200),
                            () => Get.back(),
                      );
                    },
                  );
                },
                child: Text(
                  t.cancel,
                  style: const TextStyle(color: Colors.red),
                ),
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

  static void openImagePicker(VehicleInspeController c, AppLocalizations t) {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    Get.bottomSheet(
      backgroundColor: Colors.white,
      isDismissible: true,
      enableDrag: true,
      Container(
        padding: const EdgeInsets.all(16),
        child: Wrap(
          children: [
            ListTile(
              title: Center(child: Text(t.takePhoto)),
              onTap: () async {
                Navigator.pop(Get.context!);
                await Future.delayed(const Duration(milliseconds: 300));
                c.pickImageMobile(ImageSource.camera);
              },
            ),
            ListTile(
              title: Center(child: Text(t.chooseFromGallery)),
              onTap: () async {
                Navigator.pop(Get.context!);
                await Future.delayed(const Duration(milliseconds: 300));
                c.pickImageMobile(ImageSource.gallery);
              },
            ),
            ListTile(
              title: Center(child: Text(t.cancel)),
              onTap: () => Navigator.pop(Get.context!),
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
}