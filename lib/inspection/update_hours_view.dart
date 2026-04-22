import 'package:emtrack/color/app_color.dart';
import 'package:emtrack/controllers/selected_account_controller.dart';
import 'package:emtrack/controllers/update_hours_controller.dart';
import 'package:emtrack/utils/app_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';


class UpdateHoursView extends StatelessWidget {
  UpdateHoursView({super.key});

  final UpdateHoursController updatectrl = Get.put(UpdateHoursController());
  final SelectedAccountController selectedCtrl = Get.put(
    SelectedAccountController(),
  );

  InputDecoration _fieldDecoration({String? hint, String? errorText}) {
    return InputDecoration(
      hintText: hint,
      errorText: errorText?.isNotEmpty == true ? errorText : null,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Colors.black, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Colors.red),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Colors.red, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          "Update Hours",
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: Colors.black,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 20),

            // ─── Selected Account ───────────────────────────────────────
            _label("Selected Parent Account"),
            const SizedBox(height: 4),
            Obx(
              () => Text(
                "${selectedCtrl.parentAccountName.value} - ${selectedCtrl.locationName.value}",
                style: const TextStyle(
                  color: Colors.red,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),

            const SizedBox(height: 20),

            // ─── Vehicle ID ─────────────────────────────────────────────
            _label("Vehicle ID"),
            const SizedBox(height: 4),
            Obx(
              () => Text(
                updatectrl.vehicleNumber.value,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),

            const SizedBox(height: 24),

            // ─── Last Recorded Date ─────────────────────────────────────
            _label("Last Recorded Date"),
            const SizedBox(height: 10),
            Obx(() => _disabledField(updatectrl.lastRecordedDate.value)),

            const SizedBox(height: 20),

            // ─── Survey Date ────────────────────────────────────────────
            _requiredLabel("Survey Date"),
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () => updatectrl.pickSurveyDate(context),
              child: AbsorbPointer(
                child: TextField(
                  controller: updatectrl.surveyDateController,
                  decoration: InputDecoration(
                    hintText: "Select Date",
                    suffixIcon: const Icon(
                      Icons.calendar_month,
                      color: Colors.red,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(
                        color: Colors.grey.shade300,
                        width: 1,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: Colors.grey.shade300),
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 20),

            // ─── HOURS SECTION (Hours ya Both) ──────────────────────────
            Obx(() {
              if (!updatectrl.showHours) return const SizedBox.shrink();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Last Recorded Hours
                  _label("Last Recorded Hours"),
                  const SizedBox(height: 10),
                  Obx(
                    () => _disabledField(
                      updatectrl.lastRecordedHours.value.toInt().toString(),
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Update Hours
                  _requiredLabel("Update Hours"),
                  const SizedBox(height: 10),
                  Obx(() {
                    // Crash se bachne ke liye safe check
                    final String? errorMsg = updatectrl.updateHoursError.value;
                    final bool hasError = errorMsg != null && errorMsg.isNotEmpty;

                    return TextField(
                      controller: updatectrl.updateHoursController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,1}')),
                      ],
                      onChanged: (v) {
                        updatectrl.updateHoursError.value = updatectrl.validateHours();
                      },
                      decoration: _fieldDecoration(
                        hint: "Enter Hours",
                        errorText: hasError ? errorMsg : null,
                      ).copyWith(
                        // --- Sirf Outline Focus Border Red ---

                        // Jab user click kare aur error ho
                        focusedErrorBorder: const OutlineInputBorder(
                          borderSide: BorderSide(color: Colors.red, width: 2),
                        ),

                        // Jab error ho par click na kiya ho (Outline hi rakha hai)
                        errorBorder: const OutlineInputBorder(
                          borderSide: BorderSide(color: Colors.red, width: 1),
                        ),

                        // Normal focus (Jab error na ho) - Aap ise blue ya jo chahe rakh sakte hain
                        focusedBorder: const OutlineInputBorder(
                          borderSide: BorderSide(color: Colors.red, width: 2),
                        ),
                      ),
                    );
                  }),

                  const SizedBox(height: 20),
                ],
              );
            }),

            // ─── KM SECTION (Distance ya Both) ─────────────────────────
            Obx(() {
              if (!updatectrl.showKm) return const SizedBox.shrink();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Last Recorded KM
                  _label("Last Recorded KM"),
                  const SizedBox(height: 10),
                  Obx(
                    () => _disabledField(
                      updatectrl.lastRecordedMiles.value.toInt().toString(),
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Update KM
                  _requiredLabel("Update KM"),
                  const SizedBox(height: 10),
                  Obx(
                        () {
                      // Pehle error message ko check kar lo taaki crash na ho
                      final String? errorMsg = updatectrl.updateKmError.value;
                      final bool hasError = errorMsg != null && errorMsg.isNotEmpty;

                      return TextField(
                        controller: updatectrl.updateKmController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'^\d*\.?\d{0,1}'),
                          ),
                        ],
                        onChanged: (v) {
                          updatectrl.updateKmError.value = updatectrl.validateKm();
                        },
                        decoration: _fieldDecoration(
                          hint: "Enter KM",
                          errorText: hasError ? errorMsg : null,
                        ).copyWith(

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
                      );
                    },
                  ),
                  const SizedBox(height: 20),
                ],
              );
            }),

            const SizedBox(height: 12),

            // ─── Update Button ──────────────────────────────────────────
            Obx(
              () => SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.buttonDanger,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: updatectrl.loading.value
                      ? null
                      : () {
                          // ✅ Dono validate karo
                          final hoursErr = updatectrl.showHours
                              ? updatectrl.validateHours()
                              : null;
                          final kmErr = updatectrl.showKm
                              ? updatectrl.validateKm()
                              : null;

                          updatectrl.updateHoursError.value = hoursErr;
                          updatectrl.updateKmError.value = kmErr;

                          if (hoursErr != null || kmErr != null) return;

                          FocusManager.instance.primaryFocus?.unfocus();

                          AppDialog.showConfirmDialog(
                            title: 'Update Vehicle Data',
                            message:
                                'These changes will impact tire hours/KM.\nDo you wish to proceed?',
                            okText: 'Proceed',
                            cancelText: 'Cancel',
                            onOk: () => updatectrl.submitUpdateHours(),
                          );
                        },
                  child: updatectrl.loading.value
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text(
                          "Update",
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                ),
              ),
            ),

            const SizedBox(height: 16),

            // ─── Cancel ─────────────────────────────────────────────────
            Center(
              child: GestureDetector(
                onTap: () => Get.back(),
                child: const Text(
                  "Cancel",
                  style: TextStyle(
                    color: Colors.red,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _label(String text) =>
      Text(text, style: const TextStyle(color: Colors.black54, fontSize: 13));

  Widget _requiredLabel(String text) => RichText(
    text: TextSpan(
      text: text,
      style: const TextStyle(color: Colors.black, fontSize: 13),
      children: const [
        TextSpan(
          text: " *",
          style: TextStyle(color: Colors.red),
        ),
      ],
    ),
  );

  Widget _disabledField([String? value]) => Container(
    height: 48,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
    decoration: BoxDecoration(
      color: Colors.grey.shade200,
      borderRadius: BorderRadius.circular(6),
      border: Border.all(color: Colors.grey.shade300),
    ),
    child: Text(
      value ?? "",
      style: const TextStyle(
        color: Colors.black54,
        fontWeight: FontWeight.w500,
      ),
    ),
  );
}
