// ============================================================
//  EMTrack Offline Hive Models
//  Ionic app ke SQLite tables ka Flutter/Hive equivalent
//
//  TypeId Map:
//    1  → InspectionHiveModel       (pehle se tha — mat badlo)
//    2  → MasterDataHiveModel
//    3  → VehicleHiveModel
//    4  → TyreHiveModel
//    5  → AccountHiveModel
//    6  → LocationHiveModel
//    7  → PendingOperationHiveModel
// ============================================================a

import 'package:hive/hive.dart';

// ─────────────────────────────────────────────────────────────
// 1.  MASTER DATA MODEL  (typeId = 2)
//     Ionic: axleConfigs, starRating, plyRating, casingCondition,
//            tireDispositions, tireManufacturers, tireRemovalReasons,
//            tireSizes, tireTypes  ← sab ek JSON mein save
// ─────────────────────────────────────────────────────────────
@HiveType(typeId: 2)
class MasterDataHiveModel extends HiveObject {
  @HiveField(0)
  String savedAt; // ISO datetime — kb download hua

  @HiveField(1)
  List<Map<dynamic, dynamic>> axleConfigs;

  @HiveField(2)
  List<Map<dynamic, dynamic>> starRatings;

  @HiveField(3)
  List<Map<dynamic, dynamic>> plyRatings;

  @HiveField(4)
  List<Map<dynamic, dynamic>> casingConditions;

  @HiveField(5)
  List<Map<dynamic, dynamic>> tireDispositions;

  @HiveField(6)
  List<Map<dynamic, dynamic>> tireManufacturers;

  @HiveField(7)
  List<Map<dynamic, dynamic>> tireRemovalReasons;

  @HiveField(8)
  List<Map<dynamic, dynamic>> tireSizes;

  @HiveField(9)
  List<Map<dynamic, dynamic>> tireTypes;

  @HiveField(10)
  List<Map<dynamic, dynamic>> wearConditions;

  // ─── Extra fields — create/edit tire ke liye ─────────────
  @HiveField(11)
  List<Map<dynamic, dynamic>> tireStatus;

  @HiveField(12)
  List<Map<dynamic, dynamic>> tireIndCodes;

  @HiveField(13)
  List<Map<dynamic, dynamic>> tireCompounds;

  @HiveField(14)
  List<Map<dynamic, dynamic>> tireLoadRatings;

  @HiveField(15)
  List<Map<dynamic, dynamic>> tireSpeedRatings;

  @HiveField(16)
  List<Map<dynamic, dynamic>> tireFillTypes;

  // ─── Vehicle fields — create/edit vehicle ke liye ──────────
  @HiveField(17)
  List<Map<dynamic, dynamic>> vehicleManufacturers;

  @HiveField(18)
  List<Map<dynamic, dynamic>> vehicleTypes;

  @HiveField(19)
  List<Map<dynamic, dynamic>> vehicleModels;

  @HiveField(20)
  List<Map<dynamic, dynamic>> vehicleIcons;

  MasterDataHiveModel({
    required this.savedAt,
    required this.axleConfigs,
    required this.starRatings,
    required this.plyRatings,
    required this.casingConditions,
    required this.tireDispositions,
    required this.tireManufacturers,
    required this.tireRemovalReasons,
    required this.tireSizes,
    required this.tireTypes,
    required this.wearConditions,
    this.tireStatus = const [],
    this.tireIndCodes = const [],
    this.tireCompounds = const [],
    this.tireLoadRatings = const [],
    this.tireSpeedRatings = const [],
    this.tireFillTypes = const [],
    this.vehicleManufacturers = const [],
    this.vehicleTypes = const [],
    this.vehicleModels = const [],
    this.vehicleIcons = const [],
  });

  /// API response (model Map) se banao
  factory MasterDataHiveModel.fromApiMap(Map<String, dynamic> m) {
    List<Map<dynamic, dynamic>> _list(String key) {
      final raw = m[key];
      if (raw == null) return [];
      return (raw as List)
          .map((e) => Map<dynamic, dynamic>.from(e as Map))
          .toList();
    }

    return MasterDataHiveModel(
      savedAt: 'v3|' + DateTime.now().toIso8601String(),
      axleConfigs: _list('axleConfigs'),
      starRatings: _list('starRating'),
      plyRatings: _list('plyRating'),
      casingConditions: _list('casingCondition'),
      tireDispositions: _list('tireDispositions'),
      tireManufacturers: _list('tireManufacturers'),
      tireRemovalReasons: _list('tireRemovalReasons'),
      tireSizes: _list('tireSizes'),
      tireTypes: _list('tireTypes'),
      wearConditions: _list('wearConditions'),
      tireStatus: _list('tireStatus'),
      tireIndCodes: _list('tireIndCodes'),
      tireCompounds: _list('tireCompounds'),
      tireLoadRatings: _list('tireLoadRatings'),
      tireSpeedRatings: _list('tireSpeedRatings'),
      tireFillTypes: _list('tireFillTypes'),
      vehicleManufacturers: _list('vehicleManufacturers'),
      vehicleTypes: _list('vehicleTypes'),
      vehicleModels: _list('vehicleModels'),
      vehicleIcons: _list('vehicleIcons'),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// 2.  VEHICLE MODEL  (typeId = 3)
//     Ionic: vehicles table
// ─────────────────────────────────────────────────────────────
@HiveType(typeId: 3)
class VehicleHiveModel extends HiveObject {
  @HiveField(0)
  int vehicleId;

  @HiveField(1)
  String vehicleNumber;

  @HiveField(2)
  int parentAccountId;

  @HiveField(3)
  int locationId;

  @HiveField(4)
  String? manufacturerName;

  @HiveField(5)
  int? manufacturerId;

  @HiveField(6)
  String? modelName;

  @HiveField(7)
  int? modelId;

  @HiveField(8)
  String? axleConfig;

  @HiveField(9)
  int? axleConfigId;

  @HiveField(10)
  int? tireSizeId;

  @HiveField(11)
  int? recommendedPressure;

  @HiveField(12)
  int? removalTread;

  @HiveField(13)
  double? currentHours;

  @HiveField(14)
  double? currentMiles;

  @HiveField(15)
  String? mileageType; // KM / MI

  @HiveField(16)
  int tireCount;

  @HiveField(17)
  String savedAt;

  /// Offline-create vehicle ke liye — pending sync
  @HiveField(18)
  bool isPendingSync;

  @HiveField(19)
  String? typeName;

  VehicleHiveModel({
    required this.vehicleId,
    required this.vehicleNumber,
    required this.parentAccountId,
    required this.locationId,
    this.manufacturerName,
    this.manufacturerId,
    this.modelName,
    this.modelId,
    this.axleConfig,
    this.axleConfigId,
    this.tireSizeId,
    this.recommendedPressure,
    this.removalTread,
    this.currentHours,
    this.currentMiles,
    this.mileageType,
    this.tireCount = 0,
    required this.savedAt,
    this.isPendingSync = false,
    this.typeName,
  });

  factory VehicleHiveModel.fromMap(Map<String, dynamic> m) {
    return VehicleHiveModel(
      vehicleId: _toInt(m['vehicleId']),
      vehicleNumber: m['vehicleNumber']?.toString() ?? '',
      parentAccountId: _toInt(m['parentAccountId']),
      locationId: _toInt(m['locationId']),
      manufacturerName: m['manufacturerName']?.toString(),
      manufacturerId: m['manufacturerId'] != null ? _toInt(m['manufacturerId']) : null,
      modelName: m['modelName']?.toString(),
      modelId: m['modelId'] != null ? _toInt(m['modelId']) : null,
      axleConfig: m['axleConfig']?.toString(),
      axleConfigId: m['axleConfigId'] != null ? _toInt(m['axleConfigId']) : null,
      tireSizeId: m['tireSizeId'] != null ? _toInt(m['tireSizeId']) : null,
      recommendedPressure: m['recommendedPressure'] != null ? _toInt(m['recommendedPressure']) : null,
      removalTread: m['removalTread'] != null ? _toInt(m['removalTread']) : null,
      currentHours: m['currentHours'] != null ? _toDouble(m['currentHours']) : null,
      currentMiles: m['currentMiles'] != null ? _toDouble(m['currentMiles']) : null,
      mileageType: m['mileageType']?.toString(),
      tireCount: _toInt(m['tireCount']),
      savedAt: DateTime.now().toIso8601String(),
      isPendingSync: m['isPendingSync'] == true,
      typeName: m['typeName']?.toString(),
    );
  }

  Map<String, dynamic> toMap() => {
    'vehicleId': vehicleId,
    'vehicleNumber': vehicleNumber,
    'parentAccountId': parentAccountId,
    'locationId': locationId,
    'manufacturerName': manufacturerName,
    'manufacturerId': manufacturerId,
    'modelName': modelName,
    'modelId': modelId,
    'axleConfig': axleConfig,
    'axleConfigId': axleConfigId,
    'tireSizeId': tireSizeId,
    'recommendedPressure': recommendedPressure,
    'removalTread': removalTread,
    'currentHours': currentHours,
    'currentMiles': currentMiles,
    'mileageType': mileageType,
    'tireCount': tireCount,
  };
}

// ─────────────────────────────────────────────────────────────
// 3.  TYRE MODEL  (typeId = 4)
//     Ionic: tires table
// ─────────────────────────────────────────────────────────────
@HiveType(typeId: 4)
class TyreHiveModel extends HiveObject {
  @HiveField(0)
  int tireId;

  @HiveField(1)
  int parentAccountId;

  @HiveField(2)
  int locationId;

  @HiveField(3)
  String? serialNumber;

  @HiveField(4)
  int? manufacturerId;

  @HiveField(5)
  String? manufacturerName;

  @HiveField(6)
  int? tireSizeId;

  @HiveField(7)
  String? tireSizeName;

  @HiveField(8)
  int? tireTypeId;

  @HiveField(9)
  String? tireTypeName;

  @HiveField(10)
  int? dispositionId;

  @HiveField(11)
  String? dispositionName;

  @HiveField(12)
  int? vehicleId;         // null = inventory mein
  @HiveField(13)
  String? wheelPosition;  // null = inventory mein

  @HiveField(14)
  String savedAt;

  @HiveField(15)
  bool isPendingSync;

  @HiveField(16)
  int? dispositionGroupId;

  @HiveField(17)
  String? typeName;

  TyreHiveModel({
    required this.tireId,
    required this.parentAccountId,
    required this.locationId,
    this.serialNumber,
    this.manufacturerId,
    this.manufacturerName,
    this.tireSizeId,
    this.tireSizeName,
    this.tireTypeId,
    this.tireTypeName,
    this.dispositionId,
    this.dispositionName,
    this.vehicleId,
    this.wheelPosition,
    required this.savedAt,
    this.isPendingSync = false,
    this.dispositionGroupId,
    this.typeName,
  });

  factory TyreHiveModel.fromMap(Map<String, dynamic> m) {
    return TyreHiveModel(
      tireId: _toInt(m['tireId']),
      parentAccountId: _toInt(m['parentAccountId']),
      locationId: _toInt(m['locationId']),
      serialNumber: m['serialNumber']?.toString(),
      manufacturerId: m['manufacturerId'] != null ? _toInt(m['manufacturerId']) : null,
      manufacturerName: m['manufacturerName']?.toString(),
      tireSizeId: m['tireSizeId'] != null ? _toInt(m['tireSizeId']) : null,
      tireSizeName: m['tireSizeName']?.toString(),
      tireTypeId: m['tireTypeId'] != null ? _toInt(m['tireTypeId']) : null,
      tireTypeName: m['tireTypeName']?.toString(),
      dispositionId: m['dispositionId'] != null ? _toInt(m['dispositionId']) : null,
      dispositionName: m['dispositionName']?.toString(),
      vehicleId: m['vehicleId'] != null ? _toInt(m['vehicleId']) : null,
      wheelPosition: m['wheelPosition']?.toString(),
      savedAt: DateTime.now().toIso8601String(),
      isPendingSync: m['isPendingSync'] == true,
      dispositionGroupId: m['dispositionGroupId'] != null ? _toInt(m['dispositionGroupId']) : null,
      typeName: m['typeName']?.toString(),
    );
  }

  Map<String, dynamic> toMap() => {
    'tireId': tireId,
    'parentAccountId': parentAccountId,
    'locationId': locationId,
    'serialNumber': serialNumber,
    'manufacturerId': manufacturerId,
    'manufacturerName': manufacturerName,
    'tireSizeId': tireSizeId,
    'tireSizeName': tireSizeName,
    'tireTypeId': tireTypeId,
    'tireTypeName': tireTypeName,
    'dispositionId': dispositionId,
    'dispositionName': dispositionName,
    'vehicleId': vehicleId,
    'wheelPosition': wheelPosition,
  };
}

// ─────────────────────────────────────────────────────────────
// 4.  ACCOUNT MODEL  (typeId = 5)
//     Ionic: accounts list
// ─────────────────────────────────────────────────────────────
@HiveType(typeId: 5)
class AccountHiveModel extends HiveObject {
  @HiveField(0)
  int parentAccountId;

  @HiveField(1)
  String accountName;

  @HiveField(2)
  String savedAt;

  AccountHiveModel({
    required this.parentAccountId,
    required this.accountName,
    required this.savedAt,
  });

  factory AccountHiveModel.fromMap(Map<String, dynamic> m) {
    return AccountHiveModel(
      parentAccountId: _toInt(m['parentAccountId'] ?? m['id']),
      accountName: m['accountName']?.toString() ?? '',
      savedAt: DateTime.now().toIso8601String(),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// 5.  LOCATION MODEL  (typeId = 6)
//     Ionic: locations list
// ─────────────────────────────────────────────────────────────
@HiveType(typeId: 6)
class LocationHiveModel extends HiveObject {
  @HiveField(0)
  int locationId;

  @HiveField(1)
  String locationName;

  @HiveField(2)
  int parentAccountId;

  @HiveField(3)
  String savedAt;

  LocationHiveModel({
    required this.locationId,
    required this.locationName,
    required this.parentAccountId,
    required this.savedAt,
  });

  factory LocationHiveModel.fromMap(Map<String, dynamic> m) {
    return LocationHiveModel(
      locationId: _toInt(m['locationId'] ?? m['id']),
      locationName: m['locationName']?.toString() ?? '',
      parentAccountId: _toInt(m['parentAccountId']),
      savedAt: DateTime.now().toIso8601String(),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// 6.  PENDING OPERATION MODEL  (typeId = 7)
//     Ionic: createVehicle, editTire, updateHours jaise tables
//     Generic queue — offline mein jo bhi karo, yahan save ho
// ─────────────────────────────────────────────────────────────
@HiveType(typeId: 7)
class PendingOperationHiveModel extends HiveObject {
  @HiveField(0)
  String id; // unique id (timestamp)

  /// Operation type:
  ///  'createVehicle' | 'updateVehicle' | 'createTyre' | 'editTyre'
  ///  'installTyre'   | 'removeTyre'    | 'inspectTyre'
  ///  'updateHours'   | 'inspectionRequest'
  @HiveField(1)
  String opType;

  @HiveField(2)
  Map<dynamic, dynamic> payload; // API ko bhejna wala data

  @HiveField(3)
  String endpoint; // e.g. '/api/Vehicle/Create'

  @HiveField(4)
  String httpMethod; // 'POST' | 'PUT'

  @HiveField(5)
  String createdAt;

  @HiveField(6)
  int retryCount;

  @HiveField(7)
  bool isSynced;

  @HiveField(8)
  String? syncedAt;

  @HiveField(9)
  String? lastError;

  PendingOperationHiveModel({
    required this.id,
    required this.opType,
    required this.payload,
    required this.endpoint,
    required this.httpMethod,
    required this.createdAt,
    this.retryCount = 0,
    this.isSynced = false,
    this.syncedAt,
    this.lastError,
  });
}

// ─── shared helpers ────────────────────────────────────────
int _toInt(dynamic val) {
  if (val == null) return 0;
  if (val is int) return val;
  return int.tryParse(val.toString()) ?? 0;
}

double _toDouble(dynamic val) {
  if (val == null) return 0.0;
  if (val is double) return val;
  return double.tryParse(val.toString()) ?? 0.0;
}