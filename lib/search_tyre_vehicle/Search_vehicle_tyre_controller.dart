  import 'dart:convert';
  import 'package:emtrack/inspection/vehicle_inspe_controller.dart';
  import 'package:emtrack/inspection/vehicle_inspe_view.dart';
  import 'package:emtrack/views/inspect_tyre_view.dart';
  import 'package:emtrack/inspection/vehicle_inspe_model.dart';
  import 'package:emtrack/search_tyre_vehicle/vehicle_item_model.dart';
  import 'package:emtrack/search_tyre_vehicle/tire_item_model.dart';
  import 'package:emtrack/search_tyre_vehicle/search_api_service.dart';
  import 'package:emtrack/utils/secure_storage.dart';
  import 'package:get/get.dart';

  class SearchVehicleTyreController extends GetxController {
    final SearchApi api = SearchApi();

    RxInt selectedTab = 0.obs;
    RxString searchText = ''.obs;

    RxList<VehicleItem> vehicles    = <VehicleItem>[].obs;
    RxList<TireItem> tyres          = <TireItem>[].obs;
    RxList<VehicleItem> recentVehicles = <VehicleItem>[].obs;
    RxList<TireItem> recentTyres    = <TireItem>[].obs;
    RxList<dynamic> visibleList     = <dynamic>[].obs;

    RxBool isLoading = false.obs;

    bool _isNavigating = false;

    @override
    void onInit() {
      super.onInit();
      loadData();
      loadRecentFromStorage();
    }

    Future<void> loadData() async {
      try {
        isLoading.value = true;
        final String? accountIdStr = await SecureStorage.getParentAccountId();
        if (accountIdStr == null || accountIdStr.isEmpty) return;

        final int? accountId = int.tryParse(accountIdStr);
        if (accountId == null) return;

        vehicles.value = await api.fetchVehicles(accountId);
        tyres.value    = await api.fetchTyres(accountId);

        print("✅ Vehicles loaded: ${vehicles.length}");
        print("✅ Tyres loaded: ${tyres.length}");

        updateVisibleList();
      } catch (e) {
        print("❌ loadData Error: $e");
      } finally {
        isLoading.value = false;
      }
    }

    Future<void> loadRecentFromStorage() async {
      try {
        final savedVehiclesStr = await SecureStorage.getVehicle();
        if (savedVehiclesStr != null && savedVehiclesStr.isNotEmpty) {
          final List decoded = jsonDecode(savedVehiclesStr);
          recentVehicles.value = decoded.map((e) => VehicleItem.fromJson(e)).toList();
        }

        final savedTyresStr = await SecureStorage.getTyre();
        if (savedTyresStr != null && savedTyresStr.isNotEmpty) {
          final List decoded = jsonDecode(savedTyresStr);
          recentTyres.value = decoded.map((e) => TireItem.fromJson(e)).toList();
        }
      } catch (e) {
        print("⚠️ loadRecentFromStorage error: $e");
      }
    }

    Future<void> _saveRecentVehicles() async {
      final list = recentVehicles.map((e) => e.toJson()).toList();
      await SecureStorage.saveVehicle(jsonEncode(list));
    }

    Future<void> _saveRecentTyres() async {
      final list = recentTyres.map((e) => e.toJson()).toList();
      await SecureStorage.saveTyre(jsonEncode(list));
    }

    void switchTab(int index) {
      selectedTab.value = index;
      searchText.value  = '';
      updateVisibleList();
    }

    void onSearch(String value) {
      searchText.value = value;
      updateVisibleList();
    }

    void updateVisibleList() {
      final query = searchText.value.toLowerCase().trim();

      if (selectedTab.value == 0) {
        // ✅ Vehicle search — vehicleNumber, manufacturer, typeName, modelName se
        if (query.isEmpty) {
          visibleList.value = List.from(vehicles);
        } else {
          visibleList.value = vehicles.where((v) {
            return (v.vehicleNumber ?? '').toLowerCase().contains(query) ||
                (v.manufacturer  ?? '').toLowerCase().contains(query) ||
                (v.typeName      ?? '').toLowerCase().contains(query) ||
                (v.modelName     ?? '').toLowerCase().contains(query);
          }).toList();
        }
      } else {
        // ✅ Tyre search — tireSerialNo se
        if (query.isEmpty) {
          visibleList.value = List.from(tyres);
        } else {
          visibleList.value = tyres.where((t) {
            return (t.tireSerialNo ?? '').toLowerCase().contains(query);
          }).toList();
        }
      }

      print("🔍 Search '$query' → ${visibleList.length} results");
    }

    void selectItem(dynamic item) {
      if (selectedTab.value == 0) {
        final vehicle = item as VehicleItem;

        if (!recentVehicles.any((e) => e.vehicleId == vehicle.vehicleId)) {
          recentVehicles.add(vehicle);
          _saveRecentVehicles();
        }

        if (!_isNavigating) {
          _isNavigating = true;
          Get.back();

          // ✅ Controller force delete karo
          if (Get.isRegistered<VehicleInspeController>()) {
            Get.delete<VehicleInspeController>(force: true);
          }

          Get.to(
                () => VehicleInspeView(),
            arguments: vehicle.vehicleId,
          )?.then((_) => _isNavigating = false);
        }
      } else {
        final tyre = item as TireItem;

        if (!recentTyres.any((e) => e.tireId == tyre.tireId)) {
          recentTyres.add(tyre);
          _saveRecentTyres();
        }

        if (!_isNavigating) {
          _isNavigating = true;

          // ✅ Mapping TireItem to InstalledTire
          final passingData = InstalledTire(
            tireId: tyre.tireId,
            tireSerialNo: tyre.tireSerialNo,
            wheelPosition: tyre.wheelPosition,
            currentHours: tyre.currentHours,
            currentMiles: tyre.currentMiles,
            currentTreadDepth: tyre.currentTreadDepth,
            percentageWorn: tyre.percentageWorn,

            // ✅ Sabse important: Search se milne wala ID aur Number
            vehicleId: tyre.vehicleId ?? 0,
            brandNo: tyre.vehicleNumber, // Hum brandNo ya kisi string field mein vehicle number bhej sakte hain temporary display ke liye

            inspectionDate: tyre.inspectionDate,
            outsideTread: tyre.outsideTread ?? 0.0,
            insideTread: tyre.insideTread ?? 0.0,
            currentPressure: tyre.currentPressure ?? 0.0,
            originalTread: tyre.originalTread ?? 0.0,
            removeAt: tyre.removeAt ?? 0.0,
          );

          Get.back();
          Get.to(() => InspectTyreView(), arguments: passingData)
              ?.then((_) => _isNavigating = false);
        }
      }    }

    void removeRecentVehicle(VehicleItem item) {
      recentVehicles.removeWhere((e) => e.vehicleId == item.vehicleId);
      _saveRecentVehicles();
    }

    void removeRecentTyre(TireItem item) {
      recentTyres.removeWhere((e) => e.tireId == item.tireId);
      _saveRecentTyres();
    }

    void clearSearch() {
      searchText.value = '';
      updateVisibleList();
    }
  }