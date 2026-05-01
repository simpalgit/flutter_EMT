  import 'dart:convert';
  import 'dart:io';
  import 'package:emtrack/services/offline_hive_service.dart';
  import 'package:get/get.dart';
  import 'package:http/http.dart' as http;
  import 'package:http_parser/http_parser.dart';
  import '../utils/secure_storage.dart';
  import 'global_logout_handler.dart';

  class InspectTyreService {
    final String baseUrl = "https://emtrackotrapi-staging.azurewebsites.net";

    // ═══════════════════════════════════════════════════════════
    //  Submit Inspection — try API, fail → Hive pending queue
    // ═══════════════════════════════════════════════════════════
    Future<bool> submitInspection(Map<String, dynamic> data) async {
      // ── 1. Network try ────────────────────────────────────────
      bool apiSuccess = false;
      String? apiError;

      try {
        apiSuccess = await _callApi(data);
      } catch (e) {
        apiError = e.toString();
        print('⚠️ InspectTyre API failed: $e');
      }

      if (apiSuccess) return true;

      // ── 2. Offline queue mein save karo ──────────────────────
      await OfflineHiveService.addPendingOperation(
        opType:     'inspectTyre',
        payload:    data,
        endpoint:   '/api/Inspection/InspectTire',
        httpMethod: 'PUT',
      );
      print('📦 InspectTyre saved offline (will sync later)');

      throw _OfflineSavedException('Saved offline: ${apiError ?? 'no network'}');
    }

    // ─── Raw API call ─────────────────────────────────────────
    Future<bool> _callApi(Map<String, dynamic> data) async {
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
    }

    // ═══════════════════════════════════════════════════════════
    //  GET — Tire Details by TireId (always fresh)
    // ═══════════════════════════════════════════════════════════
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

    // ═══════════════════════════════════════════════════════════
    //  POST — Upload Tire Images (multipart)
    // ═══════════════════════════════════════════════════════════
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

        final streamed  = await request.send();
        final response  = await http.Response.fromStream(streamed);

        print("📸 UPLOAD STATUS => ${response.statusCode}");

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

    // ═══════════════════════════════════════════════════════════
    //  GET — List Tire Images
    // ═══════════════════════════════════════════════════════════
    Future<List<String>> fetchTireImages(int tireId, {int? vehicleId}) async {
      try {
        final cookie = await SecureStorage.getCookie();
        if (cookie == null || cookie.isEmpty) return [];

        if (vehicleId == null || vehicleId <= 0) {
          print("⚠️ vehicleId nahi mila, images skip");
          return [];
        }

        final url = Uri.parse(
          '$baseUrl/api/Inspection/ListImages?vehicleId=$vehicleId',
        );

        final response = await http.get(
          url,
          headers: {"Accept": "application/json", "Cookie": cookie},
        );

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          if (data is Map && data['message'] is String) {
            final msg = (data['message'] as String).trim();
            if (msg.isEmpty) return [];
            return msg
                .split(',')
                .map((e) => e.trim())
                .where((e) => e.startsWith('http'))
                .toList();
          }
        }
        return [];
      } catch (e) {
        print("❌ fetchTireImages Exception: $e");
        return [];
      }
    }
  }

  // Internal exception — offline save hua
  class _OfflineSavedException implements Exception {
    final String message;
    _OfflineSavedException(this.message);
    @override
    String toString() => message;
  }
