import 'dart:convert';
import 'package:emtrack/services/api_constants.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:http/http.dart' as http;

class ApiService {
  static Future<dynamic> postApi({
    required String endpoint,
    required Map<String, dynamic> body,
  }) async {
    final url = Uri.parse(ApiConstants.baseUrl + endpoint);
    final cookie = await SecureStorage.getCookie();

    final response = await http.post(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (cookie != null && cookie.isNotEmpty) 'Cookie': cookie,
      },
      body: jsonEncode(body),
    );

    if (response.statusCode == 401 || response.statusCode == 403) {
      throw Exception("Unauthorized. Please login again.");
    }

    return jsonDecode(response.body);
  }

  static Future<dynamic> getApi({
    required String endpoint,
    Map<String, String>? queryParams,
  }) async {
    final uri = Uri.parse(
      ApiConstants.baseUrl + endpoint,
    ).replace(queryParameters: queryParams);

    final cookie = await SecureStorage.getCookie();

    final response = await http.get(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (cookie != null && cookie.isNotEmpty) 'Cookie': cookie,
      },
    );

    if (response.statusCode == 401 || response.statusCode == 403) {
      throw Exception("Unauthorized. Please login again.");
    }

    return jsonDecode(response.body);
  }

  /// ✅ DELETE with body support
  static Future<dynamic> deleteApi({
    required String endpoint,
    Map<String, dynamic>? body,
  }) async {
    final url = Uri.parse(ApiConstants.baseUrl + endpoint);
    final cookie = await SecureStorage.getCookie();

    final request = http.Request('DELETE', url);
    request.headers.addAll({
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (cookie != null && cookie.isNotEmpty) 'Cookie': cookie,
    });

    if (body != null) {
      request.body = jsonEncode(body);
    }

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode == 401 || response.statusCode == 403) {
      throw Exception("Unauthorized. Please login again.");
    }

    if (response.body.isEmpty) return {};

    return jsonDecode(response.body);
  }
}