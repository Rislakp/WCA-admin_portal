import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:homeopathy/admin/screens/courses/model/course_model.dart';
import 'package:homeopathy/services/auth_service.dart';
import 'package:http/http.dart' as http;
import '../core/constants/api_constants.dart';

class CourseApiService {
  static String get _baseUrl => ApiConstants.courses;

  Future<Map<String, String>> _getAuthHeaders() async {
    final token = await AuthService().getToken();
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  // GET all courses
  Future<List<CourseModel>> getCourses() async {
    final url = Uri.parse(_baseUrl);
    debugPrint('API URL (GET): $url');

    try {
      final headers = await _getAuthHeaders();
      final response = await http.get(url, headers: headers);
      debugPrint('STATUS (GET): ${response.statusCode}');
      debugPrint('RESPONSE (GET): ${response.body}');

      if (response.statusCode == 200) {
        final Map<String, dynamic> responseData = json.decode(response.body);
        final List<dynamic> data = responseData['data'] ?? responseData['courses'] ?? [];
        return data.map((json) => CourseModel.fromJson(json)).toList();
      } else {
        final Map<String, dynamic> responseData = json.decode(response.body);
        final errorMessage = responseData['message'] ?? responseData['error'] ?? 'Failed to load courses';
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('Error in getCourses: $e');
      rethrow;
    }
  }

  // GET single course by ID: GET /api/courses/:id
  Future<CourseModel> getCourseById(String id) async {
    final url = Uri.parse('$_baseUrl/$id');
    debugPrint('API URL (GET Single): $url');

    try {
      final response = await http.get(url);
      debugPrint('STATUS (GET Single): ${response.statusCode}');
      debugPrint('RESPONSE (GET Single): ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final Map<String, dynamic> responseData = json.decode(response.body);
        final Map<String, dynamic> data = responseData['data'] ?? responseData['course'] ?? responseData;
        return CourseModel.fromJson(data);
      } else {
        final Map<String, dynamic> responseData = json.decode(response.body);
        final errorMessage = responseData['message'] ?? responseData['error'] ?? 'Course not found';
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('Error in getCourseById: $e');
      rethrow;
    }
  }

  // POST create a new course
  Future<CourseModel> createCourse({
    required String courseTitle,
    required String instructor,
    required String category,
    required double price,
    String duration = '~10 Months',
    String status = 'Published',
    String description = '',
    String? courseBanner,
  }) async {
    final url = Uri.parse(_baseUrl);
    final headers = await _getAuthHeaders();
    final Map<String, dynamic> bodyData = {
      'courseTitle': courseTitle,
      'instructor': instructor,
      'price': price,
      'duration': duration,
      'category': category,
      'status': status,
      'description': description,
    };
    if (courseBanner != null && courseBanner.isNotEmpty) {
      bodyData['courseBanner'] = courseBanner;
      bodyData['banner'] = courseBanner;
    }
    final body = json.encode(bodyData);

    debugPrint('API URL (POST): $url');
    debugPrint('HEADERS (POST): $headers');
    debugPrint('BODY (POST): $body');

    try {
      final response = await http.post(
        url,
        headers: headers,
        body: body,
      );

      debugPrint('STATUS (POST): ${response.statusCode}');
      debugPrint('RESPONSE (POST): ${response.body}');

      final Map<String, dynamic> responseData = json.decode(response.body);
      if (response.statusCode == 200 || response.statusCode == 201) {
        final Map<String, dynamic> data = responseData['data'] ?? responseData['course'] ?? responseData;
        return CourseModel.fromJson(data);
      } else {
        // Detailed validation feedback from backend
        final errorMessage = responseData['message'] ?? responseData['error'] ?? 'Validation failed';
        final errors = responseData['errors'];
        if (errors != null) {
          throw Exception('$errorMessage: ${errors.toString()}');
        }
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('Error in createCourse: $e');
      rethrow;
    }
  }

  Future<CourseModel> createCourseFromModel(CourseModel course) async {
    return createCourse(
      courseTitle: course.title,
      instructor: course.instructor,
      category: course.category,
      price: course.price,
      duration: course.duration,
      status: course.status,
      description: course.description,
      courseBanner: course.courseBanner,
    );
  }

  // PUT update an existing course
  Future<CourseModel> updateCourse({
    required String id,
    required String courseTitle,
    required String instructor,
    required String category,
    required double price,
    String duration = '~10 Months',
    String status = 'Published',
    String description = '',
    String? courseBanner,
  }) async {
    final url = Uri.parse('$_baseUrl/$id');
    final headers = await _getAuthHeaders();
    final Map<String, dynamic> bodyData = {
      'courseTitle': courseTitle,
      'instructor': instructor,
      'price': price,
      'duration': duration,
      'category': category,
      'status': status,
      'description': description,
    };
    if (courseBanner != null && courseBanner.isNotEmpty) {
      bodyData['courseBanner'] = courseBanner;
      bodyData['banner'] = courseBanner;
    }
    final body = json.encode(bodyData);

    debugPrint('API URL (PUT): $url');
    debugPrint('HEADERS (PUT): $headers');
    debugPrint('BODY (PUT): $body');

    try {
      final response = await http.put(
        url,
        headers: headers,
        body: body,
      );

      debugPrint('STATUS (PUT): ${response.statusCode}');
      debugPrint('RESPONSE (PUT): ${response.body}');

      final Map<String, dynamic> responseData = json.decode(response.body);
      if (response.statusCode == 200 || response.statusCode == 201 || response.statusCode == 204) {
        final Map<String, dynamic> data = responseData['data'] ?? responseData['course'] ?? responseData;
        if (data.isEmpty) {
          return CourseModel(
            id: id,
            title: courseTitle,
            instructor: instructor,
            category: category,
            price: price,
            duration: duration,
            students: 0,
            status: status,
            description: description,
            image: 'menu_book',
            courseBanner: courseBanner,
          );
        }
        return CourseModel.fromJson(data);
      } else {
        final errorMessage = responseData['message'] ?? responseData['error'] ?? 'Failed to update course';
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('Error in updateCourse: $e');
      rethrow;
    }
  }

  Future<CourseModel> updateCourseFromModel(CourseModel course) async {
    return updateCourse(
      id: course.id,
      courseTitle: course.title,
      instructor: course.instructor,
      category: course.category,
      price: course.price,
      duration: course.duration,
      status: course.status,
      description: course.description,
      courseBanner: course.courseBanner,
    );
  }

  // Toggle course status between 'Published' and 'Draft'
  Future<CourseModel> togglePublishStatus(CourseModel course) async {
    final nextStatus = course.status.toLowerCase() == 'published' ? 'Draft' : 'Published';
    final updated = course.copyWith(status: nextStatus);
    return await updateCourseFromModel(updated);
  }

  // DELETE delete a course
  Future<bool> deleteCourse(String id) async {
    final url = Uri.parse('$_baseUrl/$id');
    debugPrint('API URL (DELETE): $url');

    try {
      final headers = await _getAuthHeaders();
      final response = await http.delete(url, headers: headers);
      debugPrint('STATUS (DELETE): ${response.statusCode}');
      debugPrint('RESPONSE (DELETE): ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 204) {
        return true;
      } else {
        final Map<String, dynamic> responseData = json.decode(response.body);
        final errorMessage = responseData['message'] ?? responseData['error'] ?? 'Failed to delete course';
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('Error in deleteCourse: $e');
      rethrow;
    }
  }

  // GET: Fetch modules for a course GET /api/courses/:courseId/modules
  Future<List<CourseModuleItem>> getModules(String courseId) async {
    final url = Uri.parse('$_baseUrl/$courseId/modules');
    debugPrint('API URL (GET Modules): $url');

    try {
      final headers = await _getAuthHeaders();
      final response = await http.get(url, headers: headers);
      debugPrint('STATUS (GET Modules): ${response.statusCode}');
      debugPrint('RESPONSE (GET Modules): ${response.body}');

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
          } else if (map['course'] is Map && map['course']['modules'] is List) {
            rawList = map['course']['modules'];
          }
        }

        return rawList
            .whereType<Map>()
            .map((item) => CourseModuleItem.fromJson(Map<String, dynamic>.from(item)))
            .toList();
      } else {
        final Map<String, dynamic> responseData = json.decode(response.body);
        final errorMessage = responseData['message'] ??
            responseData['error'] ??
            'Failed to load modules';
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('Error in getModules: $e');
      rethrow;
    }
  }

  // GET: Fetch all lessons in a module GET /api/courses/:courseId/modules/:moduleId/lessons
  Future<List<Map<String, dynamic>>> getLessons({
    required String courseId,
    required String moduleId,
  }) async {
    final url = Uri.parse(ApiConstants.lessons(courseId.trim(), moduleId.trim()));
    final headers = await _getAuthHeaders();

    debugPrint('API URL (GET Lessons): $url');

    try {
      final response = await http.get(url, headers: headers);
      debugPrint('STATUS (GET Lessons): ${response.statusCode}');
      debugPrint('RESPONSE (GET Lessons): ${response.body}');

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
        final Map<String, dynamic> responseData = json.decode(response.body);
        final errorMessage = responseData['message'] ??
            responseData['error'] ??
            'Failed to fetch lessons (${response.statusCode})';
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('Error in getLessons: $e');
      rethrow;
    }
  }

  // POST: Add lesson to module POST /api/courses/:courseId/modules/:moduleId/lessons
  Future<Map<String, dynamic>> addLesson({
    required String courseId,
    required String moduleId,
    required String lessonTitle,
    required String lessonType,
    String durationOrPages = '15 pages',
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
    final url = Uri.parse(ApiConstants.lessons(courseId.trim(), moduleId.trim()));
    final headers = await _getAuthHeaders();

    final List<Map<String, String>> formattedVideoParts = videoParts.map<Map<String, String>>((item) {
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

    final List<Map<String, String>> formattedAttachments = (attachments ?? []).map<Map<String, String>>((item) {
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

    final List<Map<String, String>> formattedPdfNotes = (pdfNotes ?? []).map<Map<String, String>>((item) {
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

    final List<Map<String, String>> formattedAssignmentFiles = (assignmentFiles ?? []).map<Map<String, String>>((item) {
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

    final Map<String, dynamic> bodyData = {
      'lessonTitle': lessonTitle.trim(),
      'lessonType': normalizeLessonType(lessonType),
      'durationOrPages': durationOrPages.trim(),
      'status': status,
      'mediaUrlOrPath': mediaUrlOrPath ?? fileOrLink ?? '',
      'videoParts': formattedVideoParts,
      if (fileOrLink != null && fileOrLink.isNotEmpty) 'fileOrLink': fileOrLink,
      if (meetingUrl != null) 'meetingUrl': meetingUrl,
      if (hasVideo != null) 'hasVideo': hasVideo,
      if (hasPdfNotes != null) 'hasPdfNotes': hasPdfNotes,
      if (hasAssignment != null) 'hasAssignment': hasAssignment,
      if (pdfNotes != null) 'pdfNotes': formattedPdfNotes,
      if (assignmentFiles != null) 'assignmentFiles': formattedAssignmentFiles,
      if (attachments != null) 'attachments': formattedAttachments,
      if (description != null) 'description': description.trim(),
    };

    debugPrint('API URL (POST Lesson): $url');
    debugPrint('HEADERS (POST Lesson): $headers');
    debugPrint('BODY (POST Lesson): ${json.encode(bodyData)}');

    try {
      final hasLocalFiles =
          _hasLocalFile(videoParts) ||
          _hasLocalFile(pdfNotes) ||
          _hasLocalFile(assignmentFiles) ||
          _hasLocalFile(attachments);

      final http.Response response;
      if (hasLocalFiles) {
        final request = http.MultipartRequest('POST', url);
        request.headers.addAll(Map<String, String>.from(headers)..remove('Content-Type'));
        request.fields.addAll({
          for (final entry in bodyData.entries)
            entry.key: entry.value is String
                ? entry.value.toString()
                : json.encode(entry.value),
        });

        await _addLocalFiles(request, 'video', videoParts);
        await _addLocalFiles(request, 'pdfNotes', pdfNotes);
        await _addLocalFiles(request, 'attachments', attachments);

        final streamedResponse = await request.send();
        response = await http.Response.fromStream(streamedResponse);
      } else {
        response = await http.post(url, headers: headers, body: json.encode(bodyData));
      }

      debugPrint('STATUS (POST Lesson): ${response.statusCode}');
      debugPrint('RESPONSE (POST Lesson): ${response.body}');

      final Map<String, dynamic> responseData = json.decode(response.body);

      if (response.statusCode == 200 || response.statusCode == 201) {
        return responseData['data'] ?? responseData['lesson'] ?? responseData;
      } else {
        final errorMessage = responseData['message'] ?? responseData['error'] ?? 'Failed to add lesson (${response.statusCode})';
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('Error in addLesson: $e');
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

    if (lower.contains('live') || lower.contains('stream') || lower.contains('zoom')) return 'Live Class';
    if (lower.contains('note') || lower.contains('pdf') || lower.contains('doc') || lower.contains('sheet')) return 'PDF Notes';
    if (lower.contains('assign') || lower.contains('task') || lower.contains('homework') || lower.contains('quiz')) return 'Assignment';
    if (lower.contains('record') || lower.contains('video') || lower.contains('mp4')) return 'Recorded Video';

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
    String? instructor,
    String? description,
    String? scheduleDate,
    String? scheduleTime,
    String? visibility,
    String? meetingUrl,
    bool? hasVideo,
    bool? hasPdfNotes,
    bool? hasAssignment,
    List<dynamic>? pdfNotes,
    List<dynamic>? assignmentFiles,
    List<dynamic>? attachments,
  }) async {
    final url = Uri.parse(ApiConstants.lessonById(courseId.trim(), moduleId.trim(), lessonId.trim()));
    final headers = await _getAuthHeaders();
    final Map<String, dynamic> bodyData = {};

    if (lessonTitle != null) bodyData['lessonTitle'] = lessonTitle.trim();
    if (lessonType != null) {
      bodyData['lessonType'] = normalizeLessonType(lessonType);
    }
    if (durationOrPages != null) bodyData['durationOrPages'] = durationOrPages.trim();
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
      bodyData['assignmentFiles'] = assignmentFiles.map<Map<String, String>>((item) {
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
    if (instructor != null) bodyData['instructor'] = instructor;
    if (scheduleDate != null) bodyData['scheduleDate'] = scheduleDate;
    if (scheduleTime != null) bodyData['scheduleTime'] = scheduleTime;
    if (visibility != null) bodyData['visibility'] = visibility;
    if (meetingUrl != null) bodyData['meetingUrl'] = meetingUrl;
    if (hasVideo != null) bodyData['hasVideo'] = hasVideo;
    if (hasPdfNotes != null) bodyData['hasPdfNotes'] = hasPdfNotes;
    if (hasAssignment != null) bodyData['hasAssignment'] = hasAssignment;

    final body = json.encode(bodyData);

    debugPrint('================= PUT LESSON PAYLOAD DEBUG =================');
    debugPrint('API URL (PUT Lesson): $url');
    debugPrint('Raw lessonType passed: $lessonType');
    debugPrint('Normalized lessonType in payload: ${bodyData['lessonType']}');
    debugPrint('Full JSON Payload Body: $body');
    debugPrint('===========================================================');

    try {
      final response = await http.put(url, headers: headers, body: body);
      debugPrint('STATUS (PUT Lesson): ${response.statusCode}');
      debugPrint('RESPONSE (PUT Lesson): ${response.body}');

      final Map<String, dynamic> responseData = json.decode(response.body);

      if (response.statusCode == 200 || response.statusCode == 201 || response.statusCode == 204) {
        if (responseData['data'] is Map<String, dynamic>) {
          return responseData['data'];
        } else if (responseData['lesson'] is Map<String, dynamic>) {
          return responseData['lesson'];
        }
        return responseData;
      } else {
        final errorMessage = responseData['message'] ?? responseData['error'] ?? 'Failed to update lesson (${response.statusCode})';
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('Error in updateLesson: $e');
      rethrow;
    }
  }

  // DELETE: Delete lesson DELETE /api/courses/:courseId/modules/:moduleId/lessons/:lessonId
  Future<bool> deleteLesson({
    required String courseId,
    required String moduleId,
    required String lessonId,
  }) async {
    final url = Uri.parse(ApiConstants.lessonById(courseId.trim(), moduleId.trim(), lessonId.trim()));
    final headers = await _getAuthHeaders();

    debugPrint('API URL (DELETE Lesson): $url');

    try {
      final response = await http.delete(url, headers: headers);
      debugPrint('STATUS (DELETE Lesson): ${response.statusCode}');
      debugPrint('RESPONSE (DELETE Lesson): ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 204) {
        return true;
      } else {
        final Map<String, dynamic> responseData = json.decode(response.body);
        final errorMessage = responseData['message'] ?? responseData['error'] ?? 'Failed to delete lesson (${response.statusCode})';
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('Error in deleteLesson: $e');
      rethrow;
    }
  }

  // PUT: Update module name PUT /api/courses/:courseId/modules/:moduleId
  Future<Map<String, dynamic>> updateModule({
    required String courseId,
    required String moduleId,
    required String moduleName,
  }) async {
    final url = Uri.parse(ApiConstants.moduleById(courseId, moduleId));
    final headers = await _getAuthHeaders();
    final body = json.encode({
      'moduleName': moduleName,
    });

    debugPrint('API URL (PUT Module): $url');
    try {
      final response = await http.put(url, headers: headers, body: body);
      debugPrint('STATUS (PUT Module): ${response.statusCode}');

      final Map<String, dynamic> responseData = json.decode(response.body);
      if (response.statusCode == 200 || response.statusCode == 201) {
        return responseData;
      } else {
        final errorMessage = responseData['message'] ?? responseData['error'] ?? 'Failed to update module (${response.statusCode})';
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('Error in updateModule: $e');
      rethrow;
    }
  }

  // DELETE: Delete module DELETE /api/courses/:courseId/modules/:moduleId
  Future<bool> deleteModule({
    required String courseId,
    required String moduleId,
  }) async {
    final url = Uri.parse(ApiConstants.moduleById(courseId, moduleId));
    final headers = await _getAuthHeaders();

    debugPrint('API URL (DELETE Module): $url');
    try {
      final response = await http.delete(url, headers: headers);
      debugPrint('STATUS (DELETE Module): ${response.statusCode}');

      if (response.statusCode == 200 || response.statusCode == 204) {
        return true;
      } else {
        final Map<String, dynamic> responseData = json.decode(response.body);
        final errorMessage = responseData['message'] ?? responseData['error'] ?? 'Failed to delete module (${response.statusCode})';
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('Error in deleteModule: $e');
      rethrow;
    }
  }

  // POST: Create a new module POST /api/courses/:courseId/modules
  Future<CourseModuleItem> addModule({
    required String courseId,
    required String moduleName,
  }) async {
    final url = Uri.parse(ApiConstants.modules(courseId));
    final headers = await _getAuthHeaders();
    final body = json.encode({
      'moduleName': moduleName,
      'title': moduleName,
    });

    debugPrint('API URL (POST Module): $url');
    try {
      final response = await http.post(url, headers: headers, body: body);
      debugPrint('STATUS (POST Module): ${response.statusCode}');

      final Map<String, dynamic> responseData = json.decode(response.body);
      if (response.statusCode == 200 || response.statusCode == 201) {
        final rawModule = responseData['module'] ?? responseData['data'] ?? responseData;
        if (rawModule is Map<String, dynamic>) {
          return CourseModuleItem.fromJson(rawModule);
        }
        return CourseModuleItem(
          id: responseData['moduleId']?.toString() ?? responseData['_id']?.toString() ?? DateTime.now().millisecondsSinceEpoch.toString(),
          title: moduleName,
          lessons: [],
        );
      } else {
        final errorMessage = responseData['message'] ?? responseData['error'] ?? 'Failed to create module (${response.statusCode})';
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('Error in addModule: $e');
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
        // Copy headers except Content-Type as MultipartRequest sets boundary
        headers.forEach((key, value) {
          if (key.toLowerCase() != 'content-type') {
            request.headers[key] = value;
          }
        });

        // 1. Text Field Mapping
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

        // 2. File Attachment (Attach under 'video' and 'file' field keys to match backend Multer schema)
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

        debugPrint('API URL (POST Demo Video Multipart): $url');
        debugPrint('FIELDS: ${request.fields}');
        debugPrint('FILES: ${request.files.map((f) => "${f.field}: ${f.filename}").toList()}');

        final streamedResponse = await request.send();
        final response = await http.Response.fromStream(streamedResponse);

        debugPrint('STATUS (POST Demo Video Multipart): ${response.statusCode}');
        debugPrint('RESPONSE (POST Demo Video Multipart): ${response.body}');

        if (response.statusCode == 200 || response.statusCode == 201) {
          final Map<String, dynamic> responseData = json.decode(response.body);
          return responseData['data'] ?? responseData['demoVideo'] ?? responseData;
        } else {
          final Map<String, dynamic> responseData = json.decode(response.body);
          final errorMessage = responseData['message'] ??
              responseData['error'] ??
              'Failed to create demo video (${response.statusCode})';
          throw Exception(errorMessage);
        }
      } else {
        final Map<String, dynamic> bodyData = {
          'title': title.trim(),
          'description': description?.trim() ?? '',
          'videoUrl': videoUrl?.trim() ?? '',
          if (duration != null && duration.trim().isNotEmpty) 'duration': duration.trim(),
          if (courseId != null && courseId.trim().isNotEmpty) 'courseId': courseId.trim(),
        };

        debugPrint('API URL (POST Demo Video JSON): $url');
        debugPrint('HEADERS: $headers');
        debugPrint('BODY: ${json.encode(bodyData)}');

        final response = await http.post(
          url,
          headers: headers,
          body: json.encode(bodyData),
        );

        debugPrint('STATUS (POST Demo Video JSON): ${response.statusCode}');
        debugPrint('RESPONSE (POST Demo Video JSON): ${response.body}');

        if (response.statusCode == 200 || response.statusCode == 201) {
          final Map<String, dynamic> responseData = json.decode(response.body);
          return responseData['data'] ?? responseData['demoVideo'] ?? responseData;
        } else {
          final Map<String, dynamic> responseData = json.decode(response.body);
          final errorMessage = responseData['message'] ??
              responseData['error'] ??
              'Failed to create demo video (${response.statusCode})';
          throw Exception(errorMessage);
        }
      }
    } catch (e) {
      debugPrint('Error in createDemoVideo: $e');
      rethrow;
    }
  }


  /// PUT Update Demo Video PUT /api/v1/demo-videos/:id
  /// Supports partial updates. Only provided fields are sent.
  Future<Map<String, dynamic>> updateDemoVideo({
    required String demoVideoId,
    String? title,
    String? description,
    String? videoUrl,
    String? duration,
    String? courseId,
  }) async {
    final url = Uri.parse(ApiConstants.demoVideoById(demoVideoId));
    final headers = await _getAuthHeaders();
    final Map<String, dynamic> bodyData = {};
    if (title != null && title.trim().isNotEmpty) {
      bodyData['title'] = title.trim();
    }
    if (description != null && description.trim().isNotEmpty) {
      bodyData['description'] = description.trim();
    }
    if (videoUrl != null && videoUrl.trim().isNotEmpty) {
      bodyData['videoUrl'] = videoUrl.trim();
    }
    if (duration != null && duration.trim().isNotEmpty) {
      bodyData['duration'] = duration.trim();
    }
    if (courseId != null && courseId.trim().isNotEmpty) {
      bodyData['courseId'] = courseId.trim();
    }

    debugPrint('API URL (PUT Demo Video): $url');
    debugPrint('HEADERS (PUT Demo Video): $headers');
    debugPrint('BODY (PUT Demo Video): ${json.encode(bodyData)}');

    try {
      final response = await http.put(
        url,
        headers: headers,
        body: json.encode(bodyData),
      );

      debugPrint('STATUS (PUT Demo Video): ${response.statusCode}');
      debugPrint('RESPONSE (PUT Demo Video): ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 201 || response.statusCode == 204) {
        if (response.body.trim().isEmpty) {
          return {'id': demoVideoId, ...bodyData};
        }
        final Map<String, dynamic> responseData = json.decode(response.body);
        return responseData['data'] ?? responseData['demoVideo'] ?? responseData;
      } else {
        final Map<String, dynamic> responseData = json.decode(response.body);
        final errorMessage = responseData['message'] ??
            responseData['error'] ??
            'Failed to update demo video (${response.statusCode})';
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('Error in updateDemoVideo: $e');
      rethrow;
    }
  }

  /// DELETE Demo Video DELETE /api/v1/demo-videos/:id
  Future<bool> deleteDemoVideo({
    required String demoVideoId,
  }) async {
    final url = Uri.parse(ApiConstants.demoVideoById(demoVideoId));
    final headers = await _getAuthHeaders();

    debugPrint('API URL (DELETE Demo Video): $url');

    try {
      final response = await http.delete(url, headers: headers);
      debugPrint('STATUS (DELETE Demo Video): ${response.statusCode}');
      debugPrint('RESPONSE (DELETE Demo Video): ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 204) {
        return true;
      } else {
        final Map<String, dynamic> responseData = json.decode(response.body);
        final errorMessage = responseData['message'] ??
            responseData['error'] ??
            'Failed to delete demo video (${response.statusCode})';
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('Error in deleteDemoVideo: $e');
      rethrow;
    }
  }

  /// GET All Demo Videos GET /api/v1/demo-videos
  Future<List<Map<String, dynamic>>> getDemoVideos() async {
    final url = Uri.parse(ApiConstants.demoVideos);
    final headers = await _getAuthHeaders();

    debugPrint('API URL (GET Demo Videos): $url');

    try {
      final response = await http.get(url, headers: headers);
      debugPrint('STATUS (GET Demo Videos): ${response.statusCode}');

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
}

class CourseModuleItem {
  final String id;
  final String title;
  final String duration;
  final String description;
  final List<dynamic> lessons;

  CourseModuleItem({
    required this.id,
    required this.title,
    this.duration = '',
    this.description = '',
    this.lessons = const [],
  });

  factory CourseModuleItem.fromJson(Map<String, dynamic> json) {
    final rawId = json['_id'] ?? json['id'] ?? json['moduleId'] ?? '';
    final rawTitle = json['moduleName'] ?? json['moduleTitle'] ?? json['title'] ?? json['name'] ?? '';
    final rawDuration = json['duration'] ?? '';
    final rawDescription = json['description'] ?? '';
    final rawLessons = json['lessons'] ?? json['lessonList'];

    List<dynamic> parsedLessons = [];
    if (rawLessons is List) {
      parsedLessons = rawLessons;
    }

    return CourseModuleItem(
      id: rawId.toString(),
      title: rawTitle.toString(),
      duration: rawDuration.toString(),
      description: rawDescription.toString(),
      lessons: parsedLessons,
    );
  }
}