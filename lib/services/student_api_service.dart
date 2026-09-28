import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:homeopathy/services/auth_service.dart';
import 'package:homeopathy/models/pagination_meta.dart';
import 'package:homeopathy/utils/perf_logger.dart';
import '../core/constants/api_constants.dart';
import '../admin/screens/students/model/student_model.dart' hide PaginationMeta;

class UnauthorizedException implements Exception {
  final String message;
  const UnauthorizedException([
    this.message = 'Session expired. Please log in again.',
  ]);
  @override
  String toString() => message;
}

class StudentApiService {
  static String get _adminStudentsUrl => ApiConstants.adminStudents;

  Future<Map<String, String>> _getHeaders() async {
    final token = await AuthService().getAdminToken();

    if (token == null || token.trim().isEmpty) {
      debugPrint('StudentApiService: Warning! Admin Bearer Token is missing.');
    }

    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null && token.trim().isNotEmpty)
        'Authorization': 'Bearer $token',
    };
  }

  Future<void> _handleUnauthorized(http.Response response) async {
    try {
      await AuthService().logout();
    } catch (_) {}

    throw const UnauthorizedException('Session expired. Please log in again.');
  }

  static final Map<String, Future<PaginatedResponse<StudentModel>>> _inFlightFetch = {};
  static final Map<String, PaginatedResponse<StudentModel>> _cache = {};
  static final Map<String, DateTime> _cacheTime = {};

  /// Invalidates all cached student responses
  static void invalidateCache() {
    _cache.clear();
    _cacheTime.clear();
  }

  /// Fetches a paginated/filtered list of students from the backend API.
  Future<PaginatedResponse<StudentModel>> fetchStudents({
    int page = 1,
    int limit = 20,
    String? search,
    String? course,
    String? status,
    bool forceRefresh = false,
  }) async {
    final cacheKey = '$page|$limit|${search ?? ''}|${course ?? ''}|${status ?? ''}';

    if (!forceRefresh && _cache.containsKey(cacheKey)) {
      final cacheTimestamp = _cacheTime[cacheKey];
      if (cacheTimestamp != null &&
          DateTime.now().difference(cacheTimestamp).inSeconds < 60) {
        return _cache[cacheKey]!;
      }
    }

    if (_inFlightFetch.containsKey(cacheKey)) {
      debugPrint('[StudentApiService] Deduplicating in-flight fetchStudents request: $cacheKey');
      return _inFlightFetch[cacheKey]!;
    }

    final future = _fetchStudentsInternal(
      page: page,
      limit: limit,
      search: search,
      course: course,
      status: status,
    );

    _inFlightFetch[cacheKey] = future;
    try {
      final result = await future;
      _cache[cacheKey] = result;
      _cacheTime[cacheKey] = DateTime.now();
      return result;
    } finally {
      _inFlightFetch.remove(cacheKey);
    }
  }

  Future<PaginatedResponse<StudentModel>> _fetchStudentsInternal({
    int page = 1,
    int limit = 20,
    String? search,
    String? course,
    String? status,
  }) async {
    final Map<String, String> queryParams = {
      'page': page.toString(),
      'limit': limit.toString(),
    };

    if (search != null && search.trim().isNotEmpty) {
      queryParams['search'] = search.trim();
    }
    if (course != null && course.trim().isNotEmpty && course != 'All Courses') {
      queryParams['course'] = course.trim();
    }
    if (status != null && status.trim().isNotEmpty && status != 'All Status') {
      queryParams['status'] = status.trim();
    }

    final baseUri = Uri.parse(_adminStudentsUrl);
    final url = Uri(
      scheme: baseUri.scheme,
      host: baseUri.host,
      port: baseUri.hasPort ? baseUri.port : null,
      path: baseUri.path,
      queryParameters: queryParams.isNotEmpty ? queryParams : null,
    );

    final stopwatch = Stopwatch()..start();

    try {
      final headers = await _getHeaders();
      final response = await http.get(url, headers: headers).timeout(const Duration(seconds: 15));
      stopwatch.stop();
      PerfLogger.logApi('GET', url.toString(), stopwatch.elapsed, statusCode: response.statusCode);

      if (response.statusCode == 200) {
        final Map<String, dynamic> responseData = json.decode(response.body);

        List<dynamic> studentList = [];
        dynamic rawPagination;

        if (responseData['data'] != null) {
          if (responseData['data'] is Map<String, dynamic>) {
            final dataMap = responseData['data'] as Map<String, dynamic>;
            if (dataMap['students'] is List) {
              studentList = dataMap['students'] as List<dynamic>;
            } else if (dataMap['data'] is List) {
              studentList = dataMap['data'] as List<dynamic>;
            }
            rawPagination = dataMap['pagination'] ?? dataMap['meta'];
          } else if (responseData['data'] is List) {
            studentList = responseData['data'] as List<dynamic>;
          }
        } else if (responseData['students'] is List) {
          studentList = responseData['students'] as List<dynamic>;
        }

        rawPagination ??= responseData['pagination'] ?? responseData['meta'];

        final students = studentList
            .map(
              (jsonItem) =>
                  StudentModel.fromJson(jsonItem as Map<String, dynamic>),
            )
            .toList();

        final pagination = PaginationMeta.fromJson(
          rawPagination,
          defaultLimit: limit,
          fallbackTotal: students.length,
        );

        return PaginatedResponse<StudentModel>(
          data: students,
          pagination: pagination,
        );
      } else if (response.statusCode == 401) {
        await _handleUnauthorized(response);
        return PaginatedResponse<StudentModel>(
          data: [],
          pagination: PaginationMeta(page: page, limit: limit, total: 0, totalPages: 1),
        );
      } else {
        String errorMessage =
            'Failed to load students (Status: ${response.statusCode})';
        try {
          final Map<String, dynamic> errorData = json.decode(response.body);
          errorMessage =
              errorData['message'] ?? errorData['error'] ?? errorMessage;
        } catch (_) {}
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('Error in fetchStudents: $e');
      rethrow;
    }
  }

  /// Registers a new student account via POST /api/auth/register.
  Future<StudentModel> registerStudent({
    required String name,
    required String email,
    required String password,
    required String dateOfBirth,
    required String contactNumber,
    required String qualification,
    required String course,
  }) async {
    final url = Uri.parse(ApiConstants.register);

    final body = json.encode({
      'name': name.trim(),
      'email': email.trim(),
      'password': password,
      'dateOfBirth': dateOfBirth.trim(),
      'contactNumber': contactNumber.trim(),
      'qualification': qualification.trim(),
      'course': course.trim(),
    });

    debugPrint('API URL (POST Register Student): $url');

    try {
      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: body,
      );

      debugPrint('STATUS (POST Register Student): ${response.statusCode}');

      Map<String, dynamic> responseData = {};
      try {
        final decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic>) responseData = decoded;
      } catch (_) {}

      final bool isSuccess =
          response.statusCode == 201 || response.statusCode == 200;

      if (isSuccess) {
        invalidateCache();
        final dynamic studentJson =
            responseData['student'] ??
            responseData['data']?['student'] ??
            responseData['user'] ??
            responseData['data']?['user'] ??
            responseData['data'];

        if (studentJson is Map<String, dynamic>) {
          return StudentModel.fromJson(studentJson);
        }

        return StudentModel(
          id:
              responseData['studentId']?.toString() ??
              responseData['data']?['studentId']?.toString() ??
              DateTime.now().millisecondsSinceEpoch.toString(),
          name: name.trim(),
          email: email.trim(),
          phone: contactNumber.trim(),
          dateOfBirth: dateOfBirth.trim(),
          qualification: qualification.trim(),
        );
      } else {
        String errorMessage;
        if (responseData['errors'] is List &&
            (responseData['errors'] as List).isNotEmpty) {
          errorMessage = (responseData['errors'] as List)
              .map((e) => e.toString())
              .join('\n');
        } else if (responseData['message'] != null &&
            responseData['message'].toString().isNotEmpty) {
          errorMessage = responseData['message'].toString();
        } else {
          errorMessage =
              'Registration failed (Status ${response.statusCode}). Please try again.';
        }
        throw Exception(errorMessage);
      }
    } on Exception {
      rethrow;
    } catch (e) {
      debugPrint('StudentApiService.registerStudent error: $e');
      throw Exception(
        'Unable to reach the server. Please check your internet connection.',
      );
    }
  }

  /// Permanently deletes a student account by MongoDB ID.
  /// Method: DELETE https://homeopathybackend-1.onrender.com/api/admin/students/:id
  Future<bool> deleteStudent(String studentId) async {
    if (studentId.trim().isEmpty) {
      throw Exception('Invalid student ID provided for deletion.');
    }

    final url = Uri.parse(ApiConstants.adminStudentById(studentId.trim()));
    debugPrint('API URL (DELETE Student): $url');

    try {
      final headers = await _getHeaders();
      final response = await http.delete(url, headers: headers);

      debugPrint('STATUS (DELETE Student): ${response.statusCode}');

      if (response.statusCode == 200 || response.statusCode == 204) {
        invalidateCache();
        return true;
      } else if (response.statusCode == 401) {
        await _handleUnauthorized(response);
        return false;
      } else {
        String errorMessage =
            'Failed to delete student (Status: ${response.statusCode})';
        try {
          final Map<String, dynamic> errorData = json.decode(response.body);
          errorMessage =
              errorData['message'] ?? errorData['error'] ?? errorMessage;
        } catch (_) {}
        throw Exception(errorMessage);
      }
    } on Exception {
      rethrow;
    } catch (e) {
      debugPrint('StudentApiService.deleteStudent error: $e');
      throw Exception(
        'Unable to connect to server. Please check your network connection.',
      );
    }
  }

  /// Updates student details including status/approval via API.
  Future<StudentModel> updateStudent(StudentModel student) async {
    if (student.id.trim().isEmpty) return student;

    final url = Uri.parse(ApiConstants.adminStudentById(student.id.trim()));
    debugPrint('API URL (PUT Student): $url');

    try {
      final headers = await _getHeaders();
      final body = json.encode({
        'name': student.name,
        'email': student.email,
        'phone': student.phone,
        'course': student.course,
        'subscription': student.subscription,
        'status': student.status,
        if (student.qualification != null)
          'qualification': student.qualification,
        if (student.dateOfBirth != null) 'dateOfBirth': student.dateOfBirth,
      });

      final response = await http.put(url, headers: headers, body: body);
      debugPrint('STATUS (PUT Student): ${response.statusCode}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        invalidateCache();
        final Map<String, dynamic> responseData = json.decode(response.body);
        final dynamic studentJson =
            responseData['student'] ?? responseData['data'];
        if (studentJson is Map<String, dynamic>) {
          return StudentModel.fromJson(studentJson);
        }
      }
    } catch (e) {
      debugPrint('StudentApiService.updateStudent error: $e');
    }
    return student;
  }

  /// Approves a student account matching the working rejection endpoint pattern.
  Future<StudentModel> approveStudent(String studentId) async {
    final cleanId = studentId.trim();
    if (cleanId.isEmpty) {
      throw Exception('Invalid student ID provided for approval.');
    }

    final headers = await _getHeaders();
    final String? token = headers['Authorization']?.replaceAll('Bearer ', '');
    debugPrint("Admin Token Check: $token");

    // Primary route: Same endpoint used by working reject process (PUT /api/admin/students/:id)
    final primaryUrl = Uri.parse(ApiConstants.adminStudentById(cleanId));
    // Dedicated approval route fallback (PUT /api/v1/admin/students/:id/approve)
    final approvalUrl = Uri.parse(ApiConstants.adminStudentApprove(cleanId));

    debugPrint('API URL (PUT Approve Student): $primaryUrl');

    try {
      final body = json.encode({
        'status': 'active',
        'accountStatus': 'Approved',
        'isApproved': true,
        'is_approved': true,
      });

      // Try primary student update route (proven working for rejection)
      var response = await http.put(primaryUrl, headers: headers, body: body);
      debugPrint('STATUS (PUT Student Approved): ${response.statusCode}');

      // Fallback to dedicated approval endpoint if 404 or 405
      if (response.statusCode == 404 || response.statusCode == 405) {
        debugPrint('Retrying with Dedicated Approval Route: $approvalUrl');
        response = await http.put(approvalUrl, headers: headers, body: body);
        debugPrint(
          'STATUS (Dedicated Approve Student): ${response.statusCode}',
        );
      }

      if (response.statusCode == 200 || response.statusCode == 201) {
        invalidateCache();
        final Map<String, dynamic> responseData = json.decode(response.body);
        final dynamic studentJson =
            responseData['student'] ??
            responseData['data']?['student'] ??
            responseData['data'];
        if (studentJson is Map<String, dynamic>) {
          return StudentModel.fromJson(studentJson);
        }
      } else if (response.statusCode == 401) {
        await _handleUnauthorized(response);
      } else {
        String errorMessage =
            'Failed to approve student (Status: ${response.statusCode})';
        try {
          final Map<String, dynamic> errorData = json.decode(response.body);
          errorMessage =
              errorData['message'] ?? errorData['error'] ?? errorMessage;
        } catch (_) {}
        throw Exception(errorMessage);
      }
    } on Exception {
      rethrow;
    } catch (e) {
      debugPrint('StudentApiService.approveStudent error: $e');
      throw Exception('Unable to reach server to approve student account.');
    }

    return StudentModel(
      id: cleanId,
      name: '',
      email: '',
      phone: '',
      isApproved: true,
      accountStatus: 'Approved',
      status: 'Approved',
    );
  }

  /// Exports student records as file bytes from GET /api/admin/students/export
  Future<List<int>> exportStudentsBytes({
    String? search,
    String? course,
    String? status,
  }) async {
    final Map<String, String> queryParams = {};
    if (search != null && search.trim().isNotEmpty) {
      queryParams['search'] = search.trim();
    }
    if (course != null &&
        course.trim().isNotEmpty &&
        course != 'All' &&
        course != 'All Courses') {
      queryParams['course'] = course.trim();
    }
    if (status != null &&
        status.trim().isNotEmpty &&
        status != 'All' &&
        status != 'All Status') {
      queryParams['status'] = status.trim();
    }

    final baseUri = Uri.parse('$_adminStudentsUrl/export');
    final url = Uri(
      scheme: baseUri.scheme,
      host: baseUri.host,
      port: baseUri.hasPort ? baseUri.port : null,
      path: baseUri.path,
      queryParameters: queryParams.isNotEmpty ? queryParams : null,
    );

    debugPrint('API URL (GET Export Students): $url');

    try {
      final headers = await _getHeaders();
      final response = await http.get(url, headers: headers);
      debugPrint('STATUS (GET Export Students): ${response.statusCode}');

      if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
        return response.bodyBytes;
      }
    } catch (e) {
      debugPrint('StudentApiService.exportStudentsBytes error: $e');
    }
    return [];
  }
}
