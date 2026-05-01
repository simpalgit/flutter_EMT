import 'package:emtrack/routes/app_pages.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import '../controllers/all_tyre_controller.dart';
import '../color/app_color.dart';
import '../controllers/preferences_controller.dart';
import '../utils/app_utils.dart';
import '../utils/local_helper.dart';
import 'create_vehicle_view.dart';

class AllTyresView extends StatelessWidget {
  AllTyresView({super.key});

  final AllTyreController controller = Get.put(AllTyreController());
  final PreferencesController _preferencesController =
      Get.find<PreferencesController>();
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          "All ${LocaleHelper.tyreName}",
          style: const TextStyle(color: Colors.white),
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
              decoration: const InputDecoration(
                hintText: 'Filter Tires',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
                focusedBorder: OutlineInputBorder(
                  borderSide: BorderSide(color: Colors.red, width: 2),
                ),
                enabledBorder: OutlineInputBorder(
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
                    return const Center(child: Text('No Data To Display'));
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
                              title: Text(
                                (tyre.brandNo != null)
                                    ? "${tyre.tireSerialNo ?? '-'} / ${tyre.brandNo}"
                                    : (tyre.tireSerialNo ?? '-'),
                                style: const TextStyle(
                                  color: AppColors.buttonDanger,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        'Vehicle Id:',
                                        style: TextStyle(fontSize: 12),
                                      ),
                                      SizedBox(width: 3),
                                      Text(
                                        tyre.vehicleNumber ?? '-',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                  SizedBox(height: 5),
                                  Row(
                                    children: [
                                      Row(
                                        children: [
                                          Text(
                                            'Size: ',
                                            style: TextStyle(fontSize: 12),
                                          ),
                                          Text(
                                            ' ${tyre.sizeName ?? '-'}  ',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ],
                                      ),
                                      SizedBox(height: 5),
                                      Row(
                                        children: [
                                          Text(
                                            'Type:',
                                            style: TextStyle(fontSize: 12),
                                          ),
                                          Text(
                                            ' ${tyre.typeName ?? '-'}',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                  SizedBox(height: 5),
                                  Row(
                                    children: [
                                      Text(
                                        'Status: ',
                                        style: TextStyle(fontSize: 12),
                                      ),
                                      Text(
                                        tyre.tireStatusName ?? " ",
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              trailing: Column(
                                children: [
                                  SvgPicture.asset(
                                    'assets/svgImage/tire.svg',
                                    color: Colors.red,
                                    height: 30,
                                  ),

                                  // const Icon(
                                  //   Icons.settings,
                                  //   color: AppColors.buttonDanger,
                                  //   size: 34,
                                  // ),
                                  Builder(builder: (_) {
                                    // Fallback: agar currentTreadDepth 0 ya null hai toh outside+inside se calculate karo
                                    double tread = tyre.currentTreadDepth ?? 0;
                                    if (tread == 0) {
                                      final outside = tyre.outsideTread ?? 0;
                                      final inside  = tyre.insideTread  ?? 0;
                                      if (outside > 0 || inside > 0) {
                                        tread = (outside + inside) / 2;
                                      }
                                    }
                                    final unit = _preferencesController.selectedMeasurement.value == "Imperial"
                                        ? "/32"
                                        : "/mm";
                                    return Text(
                                      "${formatNum(tread)} $unit",   // ← single space, no double slash
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    );
                                  }),                                ],
                              ),
                            ),
                          ),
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
      floatingActionButton: Material(
        color: Colors.transparent,
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () => Get.to(() => CreateVehicleView()),
          borderRadius: BorderRadius.circular(24),
          splashColor: Colors.transparent,

          highlightColor: Colors.transparent,
          child: Padding(
            padding: const EdgeInsets.all(5),

            child: Image.asset('assets/images/NewTire.png', height: 47),
          ),
        ),
      ),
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
