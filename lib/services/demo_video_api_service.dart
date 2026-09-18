import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants/api_constants.dart';
import '../models/demo_video_model.dart';
import 'auth_service.dart';

/// Dedicated API service for Course-Specific Demo Video operations.
class DemoVideoApiService {
  static const Duration _timeout = Duration(seconds: 120);

  /// Retrieves authorization headers with Bearer token.
  Future<Map<String, String>> _getAuthHeaders() async {
    String? token = await AuthService().getToken();
    if (token == null || token.isEmpty) {
      try {
        final prefs = await SharedPreferences.getInstance();
        token = prefs.getString('admin_token') ?? prefs.getString('token') ?? prefs.getString('jwt');
      } catch (_) {}
    }

    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  /// 1. GET Demo Videos for a specific course
  /// Endpoint: GET /api/v1/courses/:courseId/demo-videos (with query param fallback)
  Future<List<DemoVideo>> getDemoVideosByCourse(String courseId) async {
    final cleanCourseId = courseId.trim();
    if (cleanCourseId.isEmpty) {
      return [];
    }

    final headers = await _getAuthHeaders();
    final url = Uri.parse(ApiConstants.courseDemoVideos(cleanCourseId));

    try {
      var response = await http.get(url, headers: headers).timeout(_timeout);

      // If 404 on course route, try query param fallback /api/v1/demo-videos?courseId=...
      if (response.statusCode == 404) {
        final fallbackUrl = Uri.parse(ApiConstants.demoVideosForCourse(cleanCourseId));
        final fallbackRes = await http.get(fallbackUrl, headers: headers).timeout(_timeout);
        if (fallbackRes.statusCode == 200) {
          response = fallbackRes;
        }
      }

      final int statusCode = response.statusCode;

      if (statusCode == 200) {
        final dynamic responseData = json.decode(response.body);
        final List<dynamic> rawList = responseData is List
            ? responseData
            : (responseData['data'] ?? responseData['demoVideos'] ?? []);

        final List<DemoVideo> demoVideos = [];
        for (var item in rawList) {
          if (item is Map) {
            final demo = DemoVideo.fromJson(Map<String, dynamic>.from(item));
            // Strictly verify that the demo video belongs to this course
            if (demo.courseId.isEmpty || demo.courseId == cleanCourseId) {
              demoVideos.add(demo);
            }
          }
        }

        // Exact Logging Format (Requirement 16)
        debugPrint('========== DEMO VIDEO ==========');
        debugPrint('Course ID: $cleanCourseId');
        debugPrint('GET: ${url.path}');
        debugPrint('Status: $statusCode');
        debugPrint('Count: ${demoVideos.length}');
        for (int i = 0; i < demoVideos.length; i++) {
          final d = demoVideos[i];
          debugPrint('Demo ${i + 1}:');
          debugPrint('  id: ${d.id}');
          debugPrint('  courseId: ${d.courseId}');
          debugPrint('  title: ${d.title}');
          debugPrint('  videoUrl: ${d.videoUrl}');
          debugPrint('  thumbnailUrl: ${d.thumbnailUrl ?? d.thumbnail ?? "N/A"}');
        }
        debugPrint('================================');

        // Task 2: Demo Thumbnail Debug Logging
        for (var demo in demoVideos) {
          debugPrint('========== DEMO THUMBNAIL DEBUG ==========');
          debugPrint('Title: ${demo.title}');
          debugPrint('Video URL: ${demo.videoUrl}');
          debugPrint('thumbnailUrl: ${demo.thumbnailUrl}');
          debugPrint('thumbnail: ${demo.thumbnail}');
          debugPrint('effectiveThumbnailUrl: ${demo.effectiveThumbnailUrl}');
          debugPrint('==========================================');
        }

        return demoVideos;
      } else if (statusCode == 404) {
        debugPrint('[DemoVideoApiService] Course not found or no demo videos for $cleanCourseId');
        return [];
      } else {
        final dynamic decoded = json.decode(response.body);
        final msg = (decoded is Map ? (decoded['message'] ?? decoded['error']) : null) ??
            'Failed to fetch demo videos ($statusCode)';
        throw Exception(msg);
      }
    } catch (e) {
      debugPrint('[DemoVideoApiService] Error fetching demo videos for $cleanCourseId: $e');
      rethrow;
    }
  }

  /// 2. GET Single Demo Video by ID
  /// Endpoint: GET /api/v1/demo-videos/:id
  Future<DemoVideo?> getDemoVideoById(String id) async {
    final cleanId = id.trim();
    if (cleanId.isEmpty) return null;

    final url = Uri.parse(ApiConstants.demoVideoById(cleanId));
    final headers = await _getAuthHeaders();

    try {
      final response = await http.get(url, headers: headers).timeout(_timeout);
      if (response.statusCode == 200) {
        final dynamic responseData = json.decode(response.body);
        final Map<String, dynamic> data = responseData is Map
            ? (responseData['data'] ?? responseData['demoVideo'] ?? responseData)
            : {};
        return DemoVideo.fromJson(Map<String, dynamic>.from(data));
      } else if (response.statusCode == 404) {
        return null;
      } else {
        throw Exception('Failed to get demo video ($cleanId): ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('[DemoVideoApiService] Error getting demo video $cleanId: $e');
      rethrow;
    }
  }

  /// 3. CREATE Demo Video (Mandatory courseId)
  /// Endpoint: POST /api/v1/demo-videos
  Future<DemoVideo> createDemoVideo({
    required String title,
    required String courseId,
    String? description,
    String? videoUrl,
    String? thumbnailUrl,
    String? duration,
    PlatformFile? videoFile,
  }) async {
    final cleanCourseId = courseId.trim();
    if (cleanCourseId.isEmpty) {
      throw Exception('courseId is mandatory for creating a Demo Video');
    }
    if (title.trim().isEmpty) {
      throw Exception('Title cannot be empty');
    }

    final url = Uri.parse(ApiConstants.demoVideos);
    final headers = await _getAuthHeaders();

    try {
      if (videoFile != null) {
        final request = http.MultipartRequest('POST', url);
        final multiHeaders = Map<String, String>.from(headers)..remove('Content-Type');
        request.headers.addAll(multiHeaders);

        request.fields['title'] = title.trim();
        request.fields['courseId'] = cleanCourseId;

        if (description != null && description.trim().isNotEmpty) {
          request.fields['description'] = description.trim();
        }
        if (duration != null && duration.trim().isNotEmpty) {
          request.fields['duration'] = duration.trim();
        }
        if (thumbnailUrl != null && thumbnailUrl.trim().isNotEmpty) {
          request.fields['thumbnailUrl'] = thumbnailUrl.trim();
        }
        if (videoUrl != null && videoUrl.trim().isNotEmpty) {
          request.fields['videoUrl'] = videoUrl.trim();
        }

        if (videoFile.bytes != null) {
          request.files.add(
            http.MultipartFile.fromBytes(
              'video',
              videoFile.bytes!,
              filename: videoFile.name,
            ),
          );
        } else if (!kIsWeb && videoFile.path != null && videoFile.path!.isNotEmpty) {
          request.files.add(
            await http.MultipartFile.fromPath(
              'video',
              videoFile.path!,
              filename: videoFile.name,
            ),
          );
        }

        final streamedResponse = await request.send().timeout(_timeout);
        final response = await http.Response.fromStream(streamedResponse);

        if (response.statusCode == 200 || response.statusCode == 201) {
          final dynamic responseData = json.decode(response.body);
          final Map<String, dynamic> data = responseData is Map
              ? (responseData['data'] ?? responseData['demoVideo'] ?? responseData)
              : {};
          return DemoVideo.fromJson(Map<String, dynamic>.from(data));
        } else {
          final dynamic decoded = json.decode(response.body);
          final msg = (decoded is Map ? (decoded['message'] ?? decoded['error']) : null) ??
              'Failed to create demo video (${response.statusCode})';
          throw Exception(msg);
        }
      } else {
        if (videoUrl == null || videoUrl.trim().isEmpty) {
          throw Exception('videoUrl or videoFile is required');
        }

        final Map<String, dynamic> bodyData = {
          'title': title.trim(),
          'courseId': cleanCourseId,
          'videoUrl': videoUrl.trim(),
          'description': description?.trim() ?? '',
          if (thumbnailUrl != null && thumbnailUrl.trim().isNotEmpty) 'thumbnailUrl': thumbnailUrl.trim(),
          if (duration != null && duration.trim().isNotEmpty) 'duration': duration.trim(),
        };

        final response = await http
            .post(url, headers: headers, body: json.encode(bodyData))
            .timeout(_timeout);

        if (response.statusCode == 200 || response.statusCode == 201) {
          final dynamic responseData = json.decode(response.body);
          final Map<String, dynamic> data = responseData is Map
              ? (responseData['data'] ?? responseData['demoVideo'] ?? responseData)
              : {};
          return DemoVideo.fromJson(Map<String, dynamic>.from(data));
        } else {
          final dynamic decoded = json.decode(response.body);
          final msg = (decoded is Map ? (decoded['message'] ?? decoded['error']) : null) ??
              'Failed to create demo video (${response.statusCode})';
          throw Exception(msg);
        }
      }
    } catch (e) {
      debugPrint('[DemoVideoApiService] Error creating demo video: $e');
      rethrow;
    }
  }

  /// 4. UPDATE Demo Video (Preserves courseId if omitted)
  /// Endpoint: PUT /api/v1/demo-videos/:id
  Future<DemoVideo> updateDemoVideo(
    String id, {
    String? title,
    String? description,
    String? videoUrl,
    String? thumbnailUrl,
    String? duration,
    String? courseId,
    PlatformFile? videoFile,
  }) async {
    final cleanId = id.trim();
    if (cleanId.isEmpty) {
      throw Exception('Demo video ID is required for update');
    }

    final url = Uri.parse(ApiConstants.demoVideoById(cleanId));
    final headers = await _getAuthHeaders();
    final Map<String, dynamic> bodyData = {};

    if (title != null && title.trim().isNotEmpty) bodyData['title'] = title.trim();
    if (description != null) bodyData['description'] = description.trim();
    if (videoUrl != null && videoUrl.trim().isNotEmpty) bodyData['videoUrl'] = videoUrl.trim();
    if (thumbnailUrl != null && thumbnailUrl.trim().isNotEmpty) bodyData['thumbnailUrl'] = thumbnailUrl.trim();
    if (duration != null && duration.trim().isNotEmpty) bodyData['duration'] = duration.trim();
    if (courseId != null && courseId.trim().isNotEmpty) bodyData['courseId'] = courseId.trim();

    try {
      if (videoFile != null) {
        final request = http.MultipartRequest('PUT', url);
        final multiHeaders = Map<String, String>.from(headers)..remove('Content-Type');
        request.headers.addAll(multiHeaders);

        bodyData.forEach((key, val) {
          if (val != null) request.fields[key] = val.toString();
        });

        if (videoFile.bytes != null) {
          request.files.add(
            http.MultipartFile.fromBytes(
              'video',
              videoFile.bytes!,
              filename: videoFile.name,
            ),
          );
        } else if (!kIsWeb && videoFile.path != null && videoFile.path!.isNotEmpty) {
          request.files.add(
            await http.MultipartFile.fromPath(
              'video',
              videoFile.path!,
              filename: videoFile.name,
            ),
          );
        }

        final streamedResponse = await request.send().timeout(_timeout);
        final response = await http.Response.fromStream(streamedResponse);

        if (response.statusCode == 200 || response.statusCode == 201 || response.statusCode == 204) {
          if (response.body.trim().isEmpty) {
            return DemoVideo.fromJson({'id': cleanId, ...bodyData});
          }
          final dynamic responseData = json.decode(response.body);
          final Map<String, dynamic> data = responseData is Map
              ? (responseData['data'] ?? responseData['demoVideo'] ?? responseData)
              : {'id': cleanId, ...bodyData};
          return DemoVideo.fromJson(Map<String, dynamic>.from(data));
        } else {
          final dynamic decoded = json.decode(response.body);
          final msg = (decoded is Map ? (decoded['message'] ?? decoded['error']) : null) ??
              'Failed to update demo video (${response.statusCode})';
          throw Exception(msg);
        }
      } else {
        final response = await http
            .put(url, headers: headers, body: json.encode(bodyData))
            .timeout(_timeout);

        if (response.statusCode == 200 || response.statusCode == 201 || response.statusCode == 204) {
          if (response.body.trim().isEmpty) {
            return DemoVideo.fromJson({'id': cleanId, ...bodyData});
          }
          final dynamic responseData = json.decode(response.body);
          final Map<String, dynamic> data = responseData is Map
              ? (responseData['data'] ?? responseData['demoVideo'] ?? responseData)
              : {'id': cleanId, ...bodyData};
          return DemoVideo.fromJson(Map<String, dynamic>.from(data));
        } else {
          final dynamic decoded = json.decode(response.body);
          final msg = (decoded is Map ? (decoded['message'] ?? decoded['error']) : null) ??
              'Failed to update demo video (${response.statusCode})';
          throw Exception(msg);
        }
      }
    } catch (e) {
      debugPrint('[DemoVideoApiService] Error updating demo video $cleanId: $e');
      rethrow;
    }
  }

  /// 5. DELETE Demo Video by ID
  /// Endpoint: DELETE /api/v1/demo-videos/:id
  Future<void> deleteDemoVideo(String id) async {
    final cleanId = id.trim();
    if (cleanId.isEmpty) {
      throw Exception('Demo video ID is required for deletion');
    }

    final url = Uri.parse(ApiConstants.demoVideoById(cleanId));
    final headers = await _getAuthHeaders();

    try {
      final response = await http.delete(url, headers: headers).timeout(_timeout);

      if (response.statusCode == 200 || response.statusCode == 204) {
        debugPrint('[DemoVideoApiService] Successfully deleted demo video $cleanId');
        return;
      } else {
        final dynamic decoded = json.decode(response.body);
        final msg = (decoded is Map ? (decoded['message'] ?? decoded['error']) : null) ??
            'Failed to delete demo video ($cleanId)';
        throw Exception(msg);
      }
    } catch (e) {
      debugPrint('[DemoVideoApiService] Error deleting demo video $cleanId: $e');
      rethrow;
    }
  }
}
