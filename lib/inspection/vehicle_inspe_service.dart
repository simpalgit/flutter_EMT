import 'dart:convert';
import 'dart:io';
import 'package:emtrack/inspection/vehicle_inspe_model.dart';
import 'package:emtrack/services/api_constants.dart';
import 'package:emtrack/utils/secure_storage.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

class VehicleInspeService {

  /// ✅ Submit Inspection (Inspect / Install)
  Future<bool> submitInspection({
    required Map<String, dynamic> vehicleData,
  }) async {
    try {
      final headers = await SecureStorage.authHeaders();
      final url = Uri.parse(
        "https://emtrackotrapi-staging.azurewebsites.net/api/Inspection/UpdateInspection/",
      );
      print("🟢 PUT URL => $url");
      print("🟢 BODY => ${jsonEncode(vehicleData)}");

      final response = await http.put(
        url,
        headers: headers,
        body: jsonEncode(vehicleData),
      );

      print("🟡 STATUS => ${response.statusCode}");
      print("🟡 RESPONSE => ${response.body}");

      return response.statusCode == 200;
    } catch (e) {
      print("❌ submitInspection Exception: $e");
      return false;
    }
  }

  /// ✅ Upload Images to Server (multipart/form-data)
  Future<String> uploadInspectionImages({
    required List<File> images,
    required String vehicleId,
  }) async {
    try {
      final headers = await SecureStorage.authHeaders();
      // multipart ke liye Content-Type hata do — http package khud set karta hai
      headers.remove('Content-Type');

      final url = Uri.parse(
        "${ApiConstants.baseUrl}/api/Inspection/CreateImages?vehicleId=$vehicleId",
      );

      final request = http.MultipartRequest('POST', url);
      request.headers.addAll(headers);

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

      print("📸 UPLOAD URL => $url");
      print("📸 Files count => ${images.length}");

      final streamed = await request.send();
      final response = await http.Response.fromStream(streamed);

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
      print("❌ uploadInspectionImages Exception: $e");
      return '';
    }
  }

  /// ✅ Fetch uploaded images list for a vehicle
  /// ✅ Fetch uploaded images list for a vehicle — ALL formats handled
  Future<List<String>> fetchInspectionImages(String vehicleId) async {
    try {
      final headers = await SecureStorage.authHeaders();
      final url = Uri.parse(
        "${ApiConstants.baseUrl}/api/Inspection/ListImages?vehicleId=$vehicleId",
      );

      final response = await http.get(url, headers: headers);
      print("🖼️ LIST IMAGES STATUS => ${response.statusCode}");
      print("🖼️ LIST IMAGES BODY => ${response.body}");

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        // ✅ API "message" key mein comma-separated URLs deta hai
        if (data is Map && data['message'] is String) {
          final messageStr = data['message'] as String;
          if (messageStr.trim().isEmpty) return [];

          return messageStr
              .split(',')
              .map((e) => e.trim())
              .where((e) => e.startsWith('http'))
              .toList();
        }
      }
      return [];
    } catch (e) {
      print("❌ fetchInspectionImages Exception: $e");
      return [];
    }
  }  /// ✅ Remove Tires for Rotation
  Future<bool> removeTiresForRotation({
    required List<Map<String, dynamic>> tiresData,
  }) async {
    try {
      final headers = await SecureStorage.authHeaders();
      final url = Uri.parse("${ApiConstants.baseUrl}/api/Inspection/RemoveTire");

      print("🔄 REMOVE URL => $url");
      print("🔄 REMOVE BODY => ${jsonEncode(tiresData)}");

      final response = await http.put(url, headers: headers, body: jsonEncode(tiresData));

      print("🔄 REMOVE STATUS => ${response.statusCode}");
      print("🔄 REMOVE RESPONSE => ${response.body}");

      return response.statusCode == 200;
    } catch (e) {
      print("❌ removeTiresForRotation Exception: $e");
      return false;
    }
  }

  /// ✅ Install Tire at Position
  Future<bool> installTireAtPosition({
    required Map<String, dynamic> tireData,
  }) async {
    try {
      final headers = await SecureStorage.authHeaders();
      final url = Uri.parse("${ApiConstants.baseUrl}/api/Inspection/InstallTire");

      print("🔄 INSTALL URL => $url");
      print("🔄 INSTALL BODY => ${jsonEncode(tireData)}");

      final response = await http.put(url, headers: headers, body: jsonEncode(tireData));

      print("🔄 INSTALL STATUS => ${response.statusCode}");
      print("🔄 INSTALL RESPONSE => ${response.body}");

      return response.statusCode == 200;
    } catch (e) {
      print("❌ installTireAtPosition Exception: $e");
      return false;
    }
  }

  /// ✅ Get Inspection Record for Vehicle
  Future<VehicleInspectionResponse?> getInspectionRecord(String vehicleId) async {
    try {
      final headers = await SecureStorage.authHeaders();
      final url = Uri.parse(
        "${ApiConstants.baseUrl}/api/Inspection/GetInspectionRecordForVehicle/$vehicleId",
      );

      print("🟢 GET URL => $url");

      final response = await http.get(url, headers: headers);

      print("🟡 STATUS => ${response.statusCode}");
      print("🟡 BODY => ${response.body}");

      if (response.statusCode == 200) {
        final jsonData = jsonDecode(response.body);
        if (jsonData["didError"] == true) {
          Get.snackbar("Backend Error", jsonData["errorMessage"] ?? "Unknown error");
          return null;
        }
        return VehicleInspectionResponse.fromJson(jsonData);
      } else if (response.statusCode == 401) {
        print("❌ Unauthorized");
        return null;
      } else {
        print("❌ Failed: ${response.statusCode}");
        return null;
      }
    } catch (e) {
      print("❌ getInspectionRecord Exception: $e");
      return null;
    }
  }



  /// Fake update hours (agar real API nahi hai)
  Future<bool> updateHours(String vehicleId, String hours) async {
    await Future.delayed(const Duration(seconds: 1));
    return true;
  }
}