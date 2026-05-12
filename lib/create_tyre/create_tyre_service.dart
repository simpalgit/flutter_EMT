import 'dart:convert';
import 'dart:developer';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:emtrack/create_tyre/create_tyre_model.dart';
import 'package:emtrack/services/api_constants.dart';
import 'package:emtrack/services/offline_hive_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:http/http.dart' as http;

class CreateTyreService {
  static const String _url = ApiConstants.baseUrl + ApiConstants.createTyre;

  static Future<bool> saveTyre(
      CreateTyreModel model, {
        String? manufacturerName,
        String? tireSizeName,
        String? tireStatusName,
        String? tireTypeName, // ✅ NEW
      }) async {
    final results = await Connectivity().checkConnectivity();
    final isOnline = results.any((r) => r != ConnectivityResult.none);

    if (isOnline) {
      try {
        final success = await _callApi(model);
        return success;
      } catch (e) {
        print('⚠️ CreateTyreService: Online call failed ($e) — saving offline');
        await _saveOffline(
          model,
          manufacturerName: manufacturerName,
          tireSizeName:     tireSizeName,
          tireStatusName:   tireStatusName,
          tireTypeName:     tireTypeName, // ✅ NEW
        );
        return false;
      }
    } else {
      print('📴 CreateTyreService: Offline — saving to Hive');
      await _saveOffline(
        model,
        manufacturerName: manufacturerName,
        tireSizeName:     tireSizeName,
        tireStatusName:   tireStatusName,
        tireTypeName:     tireTypeName, // ✅ NEW
      );
      return false;
    }
  }

  static Future<bool> _callApi(CreateTyreModel model) async {
    final cookie = await SecureStorage.getCookie();
    if (cookie == null || cookie.isEmpty) {
      throw Exception("Session expired. Please login again.");
    }

    final body = _sanitizeTyreJson(model.toJson());
    body.remove("tireId");
    body.remove("vehicleId");
    body.remove("mountedRimId");
    log(jsonEncode(body));

    final response = await http
        .post(
      Uri.parse(_url),
      headers: {
        "Content-Type": "application/json",
        "Accept": "application/json",
        "Cookie": cookie,
      },
      body: jsonEncode(body),
    )
        .timeout(const Duration(seconds: 20));

    print("STATUS => ${response.statusCode}");
    print("BODY => ${response.body}");

    if (response.statusCode == 200 || response.statusCode == 201) {
      return true;
    }

    if (response.statusCode == 401) {
      await SecureStorage.clearCookie();
      throw Exception("Session expired. Please login again.");
    }

    if (response.statusCode == 400) {
      final decoded = jsonDecode(response.body);
      if (decoded is Map && decoded.isNotEmpty) {
        final firstValue = decoded.values.first;
        if (firstValue is List && firstValue.isNotEmpty) {
          throw Exception(firstValue.first.toString());
        }
      }
      throw Exception("Bad request: ${response.body}");
    }

    throw Exception("API failed: ${response.statusCode}");
  }

  static Future<void> _saveOffline(
      CreateTyreModel model, {
        String? manufacturerName,
        String? tireSizeName,
        String? tireStatusName,
        String? tireTypeName, // ✅ NEW
      }) async {
    final payload = _sanitizeTyreJson(model.toJson());
    payload.remove("vehicleId");
    payload.remove("mountedRimId");

    payload['serialNumber']      = payload['tireSerialNo'];
    payload['tireSizeId']        = payload['sizeId'];
    payload['tireTypeId']        = payload['typeId'];
    payload['dispositionName']   = 'Inventory';
    payload['dispositionId']     = 8;
    payload['dispositionGroupId'] = 1;
    payload['isPendingSync']     = true;

    // ✅ FIX: null ki jagah actual type name save karo
    payload['tireTypeName'] = tireTypeName ?? '';
    payload['typeName']     = tireTypeName ?? '';

    if (manufacturerName != null && manufacturerName.isNotEmpty) {
      payload['manufacturerName'] = manufacturerName;
    }
    if (tireSizeName != null && tireSizeName.isNotEmpty) {
      payload['tireSizeName'] = tireSizeName;
    }
    if (tireStatusName != null && tireStatusName.isNotEmpty) {
      payload['tireStatusName'] = tireStatusName;
    }

    await OfflineHiveService.saveOfflineTyre(payload);

    await OfflineHiveService.addPendingOperation(
      opType: 'createTyre',
      payload: payload,
      endpoint: ApiConstants.createTyre,
      httpMethod: 'POST',
    );

    print('📦 Tyre saved offline | typeName=$tireTypeName | size=$tireSizeName | manufacturer=$manufacturerName');
  }

  static Map<String, dynamic> _sanitizeTyreJson(Map<String, dynamic> json) {
    final sanitized = <String, dynamic>{};
    json.forEach((key, value) {
      if (value == null) {
        sanitized[key] =
        key.contains("Id") ||
            key.contains("Miles") ||
            key.contains("Tread") ||
            key.contains("Cost") ||
            key.contains("Adjustment")
            ? 0
            : null;
      } else {
        sanitized[key] = value;
      }
    });
    return sanitized;
  }
}