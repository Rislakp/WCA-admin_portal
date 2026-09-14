import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../../core/constants/api_constants.dart';
import '../../../models/course_model.dart';
import '../../../models/live_record_model.dart';
import '../../../services/auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CourseApiService {
  static const Duration _timeout = Duration(seconds: 15);

  Future<Map<String, String>> _getAuthHeaders() async {
    String? token = await AuthService().getToken();
    if (token == null || token.isEmpty) {
      try {
        final prefs = await SharedPreferences.getInstance();
        token = prefs.getString('admin_token') ??
            prefs.getString('auth_token') ??
            prefs.getString('token');
      } catch (e) {
        debugPrint('CourseAPI [_getAuthHeaders] Error retrieving fallback token: $e');
      }
    }
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  // GET: Fetch list of courses from GET /api/courses
  Future<List<CourseModel>> getCourses() async {
    try {
      final headers = await _getAuthHeaders();
      debugPrint('CourseAPI [GET]: ${ApiConstants.courses}');
      final response = await http
          .get(Uri.parse(ApiConstants.courses), headers: headers)
          .timeout(_timeout);

      debugPrint('CourseAPI [GET] Status: ${response.statusCode}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final dynamic decoded = json.decode(response.body);
        List<dynamic> rawList = [];

        if (decoded is List) {
          rawList = decoded;
        } else if (decoded is Map<String, dynamic>) {
          if (decoded['data'] is List) {
            rawList = decoded['data'];
          } else if (decoded['courses'] is List) {
            rawList = decoded['courses'];
          } else if (decoded['success'] == true && decoded['data'] != null) {
            rawList = decoded['data'] is List
                ? decoded['data']
                : [decoded['data']];
          }
        }

        return rawList
            .whereType<Map<String, dynamic>>()
            .map((item) => CourseModel.fromJson(item))
            .toList();
      }
      return [];
    } catch (e) {
      debugPrint('CourseAPI [GET] Exception: $e.');
      return [];
    }
  }

  // GET single course by ID via GET /api/courses/:id
  Future<CourseModel> getCourseById(String id) async {
    try {
      final headers = await _getAuthHeaders();
      final url = '${ApiConstants.courses}/$id';
      debugPrint('CourseAPI [GET Single]: $url');

      final response = await http
          .get(Uri.parse(url), headers: headers)
          .timeout(_timeout);

      debugPrint('CourseAPI [GET Single] Status: ${response.statusCode}');
      debugPrint('CourseAPI [GET Single] Response: ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final dynamic decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic>) {
          final dataItem = decoded['data'] ?? decoded['course'] ?? decoded;
          if (dataItem is Map<String, dynamic>) {
            return CourseModel.fromJson(dataItem);
          }
        }
      }
      final dynamic decoded = json.decode(response.body);
      String errorMessage = 'Failed to fetch course ($id)';
      if (decoded is Map<String, dynamic>) {
        errorMessage = decoded['message'] ?? decoded['error'] ?? errorMessage;
      }
      throw Exception(errorMessage);
    } catch (e) {
      debugPrint('CourseAPI [GET Single] Exception: $e');
      rethrow;
    }
  }

  // POST: Create a new course via POST /api/courses
  Future<CourseModel> createCourse(CourseModel course) async {
    try {
      final headers = await _getAuthHeaders();
      final body = {
        'courseTitle': course.title,
        'instructor': course.instructor,
        'price': course.price,
        'duration': course.duration.isNotEmpty ? course.duration : '~10 Months',
        'status': course.status.isNotEmpty ? course.status : 'Published',
        'description': course.description,
        if (course.courseBanner != null) 'courseBanner': course.courseBanner,
        if (course.courseBanner != null) 'banner': course.courseBanner,
      };

      debugPrint('CourseAPI [POST]: ${ApiConstants.courses}');
      debugPrint('CourseAPI [POST] Headers: $headers');
      debugPrint('CourseAPI [POST] Body: ${json.encode(body)}');

      final response = await http
          .post(
            Uri.parse(ApiConstants.courses),
            headers: headers,
            body: json.encode(body),
          )
          .timeout(_timeout);

      debugPrint('CourseAPI [POST] Status: ${response.statusCode}');
      debugPrint('CourseAPI [POST] Response: ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final dynamic decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic>) {
          final dataItem = decoded['data'] ?? decoded['course'] ?? decoded;
          if (dataItem is Map<String, dynamic>) {
            return CourseModel.fromJson(dataItem);
          }
        }
        return course.copyWith(
          id: 'WCA-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
        );
      } else {
        final dynamic decoded = json.decode(response.body);
        String errorMessage =
            'Failed to create course (${response.statusCode})';
        if (decoded is Map<String, dynamic>) {
          errorMessage =
              decoded['message'] ??
              decoded['error'] ??
              decoded['msg'] ??
              errorMessage;
          final errors = decoded['errors'];
          if (errors != null) {
            errorMessage = '$errorMessage: ${errors.toString()}';
          }
        }
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('CourseAPI [POST] Exception: $e');
      rethrow;
    }
  }

  // PUT: Update an existing course via PUT /api/courses/:id
  Future<CourseModel> updateCourse(CourseModel course) async {
    try {
      final headers = await _getAuthHeaders();
      final body = {
        'courseTitle': course.title,
        'instructor': course.instructor,
        'price': course.price,
        'duration': course.duration.isNotEmpty ? course.duration : '~10 Months',
        'status': course.status.isNotEmpty ? course.status : 'Published',
        'description': course.description,
        if (course.courseBanner != null) 'courseBanner': course.courseBanner,
        if (course.courseBanner != null) 'banner': course.courseBanner,
      };

      final url = '${ApiConstants.courses}/${course.id}';
      debugPrint('CourseAPI [PUT]: $url');
      debugPrint('CourseAPI [PUT] Headers: $headers');
      debugPrint('CourseAPI [PUT] Body: ${json.encode(body)}');

      final response = await http
          .put(Uri.parse(url), headers: headers, body: json.encode(body))
          .timeout(_timeout);

      debugPrint('CourseAPI [PUT] Status: ${response.statusCode}');
      debugPrint('CourseAPI [PUT] Response: ${response.body}');

      if (response.statusCode == 200 ||
          response.statusCode == 201 ||
          response.statusCode == 204) {
        final dynamic decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic>) {
          final dataItem = decoded['data'] ?? decoded['course'] ?? decoded;
          if (dataItem is Map<String, dynamic> && dataItem.isNotEmpty) {
            return CourseModel.fromJson(dataItem);
          }
        }
        return course;
      } else {
        final dynamic decoded = json.decode(response.body);
        String errorMessage =
            'Failed to update course (${response.statusCode})';
        if (decoded is Map<String, dynamic>) {
          errorMessage =
              decoded['message'] ??
              decoded['error'] ??
              decoded['msg'] ??
              errorMessage;
          final errors = decoded['errors'];
          if (errors != null) {
            errorMessage = '$errorMessage: ${errors.toString()}';
          }
        }
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('CourseAPI [PUT] Exception: $e');
      rethrow;
    }
  }

  // Toggle course status between 'Published' and 'Draft'
  Future<CourseModel> togglePublishStatus(CourseModel course) async {
    final nextStatus = course.status.toLowerCase() == 'published' ? 'Draft' : 'Published';
    final updated = course.copyWith(status: nextStatus);
    return await updateCourse(updated);
  }

  // DELETE: Delete a course via DELETE /api/courses/:id
  Future<bool> deleteCourse(String courseId) async {
    try {
      final headers = await _getAuthHeaders();
      final url = '${ApiConstants.courses}/$courseId';
      debugPrint('CourseAPI [DELETE]: $url');
      debugPrint('CourseAPI [DELETE] Headers: $headers');

      final response = await http
          .delete(Uri.parse(url), headers: headers)
          .timeout(_timeout);

      debugPrint('CourseAPI [DELETE] Status: ${response.statusCode}');
      debugPrint('CourseAPI [DELETE] Response: ${response.body}');

      if (response.statusCode == 200 ||
          response.statusCode == 204 ||
          response.statusCode == 201) {
        return true;
      } else {
        final Map<String, dynamic> responseData = json.decode(response.body);
        final errorMessage =
            responseData['message'] ??
            responseData['error'] ??
            'Failed to delete course (${response.statusCode})';
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('CourseAPI [DELETE] Exception: $e');
      rethrow;
    }
  }

  // GET: Fetch modules for a course GET /api/courses/:courseId/modules
  Future<List<Map<String, dynamic>>> getModules(String courseId) async {
    try {
      final headers = await _getAuthHeaders();
      final url = '${ApiConstants.courses}/$courseId/modules';
      debugPrint('CourseAPI [GET Modules]: $url');

      final response = await http
          .get(Uri.parse(url), headers: headers)
          .timeout(_timeout);

      debugPrint('CourseAPI [GET Modules] Status: ${response.statusCode}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final dynamic decoded = json.decode(response.body);
        List<dynamic> rawList = [];
        if (decoded is List) {
          rawList = decoded;
        } else if (decoded is Map) {
          final map = Map<String, dynamic>.from(decoded);
          if (map['data'] is List) {
            rawList = map['data'];
          } else if (map['modules'] is List) {
            rawList = map['modules'];
          } else if (map['data'] is Map && map['data']['modules'] is List) {
            rawList = map['data']['modules'];
          }
        }
        return rawList
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
      }
      return [];
    } catch (e) {
      debugPrint('CourseAPI [GET Modules] Exception: $e');
      rethrow;
    }
  }

  // GET: Fetch all lessons in a module GET /api/courses/:courseId/modules/:moduleId/lessons
  Future<List<Map<String, dynamic>>> getLessons({
    required String courseId,
    required String moduleId,
  }) async {
    final url = Uri.parse(
      ApiConstants.lessons(courseId.trim(), moduleId.trim()),
    );
    final headers = await _getAuthHeaders();

    debugPrint('CourseAPI [GET Lessons]: $url');

    try {
      final response = await http.get(url, headers: headers).timeout(_timeout);
      debugPrint('CourseAPI [GET Lessons] Status: ${response.statusCode}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final dynamic decoded = json.decode(response.body);
        List<dynamic> rawList = [];

        if (decoded is List) {
          rawList = decoded;
        } else if (decoded is Map) {
          final map = Map<String, dynamic>.from(decoded);
          if (map['data'] is List) {
            rawList = map['data'];
          } else if (map['lessons'] is List) {
            rawList = map['lessons'];
          } else if (map['data'] is Map && map['data']['lessons'] is List) {
            rawList = map['data']['lessons'];
          }
        }

        return rawList
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
      } else {
        return [];
      }
    } catch (e) {
      debugPrint('CourseAPI [GET Lessons] Exception: $e');
      return [];
    }
  }

  // POST: Add lesson to module POST /api/courses/:courseId/modules/:moduleId/lessons
  Future<Map<String, dynamic>> addLesson({
    required String courseId,
    required String moduleId,
    required String lessonTitle,
    required String lessonType,
    String durationOrPages = '45 mins',
    String status = 'Published',
    String? mediaUrlOrPath,
    List<dynamic> videoParts = const [],
    String? fileOrLink,
    String? meetingUrl,
    bool? hasVideo,
    bool? hasPdfNotes,
    bool? hasAssignment,
    List<dynamic>? pdfNotes,
    List<dynamic>? assignmentFiles,
    List<dynamic>? attachments,
    String? description,
  }) async {
    try {
      final headers = await _getAuthHeaders();
      final url = ApiConstants.lessons(courseId.trim(), moduleId.trim());

      final List<Map<String, String>> formattedVideoParts = videoParts
          .map<Map<String, String>>((item) {
            if (item is Map) {
              final secureUrl = (item['secure_url'] ?? item['secureUrl'] ?? item['url'] ?? item['path'] ?? '').toString();
              final url = secureUrl.isNotEmpty ? secureUrl : (item['url'] ?? item['path'] ?? item['name'] ?? item['title'] ?? '').toString();
              final title = (item['title'] ?? item['name'] ?? (url.isNotEmpty ? url : 'Video Part')).toString();
              final publicId = (item['public_id'] ?? item['publicId'] ?? '').toString();
              final resourceType = (item['resource_type'] ?? item['resourceType'] ?? 'video').toString();
              return {
                'url': url,
                'title': title,
                'public_id': publicId,
                'secure_url': secureUrl.isNotEmpty ? secureUrl : url,
                'resource_type': resourceType,
              };
            } else {
              final str = item.toString();
              return {'url': str, 'title': str, 'public_id': '', 'secure_url': str, 'resource_type': 'video'};
            }
          })
          .toList();

      final List<Map<String, String>> formattedAttachments = (attachments ?? [])
          .map<Map<String, String>>((item) {
            if (item is Map) {
              final secureUrl = (item['secure_url'] ?? item['secureUrl'] ?? item['url'] ?? item['path'] ?? '').toString();
              final url = secureUrl.isNotEmpty ? secureUrl : (item['url'] ?? item['path'] ?? item['name'] ?? item['title'] ?? '').toString();
              final title = (item['title'] ?? item['name'] ?? (url.isNotEmpty ? url : 'Attachment')).toString();
              final publicId = (item['public_id'] ?? item['publicId'] ?? '').toString();
              final resourceType = (item['resource_type'] ?? item['resourceType'] ?? 'raw').toString();
              return {
                'url': url,
                'title': title,
                'public_id': publicId,
                'secure_url': secureUrl.isNotEmpty ? secureUrl : url,
                'resource_type': resourceType,
              };
            } else {
              final str = item.toString();
              return {'url': str, 'title': str, 'public_id': '', 'secure_url': str, 'resource_type': 'raw'};
            }
          })
          .toList();

      final List<Map<String, String>> formattedPdfNotes = (pdfNotes ?? [])
          .map<Map<String, String>>((item) {
            if (item is Map) {
              final secureUrl = (item['secure_url'] ?? item['secureUrl'] ?? item['url'] ?? item['path'] ?? '').toString();
              final url = secureUrl.isNotEmpty ? secureUrl : (item['url'] ?? item['path'] ?? item['name'] ?? item['title'] ?? '').toString();
              final title = (item['title'] ?? item['name'] ?? (url.isNotEmpty ? url : 'PDF Note')).toString();
              final publicId = (item['public_id'] ?? item['publicId'] ?? '').toString();
              final resourceType = (item['resource_type'] ?? item['resourceType'] ?? 'raw').toString();
              return {
                'url': url,
                'title': title,
                'public_id': publicId,
                'secure_url': secureUrl.isNotEmpty ? secureUrl : url,
                'resource_type': resourceType,
              };
            } else {
              final str = item.toString();
              return {'url': str, 'title': str, 'public_id': '', 'secure_url': str, 'resource_type': 'raw'};
            }
          })
          .toList();

      final List<Map<String, String>> formattedAssignmentFiles =
          (assignmentFiles ?? []).map<Map<String, String>>((item) {
            if (item is Map) {
              final secureUrl = (item['secure_url'] ?? item['secureUrl'] ?? item['url'] ?? item['path'] ?? '').toString();
              final url = secureUrl.isNotEmpty ? secureUrl : (item['url'] ?? item['path'] ?? item['name'] ?? item['title'] ?? '').toString();
              final title = (item['title'] ?? item['name'] ?? (url.isNotEmpty ? url : 'Assignment')).toString();
              final publicId = (item['public_id'] ?? item['publicId'] ?? '').toString();
              final resourceType = (item['resource_type'] ?? item['resourceType'] ?? 'raw').toString();
              return {
                'url': url,
                'title': title,
                'public_id': publicId,
                'secure_url': secureUrl.isNotEmpty ? secureUrl : url,
                'resource_type': resourceType,
              };
            } else {
              final str = item.toString();
              return {'url': str, 'title': str, 'public_id': '', 'secure_url': str, 'resource_type': 'raw'};
            }
          }).toList();

      final body = <String, dynamic>{
        'lessonTitle': lessonTitle.trim(),
        'lessonType': normalizeLessonType(lessonType),
        'durationOrPages': durationOrPages.trim(),
        'status': status,
        'mediaUrlOrPath': mediaUrlOrPath ?? fileOrLink ?? '',
        'videoParts': formattedVideoParts,
        if (fileOrLink != null && fileOrLink.isNotEmpty)
          'fileOrLink': fileOrLink,
        if (meetingUrl != null) 'meetingUrl': meetingUrl,
        if (hasVideo != null) 'hasVideo': hasVideo,
        if (hasPdfNotes != null) 'hasPdfNotes': hasPdfNotes,
        if (hasAssignment != null) 'hasAssignment': hasAssignment,
        if (pdfNotes != null) 'pdfNotes': formattedPdfNotes,
        if (assignmentFiles != null)
          'assignmentFiles': formattedAssignmentFiles,
        if (attachments != null) 'attachments': formattedAttachments,
        if (description != null) 'description': description.trim(),
      };

      debugPrint('CourseAPI [POST Lesson]: $url');
      debugPrint('CourseAPI [POST Lesson] Body: ${json.encode(body)}');

      final hasLocalFiles =
          _hasLocalFile(videoParts) ||
          _hasLocalFile(pdfNotes) ||
          _hasLocalFile(assignmentFiles) ||
          _hasLocalFile(attachments);

      final http.Response response;
      if (hasLocalFiles) {
        final request = http.MultipartRequest('POST', Uri.parse(url));
        request.headers.addAll(headers..remove('Content-Type'));
        request.fields.addAll({
          for (final entry in body.entries)
            entry.key: entry.value is String
                ? entry.value.toString()
                : json.encode(entry.value),
        });

        await _addLocalFiles(request, 'video', videoParts);
        await _addLocalFiles(request, 'pdfNotes', pdfNotes);
        await _addLocalFiles(request, 'attachments', attachments);

        final streamedResponse = await request.send().timeout(_timeout);
        response = await http.Response.fromStream(streamedResponse);
      } else {
        response = await http
            .post(Uri.parse(url), headers: headers, body: json.encode(body))
            .timeout(_timeout);
      }

      debugPrint('CourseAPI [POST Lesson] Status: ${response.statusCode}');
      debugPrint('CourseAPI [POST Lesson] Response: ${response.body}');

      final Map<String, dynamic> responseData = json.decode(response.body);
      if (response.statusCode == 200 || response.statusCode == 201) {
        return responseData['data'] ?? responseData['lesson'] ?? responseData;
      } else {
        final errorMessage =
            responseData['message'] ??
            responseData['error'] ??
            'Failed to add lesson (${response.statusCode})';
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('CourseAPI [POST Lesson] Exception: $e');
      rethrow;
    }
  }

  bool _hasLocalFile(List<dynamic>? items) {
    return items?.any((item) {
          if (item is! Map) return false;
          final path = item['localPath'] ?? item['path'];
          final bytes = item['bytes'];
          return (path is String && path.trim().isNotEmpty) || bytes != null;
        }) ??
        false;
  }

  Future<void> _addLocalFiles(
    http.MultipartRequest request,
    String fieldName,
    List<dynamic>? items,
  ) async {
    if (items == null) return;

    for (final item in items) {
      if (item is! Map) continue;
      final path = (item['localPath'] ?? item['path'])?.toString().trim();
      final bytes = item['bytes'];
      final filename = item['name']?.toString() ?? item['title']?.toString();

      if (bytes != null) {
        request.files.add(
          http.MultipartFile.fromBytes(
            fieldName,
            bytes as List<int>,
            filename: filename ?? 'file',
          ),
        );
      } else if (!kIsWeb && path != null && path.isNotEmpty) {
        request.files.add(
          await http.MultipartFile.fromPath(
            fieldName,
            path,
            filename: filename,
          ),
        );
      }
    }
  }

  /// Whitelisted backend lesson types: Live Class, Recorded Video, PDF Notes, Assignment
  static const List<String> allowedLessonTypes = [
    'Live Class',
    'Recorded Video',
    'PDF Notes',
    'Assignment',
  ];

  static String normalizeLessonType(String? type) {
    if (type == null || type.trim().isEmpty) return 'Recorded Video';
    final raw = type.trim();
    final lower = raw.toLowerCase();

    for (final allowed in allowedLessonTypes) {
      if (allowed.toLowerCase() == lower) {
        return allowed;
      }
    }

    if (lower.contains('live') ||
        lower.contains('stream') ||
        lower.contains('zoom'))
      return 'Live Class';
    if (lower.contains('note') ||
        lower.contains('pdf') ||
        lower.contains('doc') ||
        lower.contains('sheet'))
      return 'PDF Notes';
    if (lower.contains('assign') ||
        lower.contains('task') ||
        lower.contains('homework') ||
        lower.contains('quiz'))
      return 'Assignment';
    if (lower.contains('record') ||
        lower.contains('video') ||
        lower.contains('mp4'))
      return 'Recorded Video';

    return 'Recorded Video';
  }

  // PUT: Update lesson PUT /api/courses/:courseId/modules/:moduleId/lessons/:lessonId
  Future<Map<String, dynamic>> updateLesson({
    required String courseId,
    required String moduleId,
    required String lessonId,
    String? lessonTitle,
    String? lessonType,
    String? durationOrPages,
    String? status,
    String? mediaUrlOrPath,
    List<dynamic>? videoParts,
    bool? isLocked,
    String? meetingUrl,
    bool? hasVideo,
    bool? hasPdfNotes,
    bool? hasAssignment,
    List<dynamic>? pdfNotes,
    List<dynamic>? assignmentFiles,
    List<dynamic>? attachments,
    String? description,
  }) async {
    try {
      final headers = await _getAuthHeaders();
      final url = ApiConstants.lessonById(
        courseId.trim(),
        moduleId.trim(),
        lessonId.trim(),
      );
      final Map<String, dynamic> bodyData = {};

      if (lessonTitle != null) bodyData['lessonTitle'] = lessonTitle.trim();
      if (lessonType != null) {
        bodyData['lessonType'] = normalizeLessonType(lessonType);
      }
      if (durationOrPages != null)
        bodyData['durationOrPages'] = durationOrPages.trim();
      if (description != null) bodyData['description'] = description.trim();
      if (status != null) bodyData['status'] = status;
      if (mediaUrlOrPath != null) bodyData['mediaUrlOrPath'] = mediaUrlOrPath;

      if (videoParts != null) {
        bodyData['videoParts'] = videoParts.map<Map<String, String>>((item) {
          if (item is Map) {
            final secureUrl = (item['secure_url'] ?? item['secureUrl'] ?? item['url'] ?? item['path'] ?? '').toString();
            final url = secureUrl.isNotEmpty ? secureUrl : (item['url'] ?? item['path'] ?? item['name'] ?? item['title'] ?? '').toString();
            final title = (item['title'] ?? item['name'] ?? (url.isNotEmpty ? url : 'Video Part')).toString();
            final publicId = (item['public_id'] ?? item['publicId'] ?? '').toString();
            final resourceType = (item['resource_type'] ?? item['resourceType'] ?? 'video').toString();
            return {
              'url': url,
              'title': title,
              'public_id': publicId,
              'secure_url': secureUrl.isNotEmpty ? secureUrl : url,
              'resource_type': resourceType,
            };
          } else {
            final str = item.toString();
            return {'url': str, 'title': str, 'public_id': '', 'secure_url': str, 'resource_type': 'video'};
          }
        }).toList();
      }

      if (attachments != null) {
        bodyData['attachments'] = attachments.map<Map<String, String>>((item) {
          if (item is Map) {
            final secureUrl = (item['secure_url'] ?? item['secureUrl'] ?? item['url'] ?? item['path'] ?? '').toString();
            final url = secureUrl.isNotEmpty ? secureUrl : (item['url'] ?? item['path'] ?? item['name'] ?? item['title'] ?? '').toString();
            final title = (item['title'] ?? item['name'] ?? (url.isNotEmpty ? url : 'Attachment')).toString();
            final publicId = (item['public_id'] ?? item['publicId'] ?? '').toString();
            final resourceType = (item['resource_type'] ?? item['resourceType'] ?? 'raw').toString();
            return {
              'url': url,
              'title': title,
              'public_id': publicId,
              'secure_url': secureUrl.isNotEmpty ? secureUrl : url,
              'resource_type': resourceType,
            };
          } else {
            final str = item.toString();
            return {'url': str, 'title': str, 'public_id': '', 'secure_url': str, 'resource_type': 'raw'};
          }
        }).toList();
      }

      if (pdfNotes != null) {
        bodyData['pdfNotes'] = pdfNotes.map<Map<String, String>>((item) {
          if (item is Map) {
            final secureUrl = (item['secure_url'] ?? item['secureUrl'] ?? item['url'] ?? item['path'] ?? '').toString();
            final url = secureUrl.isNotEmpty ? secureUrl : (item['url'] ?? item['path'] ?? item['name'] ?? item['title'] ?? '').toString();
            final title = (item['title'] ?? item['name'] ?? (url.isNotEmpty ? url : 'PDF Note')).toString();
            final publicId = (item['public_id'] ?? item['publicId'] ?? '').toString();
            final resourceType = (item['resource_type'] ?? item['resourceType'] ?? 'raw').toString();
            return {
              'url': url,
              'title': title,
              'public_id': publicId,
              'secure_url': secureUrl.isNotEmpty ? secureUrl : url,
              'resource_type': resourceType,
            };
          } else {
            final str = item.toString();
            return {'url': str, 'title': str, 'public_id': '', 'secure_url': str, 'resource_type': 'raw'};
          }
        }).toList();
      }

      if (assignmentFiles != null) {
        bodyData['assignmentFiles'] = assignmentFiles.map<Map<String, String>>((
          item,
        ) {
          if (item is Map) {
            final secureUrl = (item['secure_url'] ?? item['secureUrl'] ?? item['url'] ?? item['path'] ?? '').toString();
            final url = secureUrl.isNotEmpty ? secureUrl : (item['url'] ?? item['path'] ?? item['name'] ?? item['title'] ?? '').toString();
            final title = (item['title'] ?? item['name'] ?? (url.isNotEmpty ? url : 'Assignment')).toString();
            final publicId = (item['public_id'] ?? item['publicId'] ?? '').toString();
            final resourceType = (item['resource_type'] ?? item['resourceType'] ?? 'raw').toString();
            return {
              'url': url,
              'title': title,
              'public_id': publicId,
              'secure_url': secureUrl.isNotEmpty ? secureUrl : url,
              'resource_type': resourceType,
            };
          } else {
            final str = item.toString();
            return {'url': str, 'title': str, 'public_id': '', 'secure_url': str, 'resource_type': 'raw'};
          }
        }).toList();
      }

      if (isLocked != null) bodyData['isLocked'] = isLocked;
      if (meetingUrl != null) bodyData['meetingUrl'] = meetingUrl;
      if (hasVideo != null) bodyData['hasVideo'] = hasVideo;
      if (hasPdfNotes != null) bodyData['hasPdfNotes'] = hasPdfNotes;
      if (hasAssignment != null) bodyData['hasAssignment'] = hasAssignment;

      final hasLocalFiles =
          _hasLocalFile(videoParts) ||
          _hasLocalFile(pdfNotes) ||
          _hasLocalFile(assignmentFiles) ||
          _hasLocalFile(attachments);

      final http.Response response;
      if (hasLocalFiles) {
        final request = http.MultipartRequest('PUT', Uri.parse(url));
        request.headers.addAll(headers..remove('Content-Type'));
        request.fields.addAll({
          for (final entry in bodyData.entries)
            entry.key: entry.value is String
                ? entry.value.toString()
                : json.encode(entry.value),
        });

        await _addLocalFiles(request, 'video', videoParts);
        await _addLocalFiles(request, 'pdfNotes', pdfNotes);
        await _addLocalFiles(request, 'attachments', attachments);

        final streamedResponse = await request.send().timeout(_timeout);
        response = await http.Response.fromStream(streamedResponse);
      } else {
        response = await http
            .put(Uri.parse(url), headers: headers, body: json.encode(bodyData))
            .timeout(_timeout);
      }

      debugPrint('CourseAPI [PUT Lesson] Status: ${response.statusCode}');
      debugPrint('CourseAPI [PUT Lesson] Response: ${response.body}');

      final Map<String, dynamic> responseData = json.decode(response.body);
      if (response.statusCode == 200 ||
          response.statusCode == 201 ||
          response.statusCode == 204) {
        if (responseData['data'] is Map<String, dynamic>) {
          return responseData['data'];
        } else if (responseData['lesson'] is Map<String, dynamic>) {
          return responseData['lesson'];
        }
        return responseData;
      } else {
        final errorMessage =
            responseData['message'] ??
            responseData['error'] ??
            'Failed to update lesson (${response.statusCode})';
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('CourseAPI [PUT Lesson] Exception: $e');
      rethrow;
    }
  }

  // DELETE: Delete lesson DELETE /api/courses/:courseId/modules/:moduleId/lessons/:lessonId
  Future<bool> deleteLesson({
    required String courseId,
    required String moduleId,
    required String lessonId,
  }) async {
    try {
      final headers = await _getAuthHeaders();
      final url = ApiConstants.lessonById(
        courseId.trim(),
        moduleId.trim(),
        lessonId.trim(),
      );

      debugPrint('CourseAPI [DELETE Lesson]: $url');

      final response = await http
          .delete(Uri.parse(url), headers: headers)
          .timeout(_timeout);

      debugPrint('CourseAPI [DELETE Lesson] Status: ${response.statusCode}');

      if (response.statusCode == 200 || response.statusCode == 204) {
        return true;
      } else {
        final Map<String, dynamic> responseData = json.decode(response.body);
        final errorMessage =
            responseData['message'] ??
            responseData['error'] ??
            'Failed to delete lesson (${response.statusCode})';
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('CourseAPI [DELETE Lesson] Exception: $e');
      rethrow;
    }
  }

  // LIVE RECORDINGS ENDPOINTS
  Future<Map<String, dynamic>> uploadRecording({
    required String courseId,
    required String moduleId,
    required String lessonId,
    required List<int> bytes,
    required String filename,
    String? liveClassUrl,
    String? duration,
    String status = 'Published',
  }) async {
    try {
      final headers = await _getAuthHeaders();
      final url = ApiConstants.recordings(courseId, moduleId, lessonId);

      final request = http.MultipartRequest('POST', Uri.parse(url));
      request.headers.addAll(headers..remove('Content-Type'));
      
      request.fields['status'] = status;
      if (liveClassUrl != null) request.fields['liveClassUrl'] = liveClassUrl;
      if (duration != null) request.fields['duration'] = duration;

      request.files.add(
        http.MultipartFile.fromBytes(
          'recordingFile', // Using 'recordingFile' as requested by spec, or 'video'
          bytes,
          filename: filename,
        ),
      );

      debugPrint('CourseAPI [POST Recording]: $url');
      final streamedResponse = await request.send().timeout(_timeout);
      final response = await http.Response.fromStream(streamedResponse);

      debugPrint('CourseAPI [POST Recording] Status: ${response.statusCode}');

      final Map<String, dynamic> responseData = json.decode(response.body);
      if (response.statusCode == 200 || response.statusCode == 201) {
        return responseData['data'] ?? responseData['recording'] ?? responseData;
      } else {
        final errorMessage = responseData['message'] ?? responseData['error'] ?? 'Failed to upload recording (${response.statusCode})';
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('CourseAPI [POST Recording] Exception: $e');
      rethrow;
    }
  }

  Future<List<LiveRecordModel>> getLiveRecords() async {
    try {
      final headers = await _getAuthHeaders();
      final url = ApiConstants.liveRecords;
      debugPrint('CourseAPI [GET LiveRecords] Calling URL: $url');
      debugPrint('CourseAPI [GET LiveRecords] Auth Header present: ${headers.containsKey('Authorization')}');

      final response = await http.get(Uri.parse(url), headers: headers).timeout(_timeout);
      debugPrint('CourseAPI [GET LiveRecords] Response Status: ${response.statusCode}');
      debugPrint('CourseAPI [GET LiveRecords] Response Body: ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final dynamic decoded = json.decode(response.body);
        List<dynamic> rawList = [];
        if (decoded is List) {
          rawList = decoded;
        } else if (decoded is Map<String, dynamic>) {
          if (decoded['data'] is List) {
            rawList = decoded['data'];
          } else if (decoded['records'] is List) {
            rawList = decoded['records'];
          } else if (decoded['success'] == true && decoded['data'] != null) {
            rawList = decoded['data'] is List ? decoded['data'] : [decoded['data']];
          }
        }
        final records = rawList
            .whereType<Map>()
            .map((item) => LiveRecordModel.fromJson(Map<String, dynamic>.from(item)))
            .toList();

        debugPrint('CourseAPI [GET LiveRecords] Successfully parsed ${records.length} records.');
        return records;
      } else {
        debugPrint('CourseAPI [GET LiveRecords] Request failed with status ${response.statusCode}: ${response.body}');
        return [];
      }
    } catch (e, stackTrace) {
      debugPrint('CourseAPI [GET LiveRecords] Exception: $e\n$stackTrace');
      return [];
    }
  }

  Future<bool> deleteRecording(String recordingId) async {
    try {
      final headers = await _getAuthHeaders();
      final url = ApiConstants.recordingById(recordingId);
      debugPrint('CourseAPI [DELETE Recording]: $url');

      final response = await http.delete(Uri.parse(url), headers: headers).timeout(_timeout);
      debugPrint('CourseAPI [DELETE Recording] Status: ${response.statusCode}');

      if (response.statusCode == 200 || response.statusCode == 204) {
        return true;
      } else {
        final Map<String, dynamic> responseData = json.decode(response.body);
        final errorMessage = responseData['message'] ?? responseData['error'] ?? 'Failed to delete recording (${response.statusCode})';
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('CourseAPI [DELETE Recording] Exception: $e');
      rethrow;
    }
  }

  /// POST Create Demo Video POST /api/v1/demo-videos (Supports Multipart file upload)
  Future<Map<String, dynamic>> createDemoVideo({
    required String title,
    String? description,
    String? videoUrl,
    String? duration,
    String? courseId,
    PlatformFile? videoFile,
  }) async {
    final url = Uri.parse(ApiConstants.demoVideos);
    final headers = await _getAuthHeaders();

    try {
      if (videoFile != null) {
        final request = http.MultipartRequest('POST', url);
        headers.forEach((key, value) {
          if (key.toLowerCase() != 'content-type') {
            request.headers[key] = value;
          }
        });

        request.fields['title'] = title.trim();
        if (description != null && description.trim().isNotEmpty) {
          request.fields['description'] = description.trim();
        }
        if (duration != null && duration.trim().isNotEmpty) {
          request.fields['duration'] = duration.trim();
        }
        if (courseId != null && courseId.trim().isNotEmpty) {
          request.fields['courseId'] = courseId.trim();
        }

        if (videoFile.bytes != null) {
          request.files.add(
            http.MultipartFile.fromBytes(
              'video',
              videoFile.bytes!,
              filename: videoFile.name,
            ),
          );
        } else if (videoFile.path != null && videoFile.path!.isNotEmpty) {
          request.files.add(
            await http.MultipartFile.fromPath(
              'video',
              videoFile.path!,
              filename: videoFile.name,
            ),
          );
        }

        debugPrint('CourseAPI [POST Demo Video Multipart]: $url');
        debugPrint('FIELDS: ${request.fields}');
        debugPrint(
          'FILES: ${request.files.map((f) => "${f.field}: ${f.filename}").toList()}',
        );

        final streamedResponse = await request.send();
        final response = await http.Response.fromStream(streamedResponse);

        debugPrint(
          'CourseAPI [POST Demo Video Multipart] Status: ${response.statusCode}',
        );

        if (response.statusCode == 200 || response.statusCode == 201) {
          final Map<String, dynamic> responseData = json.decode(response.body);
          return responseData['data'] ??
              responseData['demoVideo'] ??
              responseData;
        } else {
          final Map<String, dynamic> responseData = json.decode(response.body);
          final errorMessage =
              responseData['message'] ??
              responseData['error'] ??
              'Failed to create demo video (${response.statusCode})';
          throw Exception(errorMessage);
        }
      } else {
        final Map<String, dynamic> bodyData = {
          'title': title.trim(),
          'description': description?.trim() ?? '',
          'videoUrl': videoUrl?.trim() ?? '',
          if (duration != null && duration.trim().isNotEmpty)
            'duration': duration.trim(),
          if (courseId != null && courseId.trim().isNotEmpty)
            'courseId': courseId.trim(),
        };

        debugPrint('CourseAPI [POST Demo Video JSON]: $url');

        final response = await http
            .post(url, headers: headers, body: json.encode(bodyData))
            .timeout(_timeout);

        debugPrint(
          'CourseAPI [POST Demo Video JSON] Status: ${response.statusCode}',
        );

        if (response.statusCode == 200 || response.statusCode == 201) {
          final Map<String, dynamic> responseData = json.decode(response.body);
          return responseData['data'] ??
              responseData['demoVideo'] ??
              responseData;
        } else {
          final Map<String, dynamic> responseData = json.decode(response.body);
          final errorMessage =
              responseData['message'] ??
              responseData['error'] ??
              'Failed to create demo video (${response.statusCode})';
          throw Exception(errorMessage);
        }
      }
    } catch (e) {
      debugPrint('CourseAPI [POST Demo Video] Exception: $e');
      rethrow;
    }
  }
}
