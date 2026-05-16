import 'package:emtrack/routes/app_pages.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import '../controllers/all_tyre_controller.dart';
import '../color/app_color.dart';
import '../controllers/auth_controller.dart';
import '../controllers/preferences_controller.dart';
import '../services/role_service.dart';
import '../utils/app_utils.dart';
import '../utils/local_helper.dart';
import 'create_vehicle_view.dart';
import '../l10n/app_localizations.dart'; // ✅ Localization import added

class AllTyresView extends StatelessWidget {
  AllTyresView({super.key});

  final AllTyreController controller = Get.put(AllTyreController());
  final PreferencesController _preferencesController =
  Get.find<PreferencesController>();
  final AuthController _auth = Get.find<AuthController>();
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          "${t.all} ${LocaleHelper.tyreName(context)}",
          style: const TextStyle(color: Colors.black),
        ),

        centerTitle: true,
        leading: const BackButton(color: AppColors.primary),
      ),
      body: Column(
        children: [
          // Search
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              onChanged: controller.onSearch,
              decoration:  InputDecoration(
                hintText: '${t.searchHint.replaceAll('...', '')} ${LocaleHelper.tyreName(context)} ', // ✅ Localized hint
                prefixIcon: const Icon(Icons.search),
                border: const OutlineInputBorder(),
                focusedBorder: const OutlineInputBorder(
                  borderSide: BorderSide(color: Colors.red, width: 2),
                ),
                enabledBorder: const OutlineInputBorder(
                  borderSide: BorderSide(color: Colors.red, width: 2),
                ),
              ),
            ),
          ),

          // Tab bar
          TabBar(
            controller: controller.tabController,
            isScrollable: true,
            indicatorColor: AppColors.buttonDanger,
            tabAlignment: TabAlignment.start,
            labelColor: AppColors.buttonDanger,
            unselectedLabelColor: AppColors.primary,
            tabs: controller.tabs.map((e) => Tab(text: e)).toList(),
          ),

          // TAB VIEW + LIST
          // TAB VIEW + LIST
          Expanded(
            child: TabBarView(
              controller: controller.tabController,
              children: controller.tabs.map((_) {
                return Obx(() {
                  // LOADING CASE
                  if (controller.isLoading.value &&
                      controller.allTyres.isEmpty) {
                    return const Center(
                      child: CircularProgressIndicator(color: Colors.red),
                    );
                  }

                  // EMPTY CASE
                  if (controller.visibleTyres.isEmpty) {
                    return Center(child: Text(t.noDataAvailable)); // ✅ Localized message
                  }

                  return RefreshIndicator(
                    onRefresh: () => controller.refresh(),
                    color: Colors.red,
                    child: ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      itemCount: controller.visibleTyres.length,
                      itemBuilder: (_, i) {
                        final tyre = controller.visibleTyres[i];
                        return GestureDetector(
                          onTap: () => controller.openBottomSheet(tyre),
                          child: Card(
                            color: Colors.red.shade50.withOpacity(0.9),
                            margin: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            shape: RoundedSuperellipseBorder(
                              side: const BorderSide(
                                color: Colors.red,
                                width: 1,
                              ),
                            ),
                            child: ListTile(
                              title: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      (tyre.brandNo != null)
                                          ? "${tyre.tireSerialNo ?? '-'} / ${tyre.brandNo}"
                                          : (tyre.tireSerialNo ?? '-'),
                                      style: const TextStyle(
                                        color: AppColors.buttonDanger,
                                        fontWeight: FontWeight.bold,
                                      ),
                                      overflow: TextOverflow.ellipsis, // ✅ Serial number bada ho toh wrap ho jaye
                                    ),
                                  ),
                                  if ((tyre.tireId ?? 0) < 0)
                                    Container(
                                      margin: const EdgeInsets.only(left: 6),
                                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Colors.orange.shade700,
                                        borderRadius: BorderRadius.circular(5),
                                      ),
                                      child: Text(
                                        t.pendingSync,
                                        style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                ],
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const SizedBox(height: 4),
                                  // --- Vehicle ID ---
                                  Row(
                                    children: [
                                      Text('${t.vehicleId}:', style: const TextStyle(fontSize: 12)),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          tyre.vehicleNumber ?? '-',
                                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 5),

                                  // --- Size & Type (Using Wrap to prevent data loss) ---
                                  Wrap(
                                    spacing: 10, // Horizontal gap
                                    runSpacing: 4, // Vertical gap agar niche wali line mein jaye
                                    children: [
                                      // Size Section
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text('${t.tyreSize}: ', style: const TextStyle(fontSize: 12)),
                                          Text(
                                            tyre.sizeName ?? '-',
                                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                          ),
                                        ],
                                      ),
                                      // Type Section
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text('${t.vehicleType}: ', style: const TextStyle(fontSize: 12)),
                                          Text(
                                            tyre.typeName ?? '-',
                                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 5),

                                  // --- Status ---
                                  Row(
                                    children: [
                                      Text('${t.status}: ', style: const TextStyle(fontSize: 12)),
                                      Expanded(
                                        child: Text(
                                          tyre.tireStatusName ?? "-",
                                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),                              trailing: SizedBox(
                              width: 70, // ✅ Trailing ko fix width di taaki ye Row se na takraye
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  SvgPicture.asset(
                                    'assets/svgImage/TIRE.svg',
                                    height: 24,
                                    colorFilter: const ColorFilter.mode(Colors.red, BlendMode.srcIn),
                                  ),
                                  const SizedBox(height: 4),
                                  Builder(builder: (_) {
                                    double tread = tyre.currentTreadDepth ?? 0;
                                    if (tread == 0) {
                                      final outside = tyre.outsideTread ?? 0;
                                      final middle  = tyre.middleTread  ?? 0;
                                      final inside  = tyre.insideTread  ?? 0;
                                      // ✅ FIX Bug 2: middleTread bhi include karo average mein
                                      if (middle > 0) {
                                        tread = (outside + middle + inside) / 3;
                                      } else if (outside > 0 || inside > 0) {
                                        tread = (outside + inside) / 2;
                                      }
                                    }
                                    final unit = _preferencesController.selectedMeasurement.value == "Imperial" ? "/32" : "mm";
                                    return FittedBox( // ✅ Tread depth text agar bada ho toh automatically fit ho jaye
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        "${formatNum(tread)} $unit",
                                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                                      ),
                                    );
                                  }),
                                ],
                              ),
                            ),
                            ),                          ),
                        );
                      },
                    ),
                  );
                });
              }).toList(),
            ),
          ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: Obx(() {
        final role = _auth.userRole.value;
        if (!RoleService.canCreateTire(role)) return const SizedBox.shrink();
        return GestureDetector(
          onTap: () => Get.toNamed(AppPages.CREATE_TYRE),
          child: Container(
            margin: const EdgeInsets.only(right: 4, bottom: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset('assets/images/NewTire.png', width: 150),
              ],
            ),
          ),
        );
      }),
      //_createTireFAB(),
    );
  }

  Widget _createTireFAB() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.yellow.shade800,
            foregroundColor: Colors.black,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(40),
                bottomLeft: Radius.circular(40),
                topRight: Radius.circular(40),
                bottomRight: Radius.circular(0),
              ),
            ),
          ),
          onPressed: () {
            Get.toNamed(AppPages.CREATE_TYRE);
          },
          child: const Text(
            'Create New Tire',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ),

        const SizedBox(width: 5),

        FloatingActionButton(
          backgroundColor: Colors.blue.shade900,
          shape: const CircleBorder(),
          onPressed: () {
            Get.toNamed(AppPages.CREATE_TYRE);
          },
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              const Icon(
                Icons.trip_origin, // tire
                color: Colors.white,
                size: 30,
              ),

              Positioned(
                top: -4,
                right: -4,
                child: Container(
                  decoration: const BoxDecoration(
                    color: Colors.red,
                    shape: BoxShape.circle,
                  ),
                  padding: const EdgeInsets.all(2),
                  child: const Icon(Icons.add, color: Colors.white, size: 14),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
      ],
    );
  }

}