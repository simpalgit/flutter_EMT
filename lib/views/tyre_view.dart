import 'package:emtrack/controllers/selected_account_controller.dart';
import 'package:emtrack/models/tyre_view_model.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/tyre_view_controller.dart';
import '../utils/local_helper.dart';

class TyreView extends StatefulWidget {
  const TyreView({super.key});

  @override
  State<TyreView> createState() => _TyreViewState();
}

class _TyreViewState extends State<TyreView> {
  late final TyreViewController controller;
  late final SelectedAccountController selectController;
  String _pressureUnitLabel = 'PSI';
  String _kmMilesLabel      = 'KM';

  @override
  void initState() {
    super.initState();
    final int? tireId = Get.arguments is int ? Get.arguments as int : null;
    controller = Get.put(TyreViewController(tireId: tireId));
    selectController = Get.put(SelectedAccountController());
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    final pressure    = await SecureStorage.getPreference('pref_pressure');
    final measurement = await SecureStorage.getPreference('pref_measurement');
    if (!mounted) return;
    setState(() {
      if (pressure != null && pressure.isNotEmpty) {
        _pressureUnitLabel = pressure;
      }
      if (measurement != null && measurement.isNotEmpty) {
        _kmMilesLabel = (measurement.toLowerCase() == 'metric') ? 'KM' : 'Miles';
      }
    });
  }

  @override
  void dispose() {
    Get.delete<TyreViewController>(force: true);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.black,
        centerTitle: true,
        title: Text(
          "View ${LocaleHelper.tyreName}",   // ✅ — no Obx needed
          style: const TextStyle(color: Colors.white),
        ),        leading: const BackButton(color: Colors.white),
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(child: CircularProgressIndicator(color: Colors.red));
        }

        final tyre = controller.tyre.value;
        if (tyre == null) {
          return const Center(child: Text("No data available"));
        }

        return Column(
          children: [
            _infoCard(tyre),
            _tabBar(),
            Expanded(
              child: TabBarView(
                controller: controller.tabController,
                children: [
                  _identificationTab(tyre),
                  _descriptionTab(tyre),
                  _treadDepthTab(tyre),
                  _costsTab(tyre),
                ],
              ),
            ),
          ],
        );
      }),
    );
  }

  Widget _infoCard(TyreViewModel tyre) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Color(0xFFEEEEEE))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Selected Parent Account and Location:",
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
          const SizedBox(height: 4),
          Obx(() => Text(
            "${selectController.parentAccountName.value} - ${selectController.locationName.value}",
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.red),
          )),
          const Divider(height: 20),
          const Text("Vehicle Number:", style: TextStyle(fontSize: 12, color: Colors.grey)),
          const SizedBox(height: 2),
          Text(
            tyre.vehicleNumber != null && tyre.vehicleNumber!.isNotEmpty
                ? tyre.vehicleNumber!
                : 'N/A',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _tabBar() {
    return TabBar(
      padding: const EdgeInsets.symmetric(horizontal: 0),
      tabAlignment: TabAlignment.start,
      controller: controller.tabController,
      isScrollable: true,
      indicator: BoxDecoration(
        color: Colors.red,
        borderRadius: BorderRadius.circular(2),
      ),
      labelColor: Colors.white,
      unselectedLabelColor: Colors.black,
      tabs: const [
        Tab(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Text("Identification"),
          ),
        ),
        Tab(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Text("Description"),
          ),
        ),
        Tab(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Text("Tread Depth"),
          ),
        ),
        Tab(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Text("Costs"),
          ),
        ),
      ],
    );
  }

  Widget _row(String title, String value, {String? subvalue}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(color: Colors.grey, fontSize: 13)),
          const SizedBox(height: 3),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  value.isEmpty ? '-' : value,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ),
              if (subvalue != null)
                Text(
                  "$subvalue% Worn",
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.red,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _identificationTab(TyreViewModel tyre) {

    // ✅ FIX: DateTime parse/toLocal nahi — string split karo
    String fmtDate(dynamic d) {
      if (d == null) return '-';
      try {
        final raw      = d.toString().trim();
        // Agar already DateTime object hai
        if (d is DateTime) {
          return "${d.day.toString().padLeft(2,'0')}/"
              "${d.month.toString().padLeft(2,'0')}/"
              "${d.year}";
        }
        // String hai — split karo
        final datePart = raw.contains('T') ? raw.split('T')[0] : raw.split(' ')[0];
        final parts    = datePart.split('-');
        if (parts.length < 3) return raw;
        final year     = parts[0];
        final month    = parts[1];
        final day      = parts[2];
        return "$day/$month/$year";
      } catch (_) {
        return '-';
      }
    }

    String brandNoDisplay = "-";
    if (tyre.brandNo != null) {
      String val = tyre.brandNo.toString().trim();
      if (val != "" && val != "0" && val != "null") {
        brandNoDisplay = val;
      }
    }

    final mileage   = tyre.mileageType?.toString().toLowerCase() ?? "";
    final bool showHours =
        mileage != "2" && mileage != "distance" && mileage != "miles";
    final bool showKm =
        mileage == "2" ||
            mileage == "distance" ||
            mileage == "miles" ||
            mileage == "3" ||
            mileage == "both";

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _row("Tire Serial Number",  tyre.tireSerialNo ?? '-'),
        _row("Brand Number",        brandNoDisplay),
        _row("Registered Date",    LocaleHelper.formatApiDate(tyre.registeredDate?.toString())),  // ✅
        _row("Evaluation Number",   tyre.evaluationNo ?? '-'),
        _row("Purchase Order Number", tyre.poNo ?? '-'),
        _row("Lot Number",          tyre.lotNo ?? '-'),
        _row(
          "Disposition",
          controller.getDispositionName(
            tyre.dispositionId,
            fallbackName: tyre.dispositionName,
          ),
        ),
        _row(
          "Status",
          controller.getTireStatusName(
            tyre.tireStatusId,
            fallbackName: tyre.tireStatusName,
          ),
        ),
        _row("Tracking Method", controller.getTrackingMethod(tyre.mileageType)),
        _row("Wheel Position",  tyre.wheelPosition ?? '-'),
        if (showHours) _row("Current Hours", _fmt(tyre.currentHours)),
        if (showKm)    _row("Current $_kmMilesLabel",    _fmt(tyre.currentMiles)),
      ],
    );
  }
  Widget _descriptionTab(TyreViewModel tyre) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _row(
          "Manufacturer",
          controller.getManufacturerName(
            tyre.manufacturerId ?? 0,
            fallbackName: tyre.manufacturerName,
          ),
        ),

        // ✅ UPDATED: Multiple sizes dikhane ke liye
        _row(
          "Tire Size",
          controller.getMultiTireSizeNames(
            tyre.sizeId, // Ye ab list ya comma string handle karega
            fallbackName: tyre.sizeName,
          ),
        ),

        _row(
          "Type",
          controller.getTypeName(tyre.typeId ?? 0, fallbackName: tyre.typeName),
        ),
        _row(
          "Star Rating",
          (tyre.starRatingId != null &&
              tyre.starRatingId! >= 1 &&
              tyre.starRatingId! <= 5)
              ? ["**", "***", "****", "*/**", "***/****"][tyre.starRatingId! -
              1]
              : (tyre.ratingName ?? "-"),
        ),
        _row("Ind. Code", controller.getIndCodeName(tyre.indCodeId ?? 0)),
        _row(
          "Compound",
          controller.getCompoundName(
            tyre.compoundId ?? 0,
            fallbackName: tyre.compoundName,
          ),
        ),
        _row(
          "Load Rating",
          controller.getLoadRatingName(tyre.loadRatingId ?? 0),
        ),
        _row(
          "Speed Rating",
          controller.getSpeedRatingName(tyre.speedRatingId ?? 0),
        ),
      ],
    );
  }

  Widget _treadDepthTab(TyreViewModel tyre) {
    final orig   = tyre.originalTread ?? 0;
    final remove = tyre.removeAt ?? 0;

    // ✅ Worn % calculate karo
    String wornPct(double? tread) {
      if (orig <= remove) return '0';
      final t   = tread ?? 0;
      final pct = ((1 - (t - remove) / (orig - remove)) * 100).round();
      return pct.toString();
    }

    // ✅ Warning dikhani chahiye?
    bool isWarn(double? tread) {
      if (orig <= remove) return false;
      final t   = tread ?? 0;
      final pct = ((1 - (t - remove) / (orig - remove)) * 100).round();
      return pct > 100 || pct < 0;
    }

    // ✅ Row + warning message niche
    Widget rowWithWarn(String label, double? tread) {
      final pct  = wornPct(tread);
      final warn = isWarn(tread);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _row(label, _fmt(tread), subvalue: pct),
          if (warn)
            Padding(
              padding: const EdgeInsets.only(bottom: 10, top: 2),
              child: Text(
                "$pct% worn",
                style: const TextStyle(
                  color: Colors.red,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
        ],
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _row("Original Tread",      _fmt(tyre.originalTread)),
        _row("Remove At",           _fmt(tyre.removeAt)),
        _row("Purchased Tread",     _fmt(tyre.purchasedTread)),
        rowWithWarn("Outside Tread", tyre.outsideTread), // ✅
        rowWithWarn("Inside Tread",  tyre.insideTread),  // ✅
        _row("Middle Tread",        _fmt(tyre.middleTread)),
        _row("Current Tread Depth", _fmt(tyre.currentTreadDepth)),
        _row("% Worn",              "${_fmt(tyre.percentageWorn)}%"),
        _row("Recommended Pressure (${_pressureUnitLabel})", _fmt(tyre.recommendedPressure)),
        _row("Current Pressure (${_pressureUnitLabel})",    _fmt(tyre.currentPressure)),
      ],
    );
  }
  Widget _costsTab(TyreViewModel tyre) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _row("Purchase Cost", _fmt(tyre.purchaseCost)),
        _row("Casing Value", _fmt(tyre.casingValue)),
        _row("Fill Type", controller.getFillTypeName(tyre.fillTypeId ?? 0)),
        _row("Fill Cost", _fmt(tyre.fillCost)),
        _row("Number of Repairs", (tyre.repairCount ?? 0).toString()),
        _row("Repair Cost", _fmt(tyre.repairCost)),
        _row("Number of Retreads", (tyre.retreadCount ?? 0).toString()),
        _row("Retread Cost", _fmt(tyre.retreadCost)),
        _row("Warranty Adjustment", _fmt(tyre.warrantyAdjustment)),
        _row("Cost Adjustment", _fmt(tyre.costAdjustment)),
        _row("Sold Amount", _fmt(tyre.soldAmount)),
        _row("Net Cost", _fmt(tyre.netCost)),
      ],
    );
  }

  String _fmt(num? v) {
    if (v == null) return '-';
    return v % 1 == 0 ? v.toInt().toString() : v.toString();
  }
}