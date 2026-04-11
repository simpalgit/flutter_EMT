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

  /// ✅ Load real data from VehicleInspeController — NO API call
  void loadFromInspection() {
    tyres.clear();
    bufferTyre = null;
    bufferIndex = null;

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

    final axleConfig = inspeController.model?.axleConfig ?? '';

    // ✅ Total slots axle config se nikalo e.g. "22" = 4, "222" = 6
    int totalSlots = 0;
    for (int i = 0; i < axleConfig.length; i++) {
      totalSlots += int.tryParse(axleConfig[i]) ?? 0;
    }

    // ✅ Fallback agar axleConfig nahi hai
    if (totalSlots == 0) totalSlots = tireList.length;

    // ✅ Ensure enough slots for all tires
    if (totalSlots < tireList.length) totalSlots = tireList.length;

    // ✅ Saare slots null se initialize karo
    tyres = List<TyreData?>.filled(totalSlots, null, growable: true);

    // ✅ Wheel position se index map karo
    bool anyMapped = false;
    for (var tire in tireList) {
      final pos = tire.wheelPosition ?? '';
      final idx = _positionToIndex(pos, axleConfig);
      if (idx >= 0 && idx < totalSlots) {
        tyres[idx] = _mapTireToTyreData(tire);
        anyMapped = true;
      }
    }

    // ✅ Agar position map nahi hua toh sequentially add karo
    if (!anyMapped) {
      print("⚠️ Position mapping failed — adding sequentially");
      for (int i = 0; i < tireList.length && i < totalSlots; i++) {
        tyres[i] = _mapTireToTyreData(tireList[i]);
      }
    }

    print("✅ RotationController loaded: ${tyres.length} slots, "
        "${tyres.where((t) => t != null).length} tires mapped");
  }

  /// ✅ WheelPosition → index mapping
  /// Format: 1L=0, 1R=1, 2L=2, 2R=3, 3L=4, 3R=5
  int _positionToIndex(String position, String axleConfig) {
    if (position.isEmpty || position.length < 2) return -1;

    try {
      final side = position[position.length - 1]; // 'L' or 'R'
      final axleNum =
          int.tryParse(position.substring(0, position.length - 1)) ?? 1;

      // Count slots before this axle
      int offset = 0;
      for (int i = 0; i < axleNum - 1 && i < axleConfig.length; i++) {
        offset += int.tryParse(axleConfig[i]) ?? 2;
      }

      // L = left (even index), R = right (odd index)
      return side == 'L' ? offset : offset + 1;
    } catch (_) {
      return -1;
    }
  }

  TyreData _mapTireToTyreData(InstalledTire tire) {
    final worn = tire.percentageWorn ?? 0.0;

    Color percentColor;
    Color borderColor;
    final String percentLabel = '${worn.toStringAsFixed(0)}%';

    if (worn < 25) {
      percentColor = Colors.green;
      borderColor = Colors.green;
    } else if (worn < 50) {
      percentColor = Colors.yellow.shade700;
      borderColor = Colors.yellow.shade700;
    } else if (worn < 75) {
      percentColor = const Color(0xFFB57B1C);
      borderColor = const Color(0xFFB57B1C);
    } else {
      percentColor = Colors.red;
      borderColor = Colors.red;
    }

    return TyreData(
      serial: tire.tireSerialNo ?? '',
      percent: percentLabel,
      percentColor: percentColor,
      borderColor: borderColor,
      p: tire.currentPressure?.toStringAsFixed(0) ?? '0',
      to: tire.outsideTread?.toStringAsFixed(0) ?? '0',
      ti: tire.insideTread?.toStringAsFixed(0) ?? '0',
      miles:
      '${tire.currentMiles?.toStringAsFixed(0) ?? 0} Miles\n'
          '${tire.currentHours?.toStringAsFixed(0) ?? 0} hrs',
    );
  }

  void moveTyre(int from, int to) {
    if (from >= tyres.length || to >= tyres.length) return;
    tyres[to] = tyres[from];
    tyres[from] = null;
  }

  void swapTyres(int from, int to) {
    if (from >= tyres.length || to >= tyres.length) return;
    final temp = tyres[to];
    tyres[to] = tyres[from];
    tyres[from] = temp;
  }

  void moveToBuffer(int index) {
    if (index >= tyres.length) return;
    bufferTyre = tyres[index];
    bufferIndex = index;
    tyres[index] = null;
  }

  void placeFromBuffer(int index) {
    if (bufferTyre == null || index >= tyres.length) return;
    tyres[index] = bufferTyre;
    bufferTyre = null;
    bufferIndex = null;
  }
}