import 'dart:convert';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:emtrack/inspection/update_hours_view.dart';
import 'package:emtrack/inspection/vehicle_inspe_model.dart';
import 'package:emtrack/inspection/vehicle_inspe_service.dart';
import 'package:emtrack/models/tyre_model.dart';
import 'package:emtrack/routes/app_pages.dart';
import 'package:emtrack/services/offline_hive_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path/path.dart' as p; // ✅ Added safely for file parsing
import 'package:path_provider/path_provider.dart'; // ✅ Added safely for secure storage directory

import '../utils/app_snackbar.dart';
import 'package:emtrack/utils/app_logger.dart';

class VehicleInspeController extends GetxController {
  final VehicleInspeService service = VehicleInspeService();

  RxList<InstalledTire> tires = <InstalledTire>[].obs;
  VehicleInspectionModel? model;

  final TextEditingController commentsCtrl = TextEditingController();
  final TextEditingController vehicleNumberCtrl = TextEditingController();
  final TextEditingController vehicleIdCtrl = TextEditingController();
  final TextEditingController hoursCtrl = TextEditingController();
  final TextEditingController kmCtrl = TextEditingController();

  RxString vehicleId = ''.obs;
  RxString hours = ''.obs;
  RxString km = ''.obs;
  RxString mileageType = 'Both'.obs;
  RxBool isSubmitting = false.obs;
  RxBool showHourWarning = true.obs;
  RxBool isUploadingImages = false.obs;
  RxBool isLoading = false.obs;
  RxBool isOffline = false.obs;

  double _serverHours = 0.0;
  double _serverKm = 0.0;

  RxList<File> uploadedImages = <File>[].obs;
  final ImagePicker _picker = ImagePicker();

  Rxn<VehicleInspectionResponse> inspectionResponse =
  Rxn<VehicleInspectionResponse>();

  String get _prefsKey => 'vehicle_images_${vehicleId.value}';
  String get _hoursDeltaKey => 'vehicle_hours_delta_${vehicleId.value}';
  String get _kmDeltaKey => 'vehicle_km_delta_${vehicleId.value}';
  String get _prevHoursKey => 'vehicle_prev_hours_${vehicleId.value}';
  String get _prevKmKey => 'vehicle_prev_km_${vehicleId.value}';
  String get _tireDeltaMapKey => 'tire_hours_delta_map_${vehicleId.value}';
  String get _tireMileDeltaMapKey => 'tire_km_delta_map_${vehicleId.value}';
  String get _tireCommentMapKey => 'tire_comment_map_${vehicleId.value}';
  String get _vehicleCommentKey => 'vehicle_comment_${vehicleId.value}';

  bool get showHours =>
      mileageType.value == '1' ||
          mileageType.value == '3' ||
          mileageType.value == 'Hours' ||
          mileageType.value == 'Both';

  bool get showKm =>
      mileageType.value == '2' ||
          mileageType.value == '3' ||
          mileageType.value == 'Distance' ||
          mileageType.value == 'Both';

  @override
  void onInit() {
    super.onInit();
    final argVehicleId = Get.arguments;

    if (argVehicleId == null) {
      return;
    }

    int? parsedId;
    if (argVehicleId is int) {
      parsedId = argVehicleId;
    } else if (argVehicleId is String) {
      parsedId = int.tryParse(argVehicleId);
    }

    if (parsedId == null || parsedId == 0) {

      return;
    }

    vehicleId.value = parsedId.toString();
    vehicleIdCtrl.text = parsedId.toString();


    if (parsedId < 0) {
      _resolveAndFetch();
    } else {
      fetchInspectionData();
    }

    _loadSavedImages();
  }

  Future<void> refreshAfterTireInspection() async {

    tires.refresh();

  }

  Future<void> _resolveAndFetch() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final tempIdStr = vehicleId.value;

      final realIdFromSP = prefs.getInt('vehicle_real_id_$tempIdStr');
      if (realIdFromSP != null && realIdFromSP > 0) {
        vehicleId.value = realIdFromSP.toString();
        vehicleIdCtrl.text = realIdFromSP.toString();
        fetchInspectionData();
        return;
      }


      final vehInBox = OfflineHiveService.getVehicleById(
        int.tryParse(tempIdStr) ?? 0,
      );
      if (vehInBox == null) {

      } else {

      }
    } catch (e) {
    }
    fetchInspectionData();
  }

  static Future<void> saveLastInspectionDate(String date) async {
    final storage = FlutterSecureStorage();
    await storage.write(key: 'last_inspection_date', value: date);
  }

  static Future<String?> getLastInspectionDate() async {
    final storage = FlutterSecureStorage();
    return await storage.read(key: 'last_inspection_date');
  }

  Future<void> _loadSavedImages() async {
    try {
      if (vehicleId.value.isEmpty) {
        return;
      }
      final prefs = await SharedPreferences.getInstance();
      final List<String> paths = prefs.getStringList(_prefsKey) ?? [];
      final existing = paths
          .map((p) => File(p))
          .where(
            (f) => f.path.startsWith('http') || f.existsSync(),
      )
          .toList();
      uploadedImages.assignAll(existing);

    } catch (e) {
    }
  }

  Future<void> _saveImagePaths() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final paths = uploadedImages.map((f) => f.path).toList();
      await prefs.setStringList(_prefsKey, paths);
    } catch (e) {
    }
  }

  Future<void> _clearSavedImages() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefsKey);
      uploadedImages.clear();
    } catch (e) {
    }
  }



  Future<Map<String, double>> _loadTireHoursDeltaMap() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_tireDeltaMapKey);
      if (raw == null) return {};
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, (v as num).toDouble()));
    } catch (e) {
      return {};
    }
  }

  Future<Map<String, double>> _loadTireKmDeltaMap() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_tireMileDeltaMapKey);
      if (raw == null) return {};
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, (v as num).toDouble()));
    } catch (e) {
      return {};
    }
  }

  Future<Map<String, String>> _loadTireCommentMap() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_tireCommentMapKey);
      if (raw == null) return {};
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, v.toString()));
    } catch (e) {
      return {};
    }
  }

  Future<void> _saveTireCommentMap(Map<String, String> map) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_tireCommentMapKey, jsonEncode(map));
    } catch (e) {
    }
  }

  Future<void> _saveTireHoursDeltaMap(Map<String, double> map) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_tireDeltaMapKey, jsonEncode(map));
    } catch (e) {
    }
  }

  Future<void> _saveTireKmDeltaMap(Map<String, double> map) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_tireMileDeltaMapKey, jsonEncode(map));
    } catch (e) {
    }
  }

  // FETCH INSPECTION DATA
  Future<void> fetchInspectionData() async {
    if (isClosed) return;

    final currentId = int.tryParse(vehicleId.value);
    if (currentId != null && currentId < 0) {
      final stillTemp = OfflineHiveService.getVehicleById(currentId);
      if (stillTemp == null) {

      }
    }

    isLoading.value = true;
    final response = await service.getInspectionRecord(vehicleId.value);
    isLoading.value = false;

    final online = await _checkOnline();
    isOffline.value = !online;

    if (response == null || response.didError == true) {
      final cachedJson = OfflineHiveService.getInspectionCache(vehicleId.value);
      if (cachedJson != null) {
        try {
          final map = jsonDecode(cachedJson) as Map<String, dynamic>;
          final modelMap = map['model'] as Map<String, dynamic>?;
          if (modelMap != null) {
            _serverHours =
                (modelMap['lastRecordedHours'] as num?)?.toDouble() ?? 0.0;
            _serverKm =
                (modelMap['lastRecordedMiles'] as num?)?.toDouble() ?? 0.0;

            final prefs = await SharedPreferences.getInstance();
            await prefs.setDouble(
              'server_hours_${vehicleId.value}',
              _serverHours,
            );
            await prefs.setDouble('server_km_${vehicleId.value}', _serverKm);

            hoursCtrl.text = _serverHours.toInt().toString();
            kmCtrl.text = _serverKm.toInt().toString();
            hours.value = hoursCtrl.text;
            km.value = kmCtrl.text;

            mileageType.value =
                modelMap['vehicleMileageType']?.toString() ?? 'Both';

            final cachedResponse = VehicleInspectionResponse.fromJson(map);
            inspectionResponse.value = cachedResponse;
            model = cachedResponse.model;

            if (model != null) {
              final axle = model!.axleConfig?.trim() ?? '';
              if (axle.isEmpty) {
                model!.axleConfig = _resolveFromAxleConfigId(
                  model!.axleConfigId ?? 1,
                );
              }
              vehicleNumberCtrl.text = model!.vehicleNumber.toString();
              final savedComment = await _loadVehicleComment();
              commentsCtrl.text = savedComment.isNotEmpty
                  ? savedComment
                  : (model?.comments ?? "");
            }

            final rawTires = model?.installedTires ?? [];
            final hoursDeltaMap = await _loadTireHoursDeltaMap();
            final kmDeltaMap = await _loadTireKmDeltaMap();
            final commentMap = await _loadTireCommentMap();

            for (final tire in rawTires) {
              final key = _tireKey(tire);
              final serverComment = (tire.comments ?? '').trim();
              if (serverComment.isNotEmpty &&
                  serverComment.toLowerCase() != 'rotation') {
                commentMap[key] = serverComment;
              }
            }
            await _saveTireCommentMap(commentMap);

            final adjustedTires = rawTires.map((tire) {
              final key = _tireKey(tire);
              final hoursDelta = hoursDeltaMap[key] ?? 0.0;
              final kmDelta = kmDeltaMap[key] ?? 0.0;

              final serverComment = (tire.comments ?? '').trim();
              final finalComment = serverComment.toLowerCase() == 'rotation'
                  ? (commentMap[key] ?? '')
                  : serverComment;

              final origTread = tire.originalTread ?? 0.0;
              final currTread = tire.currentTreadDepth ?? 0.0;
              final removeAt = tire.removeAt ?? 0.0;
              double finalPercent = tire.percentageWorn ?? 0.0;
              if (finalPercent == 0.0 && (origTread - removeAt) > 0) {
                finalPercent = ((1 - (currTread - removeAt) / (origTread - removeAt)) * 100)
                    .clamp(0.0, 100.0);
              }

              return InstalledTire(
                tireId: tire.tireId,
                tireSerialNo: tire.tireSerialNo,
                wheelPosition: tire.wheelPosition,
                currentTreadDepth: tire.currentTreadDepth,
                currentPressure: tire.currentPressure,
                currentHours: (tire.currentHours ?? 0.0) + hoursDelta,
                currentMiles: (tire.currentMiles ?? 0.0) + kmDelta,
                outsideTread: tire.outsideTread,
                middleTread: tire.middleTread,
                insideTread: tire.insideTread,
                originalTread: tire.originalTread,
                removeAt: tire.removeAt,
                dispositionId: tire.dispositionId,
                casingConditionId: tire.casingConditionId,
                wearConditionId: tire.wearConditionId,
                percentageWorn: finalPercent,
                sizeName: tire.sizeName,
                typeName: tire.typeName,
                manufacturerName: tire.manufacturerName,
                brandNo: tire.brandNo,
                mountedRimId: tire.mountedRimId,
                pressureType: tire.pressureType,
                vehicleId: tire.vehicleId,
                removalReasonId: tire.removalReasonId,
                comments: finalComment,
                inspectionDate: tire.inspectionDate,
                mileageType: tire.mileageType,
                imagesLocation: tire.imagesLocation,
                locationId: tire.locationId,
                parentAccountId: tire.parentAccountId,
                registeredDate: tire.registeredDate,
                manufacturerId: tire.manufacturerId,
                typeId: tire.typeId,
                sizeId: tire.sizeId,
                wearNonSkid: tire.wearNonSkid,
                createdBy: tire.createdBy,
              );
            }).toList();

            tires.assignAll(_sortedByPosition(adjustedTires));

          }
        } catch (e) {
        }
      } else {
      }
      isLoading.value = false;
      return;
    }

    if (response.didError == false) {
      inspectionResponse.value = response;
      model = response.model;

      if (model != null) {
        final axle = model!.axleConfig?.trim() ?? '';
        if (axle.isEmpty) {
          model!.axleConfig = _resolveFromAxleConfigId(
            model!.axleConfigId ?? 1,
          );
        }

        final cachedJson = OfflineHiveService.getInspectionCache(
          vehicleId.value,
        );
        String existingServerImages = '';
        if (cachedJson != null) {
          try {
            final Map<String, dynamic> parsedCache = jsonDecode(cachedJson);
            existingServerImages =
                parsedCache['model']?['imagesLocation']?.toString() ?? '';
          } catch (_) {}
        }

        if (existingServerImages.isNotEmpty && uploadedImages.isEmpty) {
          try {
            final List<String> serverPaths = await service
                .fetchInspectionImages(vehicleId.value);
            if (serverPaths.isNotEmpty) {

              for (var remoteUrl in serverPaths) {
                if (!uploadedImages.any((f) => f.path == remoteUrl)) {
                  uploadedImages.add(File(remoteUrl));
                }
              }
            }
          } catch (_) {}
        }
      }

      if (isClosed) return;

      vehicleNumberCtrl.text = model!.vehicleNumber.toString();
      mileageType.value = model?.vehicleMileageType ?? 'Both';

      final rawHours = model?.lastRecordedHours;
      hours.value = rawHours != null ? rawHours.toInt().toString() : "";
      hoursCtrl.text = hours.value;
      _serverHours = rawHours ?? 0.0;

      final rawKm = model?.lastRecordedMiles;
      km.value = rawKm != null ? rawKm.toInt().toString() : "";
      kmCtrl.text = km.value;
      _serverKm = rawKm ?? 0.0;

      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble('server_hours_${vehicleId.value}', _serverHours);
      await prefs.setDouble('server_km_${vehicleId.value}', _serverKm);

      if (commentsCtrl.text.trim().isEmpty) {
        commentsCtrl.text = model?.comments ?? "";
      }

      final rawTires = model?.installedTires ?? [];
      final hoursDeltaMap = await _loadTireHoursDeltaMap();
      final kmDeltaMap = await _loadTireKmDeltaMap();
      final commentMap = await _loadTireCommentMap();

      for (final tire in rawTires) {
        final key = _tireKey(tire);
        final serverComment = (tire.comments ?? '').trim();
        if (serverComment.isNotEmpty &&
            serverComment.toLowerCase() != 'rotation') {
          commentMap[key] = serverComment;
        }
      }
      await _saveTireCommentMap(commentMap);

      final adjustedTires = rawTires.map((tire) {
        final key = _tireKey(tire);
        final hoursDelta = hoursDeltaMap[key] ?? 0.0;
        final kmDelta = kmDeltaMap[key] ?? 0.0;

        final serverComment = (tire.comments ?? '').trim();
        final finalComment = serverComment.toLowerCase() == 'rotation'
            ? (commentMap[key] ?? '')
            : serverComment;


        final origTreadO = tire.originalTread ?? 0.0;
        final currTreadO = tire.currentTreadDepth ?? 0.0;
        final removeAtO = tire.removeAt ?? 0.0;
        double finalPercentO = tire.percentageWorn ?? 0.0;
        if (finalPercentO == 0.0 && (origTreadO - removeAtO) > 0) {
          finalPercentO = ((1 - (currTreadO - removeAtO) / (origTreadO - removeAtO)) * 100)
              .clamp(0.0, 100.0);
        }

        return InstalledTire(
          tireId: tire.tireId,
          tireSerialNo: tire.tireSerialNo,
          wheelPosition: tire.wheelPosition,
          currentTreadDepth: tire.currentTreadDepth,
          currentPressure: tire.currentPressure,
          currentHours: (tire.currentHours ?? 0.0) + hoursDelta,
          currentMiles: (tire.currentMiles ?? 0.0) + kmDelta,
          outsideTread: tire.outsideTread,
          middleTread: tire.middleTread,
          insideTread: tire.insideTread,
          originalTread: tire.originalTread,
          removeAt: tire.removeAt,
          dispositionId: tire.dispositionId,
          casingConditionId: tire.casingConditionId,
          wearConditionId: tire.wearConditionId,
          percentageWorn: finalPercentO,
          sizeName: tire.sizeName,
          typeName: tire.typeName,
          manufacturerName: tire.manufacturerName,
          brandNo: tire.brandNo,
          mountedRimId: tire.mountedRimId,
          pressureType: tire.pressureType,
          vehicleId: tire.vehicleId,
          removalReasonId: tire.removalReasonId,
          comments: finalComment,
          inspectionDate: tire.inspectionDate,
          mileageType: tire.mileageType,
          imagesLocation: tire.imagesLocation,
          locationId: tire.locationId,
          parentAccountId: tire.parentAccountId,
          registeredDate: tire.registeredDate,
          manufacturerId: tire.manufacturerId,
          typeId: tire.typeId,
          sizeId: tire.sizeId,
          wearNonSkid: tire.wearNonSkid,
          createdBy: tire.createdBy,
        );
      }).toList();

      final serverTireIds = adjustedTires.map((t) => t.tireId).toSet();

      if (isClosed) return;
      final localOnlyTires = <InstalledTire>[];
      for (final t in tires) {
        if (t.tireId == null) continue;
        if (serverTireIds.contains(t.tireId)) continue;

        if (t.tireId! < 0) {
          final realId = prefs.getInt('tyre_real_id_${t.tireId}');
          if (realId != null && realId > 0 && serverTireIds.contains(realId)) {

            continue;
          }
        }

        final samePositionInServer = adjustedTires.any(
              (s) =>
          s.wheelPosition != null &&
              s.wheelPosition!.isNotEmpty &&
              s.wheelPosition == t.wheelPosition,
        );
        if (samePositionInServer) {

          continue;
        }

        localOnlyTires.add(t);
      }

      if (localOnlyTires.isNotEmpty) {

      }
      tires.assignAll(_sortedByPosition([...adjustedTires, ...localOnlyTires]));

      await _saveTireHoursDeltaMap({});
      await _saveTireKmDeltaMap({});

    } else {
    }
  }

  String _tireKey(InstalledTire tire) =>
      '${tire.tireId ?? 0}_${tire.wheelPosition ?? ""}';


  List<InstalledTire> _sortedByPosition(List<InstalledTire> list) {
    final sorted = List<InstalledTire>.from(list);
    sorted.sort((a, b) {
      final pa = a.wheelPosition ?? '';
      final pb = b.wheelPosition ?? '';
      final na = int.tryParse(pa.replaceAll(RegExp(r'[^0-9]'), '')) ?? 999;
      final nb = int.tryParse(pb.replaceAll(RegExp(r'[^0-9]'), '')) ?? 999;
      if (na != nb) return na.compareTo(nb);
      return pa.compareTo(pb);
    });
    return sorted;
  }

  String _resolveFromAxleConfigId(int axleConfigId) {
    switch (axleConfigId) {
      case 1:
        return "22";
      case 2:
        return "222";
      case 3:
        return "2222";
      case 4:
        return "22222";
      case 5:
        return "24";
      case 6:
        return "224";
      case 7:
        return "2";
      case 8:
        return "242";
      case 9:
        return "24";
      default:
        return "22";
    }
  }

  void addInstalledTyreLocally(TyreModel tyreModel) {
    try {
      tires.removeWhere(
            (t) => t.wheelPosition?.trim() == tyreModel.wheelPosition?.trim(),
      );

      final double _origT  = tyreModel.originalTread ?? 0.0;
      final double _remAt  = tyreModel.removeAt ?? 0.0;
      final double _currT  = tyreModel.currentTreadDepth ?? 0.0;
      final double _denom  = _origT - _remAt;
      double _pct = tyreModel.percentageWorn ?? 0.0;
      if (_pct == 0.0 && _denom > 0) {
        _pct = ((1 - (_currT - _remAt) / _denom) * 100).clamp(0.0, 100.0);
      }

      final installedTire = InstalledTire(
        tireId: tyreModel.tireId,
        tireSerialNo: tyreModel.tireSerialNo,
        wheelPosition: tyreModel.wheelPosition,
        currentTreadDepth: tyreModel.currentTreadDepth,
        currentPressure: tyreModel.currentPressure,
        currentHours: tyreModel.currentHours,
        currentMiles: tyreModel.currentMiles ?? 0.0,
        outsideTread: tyreModel.outsideTread,
        middleTread: tyreModel.currentTreadDepth,
        insideTread: tyreModel.insideTread,
        dispositionId: tyreModel.dispositionId,
        casingConditionId: tyreModel.casingConditionId,
        wearConditionId: tyreModel.wearConditionId,
        percentageWorn: _pct,
        originalTread: tyreModel.originalTread,
        sizeName: tyreModel.sizeName,
        typeName: tyreModel.typeName,
        manufacturerName: tyreModel.manufacturerName,
        removeAt: tyreModel.removeAt,
        brandNo: tyreModel.brandNo,
        comments: tyreModel.comments,
        vehicleId: int.tryParse(vehicleId.value),
      );

      tires.add(installedTire);
      tires.refresh();
    } catch (e) {
    }
  }

  String _getTireAction(InstalledTire tire) {
    if (tire.tireId == null || tire.tireId == 0) return "Install";
    return "Inspect";
  }

  Future<void> pickImageMobile(ImageSource source) async {
    try {
      if (!Platform.isAndroid && !Platform.isIOS) return;
      final XFile? image = await _picker.pickImage(
        source: source,
        imageQuality: 80,
      );
      if (image != null) {
        final permanentFile = await _copyToPermanentStorage(image.path);
        uploadedImages.add(permanentFile);
        await _saveImagePaths();

      }
    } catch (e) {
    }
  }

  Future<File> _copyToPermanentStorage(String tempPath) async {
    final docsDir = await getApplicationDocumentsDirectory();
    final imagesDir = Directory(
      p.join(docsDir.path, 'vehicle_inspection_images'),
    );
    if (!imagesDir.existsSync()) {
      imagesDir.createSync(recursive: true);
    }
    final fileName =
        'veh_${vehicleId.value}_${DateTime.now().millisecondsSinceEpoch}.jpg';
    final destPath = p.join(imagesDir.path, fileName);
    final copiedFile = await File(tempPath).copy(destPath);
    return copiedFile;
  }

  // REMOVE LOCAL IMAGE
  Future<void> removeUploadedImage(int index) async {
    if (index >= 0 && index < uploadedImages.length) {
      final file = uploadedImages[index];
      uploadedImages.removeAt(index);
      await _saveImagePaths();
      try {
        if (file.existsSync() && !file.path.startsWith('http')) {
          file.deleteSync();
        }
      } catch (_) {}
    }
  }

  Future<void> _clearTireDeltas() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_tireDeltaMapKey);
      await prefs.remove(_tireMileDeltaMapKey);
      await prefs.remove(_prevHoursKey);
      await prefs.remove(_prevKmKey);
    } catch (e) {
    }
  }

  Future<void> _patchVehicleDetailCache({
    required int vehicleId,
    required double newHours,
    required double newKm,
  }) async {
    try {
      final cached = OfflineHiveService.getVehicleDetailCache(vehicleId);
      if (cached == null) return;

      final map = jsonDecode(cached) as Map<String, dynamic>;
      if (newHours > 0) map['currentHours'] = newHours;
      if (newKm > 0) map['currentMiles'] = newKm;

      await OfflineHiveService.saveVehicleDetailCache(
        vehicleId,
        jsonEncode(map),
      );

    } catch (e) {

    }
  }

  // SUBMIT
  Future<void> submit() async {
    try {
      isSubmitting.value = true;

      final parentAccountId = await SecureStorage.getParentAccountId();
      final parentAccountName = await SecureStorage.getParentAccountName();
      final locationId = await SecureStorage.getLocationId();
      final locationName = await SecureStorage.getLocationName() ?? '';
      final requestorName = await SecureStorage.getUserProfileName() ?? '';

      if (model == null) {
        Get.snackbar("Error", "Vehicle data not loaded");
        isSubmitting.value = false;
        return;
      }

      if (tires.isEmpty) {
        Get.snackbar("Error", "No tires found for this vehicle");
        isSubmitting.value = false;
        return;
      }

      String imagesLocation = '';

      final physicalFiles = uploadedImages
          .where((f) => !f.path.startsWith('http'))
          .toList();
      if (physicalFiles.isNotEmpty) {
        isUploadingImages.value = true;
        imagesLocation = await service.uploadInspectionImages(
          images: physicalFiles,
          vehicleId: vehicleId.value,
        );
        isUploadingImages.value = false;
      }

      final double submittedHours = showHours
          ? (double.tryParse(hoursCtrl.text) ?? 0.0)
          : (model?.lastRecordedHours ?? 0.0);

      final double submittedKm = showKm
          ? (double.tryParse(kmCtrl.text) ?? 0.0)
          : (model?.lastRecordedMiles ?? 0.0);

      final double hoursDelta = submittedHours > _serverHours
          ? submittedHours - _serverHours
          : 0.0;
      final double kmDelta = submittedKm > _serverKm
          ? submittedKm - _serverKm
          : 0.0;



      bool anyOffline = false;
      final commentMapToSave = await _loadTireCommentMap();

      String cacheImgLocation = '';
      final cachedJson = OfflineHiveService.getInspectionCache(vehicleId.value);
      if (cachedJson != null) {
        try {
          final Map<String, dynamic> parsedCache = jsonDecode(cachedJson);
          cacheImgLocation =
              parsedCache['model']?['imagesLocation']?.toString() ?? '';
        } catch (_) {}
      }

      for (var tire in tires) {
        final String action = _getTireAction(tire);

        final resolvedComment = () {
          final tc = (tire.comments ?? '').trim();
          final isRotation = tc.toLowerCase() == 'rotation';
          if (tc.isNotEmpty && !isRotation) return tc;
          return commentsCtrl.text.trim();
        }();

        final key = _tireKey(tire);
        if (resolvedComment.isNotEmpty &&
            resolvedComment.toLowerCase() != 'rotation') {
          commentMapToSave[key] = resolvedComment;
        }

        final double tireHours = tire.currentHours ?? 0.0;
        final double tireKm = tire.currentMiles ?? 0.0;



        final int resolvedVehicleIdForInsp = await _resolveVehicleId(model!.vehicleId ?? 0);
        final int resolvedTireIdForInsp = await _resolveTyreId(tire.tireId ?? 0);

        final vehicleData = {
          "action": action,
          "inspectionDate": DateTime.now().toIso8601String(),
          "locationId": int.tryParse(locationId ?? "0") ?? 0,
          "parentAccountId": int.tryParse(parentAccountId ?? "0") ?? 0,
          "vehicleId": resolvedVehicleIdForInsp,
          "vehicleNumber": model!.vehicleNumber?.toString() ?? '',
          "locationName": locationName,
          "accountName": parentAccountName ?? '',
          "requestorName": requestorName,
          "inspectedTyreCount": tires.length,
          "totalTyreCount": tires.length,
          "tireId": resolvedTireIdForInsp,
          "currentHours": submittedHours,
          "currentMiles": submittedKm,
          "tireCurrentHours": tireHours,
          "tireCurrentMiles": tireKm,
          "imagesLocation": imagesLocation.isNotEmpty
              ? imagesLocation
              : cacheImgLocation,
          "tireSerialNo": tire.tireSerialNo ?? "",
          "brandNo": tire.brandNo ?? "",
          "outsideTread": tire.outsideTread ?? 0.0,
          "middleTread": tire.middleTread ?? 0.0,
          "insideTread": tire.insideTread ?? 0.0,
          "currentTreadDepth": tire.currentTreadDepth ?? 0.0,
          "currentPressure": tire.currentPressure ?? 0.0,
          "casingConditionId": tire.casingConditionId ?? 0,
          "wearConditionId": tire.wearConditionId ?? 0,
          "comments": resolvedComment,
          "dispositionId": tire.dispositionId ?? 0,
          "rimDispositionId": "",
          "wheelPosition": tire.wheelPosition ?? "",
          "percentageWorn": tire.percentageWorn ?? 0.0,
          "pressureType": tire.pressureType ?? "C",
          "removalReasonId": tire.removalReasonId ?? 0,
        };

        final result = await service.submitInspection(vehicleData: vehicleData);
        if (!result) anyOffline = true;
      }

      await _saveTireCommentMap(commentMapToSave);
      await SecureStorage.saveLastInspectionDate(
        DateTime.now().toIso8601String(),
      );

      if (model?.vehicleId != null) {
        await OfflineHiveService.updateVehicleHours(
          model!.vehicleId!,
          submittedHours,
          submittedKm,
        );
      }

      if (model?.vehicleId != null) {
        await _patchVehicleDetailCache(
          vehicleId: model!.vehicleId!,
          newHours: submittedHours,
          newKm: submittedKm,
        );
      }

      await _patchInspectionCacheTireHours();

      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(
        'cache_protected_${vehicleId.value}',
        DateTime.now().millisecondsSinceEpoch,
      );

      await _clearTireDeltas();

      _serverHours = submittedHours;
      _serverKm = submittedKm;

      await saveVehicleComment(commentsCtrl.text.trim());

      Get.offAllNamed(AppPages.HOME);

      if (anyOffline) {
        AppSnackbar.offlineSuccess(
          'Vehicle ${vehicleNumberCtrl.text} inspected successfully.',
          title: 'Vehicle Inspection Successful.',
        );
      } else {
        AppSnackbar.success(
          'Vehicle ${vehicleNumberCtrl.text} inspected successfully.',
          title: 'Vehicle Inspection Successful.',
        );
      }
    } catch (e) {
    } finally {
      isSubmitting.value = false;
      isUploadingImages.value = false;
    }
  }

  // Comment SP mein save karo
  Future<void> saveVehicleComment(String comment) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_vehicleCommentKey, comment);
  }

  // Comment SP se load karo
  Future<String> _loadVehicleComment() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_vehicleCommentKey) ?? '';
  }

  Future<Map<String, bool>> submitRotationOnly() async {
    try {
      final parentAccountId = await SecureStorage.getParentAccountId();
      final locationId = await SecureStorage.getLocationId();

      if (model == null) {
        return {'success': false, 'savedOffline': false};
      }
      if (tires.isEmpty) {
        return {'success': false, 'savedOffline': false};
      }

      final now = DateTime.now().toIso8601String();
      final locId = int.tryParse(locationId ?? "0") ?? 0;
      final parentId = int.tryParse(parentAccountId ?? "0") ?? 0;
      final vId = model!.vehicleId ?? 0;

      final double currentHours = showHours
          ? (double.tryParse(hoursCtrl.text) ?? 0.0)
          : (model?.lastRecordedHours ?? 0.0);

      final double currentKm = showKm
          ? (double.tryParse(kmCtrl.text) ?? 0.0)
          : (model?.lastRecordedMiles ?? 0.0);

      final int resolvedVId = await _resolveVehicleId(vId);

      final List<int> resolvedTireIds = await Future.wait(
        tires.map((tire) => _resolveTyreId(tire.tireId ?? 0)),
      );

      final seenTireIds = <int>{};
      final uniqueIndexes = <int>[];
      for (int i = 0; i < tires.length; i++) {
        final resolvedId = resolvedTireIds[i];
        if (resolvedId > 0 && !seenTireIds.contains(resolvedId)) {
          seenTireIds.add(resolvedId);
          uniqueIndexes.add(i);
        } else if (resolvedId <= 0) {

        } else {

        }
      }

      final validTires = uniqueIndexes.map((i) => tires[i]).toList();
      final validResolvedIds = uniqueIndexes.map((i) => resolvedTireIds[i]).toList();

      if (validTires.isEmpty) {
        return {'success': false, 'savedOffline': false};
      }

      final List<Map<String, dynamic>> removeList = List.generate(
        validTires.length,
            (i) {
          final tire = validTires[i];
          final resolvedTireId = validResolvedIds[i];
          return {
            "action": "Remove",
            "inspectionDate": now,
            "locationId": locId,
            "parentAccountId": parentId,
            "vehicleId": resolvedVId,
            "inspectionId": 0,
            "tireId": resolvedTireId,
            "currentHours": currentHours,
            "currentMiles": currentKm,
            "tireSerialNo": tire.tireSerialNo ?? "",
            "brandNumber": tire.brandNo ?? "",
            "originalTread": tire.originalTread ?? 0.0,
            "removeAt": tire.removeAt ?? 0.0,
            "outsideTread": tire.outsideTread ?? 0.0,
            "middleTread": tire.middleTread ?? 0.0,
            "insideTread": tire.insideTread ?? 0.0,
            "currentTreadDepth": tire.currentTreadDepth ?? 0.0,
            "currentPressure": tire.currentPressure ?? 0.0,
            "pressureUnitId": 1,
            "casingConditionId": tire.casingConditionId ?? 0,
            "wearConditionId": tire.wearConditionId ?? 0,
            "comments": "",
            "removalReasonId": tire.removalReasonId ?? 0,
            "dispositionId": tire.dispositionId ?? 7,
            "rimDispositionId": tire.dispositionId ?? 7,
            "wheelPosition": tire.wheelPosition ?? "",
            "mountedRimId": tire.mountedRimId ?? 0,
            "pressureType": "",
            "hoursAdjustToTire": 0.0,
            "milesAdjustToTire": 0.0,
            "isMobInstall": true,
          };
        },
      );

      bool removeOk = false;
      bool removeSavedOffline = false;
      try {
        removeOk = await service.removeTiresForRotation(tiresData: removeList);
        if (!removeOk) {

          removeSavedOffline = true;
          removeOk = true;
        }
      } catch (e) {
        final isOffline = e.toString().contains('Saved offline');
        if (isOffline) {
          removeSavedOffline = true;
          removeOk = true;
        } else {
          return {'success': false, 'savedOffline': false};
        }
      }
      if (!removeOk) {
        return {'success': false, 'savedOffline': false};
      }

      bool allInstalled = true;
      bool installSavedOffline = false;
      for (int i = 0; i < validTires.length; i++) {
        final tire = validTires[i];
        final resolvedTireId = validResolvedIds[i];
        final installData = {
          "action": "Install",
          "inspectionDate": DateTime.now().toIso8601String(),
          "locationId": locId,
          "parentAccountId": parentId,
          "vehicleId": resolvedVId,
          "inspectionId": 0,
          "tireId": resolvedTireId,
          "currentHours": currentHours,
          "currentMiles": currentKm,
          "tireSerialNo": tire.tireSerialNo ?? "",
          "brandNumber": tire.brandNo ?? "",
          "originalTread": tire.originalTread ?? 0.0,
          "removeAt": tire.removeAt ?? 0.0,
          "outsideTread": tire.outsideTread ?? 0.0,
          "middleTread": tire.middleTread ?? 0.0,
          "insideTread": tire.insideTread ?? 0.0,
          "currentTreadDepth": tire.currentTreadDepth ?? 0.0,
          "currentPressure": tire.currentPressure ?? 0.0,
          "pressureUnitId": 1,
          "casingConditionId": tire.casingConditionId ?? 0,
          "wearConditionId": tire.wearConditionId ?? 0,
          "comments": "Rotation",
          "removalReasonId": 0,
          "dispositionId": tire.dispositionId ?? 7,
          "rimDispositionId": tire.dispositionId ?? 7,
          "wheelPosition": tire.wheelPosition ?? "",
          "mountedRimId": tire.mountedRimId ?? 0,
          "pressureType": "",
          "hoursAdjustToTire": 0.0,
          "milesAdjustToTire": 0.0,
          "isMobInstall": true,
        };

        try {
          final installed = await service.installTireAtPosition(
            tireData: installData,
          );
          if (!installed) {

            installSavedOffline = true;
          }
        } catch (e) {
          final isOffline = e.toString().contains('Saved offline');
          if (isOffline) {
            installSavedOffline = true;
          } else {
            allInstalled = false;
          }
        }
      }

      final savedOffline = removeSavedOffline || installSavedOffline;

      if (allInstalled && resolvedVId > 0) {
        _updateRotationInCache(resolvedVId, tiresOverride: validTires);
      }

      return {'success': allInstalled, 'savedOffline': savedOffline};
    } catch (e) {
      return {'success': false, 'savedOffline': false};
    }
  }

  void _updateRotationInCache(int vehicleId, {List<InstalledTire>? tiresOverride}) {
    try {
      final cacheKey = 'insp_$vehicleId';
      final cached = OfflineHiveService.getInspectionCache(
        vehicleId.toString(),
      );
      if (cached == null) return;

      final jsonData = jsonDecode(cached) as Map<String, dynamic>;
      final model = jsonData['model'] as Map<String, dynamic>?;
      if (model == null) return;

      final tiresToUpdate = tiresOverride ?? tires;
      final cachedTiles = model['installedTires'] as List? ?? [];
      for (final updatedTire in tiresToUpdate) {
        final tireId = updatedTire.tireId ?? 0;
        final newPosition = updatedTire.wheelPosition ?? '';
        for (final cached in cachedTiles) {
          if ((cached as Map)['tireId'] == tireId) {
            cached['wheelPosition'] = newPosition;
            break;
          }
        }
      }
      model['installedTires'] = cachedTiles;
      jsonData['model'] = model;

      OfflineHiveService.saveInspectionCache(
        vehicleId.toString(),
        jsonEncode(jsonData),
      ).catchError((_) {});

    } catch (e) {
    }
  }

  Future<void> goToUpdateHours() async {
    final double baseHours = double.tryParse(hours.value) ?? _serverHours;
    final double baseKm = double.tryParse(km.value) ?? _serverKm;

    final result = await Get.to(
          () => UpdateHoursView(),
      arguments: int.parse(vehicleId.value),
    );

    if (result != null) {
      double? newHours;
      double? newKm;

      if (result is Map) {
        final rawHours = result['hours'] ?? result['currentHours'];
        final rawKm = result['km'] ?? result['currentMiles'];
        newHours = (rawHours as num?)?.toDouble();
        newKm = (rawKm as num?)?.toDouble();
      } else if (result is double) {
        newHours = result;
      } else if (result is int) {
        newHours = result.toDouble();
      } else if (result is String) {
        newHours = double.tryParse(result);
      }

      if (newHours != null) {
        hours.value = newHours.toInt().toString();
        hoursCtrl.text = newHours.toInt().toString();
        model?.lastRecordedHours = newHours;
      }
      if (newKm != null) {
        km.value = newKm.toInt().toString();
        kmCtrl.text = newKm.toInt().toString();
        model?.lastRecordedMiles = newKm;
      }

      final double hoursDiff = (newHours != null && newHours > baseHours)
          ? (newHours - baseHours)
          : 0.0;
      final double kmDiff = (newKm != null && newKm > baseKm)
          ? (newKm - baseKm)
          : 0.0;

      if (hoursDiff > 0 || kmDiff > 0) {
        await _applyDeltaToTires(hoursDiff: hoursDiff, kmDiff: kmDiff);

        if (newHours != null) _serverHours = newHours;
        if (newKm != null) _serverKm = newKm;
      }

    }
  }

  Future<void> _applyDeltaToTires({
    required double hoursDiff,
    required double kmDiff,
  }) async {
    final hoursDeltaMap = await _loadTireHoursDeltaMap();
    final kmDeltaMap = await _loadTireKmDeltaMap();

    final updatedTires = tires.map((tire) {
      final key = _tireKey(tire);

      final prevHoursDelta = hoursDeltaMap[key] ?? 0.0;
      final prevKmDelta = kmDeltaMap[key] ?? 0.0;

      final newHoursDelta = prevHoursDelta + hoursDiff;
      final newKmDelta = prevKmDelta + kmDiff;

      hoursDeltaMap[key] = newHoursDelta;
      kmDeltaMap[key] = newKmDelta;

      return InstalledTire(
        tireId: tire.tireId,
        tireSerialNo: tire.tireSerialNo,
        wheelPosition: tire.wheelPosition,
        currentTreadDepth: tire.currentTreadDepth,
        currentPressure: tire.currentPressure,
        currentHours: (tire.currentHours ?? 0.0) + hoursDiff,
        currentMiles: (tire.currentMiles ?? 0.0) + kmDiff,
        outsideTread: tire.outsideTread,
        middleTread: tire.middleTread,
        insideTread: tire.insideTread,
        originalTread: tire.originalTread,
        removeAt: tire.removeAt,
        dispositionId: tire.dispositionId,
        casingConditionId: tire.casingConditionId,
        wearConditionId: tire.wearConditionId,
        percentageWorn: tire.percentageWorn,
        sizeName: tire.sizeName,
        typeName: tire.typeName,
        manufacturerName: tire.manufacturerName,
        brandNo: tire.brandNo,
        mountedRimId: tire.mountedRimId,
        pressureType: tire.pressureType,
        vehicleId: tire.vehicleId,
        removalReasonId: tire.removalReasonId,
        comments: tire.comments,
        inspectionDate: tire.inspectionDate,
        mileageType: tire.mileageType,
        imagesLocation: tire.imagesLocation,
        locationId: tire.locationId,
        parentAccountId: tire.parentAccountId,
        registeredDate: tire.registeredDate,
        manufacturerId: tire.manufacturerId,
        typeId: tire.typeId,
        sizeId: tire.sizeId,
        wearNonSkid: tire.wearNonSkid,
        createdBy: tire.createdBy,
      );
    }).toList();

    tires.assignAll(_sortedByPosition(updatedTires));

    await _saveTireHoursDeltaMap(hoursDeltaMap);
    await _saveTireKmDeltaMap(kmDeltaMap);
  }

  void closeWarning() => showHourWarning.value = false;

  Future<bool> _checkOnline() async {
    final results = await Connectivity().checkConnectivity();
    return results.any((r) => r != ConnectivityResult.none);
  }

  Future<void> _patchInspectionCacheTireHours() async {
    try {
      final vid = model?.vehicleId;
      if (vid == null) {
        return;
      }

      final cached = OfflineHiveService.getInspectionCache(vehicleId.value);
      if (cached == null) {
        return;
      }

      final jsonData = jsonDecode(cached) as Map<String, dynamic>;
      final modelMap = jsonData['model'] as Map<String, dynamic>?;
      if (modelMap == null) return;

      final cachedTireList = modelMap['installedTires'] as List? ?? [];

      for (final updatedTire in tires) {
        for (final cachedTire in cachedTireList) {
          final ct = cachedTire as Map<String, dynamic>;
          if (ct['tireId'] == updatedTire.tireId &&
              ct['wheelPosition'] == updatedTire.wheelPosition) {
            ct['currentHours'] = updatedTire.currentHours ?? 0.0;
            ct['currentMiles'] = updatedTire.currentMiles ?? 0.0;
            break;
          }
        }
      }

      final submittedHours = double.tryParse(hoursCtrl.text) ?? 0.0;
      final submittedKm = double.tryParse(kmCtrl.text) ?? 0.0;
      modelMap['lastRecordedHours'] = submittedHours;
      modelMap['lastRecordedMiles'] = submittedKm;

      modelMap['installedTires'] = cachedTireList;
      jsonData['model'] = modelMap;

      await OfflineHiveService.saveInspectionCache(
        vehicleId.value,
        jsonEncode(jsonData),
      );
    } catch (e) {
    }
  }

  Future<void> patchTireInCache(InstalledTire updatedTire) async {
    try {
      final cached = OfflineHiveService.getInspectionCache(vehicleId.value);
      if (cached == null) return;

      final jsonData = jsonDecode(cached) as Map<String, dynamic>;
      final modelMap = jsonData['model'] as Map<String, dynamic>?;
      if (modelMap == null) return;

      final cachedTireList = modelMap['installedTires'] as List? ?? [];

      for (final cachedTire in cachedTireList) {
        final ct = cachedTire as Map<String, dynamic>;
        if (ct['tireId'] == updatedTire.tireId &&
            ct['wheelPosition'] == updatedTire.wheelPosition) {
          ct['outsideTread'] = updatedTire.outsideTread ?? 0.0;
          ct['insideTread'] = updatedTire.insideTread ?? 0.0;
          ct['currentTreadDepth'] = updatedTire.currentTreadDepth ?? 0.0;
          ct['currentPressure'] = updatedTire.currentPressure ?? 0.0;
          ct['wearConditionId'] = updatedTire.wearConditionId ?? 0;
          ct['casingConditionId'] = updatedTire.casingConditionId ?? 0;
          ct['comments'] = updatedTire.comments ?? '';
          ct['currentHours'] = updatedTire.currentHours ?? 0.0;
          ct['currentMiles'] = updatedTire.currentMiles ?? 0.0;
          break;
        }
      }

      modelMap['installedTires'] = cachedTireList;
      jsonData['model'] = modelMap;

      await OfflineHiveService.saveInspectionCache(
        vehicleId.value,
        jsonEncode(jsonData),
      );
    } catch (e) {
    }
  }


  Future<int> _resolveTyreId(int tireId) async {
    if (tireId > 0) return tireId;
    try {
      final prefs = await SharedPreferences.getInstance();
      final realId = prefs.getInt('tyre_real_id_$tireId');
      if (realId != null && realId > 0) {
        return realId;
      }
    } catch (e) {
    }
    return tireId;
  }

  Future<int> _resolveVehicleId(int vehId) async {
    if (vehId > 0) return vehId;
    try {
      final prefs = await SharedPreferences.getInstance();
      final realId = prefs.getInt('vehicle_real_id_$vehId');
      if (realId != null && realId > 0) {
        return realId;
      }
    } catch (e) {
    }
    return vehId;
  }

  @override
  void onClose() {
    commentsCtrl.dispose();
    vehicleNumberCtrl.dispose();
    vehicleIdCtrl.dispose();
    hoursCtrl.dispose();
    kmCtrl.dispose();
    super.onClose();
  }
}