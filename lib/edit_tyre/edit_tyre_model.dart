class EditTyreModel {
  double? averageTreadDepth;

  int? brandNo;

  double? casingValue;

  int? compoundId;

  double? costAdjustment;

  double? currentHours;

  double? currentMiles;

  double? currentPressure;

  double? currentTreadDepth;

  int? dispositionId;

  String? evaluationNo;

  int? fillTypeId;

  double? fillCost;

  int? indCodeId;

  double? insideTread;

  bool? isEditable;

  bool? isMountToRim;

  String? imagesLocation;

  String? lotNo;

  int? loadRatingId;

  String? mileageType;

  double? middleTread;

  int? manufacturerId;

  String? mountStatus;

  int? mountedRimId;

  String? mountedRimSerialNo;

  double? netCost;

  int? numberOfRetreads;

  double? originalTread;

  double? outsideTread;

  int? parentAccountId;

  double? percentageWorn;

  int? plyId;

  String? poNo;

  double? purchaseCost;

  double? purchasedTread;

  int? repairCount;

  double? repairCost;

  String? registeredDate;

  double? removeAt;

  int? retreadCount;

  double? retreadCost;

  double? recommendedPressure;

  int? sizeId;

  double? soldAmount;

  int? speedRatingId;

  int? starRatingId;

  int? tireId;

  String? tireSerialNo;

  int? tireStatusId;

  int? trackingMethod;

  int? typeId;

  int? vehicleId;

  String? vehicleNumber;

  int? locationId;

  double? warrantyAdjustment;

  String? wheelPosition;
  // EditTyreModel mein add karo
  String? dispositionName;

  // ---------------- CONSTRUCTOR ----------------

  EditTyreModel({
    this.averageTreadDepth,
    this.brandNo,
    this.casingValue,
    this.compoundId,
    this.costAdjustment,
    this.currentHours,
    this.currentMiles,
    this.currentPressure,
    this.currentTreadDepth,
    this.dispositionId,
    this.evaluationNo,
    this.fillTypeId,
    this.fillCost,
    this.indCodeId,
    this.insideTread,
    this.isEditable,
    this.isMountToRim,
    this.imagesLocation,
    this.lotNo,
    this.loadRatingId,
    this.mileageType = '1',
    this.middleTread,
    this.manufacturerId,
    this.mountStatus = 'Not Mounted',
    this.mountedRimId,
    this.mountedRimSerialNo,
    this.netCost,
    this.numberOfRetreads = 0,
    this.originalTread,
    this.outsideTread,
    this.parentAccountId,
    this.percentageWorn,
    this.plyId,
    this.poNo,
    this.purchaseCost,
    this.purchasedTread,
    this.repairCount,
    this.repairCost,
    this.registeredDate,
    this.removeAt,
    this.retreadCount,
    this.retreadCost,
    this.recommendedPressure,
    this.sizeId,
    this.soldAmount,
    this.speedRatingId,
    this.starRatingId,
    this.tireId,
    this.tireSerialNo,
    this.tireStatusId,
    this.trackingMethod = 0,
    this.typeId,
    this.vehicleId,
    this.vehicleNumber,
    this.locationId,
    this.warrantyAdjustment,
    this.wheelPosition,
    this.dispositionName,
  });

  // ---------------- FROM JSON ----------------

  factory EditTyreModel.fromJson(Map<String, dynamic> json) {
    int safeInt(dynamic value) {
      if (value == null) return 0;
      if (value is int) return value;
      if (value is String) return int.tryParse(value) ?? 0;
      return 0;
    }

    double safeDouble(dynamic value) {
      if (value == null) return 0.0;
      if (value is double) return value;
      if (value is int) return value.toDouble();
      if (value is String) return double.tryParse(value) ?? 0.0;
      return 0.0;
    }

    int? parseBrandNo(dynamic value) {
      if (value == null) return null;
      if (value is int) return value;
      return int.tryParse(value.toString());
    }
    return EditTyreModel(
      dispositionName: json['dispositionName']?.toString(),

      averageTreadDepth: safeDouble(json['averageTreadDepth']),
      brandNo: parseBrandNo(json['brandNo']),
      casingValue: safeDouble(json['casingValue']),
      compoundId: safeInt(json['compoundId']),
      costAdjustment: safeDouble(json['costAdjustment']),
      currentHours: safeDouble(json['currentHours']),
      currentMiles: safeDouble(json['currentMiles']),
      currentPressure: safeDouble(json['currentPressure']),
      currentTreadDepth: safeDouble(json['currentTreadDepth']),
      dispositionId: safeInt(json['dispositionId']),
      evaluationNo: json['evaluationNo']?.toString() ?? '',
      fillTypeId: safeInt(json['fillTypeId']),
      fillCost: safeDouble(json['fillCost']),
      indCodeId: safeInt(json['indCodeId']),
      insideTread: safeDouble(json['insideTread']),
      isEditable: json['isEditable'] ?? false,
      isMountToRim: json['isMountToRim'] ?? false,
      imagesLocation: json['imagesLocation']?.toString(),
      lotNo: json['lotNo']?.toString() ?? '',
      loadRatingId: safeInt(json['loadRatingId']),
      mileageType: json['mileageType']?.toString() ?? '1',
      middleTread: safeDouble(json['middleTread']),
      manufacturerId: safeInt(json['manufacturerId']),
      mountStatus: json['mountStatus']?.toString() ?? 'Not Mounted',
      mountedRimId: safeInt(json['mountedRimId']),
      mountedRimSerialNo: json['mountedRimSerialNo']?.toString(),
      netCost: safeDouble(json['netCost']),
      numberOfRetreads: safeInt(json['numberOfRetreads']),
      originalTread: safeDouble(json['originalTread']),
      outsideTread: safeDouble(json['outsideTread']),
      parentAccountId: safeInt(json['parentAccountId']),
      percentageWorn: safeDouble(json['percentageWorn']),
      plyId: safeInt(json['plyId']),
      poNo: json['poNo']?.toString() ?? '',
      purchaseCost: safeDouble(json['purchaseCost']),
      purchasedTread: safeDouble(json['purchasedTread']),
      repairCount: safeInt(json['repairCount']),
      repairCost: safeDouble(json['repairCost']),
      registeredDate: json['registeredDate']?.toString() ?? '',
      removeAt: safeDouble(json['removeAt']),
      retreadCount: safeInt(json['retreadCount']),
      retreadCost: safeDouble(json['retreadCost']),
      recommendedPressure: safeDouble(json['recommendedPressure']),
      sizeId: safeInt(json['sizeId']),
      soldAmount: safeDouble(json['soldAmount']),
      speedRatingId: safeInt(json['speedRatingId']),
      starRatingId: safeInt(json['starRatingId']),
      tireId: safeInt(json['tireId']),
      tireSerialNo: json['tireSerialNo']?.toString() ?? '',
      tireStatusId: safeInt(json['tireStatusId']),
      trackingMethod: safeInt(json['trackingMethod']),
      typeId: safeInt(json['typeId']),
      vehicleId: safeInt(json['vehicleId']),
      vehicleNumber: json['vehicleNumber']?.toString(),
      locationId: safeInt(json['locationId']),
      warrantyAdjustment: safeDouble(json['warrantyAdjustment']),
      wheelPosition: json['wheelPosition']?.toString(),
    );
  }

  // ---------------- TO JSON ----------------

  Map<String, dynamic> toJson() {
    final data = <String, dynamic>{
      "casingValue": casingValue,
      "compoundId": compoundId,
      "costAdjustment": costAdjustment,
      "currentHours": currentHours,
      "currentMiles": currentMiles,
      "dispositionId": dispositionId,
      "insideTread": insideTread,
      "isEditable": isEditable,
      "isMountToRim": isMountToRim,
      "loadRatingId": loadRatingId,
      "mileageType": mileageType,
      "manufacturerId": manufacturerId,
      "mountStatus": mountStatus,
      "netCost": netCost,
      "numberOfRetreads": numberOfRetreads,
      "originalTread": originalTread,
      "outsideTread": outsideTread,
      "parentAccountId": parentAccountId,
      "purchaseCost": purchaseCost,
      "purchasedTread": purchasedTread,
      "repairCost": repairCost,
      "registeredDate": registeredDate,
      "removeAt": removeAt,
      "retreadCost": retreadCost,
      "sizeId": sizeId,
      "soldAmount": soldAmount,
      "tireId": tireId,
      "tireSerialNo": tireSerialNo,
      "tireStatusId": tireStatusId,
      "trackingMethod": trackingMethod,
      "typeId": typeId,
      "locationId": locationId,
      "warrantyAdjustment": warrantyAdjustment,

      // ✅ Optional string fields — empty hone par null bhejo
      if (brandNo != null && brandNo != 0) "brandNo": brandNo,
      if (lotNo != null && lotNo!.isNotEmpty) "lotNo": lotNo,
      if (poNo != null && poNo!.isNotEmpty) "poNo": poNo,
      if (evaluationNo != null && evaluationNo!.isNotEmpty) "evaluationNo": evaluationNo,
      if (wheelPosition != null && wheelPosition!.isNotEmpty && wheelPosition != "N/A")
        "wheelPosition": wheelPosition,

      // ✅ Zero ID fields — 0 hone par send mat karo
      if (speedRatingId != null && speedRatingId != 0) "speedRatingId": speedRatingId,
      if (starRatingId != null && starRatingId != 0) "starRatingId": starRatingId,
      if (indCodeId != null && indCodeId != 0) "indCodeId": indCodeId,
      if (fillTypeId != null && fillTypeId != 0) "fillTypeId": fillTypeId,
      if (fillCost != null && fillCost != 0.0) "fillCost": fillCost,
      if (mountedRimId != null && mountedRimId != 0) "mountedRimId": mountedRimId,
      if (mountedRimSerialNo != null && mountedRimSerialNo!.isNotEmpty)
        "mountedRimSerialNo": mountedRimSerialNo,

      // ✅ Vehicle fields
      if (vehicleId != null && vehicleId != 0) "vehicleId": vehicleId,
      if (vehicleNumber != null && vehicleNumber!.isNotEmpty) "vehicleNumber": vehicleNumber,
    };

    data.removeWhere((key, value) => value == null);
    return data;
  }}

Map<String, dynamic> _removeNulls(Map<String, dynamic> data) {
  data.removeWhere((key, value) => value == null);
  return data;
}