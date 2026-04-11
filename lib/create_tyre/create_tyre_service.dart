import 'dart:convert';
import 'dart:developer';
import 'dart:io';
import 'package:emtrack/create_tyre/create_tyre_model.dart';
import 'package:emtrack/services/api_constants.dart';
import 'package:emtrack/utils/hive_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:http/http.dart' as http;

class CreateTyreService {
  static const String _url = ApiConstants.baseUrl + ApiConstants.createTyre;

  static Future<bool> _isOnline() async {
    try {
      final result = await InternetAddress.lookup('google.com')
          .timeout(const Duration(seconds: 5));
      return result.isNotEmpty && result[0].rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> saveTyre(CreateTyreModel model) async {
    final online = await _isOnline();
    if (!online) {
      return await _saveTyreLocally(model);
    }

    try {
      return await _saveTyreOnServer(model);
    } catch (e) {
      // Agar server call fail ho, offline save karo
      return await _saveTyreLocally(model);
    }
  }

  static Future<bool> _saveTyreLocally(CreateTyreModel model) async {
    try {
      final localId = -(DateTime.now().millisecondsSinceEpoch);

      final tireMap = _sanitizeTyreJson(model.toJson());
      tireMap['tireId']    = localId;
      tireMap['is_synced'] = false;
      tireMap['local_id']  = localId;
      tireMap['server_id'] = null;

      // 1. Hive tire box mein save karo
      final box = HiveService.tireBox;
      await box.put(localId.toString(), jsonEncode(tireMap));
      HiveService.incrementTyreCount();

      // 2. Pending operations queue mein daalo
      await HiveService.addPendingOperation(
        opType:   'CREATE_TYRE',
        payload:  tireMap,
        endpoint: ApiConstants.createTyre,
      );

      print('✅ Offline Tyre saved locally: localId=$localId');
      return true;
    } catch (e) {
      print('❌ Offline tyre save error: $e');
      return false;
    }
  }

  // ─── ONLINE: Server pe create karo ───
  static Future<bool> _saveTyreOnServer(CreateTyreModel model) async {
    try {
      final cookie = await SecureStorage.getCookie();

      if (cookie == null || cookie.isEmpty) {
        throw Exception("Session expired. Please login again.");
      }

      final body = _sanitizeTyreJson(model.toJson());
      body.remove("tireId");
      body.remove("vehicleId");
      body.remove("mountedRimId");
      log(jsonEncode(body));

      print("COOKIE => $cookie");
      print("REQUEST => ${jsonEncode(body)}");

      final response = await http.post(
        Uri.parse(_url),
        headers: {
          "Content-Type": "application/json",
          "Accept":       "application/json",
          "Cookie":       cookie,
        },
        body: jsonEncode(body),
      );

      print("STATUS => ${response.statusCode}");
      print("BODY => ${response.body}");

      if (response.statusCode == 200 || response.statusCode == 201) {
        try {
          final jsonResp = jsonDecode(response.body);
          final serverId = jsonResp['insertedId'] as int?;
          if (serverId != null) {
            final tireMap        = _sanitizeTyreJson(model.toJson());
            tireMap['tireId']    = serverId;
            tireMap['is_synced'] = true;
            tireMap['server_id'] = serverId;
            final box = HiveService.tireBox;
            await box.put(serverId.toString(), jsonEncode(tireMap));
            HiveService.incrementTyreCount();
          }
        } catch (_) {}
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
    } catch (e) {
      print("ERROR => $e");
      rethrow;
    }
  }

  // ─── Null numeric fields ko 0 se replace karo ───
  static Map<String, dynamic> _sanitizeTyreJson(Map<String, dynamic> json) {
    final sanitized = <String, dynamic>{};
    json.forEach((key, value) {
      if (value == null) {
        sanitized[key] =
        key.contains("Id")         ||
            key.contains("Miles")      ||
            key.contains("Tread")      ||
            key.contains("Cost")       ||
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