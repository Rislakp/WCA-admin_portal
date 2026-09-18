import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../core/constants/api_constants.dart';
import 'auth_service.dart';

/// Service class dedicated to Demo Video API calls
class DemoVideoService {
  Future<Map<String, String>> _getAuthHeaders() async {
    final token = await AuthService().getToken();
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  /// 1. GET Demo Videos - GET /api/v1/demo-videos (or ?courseId=CRS-XXXX)
  Future<List<Map<String, dynamic>>> getDemoVideos({String? courseId}) async {
    final cleanCourseId = courseId?.trim();
    final Uri url;
    if (cleanCourseId != null && cleanCourseId.isNotEmpty) {
      url = Uri.parse(ApiConstants.demoVideos).replace(
        queryParameters: {'courseId': cleanCourseId},
      );
    } else {
      url = Uri.parse(ApiConstants.demoVideos);
    }
    final headers = await _getAuthHeaders();

    debugPrint('DemoVideoService [GET]: $url');

    try {
      final response = await http.get(url, headers: headers);
      debugPrint('DemoVideoService [GET] Status: ${response.statusCode}');

      if (response.statusCode == 200) {
        final dynamic responseData = json.decode(response.body);
        final List<dynamic> list = responseData is List
            ? responseData
            : (responseData['data'] ?? responseData['demoVideos'] ?? []);
        return list.map((item) => item as Map<String, dynamic>).toList();
      } else {
        throw Exception('Failed to fetch demo videos (${response.statusCode})');
      }
    } catch (e) {
      debugPrint('Error in getDemoVideos: $e');
      rethrow;
    }
  }

  /// 2. PUT Update Demo Video - PUT /api/v1/demo-videos/:id
  Future<Map<String, dynamic>> updateDemoVideo(
    String id,
    Map<String, dynamic> updatedData, {
    PlatformFile? videoFile,
  }) async {
    final url = Uri.parse(ApiConstants.demoVideoById(id));
    final headers = await _getAuthHeaders();

    try {
      if (videoFile != null) {
        final request = http.MultipartRequest('PUT', url);
        headers.forEach((key, value) {
          if (key.toLowerCase() != 'content-type') {
            request.headers[key] = value;
          }
        });

        updatedData.forEach((key, value) {
          if (value != null) {
            request.fields[key] = value.toString();
          }
        });

        if (kIsWeb || videoFile.bytes != null) {
          if (videoFile.bytes != null) {
            request.files.add(
              http.MultipartFile.fromBytes(
                'video',
                videoFile.bytes!,
                filename: videoFile.name,
              ),
            );
          }
        } else if (!kIsWeb && videoFile.path != null && videoFile.path!.isNotEmpty) {
          request.files.add(
            await http.MultipartFile.fromPath(
              'video',
              videoFile.path!,
              filename: videoFile.name,
            ),
          );
        }

        final streamedResponse = await request.send();
        final response = await http.Response.fromStream(streamedResponse);

        if (response.statusCode == 200 || response.statusCode == 201 || response.statusCode == 204) {
          if (response.body.trim().isEmpty) return {'id': id, ...updatedData};
          final Map<String, dynamic> responseData = json.decode(response.body);
          return responseData['data'] ?? responseData['demoVideo'] ?? responseData;
        } else {
          final Map<String, dynamic> responseData = json.decode(response.body);
          throw Exception(responseData['message'] ?? 'Failed to update demo video');
        }
      } else {
        final response = await http.put(
          url,
          headers: headers,
          body: json.encode(updatedData),
        );

        debugPrint('DemoVideoService [PUT] Status: ${response.statusCode}');

        if (response.statusCode == 200 || response.statusCode == 201 || response.statusCode == 204) {
          if (response.body.trim().isEmpty) return {'id': id, ...updatedData};
          final Map<String, dynamic> responseData = json.decode(response.body);
          return responseData['data'] ?? responseData['demoVideo'] ?? responseData;
        } else {
          final Map<String, dynamic> responseData = json.decode(response.body);
          throw Exception(responseData['message'] ?? 'Failed to update demo video (${response.statusCode})');
        }
      }
    } catch (e) {
      debugPrint('Error in updateDemoVideo: $e');
      rethrow;
    }
  }

  /// 3. DELETE Demo Video - DELETE /api/v1/demo-videos/:id
  Future<bool> deleteDemoVideo(String id) async {
    final url = Uri.parse(ApiConstants.demoVideoById(id));
    final headers = await _getAuthHeaders();

    debugPrint('DemoVideoService [DELETE]: $url');

    try {
      final response = await http.delete(url, headers: headers);
      debugPrint('DemoVideoService [DELETE] Status: ${response.statusCode}');

      if (response.statusCode == 200 || response.statusCode == 204) {
        return true;
      } else {
        final Map<String, dynamic> responseData = json.decode(response.body);
        final errorMessage = responseData['message'] ?? responseData['error'] ?? 'Failed to delete demo video (${response.statusCode})';
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('Error in deleteDemoVideo: $e');
      rethrow;
    }
  }
}
