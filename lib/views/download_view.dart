import 'package:emtrack/color/app_color.dart';
import 'package:emtrack/controllers/download_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';


class DownloadView extends StatelessWidget {
  const DownloadView({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.put(DownloadController());

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: const Color(0xFFEEEEEE),
        appBar: AppBar(
          backgroundColor: AppColors.primary,
          automaticallyImplyLeading: false,
          title: const Text(
            'Downloading...',
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        body: Center(
          child: Obx(() {
            if (ctrl.hasError.value) {
              return _ErrorCard(ctrl: ctrl);
            }
            return _ProgressCard(ctrl: ctrl);
          }),
        ),
      ),
    );
  }
}

class _ProgressCard extends StatelessWidget {
  final DownloadController ctrl;
  const _ProgressCard({required this.ctrl});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 280,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Row (Spinner + Text)
          Row(
            children: [
              SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(width: 12),

              Expanded(
                child: Obx(() => Text(
                  '${(ctrl.progress.value * 100).toInt()}% Download Completed...',
                  style: const TextStyle(
                    fontSize: 14,
                    color: Colors.black87,
                  ),
                )),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Thin Progress Bar
          Obx(() => LinearProgressIndicator(
            value: ctrl.progress.value,
            minHeight: 3,
            backgroundColor: Color(0xFFE0E0E0),
            valueColor:
            AlwaysStoppedAnimation<Color>(AppColors.primary),
          )),
        ],
      ),
    );
  }
}
// Error Card
class _ErrorCard extends StatelessWidget {
  final DownloadController ctrl;
  const _ErrorCard({required this.ctrl});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 32),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 8, offset: Offset(0, 2)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_rounded, size: 52, color: Colors.redAccent),
          const SizedBox(height: 14),
          Obx(() => Text(
                ctrl.errorMessage.value,
                textAlign: TextAlign.center,
                style:
                    const TextStyle(color: Colors.red, fontSize: 14),
              )),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: ctrl.retry,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
