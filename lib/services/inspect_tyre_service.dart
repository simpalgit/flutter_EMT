import 'dart:convert';
import 'dart:io';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import '../utils/secure_storage.dart';
import 'global_logout_handler.dart';

class InspectTyreService {
  final String baseUrl = "https://emtrackotrapi-staging.azurewebsites.net";

  // =========================================================
  // 🔹 PUT : Inspect Tire
  // =========================================================
  Future<bool> submitInspection(Map<String, dynamic> data) async {
    try {
      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) throw Exception("Authentication cookie missing");

      final url = Uri.parse('$baseUrl/api/Inspection/InspectTire');
      print("📤 REQUEST BODY: ${jsonEncode(data)}");

      final response = await http.put(
        url,
        headers: {
          "Content-Type": "application/json",
          "Accept": "application/json",
          "Cookie": cookie,
        },
        body: jsonEncode(data),
      );

      print("📡 STATUS CODE: ${response.statusCode}");
      print("📥 RESPONSE BODY: ${response.body}");

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map) {
          if (decoded["didError"] == false) return true;
          throw Exception(decoded["errorMessage"] ?? "Inspection failed");
        }
        return true;
      }

      if (response.statusCode == 401 || response.statusCode == 403) {
        Get.find<GlobalLogoutHandler>().forceLogout();
        throw Exception("Session expired. Please login again.");
      }

      if (response.statusCode == 400) {
        final decoded = jsonDecode(response.body);
        throw Exception(decoded["errorMessage"] ?? "Validation failed");
      }

      if (response.statusCode >= 500) {
        throw Exception("Server error (${response.statusCode}). Try again later.");
      }

      throw Exception("Failed to submit inspection (${response.statusCode})");
    } catch (e) {
      print("❌ Inspect API Error: $e");
      rethrow;
    }
  }

  // =========================================================
  // 🔹 GET : Tire Details by TireId
  // =========================================================
  Future<Map<String, dynamic>> getTireById(int tireId) async {
    try {
      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) throw Exception("Authentication cookie missing");

      final url = Uri.parse('$baseUrl/api/Tire/GetById/$tireId');
      final response = await http.get(
        url,
        headers: {"Accept": "application/json", "Cookie": cookie},
      );

      print("📡 GET STATUS: ${response.statusCode}");
      print("📥 GET BODY: ${response.body}");

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map && decoded["didError"] == false) {
          return decoded["model"] ?? {};
        }
        throw Exception(decoded["errorMessage"] ?? "Failed to load tire");
      }

      if (response.statusCode == 401 || response.statusCode == 403) {
        Get.find<GlobalLogoutHandler>().forceLogout();
        throw Exception("Session expired. Please login again.");
      }

      throw Exception("Failed to fetch tire (${response.statusCode})");
    } catch (e) {
      print("❌ Get Tire API Error: $e");
      rethrow;
    }
  }

  // =========================================================
  // 🔹 POST : Upload Tire Images (multipart)
  // =========================================================
  Future<String> uploadTireImages({
    required List<File> images,
    required int tireId,
  }) async {
    try {
      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) throw Exception("Authentication cookie missing");

      final url = Uri.parse('$baseUrl/api/Tire/CreateImages?tireId=$tireId');

      final request = http.MultipartRequest('POST', url);
      request.headers.addAll({
        "Accept": "application/json",
        "Cookie": cookie,
        // Content-Type mat dalo — multipart khud set karta hai
      });

      for (final file in images) {
        final ext = file.path.split('.').last.toLowerCase();
        final mediaType = ext == 'png' ? MediaType('image', 'png') : MediaType('image', 'jpeg');
        final multipartFile = await http.MultipartFile.fromPath(
          'imgsrc',
          file.path,
          contentType: mediaType,
        );
        request.files.add(multipartFile);
      }

      print("📸 TIRE UPLOAD URL => $url");
      print("📸 Files count => ${images.length}");

      final streamed  = await request.send();
      final response  = await http.Response.fromStream(streamed);

      print("📸 UPLOAD STATUS => ${response.statusCode}");
      print("📸 UPLOAD RESPONSE => ${response.body}");

      if (response.statusCode == 200) {
        try {
          final jsonData = jsonDecode(response.body);
          return jsonData['imagesLocation'] ?? jsonData['imageUrl'] ?? '';
        } catch (_) {
          return '';
        }
      }
      return '';
    } catch (e) {
      print("❌ uploadTireImages Exception: $e");
      return '';
    }
  }

  // =========================================================
  // 🔹 GET : List Tire Images
  // =========================================================
  Future<List<String>> fetchTireImages(int tireId) async {
    try {
      final cookie = await SecureStorage.getCookie();
      if (cookie == null || cookie.isEmpty) throw Exception("Authentication cookie missing");

      final url = Uri.parse('$baseUrl/api/Tire/ListImages?tireId=$tireId');
      print("🖼️ TIRE LIST IMAGES URL => $url");

      final response = await http.get(
        url,
        headers: {"Accept": "application/json", "Cookie": cookie},
      );

      print("🖼️ LIST STATUS => ${response.statusCode}");
      print("🖼️ LIST BODY => ${response.body}");

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        // Possible formats — sab handle karo
        if (data is List) {
          return data.map((e) => e.toString()).toList();
        }
        if (data is Map) {
          // { "model": [...] }
          if (data['model'] is List) {
            return (data['model'] as List).map((e) => e.toString()).toList();
          }
          // { "images": [...] }
          if (data['images'] is List) {
            return (data['images'] as List).map((e) => e.toString()).toList();
          }
          // { "didError": false, "model": "url" } — single string
          if (data['model'] is String && (data['model'] as String).isNotEmpty) {
            return [data['model'] as String];
          }
        }
      }
      return [];
    } catch (e) {
      print("❌ fetchTireImages Exception: $e");
      return [];
    }
  }
}