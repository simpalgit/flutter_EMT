import 'package:emtrack/inspection/vehicle_inspe_controller.dart';
import 'package:emtrack/inspection/vehicle_inspe_model.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../models/tyre_data.dart';

class TyreRotationController {
  static final TyreRotationController instance = TyreRotationController._();
  TyreRotationController._();

  TyreData? bufferTyre;
  int? bufferIndex;
  List<TyreData?> tyres = [];

  List<InstalledTire?> _originalTires = [];
  InstalledTire? _bufferOriginalTire;
  String _axleConfig = '';

  void loadFromInspection() {
    tyres.clear();
    _originalTires.clear();
    bufferTyre = null;
    bufferIndex = null;
    _bufferOriginalTire = null;

    if (!Get.isRegistered<VehicleInspeController>()) {
      print("⚠️ VehicleInspeController not registered");
      return;
    }

    final inspeController = Get.find<VehicleInspeController>();
    final tireList = inspeController.tires;

    if (tireList.isEmpty) {
      print("⚠️ No tires in inspeController");
      return;
    }

    _axleConfig = inspeController.model?.axleConfig ?? '';
    print("🔧 axleConfig: $_axleConfig");

    int totalSlots = 0;
    for (int i = 0; i < _axleConfig.length; i++) {
      totalSlots += int.tryParse(_axleConfig[i]) ?? 0;
    }

    if (totalSlots == 0) totalSlots = tireList.length;
    if (totalSlots < tireList.length) totalSlots = tireList.length;

    tyres         = List<TyreData?>.filled(totalSlots, null, growable: true);
    _originalTires = List<InstalledTire?>.filled(totalSlots, null, growable: true);

    bool anyMapped = false;
    for (var tire in tireList) {
      final pos = tire.wheelPosition ?? '';
      final idx = _positionToIndex(pos, _axleConfig);
      print("🔍 pos=$pos → idx=$idx (axleConfig=$_axleConfig)");
      if (idx >= 0 && idx < totalSlots) {
        tyres[idx]          = _mapTireToTyreData(tire);
        _originalTires[idx] = tire;
        anyMapped = true;
      }
    }

    if (!anyMapped) {
      print("⚠️ Position mapping failed — adding sequentially");
      for (int i = 0; i < tireList.length && i < totalSlots; i++) {
        tyres[i]          = _mapTireToTyreData(tireList[i]);
        _originalTires[i] = tireList[i];
      }
    }

    print("✅ RotationController loaded: ${tyres.length} slots, "
        "${tyres.where((t) => t != null).length} tires mapped");
  }

  /// ✅ Save button ke baad call karo — naye positions se VehicleInspeController update
  void applyRotationToInspection() {
    if (!Get.isRegistered<VehicleInspeController>()) {
      print("⚠️ VehicleInspeController not found — cannot apply rotation");
      return;
    }

    final inspeController = Get.find<VehicleInspeController>();
    final List<InstalledTire> updatedTires = [];

    for (int i = 0; i < _originalTires.length; i++) {
      final tire = _originalTires[i];
      if (tire == null) continue;

      final newPosition = _indexToPosition(i, _axleConfig);

      final updatedTire = InstalledTire(
        tireId:            tire.tireId,
        tireSerialNo:      tire.tireSerialNo,
        wheelPosition:     newPosition,
        currentTreadDepth: tire.currentTreadDepth,
        currentPressure:   tire.currentPressure,
        currentHours:      tire.currentHours,
        currentMiles:      tire.currentMiles,
        outsideTread:      tire.outsideTread,
        middleTread:       tire.middleTread,
        insideTread:       tire.insideTread,
        dispositionId:     tire.dispositionId,
        casingConditionId: tire.casingConditionId,
        wearConditionId:   tire.wearConditionId,
        percentageWorn:    tire.percentageWorn,
        originalTread:     tire.originalTread,
        removeAt:          tire.removeAt,
        sizeName:          tire.sizeName,
        typeName:          tire.typeName,
        manufacturerName:  tire.manufacturerName,
        vehicleId:         tire.vehicleId,
        brandNo:           tire.brandNo,
        removalReasonId:   tire.removalReasonId,
        mountedRimId:      tire.mountedRimId,
        pressureType:      tire.pressureType,
        comments:          tire.comments,
      );

      updatedTires.add(updatedTire);
      print("🔄 Rotation: slot $i → position $newPosition (serial: ${tire.tireSerialNo})");
    }

    inspeController.tires.assignAll(updatedTires);
    print("✅ Rotation applied: ${updatedTires.length} tires updated");
  }

  // ✅ FIXED: Index → wheelPosition
  // axleConfig "224" = axle1(2 tires), axle2(2 tires), axle3(4 tires)
  // Dual axle (4 tires) → LO, LI, RI, RO
  String _indexToPosition(int index, String axleConfig) {
    int offset = 0;
    for (int axle = 0; axle < axleConfig.length; axle++) {
      final slots = int.tryParse(axleConfig[axle]) ?? 2;
      if (index < offset + slots) {
        final posInAxle = index - offset;
        if (slots == 4) {
          // Dual: 0=LO, 1=LI, 2=RI, 3=RO
          const sides = ['LO', 'LI', 'RI', 'RO'];
          return '${axle + 1}${sides[posInAxle % 4]}';
        } else {
          // Single: 0=L, 1=R
          final side = (posInAxle % 2 == 0) ? 'L' : 'R';
          return '${axle + 1}$side';
        }
      }
      offset += slots;
    }
    // Fallback
    final axleNum = (index ~/ 2) + 1;
    final side    = (index % 2 == 0) ? 'L' : 'R';
    return '$axleNum$side';
  }

  // ✅ FIXED: wheelPosition → Index
  // Handles: 1L, 1R, 2LO, 2LI, 2RI, 2RO
  int _positionToIndex(String position, String axleConfig) {
    if (position.isEmpty || position.length < 2) return -1;

    try {
      // Extract axle number (digits only)
      final axleNum = int.tryParse(
        position.replaceAll(RegExp(r'[^0-9]'), ''),
      ) ?? 1;

      // Extract side part (letters only)
      final sidePart = position.replaceAll(RegExp(r'[0-9]'), '').toUpperCase();

      // Calculate offset up to this axle
      int offset = 0;
      for (int i = 0; i < axleNum - 1 && i < axleConfig.length; i++) {
        offset += int.tryParse(axleConfig[i]) ?? 2;
      }

      // Get slot count for this axle
      final axleSlots = axleNum <= axleConfig.length
          ? (int.tryParse(axleConfig[axleNum - 1]) ?? 2)
          : 2;

      if (axleSlots == 4) {
        // Dual axle: LO=0, LI=1, RI=2, RO=3
        switch (sidePart) {
          case 'LO': return offset + 0;
          case 'LI': return offset + 1;
          case 'RI': return offset + 2;
          case 'RO': return offset + 3;
          case 'L':  return offset + 0; // fallback
          case 'R':  return offset + 3; // fallback
          default:   return offset + 0;
        }
      } else {
        // Single axle: L=0, R=1
        switch (sidePart) {
          case 'L':  return offset + 0;
          case 'R':  return offset + 1;
          default:   return offset + 0;
        }
      }
    } catch (e) {
      print("⚠️ _positionToIndex error: $e for pos=$position");
      return -1;
    }
  }

  String _clean(dynamic val) {
    if (val == null) return '0';
    final d = double.tryParse(val.toString());
    if (d == null) return val.toString();
    return d == d.truncateToDouble() ? d.toInt().toString() : d.toString();
  }

  TyreData _mapTireToTyreData(InstalledTire tire) {
    final worn = tire.percentageWorn ?? 0.0;

    Color percentColor;
    Color borderColor;
    final String percentLabel = '${worn.toStringAsFixed(0)}%';

    if (worn < 25) {
      percentColor = Colors.green;
      borderColor  = Colors.green;
    } else if (worn < 50) {
      percentColor = Colors.yellow.shade700;
      borderColor  = Colors.yellow.shade700;
    } else if (worn < 75) {
      percentColor = const Color(0xFFB57B1C);
      borderColor  = const Color(0xFFB57B1C);
    } else {
      percentColor = Colors.red;
      borderColor  = Colors.red;
    }

    return TyreData(
      serial:       tire.tireSerialNo ?? '',
      percent:      percentLabel,
      percentColor: percentColor,
      borderColor:  borderColor,
      // ✅ _clean() use kiya — no .0
      p:     _clean(tire.currentPressure),
      to:    _clean(tire.outsideTread),
      ti:    _clean(tire.insideTread),
      miles: '${_clean(tire.currentMiles)} Miles\n${_clean(tire.currentHours)} hrs',
    );
  }

  void moveTyre(int from, int to) {
    if (from >= tyres.length || to >= tyres.length) return;
    tyres[to]          = tyres[from];
    tyres[from]        = null;
    _originalTires[to]   = _originalTires[from];
    _originalTires[from] = null;
  }

  void swapTyres(int from, int to) {
    if (from >= tyres.length || to >= tyres.length) return;
    final temp           = tyres[to];
    tyres[to]            = tyres[from];
    tyres[from]          = temp;
    final tempOrig       = _originalTires[to];
    _originalTires[to]   = _originalTires[from];
    _originalTires[from] = tempOrig;
  }

  void moveToBuffer(int index) {
    if (index >= tyres.length) return;
    bufferTyre            = tyres[index];
    bufferIndex           = index;
    tyres[index]          = null;
    _bufferOriginalTire   = _originalTires[index];
    _originalTires[index] = null;
  }

  void placeFromBuffer(int index) {
    if (bufferTyre == null || index >= tyres.length) return;
    tyres[index]          = bufferTyre;
    bufferTyre            = null;
    bufferIndex           = null;
    _originalTires[index] = _bufferOriginalTire;
    _bufferOriginalTire   = null;
  }
}