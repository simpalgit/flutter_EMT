import 'dart:convert';
import 'dart:developer';
import 'package:emtrack/create_tyre/create_tyre_model.dart';
import 'package:emtrack/services/api_constants.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:http/http.dart' as http;

class CreateTyreService {
  static const String _url = ApiConstants.baseUrl + ApiConstants.createTyre;

  static Future<bool> saveTyre(CreateTyreModel model) async {
    return await _callApi(model);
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

    final response = await http.post(
      Uri.parse(_url),
      headers: {
        "Content-Type": "application/json",
        "Accept": "application/json",
        "Cookie": cookie,
      },
      body: jsonEncode(body),
    );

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
