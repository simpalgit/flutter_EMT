import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:emtrack/edit_tyre/edit_tyre_model.dart';
import 'package:emtrack/services/api_constants.dart';
import 'package:emtrack/utils/local_db.dart';
import 'package:emtrack/utils/local_storage_service.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:http/http.dart' as http;

class EditTyreService {
  // ================= UPDATE TYRE =================
  static Future<void> updateTyre(EditTyreModel model) async {
    try {
      final cookie = await SecureStorage.getCookie();

      if (cookie == null || cookie.isEmpty) {
        throw Exception("Session expired. Please login again.");
      }

      final url = "${ApiConstants.baseUrl}/api/Tire";

      final Map<String, dynamic> payload = model.toJson();
      // Don't send vehicleId/vehicleNumber when invalid to avoid backend 500
      if (payload['vehicleId'] == null || payload['vehicleId'] == 0) {
        payload.remove('vehicleId');
      }
      final vNum = payload['vehicleNumber'] as String?;
      if (vNum == null || vNum.isEmpty) {
        payload.remove('vehicleNumber');
      }
      final body = jsonEncode(payload);

      final connectivity = await Connectivity().checkConnectivity();
      final isOffline = connectivity.contains(ConnectivityResult.none);
      if (isOffline) {
        final tireId = payload['tireId'] as int?;

        await LocalDatabaseService.addPendingOperation(
          opType: 'tyre_update',
          endpoint: ApiConstants.createTyre,
          payload: payload,
        );

        if (tireId != null && tireId != 0) {
          await LocalDatabaseService.saveTires([payload]);
        }

        final tyres = await LocalStorageService.getTyres();
        final idx = tyres.indexWhere((e) => (e['tireId'] as int?) == tireId);
        if (idx >= 0) {
          tyres[idx] = {
            ...tyres[idx],
            ...payload,
            'syncStatus': 'pending',
            '_localOnly': true,
          };
          await LocalStorageService.saveTyres(tyres);
        }

        return;
      }

      final response = await http.put(
        Uri.parse(url),
        headers: {
          "Content-Type": "application/json",
          "Accept": "application/json",
          "Cookie": cookie,
        },
        body: body,
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        return;
      }

      if (response.statusCode == 401) {
        await SecureStorage.clearCookie();
        throw Exception("Session expired. Please login again.");
      }

      throw Exception("Failed to update tyre");
    } catch (e) {
      rethrow;
    }
  }

  // ================= GET BY ID (already working) =================
  static Future<EditTyreModel> getTyreById(int tireId) async {
    final cookie = await SecureStorage.getCookie();

    final url = "${ApiConstants.baseUrl}/api/Tire/GetById/$tireId";

    final response = await http.get(
      Uri.parse(url),
      headers: {"Accept": "application/json", "Cookie": cookie!},
    );


    final decoded = jsonDecode(response.body);

    final modelJson = decoded['model'];

    final tyreModel = EditTyreModel.fromJson(modelJson);
    print(
      "🔵 TyreModel after fromJson => ${tyreModel.toJson()}",
    ); // 🔹 final model check

    return tyreModel;
  }
}
