import 'package:emtrack/controllers/selected_account_controller.dart';
import 'package:emtrack/models/tyre_view_model.dart';
import 'package:emtrack/routes/app_pages.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/tyre_view_controller.dart';
import '../l10n/app_localizations.dart';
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
    final t = AppLocalizations.of(context)!; // ✅ Added localization instance

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.black,
        centerTitle: true,
        title: Text(
          t.viewTyre, // ✅ Localized
          style: const TextStyle(color: Colors.white),
        ),
        leading: const BackButton(color: Colors.white),
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(child: CircularProgressIndicator(color: Colors.red));
        }

        final tyre = controller.tyre.value;
        if (tyre == null) {
          return Center(child: Text(t.noDataAvailable)); // ✅ Localized
        }

        return Column(
          children: [
            _infoCard(tyre, t), // ✅ Passed t
            _tabBar(t), // ✅ Passed t
            Expanded(
              child: TabBarView(
                controller: controller.tabController,
                children: [
                  _identificationTab(tyre, t), // ✅ Passed t
                  _descriptionTab(tyre, t), // ✅ Passed t
                  _treadDepthTab(tyre, t), // ✅ Passed t
                  _costsTab(tyre, t), // ✅ Passed t
                ],
              ),
            ),
          ],
        );
      }),
    );
  }

  Widget _infoCard(TyreViewModel tyre, AppLocalizations t) {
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
          Text(
            t.selectedParentAccountLocation, // ✅ Localized
            style: const TextStyle(fontSize: 12, color: Colors.grey),
          ),
          const SizedBox(height: 4),
          Obx(() => Text(
            "${selectController.parentAccountName.value} - ${selectController.locationName.value}",
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.red),
          )),
          const Divider(height: 20),
          Text(t.vehicleNumber, style: const TextStyle(fontSize: 12, color: Colors.grey)), // ✅ Localized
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

  Widget _tabBar(AppLocalizations t) {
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
      tabs: [
        Tab(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Text(t.identification), // ✅ Localized
          ),
        ),
        Tab(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Text(t.description), // ✅ Localized
          ),
        ),
        Tab(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Text(t.treadDepth), // ✅ Localized
          ),
        ),
        Tab(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Text(t.costs), // ✅ Localized
          ),
        ),
      ],
    );
  }

  Widget _row(String title, String value, {String? subvalue, AppLocalizations? t}) {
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
                  "$subvalue${t?.percentageWorn ?? "% Worn"}", // ✅ Localized % Worn if t is passed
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

  Widget _identificationTab(TyreViewModel tyre, AppLocalizations t) {
    String fmtDate(dynamic d) {
      if (d == null) return '-';
      try {
        final raw      = d.toString().trim();
        if (d is DateTime) {
          return "${d.day.toString().padLeft(2,'0')}/"
              "${d.month.toString().padLeft(2,'0')}/"
              "${d.year}";
        }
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

    // NAYA ✅
    String brandNoDisplay = "-";
    if (tyre.brandNo != null) {
      String val = tyre.brandNo.toString().trim();
      if (val.isNotEmpty && val != "0" && val != "null" && val != "0.0") {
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
        _row(t.tyreSerialNumber,  tyre.tireSerialNo ?? '-'), // ✅ Localized
        _row(t.brandNumber,        brandNoDisplay), // ✅ Localized
        _row(t.registerDate,    LocaleHelper.formatApiDate(tyre.registeredDate?.toString())),
        _row(t.evaluationNumber,   tyre.evaluationNo ?? '-'), // ✅ Localized
        _row(t.purchaseOrderNumber, tyre.poNo ?? '-'), // ✅ Localized
        _row(t.lotNumber,          tyre.lotNo ?? '-'), // ✅ Localized
        _row(t.disposition, controller.getDispositionName(tyre.dispositionId, fallbackName: tyre.dispositionName)),
        _row(t.status, controller.getTireStatusName(tyre.tireStatusId, fallbackName: tyre.tireStatusName)),
        _row(t.trackingMethod, controller.getTrackingMethod(tyre.mileageType)),
        _row(t.wheelPosition,  tyre.wheelPosition ?? '-'),
        if (showHours) _row(t.currentHours, _fmt(tyre.currentHours)),
        if (showKm)    _row("${t.currentDistance} $_kmMilesLabel",    _fmt(tyre.currentMiles)), // ✅ Localized
      ],
    );
  }
  Widget _descriptionTab(TyreViewModel tyre, AppLocalizations t) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _row(t.manufacturer, controller.getManufacturerName(tyre.manufacturerId ?? 0, fallbackName: tyre.manufacturerName)),
        _row(t.tyreSize, controller.getMultiTireSizeNames(tyre.sizeId, fallbackName: tyre.sizeName)),
        _row(t.vehicleType, controller.getTypeName(tyre.typeId ?? 0, fallbackName: tyre.typeName)),
        _row(
          // Label decide karo: starRatingId > 0 → Star Rating, else Ply Rating
          // plyId==1123 ek purana dummy value tha (star selected hone pe bhi bhejte the)
          (tyre.starRatingId != null && tyre.starRatingId! > 0) ? t.starRating : "Ply Rating",
          // Value decide karo
          (tyre.starRatingId != null && tyre.starRatingId! > 0)
          // ✅ Star Rating selected: 1-5 range mein symbol, warna ratingName
              ? ((tyre.starRatingId! >= 1 && tyre.starRatingId! <= 5)
              ? ["**", "***", "****", "*/**", "***/****"][tyre.starRatingId! - 1]
              : (tyre.ratingName ?? "-"))
          // ✅ Ply Rating selected: plyId > 0 aur 1123 nahi ho toh name fetch karo
              : (tyre.plyId != null && tyre.plyId! > 0 && tyre.plyId != 1123
              ? (controller.getPlyRatingName(tyre.plyId).isNotEmpty &&
              controller.getPlyRatingName(tyre.plyId) != "-"
              ? controller.getPlyRatingName(tyre.plyId)
              : (tyre.ratingName ?? "-"))
              : (tyre.ratingName ?? "-")),
        ),
        _row(t.indCode, controller.getIndCodeName(tyre.indCodeId ?? 0)),
        _row(t.compound, controller.getCompoundName(tyre.compoundId ?? 0, fallbackName: tyre.compoundName)),
        _row(t.loadRating, controller.getLoadRatingName(tyre.loadRatingId ?? 0)),
        _row(t.speedRating, controller.getSpeedRatingName(tyre.speedRatingId ?? 0)),
      ],
    );
  }

  Widget _treadDepthTab(TyreViewModel tyre, AppLocalizations t) {
    final orig   = tyre.originalTread ?? 0;
    final remove = tyre.removeAt ?? 0;

    String wornPct(double? tread) {
      if (orig <= remove) return '0';
      final t   = tread ?? 0;
      final pct = ((1 - (t - remove) / (orig - remove)) * 100).round();
      return pct.toString();
    }

    bool isWarn(double? tread) {
      if (orig <= remove) return false;
      final t   = tread ?? 0;
      final pct = ((1 - (t - remove) / (orig - remove)) * 100).round();
      return pct > 100 || pct < 0;
    }

    Widget rowWithWarn(String label, double? tread) {
      final pct  = wornPct(tread);
      final warn = isWarn(tread);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _row(label, _fmt(tread), subvalue: pct, t: t), // ✅ Passed t for % Worn
          if (warn)
            Padding(
              padding: const EdgeInsets.only(bottom: 10, top: 2),
              child: Text(
                "$pct${t.percentageWorn}", // ✅ Localized % worn warning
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
        _row(t.originalTread,      _fmt(tyre.originalTread)),
        _row(t.removeAt,           _fmt(tyre.removeAt)),
        _row(t.purchasedTread,     _fmt(tyre.purchasedTread)),
        rowWithWarn(t.outside, tyre.outsideTread),
        if ((tyre.middleTread ?? 0) > 0) rowWithWarn("Middle Tread", tyre.middleTread),
        rowWithWarn(t.inside,  tyre.insideTread),
        _row(t.currentTreadDepth, _fmt(tyre.currentTreadDepth)),
        _row(t.percentageWorn,              "${_fmt(tyre.percentageWorn)}%"),
        _row("${t.recommendedPressure} (${_pressureUnitLabel})", _fmt(tyre.recommendedPressure)),
        _row("${t.currentPressure} (${_pressureUnitLabel})",    _fmt(tyre.currentPressure)),
      ],
    );
  }
  Widget _costsTab(TyreViewModel tyre, AppLocalizations t) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _row(t.purchaseCostA, _fmt(tyre.purchaseCost)),
        _row(t.casingValueB, _fmt(tyre.casingValue)),
        _row(t.fillType, controller.getFillTypeName(tyre.fillTypeId ?? 0)),
        _row(t.fillCost, _fmt(tyre.fillCost)),
        _row("Number of Repairs", (tyre.repairCount ?? 0).toString()), // This wasn't in your keys, kept as is
        _row(t.repairCost, _fmt(tyre.repairCost)),
        _row(t.numberOfRetreads, (tyre.retreadCount ?? 0).toString()),
        _row(t.retreadCost, _fmt(tyre.retreadCost)),
        _row(t.warrantyAdjustment, _fmt(tyre.warrantyAdjustment)),
        _row(t.costAdjustment, _fmt(tyre.costAdjustment)),
        _row(t.soldAmount, _fmt(tyre.soldAmount)),
        _row(t.netCost, _fmt(tyre.netCost)),
      ],
    );
  }

  String _fmt(num? v) {
    if (v == null) return '-';
    return v % 1 == 0 ? v.toInt().toString() : v.toString();
  }
}