import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../../core/constants/api_constants.dart';
import '../../../models/course_model.dart';
import '../../../services/auth_service.dart';

class CourseApiService {
  static const Duration _timeout = Duration(seconds: 15);

  Future<Map<String, String>> _getAuthHeaders() async {
    final token = await AuthService().getToken();
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  /// Initial fallback courses to ensure smooth UI operation
  static final List<CourseModel> initialCourses = [
    const CourseModel(
      id: 'WCA-AIAPGET',
      title: 'AIAPGET (Homoeopathy)',
      instructor: 'Dr. Renu Sharma',
      category: 'PG Entrance',
      price: 24999.0,
      duration: '~10 Months',
      students: 480,
      status: 'Published',
      description:
          'Saturday Live Expert Lectures + Sunday Mock Tests. 3-stage module breakdown covering Homoeopathic subjects, allied medical subjects, and rapid revision.',
      image: 'workspace_premium',
    ),
    const CourseModel(
      id: 'WCA-UPSC-PSC',
      title: 'UPSC / State PSC (Medical Officer)',
      instructor: 'Dr. Arjun Mehta',
      category: 'Government Jobs',
      price: 19999.0,
      duration: 'Exam Intimation to 5 Days Pre-Exam + Interview Assistance',
      students: 310,
      status: 'Published',
      description:
          'Complete syllabus coverage for UPSC MO and State PSC exams. Weightage-based module breakdown and personalized mock interview guidance.',
      image: 'gavel',
    ),
    const CourseModel(
      id: 'WCA-NTET',
      title: 'NTET (National Teachers Eligibility Test)',
      instructor: 'Dr. Meera Nair',
      category: 'Teacher Eligibility',
      price: 14999.0,
      duration: '6 Months',
      students: 195,
      status: 'Published',
      description:
          'Comprehensive teaching package covering teaching methods, classroom management, educational psychology, technologies, and adult pedagogy (Andragogy).',
      image: 'psychology',
    ),
  ];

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
            rawList = decoded['data'] is List ? decoded['data'] : [decoded['data']];
          }
        }

        final parsedList = rawList
            .whereType<Map<String, dynamic>>()
            .map((item) => CourseModel.fromJson(item))
            .toList();

        if (parsedList.isNotEmpty) {
          return parsedList;
        }
      }
      return initialCourses;
    } catch (e) {
      debugPrint('CourseAPI [GET] Exception: $e. Returning initial courses.');
      return initialCourses;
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
        String errorMessage = 'Failed to create course (${response.statusCode})';
        if (decoded is Map<String, dynamic>) {
          errorMessage = decoded['message'] ?? decoded['error'] ?? decoded['msg'] ?? errorMessage;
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
          .put(
            Uri.parse(url),
            headers: headers,
            body: json.encode(body),
          )
          .timeout(_timeout);

      debugPrint('CourseAPI [PUT] Status: ${response.statusCode}');
      debugPrint('CourseAPI [PUT] Response: ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 201 || response.statusCode == 204) {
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
        String errorMessage = 'Failed to update course (${response.statusCode})';
        if (decoded is Map<String, dynamic>) {
          errorMessage = decoded['message'] ?? decoded['error'] ?? decoded['msg'] ?? errorMessage;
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
        final errorMessage = responseData['message'] ?? responseData['error'] ?? 'Failed to delete course (${response.statusCode})';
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
        } else if (decoded is Map<String, dynamic>) {
          if (decoded['data'] is List) {
            rawList = decoded['data'];
          } else if (decoded['modules'] is List) {
            rawList = decoded['modules'];
          } else if (decoded['data'] is Map<String, dynamic> &&
              decoded['data']['modules'] is List) {
            rawList = decoded['data']['modules'];
          }
        }
        return rawList.whereType<Map<String, dynamic>>().toList();
      }
      return [];
    } catch (e) {
      debugPrint('CourseAPI [GET Modules] Exception: $e');
      rethrow;
    }
  }

  // POST: Add lesson to module POST /api/courses/:courseId/modules/:moduleId/lessons
  Future<Map<String, dynamic>> addLesson({
    required String courseId,
    required String moduleId,
    required String lessonTitle,
    required String lessonType,
    required String fileOrLink,
  }) async {
    try {
      final headers = await _getAuthHeaders();
      final url = '${ApiConstants.courses}/$courseId/modules/$moduleId/lessons';
      final body = {
        'lessonTitle': lessonTitle,
        'lessonType': lessonType, // "Live Class" | "Recorded Video" | "PDF Notes" | "Assignment"
        'fileOrLink': fileOrLink,
      };

      debugPrint('CourseAPI [POST Lesson]: $url');
      debugPrint('CourseAPI [POST Lesson] Body: ${json.encode(body)}');

      final response = await http
          .post(
            Uri.parse(url),
            headers: headers,
            body: json.encode(body),
          )
          .timeout(_timeout);

      debugPrint('CourseAPI [POST Lesson] Status: ${response.statusCode}');
      debugPrint('CourseAPI [POST Lesson] Response: ${response.body}');

      final Map<String, dynamic> responseData = json.decode(response.body);
      if (response.statusCode == 200 || response.statusCode == 201) {
        return responseData['data'] ?? responseData['lesson'] ?? responseData;
      } else {
        final errorMessage = responseData['message'] ?? responseData['error'] ?? 'Failed to add lesson (${response.statusCode})';
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('CourseAPI [POST Lesson] Exception: $e');
      rethrow;
    }
  }
}
