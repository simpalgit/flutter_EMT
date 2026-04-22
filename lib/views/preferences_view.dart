import 'package:emtrack/color/app_color.dart';
import 'package:emtrack/controllers/preferences_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class PreferencesView extends GetView<PreferencesController> {
  PreferencesView({super.key});

  @override
  final PreferencesController controller = Get.put(PreferencesController());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        iconTheme: const IconThemeData(color: Colors.white),
        backgroundColor: AppColors.primary,
        centerTitle: true,
        title: const Text(
          "Preferences",
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(
            child: CircularProgressIndicator(color: Colors.red),
          );
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 8),
              _buildSectionLabel("Language"),
              const SizedBox(height: 6),
              _selector(
                title: "Language",
                value: controller.selectedLanguage,
                items: controller.languages,
                onSelect: controller.updateLanguage,
              ),
              const SizedBox(height: 16),
              _buildSectionLabel("Measurement System"),
              const SizedBox(height: 6),
              _selector(
                title: "Measurement System",
                value: controller.selectedMeasurement,
                items: controller.measurementSystems,
                onSelect: controller.updateMeasurement,
              ),
              const SizedBox(height: 16),
              _buildSectionLabel("Pressure Unit"),
              const SizedBox(height: 6),
              _selector(
                title: "Pressure Unit",
                value: controller.selectedPressure,
                items: controller.pressureUnits,
                onSelect: controller.updatePressure,
              ),
              const SizedBox(height: 32),
              _primaryButton(
                text: "Update",
                onTap: controller.updatePre,
              ),
              const SizedBox(height: 12),
              _secondaryButton(
                text: "Cancel",
                onTap: controller.cancelPreferences,
              ),
              const SizedBox(height: 24),
            ],
          ),
        );
      }),
    );
  }

  Widget _buildSectionLabel(String label) {
    return Text(
      label,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: Colors.black54,
        letterSpacing: 0.3,
      ),
    );
  }

  Widget _selector({
    required String title,
    required RxString value,
    required List<String> items,
    required Function(String) onSelect,
  }) {
    return Obx(
          () => GestureDetector(
        onTap: () => _showSelectionDialog(
          title: title,
          items: items,
          currentValue: value.value,
          onSelect: onSelect,
        ),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey.shade300),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  value.value.isEmpty ? 'Select $title' : value.value,
                  style: TextStyle(
                    fontSize: 15,
                    color: value.value.isEmpty
                        ? Colors.grey.shade500
                        : Colors.black87,
                  ),
                ),
              ),
              const Icon(Icons.keyboard_arrow_down_rounded,
                  color: Colors.black54),
            ],
          ),
        ),
      ),
    );
  }

  void _showSelectionDialog({
    required String title,
    required List<String> items,
    required String currentValue,
    required Function(String) onSelect,
  }) {
    final RxString tempValue = currentValue.obs;

    Get.dialog(
      AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        titlePadding: EdgeInsets.zero,
        contentPadding: const EdgeInsets.symmetric(horizontal: 0, vertical: 4),
        actionsPadding: EdgeInsets.zero,
        title: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 17,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            const Divider(height: 1, thickness: 1),
          ],
        ),
        content: SizedBox(
          height: 260,
          width: Get.width * 0.8,
          child: ListView.builder(
              itemCount: items.length,
              itemBuilder: (_, i) {
                final e = items[i];
                final isSelected = tempValue.value == e;
                return ListTile(
                  dense: true,
                  title: Text(
                    e,
                    style: TextStyle(
                      fontSize: 15,
                      color: isSelected ? Colors.red : Colors.black87,
                      fontWeight: isSelected
                          ? FontWeight.w600
                          : FontWeight.normal,
                    ),
                  ),
                  trailing: isSelected
                      ? const Icon(Icons.check_circle,
                      color: Colors.red, size: 20)
                      : null,
                  onTap: () => tempValue.value = e,
                );
              },
            ),
          ),

        actions: [
          const Divider(height: 1, thickness: 1),
          Row(
            children: [
              Expanded(
                child: TextButton(
                  onPressed: () => Get.back(),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.grey.shade700,
                    shape: const RoundedRectangleBorder(
                      borderRadius:
                      BorderRadius.only(bottomLeft: Radius.circular(12)),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: const Text("Cancel", style: TextStyle(fontSize: 15)),
                ),
              ),
              Container(width: 1, height: 48, color: Colors.grey.shade300),
              Expanded(
                child: TextButton(
                  onPressed: () {
                    if (tempValue.value.isNotEmpty) {
                      onSelect(tempValue.value);
                    }
                    Get.back();
                  },
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.red,
                    shape: const RoundedRectangleBorder(
                      borderRadius:
                      BorderRadius.only(bottomRight: Radius.circular(12)),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: const Text(
                    "OK",
                    style: TextStyle(
                        fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
      barrierDismissible: false,
    );
  }

  Widget _primaryButton({
    required String text,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton(
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
        child: Text(
          text,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  Widget _secondaryButton({
    required String text,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: AppColors.primary, width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
        child: Text(
          text,
          style: TextStyle(
            color: AppColors.primary,
            fontSize: 16,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }
}