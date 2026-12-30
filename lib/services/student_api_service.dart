import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:homeopathy/services/auth_service.dart';
import 'package:homeopathy/models/pagination_meta.dart';
import 'package:homeopathy/utils/perf_logger.dart';
import '../core/constants/api_constants.dart';
import '../admin/screens/queries/model/pending_query_models.dart';
import '../admin/screens/students/model/student_model.dart' hide PaginationMeta;

class UnauthorizedException implements Exception {
  final String message;
  const UnauthorizedException([
    this.message = 'Session expired. Please log in again.',
  ]);
  @override
  String toString() => message;
}

class ForbiddenException implements Exception {
  final String message;
  const ForbiddenException([
    this.message = 'Access denied. Admin privileges required.',
  ]);
  @override
  String toString() => message;
}

class StudentApiService {
  StudentApiService({http.Client? client}) : _injectedClient = client;

  final http.Client? _injectedClient;

  static String get _adminStudentsUrl => ApiConstants.adminStudents;

  Future<http.Response> _clientGet(
    Uri url,
    Map<String, String> headers,
  ) {
    return _injectedClient != null
        ? _injectedClient.get(url, headers: headers)
        : http.get(url, headers: headers);
  }

  Future<http.Response> _clientPost(
    Uri url,
    Map<String, String> headers,
    String body,
  ) {
    return _injectedClient != null
        ? _injectedClient.post(url, headers: headers, body: body)
        : http.post(url, headers: headers, body: body);
  }

  Future<http.Response> _clientPut(
    Uri url,
    Map<String, String> headers,
    String body,
  ) {
    return _injectedClient != null
        ? _injectedClient.put(url, headers: headers, body: body)
        : http.put(url, headers: headers, body: body);
  }

  Future<http.Response> _clientPatch(
    Uri url,
    Map<String, String> headers,
    String body,
  ) {
    return _injectedClient != null
        ? _injectedClient.patch(url, headers: headers, body: body)
        : http.patch(url, headers: headers, body: body);
  }

  static bool _isSyncableSubscriptionPlan(
    String plan, {
    DateTime? startDate,
    DateTime? expiryDate,
  }) {
    final norm = plan.trim().toLowerCase();
    if (norm == 'quarterly' ||
        norm == 'half yearly' ||
        norm == 'half_yearly' ||
        norm == 'yearly' ||
        norm == 'annual') {
      return true;
    }
    if ((norm == 'none' || norm == 'no subscription') &&
        (startDate != null || expiryDate != null)) {
      return true;
    }
    return false;
  }

  Future<Map<String, String>> _getHeaders() async {
    String? token;
    try {
      token = await AuthService().getAdminToken();
    } catch (_) {
      token = null;
    }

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
    if (_injectedClient == null) {
      try {
        await AuthService().logout();
      } catch (_) {}
    }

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
    String? courseId,
    String? status,
    bool forceRefresh = false,
  }) async {
    final effectiveCourseKey = courseId ?? course ?? '';
    final cacheKey = '$page|$limit|${search ?? ''}|$effectiveCourseKey|${status ?? ''}';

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
      courseId: courseId,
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
    String? courseId,
    String? status,
  }) async {
    final Map<String, String> queryParams = {
      'page': page.toString(),
      'limit': limit.toString(),
    };

    if (search != null && search.trim().isNotEmpty) {
      queryParams['search'] = search.trim();
    }
    final effectiveCourse = (courseId != null &&
            courseId.trim().isNotEmpty &&
            courseId != 'All Courses' &&
            courseId != 'All')
        ? courseId.trim()
        : (course != null &&
                course.trim().isNotEmpty &&
                course != 'All Courses' &&
                course != 'All'
            ? course.trim()
            : null);
    if (effectiveCourse != null) {
      queryParams['courseId'] = effectiveCourse;
      queryParams['course_id'] = effectiveCourse;
      queryParams['course'] = effectiveCourse;
    }
    if (status != null &&
        status.trim().isNotEmpty &&
        status != 'All Status' &&
        status != 'All') {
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
      final response = await _clientGet(url, headers)
          .timeout(const Duration(seconds: 15));
      stopwatch.stop();
      PerfLogger.logApi('GET', url.toString(), stopwatch.elapsed, statusCode: response.statusCode);

      if (response.statusCode == 200) {
        debugPrint('STUDENT LIST REFRESH RESPONSE: 200');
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

  /// Fetches full student details (including stats and attendedExams) by ID
  /// via GET /api/admin/students/:id
  Future<StudentModel?> getStudentById(String studentId) async {
    final cleanId = studentId.trim();
    if (cleanId.isEmpty) return null;

    final url = Uri.parse(ApiConstants.adminStudentById(cleanId));
    try {
      final headers = await _getHeaders();
      final response = await _clientGet(url, headers)
          .timeout(const Duration(seconds: 15));
      if (response.statusCode == 200) {
        final Map<String, dynamic> responseData = json.decode(response.body);
        final dynamic studentJson =
            responseData['data'] ?? responseData['student'];
        if (studentJson is Map<String, dynamic>) {
          return StudentModel.fromJson(studentJson);
        }
      } else if (response.statusCode == 401) {
        await _handleUnauthorized(response);
        throw const UnauthorizedException();
      } else if (response.statusCode == 403) {
        throw Exception('Access denied. Admin privileges required.');
      } else if (response.statusCode == 404) {
        debugPrint('[StudentApiService] Student $cleanId not found.');
        return null;
      } else {
        var message = 'Failed to fetch student details (${response.statusCode}).';
        try {
          final decoded = json.decode(response.body);
          if (decoded is Map) {
            message = (decoded['message'] ?? decoded['error'] ?? message).toString();
          }
        } catch (_) {}
        throw Exception(message);
      }
    } catch (e) {
      debugPrint('[StudentApiService] getStudentById error: $e');
      if (e is UnauthorizedException) rethrow;
    }
    return null;
  }

  /// Creates a student account via admin endpoint POST /api/admin/students.
  /// Maps to documented fields:
  /// name, email, phoneNumber, password, collegeName, qualification, courseId, course, subscription, status.
  Future<StudentModel> createStudent({
    required String name,
    required String email,
    required String password,
    String? phoneNumber,
    String? contactNumber,
    String? collegeName,
    String? qualification,
    String? courseId,
    String? course,
    String? subscription,
    String? status,
    String? dateOfBirth,
    List<String>? courseIds,
    DateTime? subscriptionStartDate,
    DateTime? subscriptionExpiresAt,
  }) async {
    final cleanName = name.trim();
    final cleanEmail = email.trim().toLowerCase();
    final effectivePhone = (phoneNumber ?? contactNumber ?? '').trim();
    final effectiveCollege = collegeName?.trim() ?? '';
    final effectiveQualification = qualification?.trim() ?? '';
    final effectiveSubscription =
        (subscription != null && subscription.trim().isNotEmpty)
            ? subscription.trim()
            : 'Monthly';
    final effectiveStatus =
        (status != null && status.trim().isNotEmpty) ? status.trim() : 'Active';

    if (cleanName.isEmpty) {
      throw Exception('Name is a required field.');
    }
    if (cleanEmail.isEmpty) {
      throw Exception('Email is a required field.');
    }
    if (password.trim().isEmpty) {
      throw Exception('Password is a required field.');
    }

    final selectedCourseIds = (courseIds ?? [
      if (courseId != null && courseId.trim().isNotEmpty) courseId.trim(),
      if (course != null && course.trim().isNotEmpty) course.trim(),
    ])
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();

    final primaryCourseId = courseId?.trim() ??
        (selectedCourseIds.isNotEmpty ? selectedCourseIds.first : '');
    final primaryCourseTitle = course?.trim() ?? '';

    final adminUrl = Uri.parse(_adminStudentsUrl);
    final headers = await _getHeaders();

    final body = json.encode({
      'name': cleanName,
      'email': cleanEmail,
      'password': password,
      'phoneNumber': effectivePhone,
      'phone': effectivePhone,
      if (effectivePhone.isNotEmpty) 'contactNumber': effectivePhone,
      'collegeName': effectiveCollege,
      'college': effectiveCollege,
      'qualification': effectiveQualification,
      'courseId': primaryCourseId,
      'course': primaryCourseTitle,
      'subscription': effectiveSubscription,
      'subscriptionPlan': effectiveSubscription,
      if (subscriptionStartDate != null)
        'subscriptionStartDate': subscriptionStartDate.toUtc().toIso8601String(),
      if (subscriptionExpiresAt != null)
        'subscriptionExpiresAt': subscriptionExpiresAt.toUtc().toIso8601String(),
      'status': effectiveStatus,
      if (selectedCourseIds.isNotEmpty) 'courseIds': selectedCourseIds,
      if (selectedCourseIds.isNotEmpty)
        'registeredCourseIds': selectedCourseIds,
      if (selectedCourseIds.isNotEmpty) 'courses': selectedCourseIds,
      if (selectedCourseIds.isNotEmpty)
        'registeredCourseId': selectedCourseIds.first,
      if (dateOfBirth != null && dateOfBirth.trim().isNotEmpty)
        'dateOfBirth': dateOfBirth.trim(),
    });

    try {
      final response = await _clientPost(adminUrl, headers, body)
          .timeout(const Duration(seconds: 20));

      if (response.statusCode == 200 || response.statusCode == 201) {
        invalidateCache();
        final Map<String, dynamic> responseData = json.decode(response.body);
        final dynamic rawStudent =
            responseData['data'] ?? responseData['student'];
        final dynamic studentJson =
            rawStudent is Map && rawStudent['student'] is Map
                ? rawStudent['student']
                : rawStudent;
        StudentModel createdStudent;
        if (studentJson is Map<String, dynamic>) {
          createdStudent = StudentModel.fromJson(studentJson);
        } else {
          createdStudent = StudentModel(
            id: responseData['studentId']?.toString() ??
                responseData['id']?.toString() ??
                DateTime.now().millisecondsSinceEpoch.toString(),
            name: cleanName,
            email: cleanEmail,
            phone: effectivePhone,
            collegeName: effectiveCollege,
            dateOfBirth: dateOfBirth?.trim(),
            qualification: effectiveQualification,
            course: primaryCourseTitle,
            courseIds: selectedCourseIds,
            subscription: effectiveSubscription,
            status: effectiveStatus,
          );
        }

        // If multiple courses were assigned, ensure they are persisted
        if (selectedCourseIds.length > 1 && createdStudent.id.isNotEmpty) {
          try {
            final syncedStudent = await updateStudent(
              createdStudent.copyWith(courseIds: selectedCourseIds),
            );
            createdStudent = syncedStudent;
          } catch (updateErr) {
            debugPrint('[StudentApiService] Post-create course sync notice: $updateErr');
          }
        }

        if (createdStudent.id.isNotEmpty &&
            _isSyncableSubscriptionPlan(
              effectiveSubscription,
              startDate: subscriptionStartDate,
              expiryDate: subscriptionExpiresAt,
            )) {
          try {
            await syncStudentSubscription(
              studentId: createdStudent.id,
              plan: effectiveSubscription,
              startDate: subscriptionStartDate,
              expiryDate: subscriptionExpiresAt,
              isNew: true,
            );
          } catch (subErr) {
            debugPrint('[StudentApiService] Post-create subscription sync notice: $subErr');
          }
        }

        return createdStudent;
      } else if (response.statusCode == 401) {
        await _handleUnauthorized(response);
        throw const UnauthorizedException();
      } else if (response.statusCode == 403) {
        throw Exception('Access denied. Admin privileges required.');
      } else {
        var message = 'Failed to create student (${response.statusCode}).';
        try {
          final decoded = json.decode(response.body);
          if (decoded is Map) {
            message =
                (decoded['message'] ?? decoded['error'] ?? message).toString();
          }
        } catch (_) {}
        throw Exception(message);
      }
    } catch (e) {
      debugPrint('[StudentApiService] POST /api/admin/students error: $e');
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
    List<String>? courseIds,
    String? collegeName,
  }) async {
    final url = Uri.parse(ApiConstants.register);
    final selectedCourseIds = (courseIds ?? [if (course.trim().isNotEmpty) course.trim()])
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();

    final body = json.encode({
      'name': name.trim(),
      'email': email.trim(),
      'password': password,
      'dateOfBirth': dateOfBirth.trim(),
      'contactNumber': contactNumber.trim(),
      'qualification': qualification.trim(),
      if (collegeName != null && collegeName.trim().isNotEmpty) ...{
        'collegeName': collegeName.trim(),
        'college_name': collegeName.trim(),
        'college': collegeName.trim(),
      },
      'course': course.trim(),
      'courseIds': selectedCourseIds,
      'registeredCourseIds': selectedCourseIds,
      'courses': selectedCourseIds,
      if (selectedCourseIds.isNotEmpty)
        'registeredCourseId': selectedCourseIds.first,
      if (selectedCourseIds.isNotEmpty)
        'courseId': selectedCourseIds.first,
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

        StudentModel registeredStudent;
        if (studentJson is Map<String, dynamic>) {
          registeredStudent = StudentModel.fromJson(studentJson);
        } else {
          registeredStudent = StudentModel(
            id:
                responseData['studentId']?.toString() ??
                responseData['data']?['studentId']?.toString() ??
                DateTime.now().millisecondsSinceEpoch.toString(),
            name: name.trim(),
            email: email.trim(),
            phone: contactNumber.trim(),
            dateOfBirth: dateOfBirth.trim(),
            qualification: qualification.trim(),
            course: course.trim(),
            courseIds: selectedCourseIds,
          );
        }

        // Ensure all selected courses are persisted on the backend record
        if (selectedCourseIds.isNotEmpty && registeredStudent.id.isNotEmpty) {
          try {
            final syncedStudent = await updateStudent(
              registeredStudent.copyWith(courseIds: selectedCourseIds),
            );
            return syncedStudent;
          } catch (updateErr) {
            debugPrint('[StudentApiService] Post-register course sync notice: $updateErr');
          }
        }

        return registeredStudent;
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
      debugPrint('DELETE RESPONSE: ${response.statusCode}');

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

  /// Updates student details via PUT /api/admin/students/:id
  /// Maps supported fields only: name, phone, qualification, collegeName, courseId, status, subscription.
  Future<StudentModel> updateStudent(StudentModel student) async {
    final cleanId = student.id.trim();
    if (cleanId.isEmpty) return student;

    final url = Uri.parse(ApiConstants.adminStudentById(cleanId));
    debugPrint('API URL (PUT Student): $url');

    try {
      final headers = await _getHeaders();

      // Normalise status to backend enum: ['Active', 'Inactive', 'Trial', 'Expired', 'Pending']
      String normalizedStatus = student.status.trim();
      if (normalizedStatus.toLowerCase() == 'approved') {
        normalizedStatus = 'Active';
      } else if (normalizedStatus.toLowerCase() == 'rejected' ||
          normalizedStatus.toLowerCase() == 'suspended') {
        normalizedStatus = 'Inactive';
      }

      final String primaryCourseId = student.courseIds.isNotEmpty
          ? student.courseIds.first.trim()
          : (student.enrolledCourse.id.trim().isNotEmpty
              ? student.enrolledCourse.id.trim()
              : student.course.trim());

      final selectedCourseIds = student.courseIds.isNotEmpty
          ? student.courseIds
          : [if (student.course.trim().isNotEmpty) student.course.trim()];

      final Map<String, dynamic> bodyMap = {
        'name': student.name.trim(),
        if (student.email.trim().isNotEmpty) 'email': student.email.trim(),
        'phone': student.phone.trim(),
        'contactNumber': student.phone.trim(),
        if (student.qualification != null && student.qualification!.trim().isNotEmpty)
          'qualification': student.qualification!.trim(),
        if (student.collegeName != null && student.collegeName!.trim().isNotEmpty) ...{
          'collegeName': student.collegeName!.trim(),
          'college_name': student.collegeName!.trim(),
          'college': student.collegeName!.trim(),
        },
        if (student.dateOfBirth != null && student.dateOfBirth!.trim().isNotEmpty)
          'dateOfBirth': student.dateOfBirth!.trim(),
        if (student.course.trim().isNotEmpty) 'course': student.course.trim(),
        if (primaryCourseId.isNotEmpty) 'courseId': primaryCourseId,
        if (selectedCourseIds.isNotEmpty) ...{
          'courseIds': selectedCourseIds,
          'registeredCourseIds': selectedCourseIds,
          'courses': selectedCourseIds,
          'registeredCourseId': selectedCourseIds.first,
        },
        'status': normalizedStatus,
        'subscription': student.subscription.trim(),
        'subscriptionPlan': student.subscription.trim(),
        if (student.subscriptionDetails.startDate != null)
          'subscriptionStartDate':
              student.subscriptionDetails.startDate!.toUtc().toIso8601String(),
        if (student.subscriptionDetails.expiryDate != null)
          'subscriptionExpiresAt':
              student.subscriptionDetails.expiryDate!.toUtc().toIso8601String(),
      };

      final body = json.encode(bodyMap);

      final response = await _clientPut(url, headers, body)
          .timeout(const Duration(seconds: 20));
      debugPrint('STATUS (PUT Student): ${response.statusCode}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        invalidateCache();
        final Map<String, dynamic> responseData = json.decode(response.body);
        final dynamic studentJson =
            responseData['student'] ??
            (responseData['data'] is Map
                ? (responseData['data']['student'] ?? responseData['data'])
                : null);
        final resultStudent = studentJson is Map<String, dynamic>
            ? StudentModel.fromJson(studentJson)
            : student;

        final subPlan = student.subscription.trim();
        final subStart = student.subscriptionDetails.startDate;
        final subExpiry = student.subscriptionDetails.expiryDate;
        if (_isSyncableSubscriptionPlan(
              subPlan,
              startDate: subStart,
              expiryDate: subExpiry,
            ) ||
            subPlan.toLowerCase() == 'none' ||
            subPlan.toLowerCase() == 'no subscription') {
          try {
            await syncStudentSubscription(
              studentId: cleanId,
              plan: subPlan,
              startDate: subStart,
              expiryDate: subExpiry,
            );
          } catch (subErr) {
            debugPrint('[StudentApiService] Post-update subscription sync notice: $subErr');
          }
        }

        return resultStudent;
      }
      if (response.statusCode == 401) {
        await _handleUnauthorized(response);
        throw const UnauthorizedException();
      }
      if (response.statusCode == 403) {
        throw Exception('Access denied. Admin privileges required.');
      }
      var message = 'Failed to update student (${response.statusCode}).';
      try {
        final decoded = json.decode(response.body);
        if (decoded is Map) {
          message = (decoded['message'] ?? decoded['error'] ?? message).toString();
        }
      } catch (_) {}
      throw Exception(message);
    } catch (e) {
      debugPrint('StudentApiService.updateStudent error: $e');
      rethrow;
    }
  }

  /// Fetches paginated pending student queries via
  /// `GET /api/admin/queries/students` with optional `search`, `page`, and `limit`.
  Future<PendingQueriesResponse> fetchPendingQueryStudents({
    String? search,
    int page = 1,
    int limit = 20,
  }) async {
    final Map<String, String> queryParams = {
      'page': page.clamp(1, 999999).toString(),
      'limit': limit.clamp(1, 500).toString(),
    };
    if (search != null && search.trim().isNotEmpty) {
      queryParams['search'] = search.trim();
    }

    final baseUri = Uri.parse(ApiConstants.adminQueryStudents);
    final url = Uri(
      scheme: baseUri.scheme,
      host: baseUri.host,
      port: baseUri.hasPort ? baseUri.port : null,
      path: baseUri.path,
      queryParameters: queryParams,
    );

    final stopwatch = Stopwatch()..start();
    try {
      final headers = await _getHeaders();
      final response =
          await _clientGet(url, headers).timeout(const Duration(seconds: 15));
      stopwatch.stop();
      PerfLogger.logApi(
        'GET',
        url.toString(),
        stopwatch.elapsed,
        statusCode: response.statusCode,
      );

      if (response.statusCode == 200) {
        final decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic>) {
          return PendingQueriesResponse.fromJson(
            decoded,
            defaultPage: page,
            defaultLimit: limit,
          );
        }
        if (decoded is Map) {
          return PendingQueriesResponse.fromJson(
            Map<String, dynamic>.from(decoded),
            defaultPage: page,
            defaultLimit: limit,
          );
        }
        return PendingQueriesResponse(page: page, limit: limit);
      } else if (response.statusCode == 401) {
        await _handleUnauthorized(response);
        throw const UnauthorizedException();
      } else if (response.statusCode == 403) {
        var msg = 'Access denied. Admin privileges required.';
        try {
          final decoded = json.decode(response.body);
          if (decoded is Map &&
              (decoded['message'] ?? decoded['error']) != null) {
            msg = (decoded['message'] ?? decoded['error']).toString();
          }
        } catch (_) {}
        throw ForbiddenException(msg);
      } else {
        var message = 'Failed to fetch pending queries (${response.statusCode}).';
        try {
          final decoded = json.decode(response.body);
          if (decoded is Map) {
            message =
                (decoded['message'] ?? decoded['error'] ?? message).toString();
          }
        } catch (_) {}
        throw Exception(message);
      }
    } on Exception {
      rethrow;
    } catch (e) {
      debugPrint('StudentApiService.fetchPendingQueryStudents error: $e');
      throw Exception(
        'Unable to connect to server. Please check your network connection.',
      );
    }
  }

  /// Approves a student account via `PATCH /api/admin/students/:id/approve`
  /// (body: `{ accountStatus }` optional) with `PUT` fallbacks.
  Future<StudentModel> approveStudent(
    String studentId, {
    String? accountStatus,
  }) async {
    final cleanId = studentId.trim();
    if (cleanId.isEmpty) {
      throw Exception('Invalid student ID provided for approval.');
    }

    final headers = await _getHeaders();
    final approvalUrl = Uri.parse(ApiConstants.adminStudentApprove(cleanId));
    final updateUrl = Uri.parse(ApiConstants.adminStudentById(cleanId));
    final approvePayload = json.encode({
      if (accountStatus != null && accountStatus.trim().isNotEmpty)
        'accountStatus': accountStatus.trim(),
    });

    debugPrint('API URL (PATCH Approve Student): $approvalUrl');

    try {
      // 1. Try PATCH /api/admin/students/:id/approve
      var response = await _clientPatch(approvalUrl, headers, approvePayload)
          .timeout(const Duration(seconds: 20));
      debugPrint('STATUS (PATCH Student Approved): ${response.statusCode}');

      // 2. Fallback to PUT /api/admin/students/:id/approve if 404 or 405
      if (response.statusCode == 404 || response.statusCode == 405) {
        response = await _clientPut(approvalUrl, headers, approvePayload)
            .timeout(const Duration(seconds: 20));
      }

      // 3. Fallback to PUT /api/admin/students/:id with active/approved payload
      if (response.statusCode == 404 || response.statusCode == 405) {
        final body = json.encode({
          'status': 'Active',
          'accountStatus':
              (accountStatus != null && accountStatus.trim().isNotEmpty)
                  ? accountStatus.trim()
                  : 'Approved',
          'isApproved': true,
        });
        response = await _clientPut(updateUrl, headers, body)
            .timeout(const Duration(seconds: 20));
      }

      if (response.statusCode == 200 || response.statusCode == 201) {
        invalidateCache();
        final decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic>) {
          final dynamic studentJson =
              decoded['student'] ??
              (decoded['data'] is Map
                  ? (decoded['data']['student'] ?? decoded['data'])
                  : null);
          if (studentJson is Map<String, dynamic>) {
            return StudentModel.fromJson(studentJson);
          }
        }
      } else if (response.statusCode == 401) {
        await _handleUnauthorized(response);
        throw const UnauthorizedException();
      } else if (response.statusCode == 403) {
        throw const ForbiddenException();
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

  /// Rejects a student account via PUT /api/admin/students/:id/reject
  /// with PATCH and PUT fallbacks.
  Future<StudentModel> rejectStudent(
    String studentId, {
    String? reason,
  }) async {
    final cleanId = studentId.trim();
    if (cleanId.isEmpty) {
      throw Exception('Invalid student ID provided for rejection.');
    }

    final headers = await _getHeaders();
    final rejectUrl = Uri.parse(ApiConstants.adminStudentReject(cleanId));
    final updateUrl = Uri.parse(ApiConstants.adminStudentById(cleanId));
    final body = json.encode({
      if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
    });

    debugPrint('API URL (PUT Reject Student): $rejectUrl');

    try {
      // 1. Try PUT /api/admin/students/:id/reject
      var response = await http.put(rejectUrl, headers: headers, body: body);
      debugPrint('STATUS (PUT Student Rejected): ${response.statusCode}');

      // 2. Fallback to PATCH if 404 or 405
      if (response.statusCode == 404 || response.statusCode == 405) {
        response = await http.patch(rejectUrl, headers: headers, body: body);
      }

      // 3. Fallback to PUT /api/admin/students/:id with inactive/rejected payload
      if (response.statusCode == 404 || response.statusCode == 405) {
        final fallbackBody = json.encode({
          'status': 'Inactive',
          'accountStatus': 'Rejected',
          'isApproved': false,
        });
        response = await http.put(
          updateUrl,
          headers: headers,
          body: fallbackBody,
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
            'Failed to reject student (Status: ${response.statusCode})';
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
      debugPrint('StudentApiService.rejectStudent error: $e');
      throw Exception('Unable to reach server to reject student account.');
    }

    return StudentModel(
      id: cleanId,
      name: '',
      email: '',
      phone: '',
      isApproved: false,
      accountStatus: 'Rejected',
      status: 'Inactive',
    );
  }

  /// Fetches exported student list from GET /api/admin/students/export.
  /// If the backend returns JSON, parses and returns the StudentModel list.
  Future<List<StudentModel>> fetchExportStudents({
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

    final baseUri = Uri.parse(ApiConstants.adminStudentsExport);
    final url = Uri(
      scheme: baseUri.scheme,
      host: baseUri.host,
      port: baseUri.hasPort ? baseUri.port : null,
      path: baseUri.path,
      queryParameters: queryParams.isNotEmpty ? queryParams : null,
    );

    try {
      final headers = await _getHeaders();
      final response = await http.get(url, headers: headers);
      if (response.statusCode == 200) {
        final decoded = json.decode(response.body);
        List<dynamic> list = [];
        if (decoded is Map<String, dynamic>) {
          if (decoded['data'] is List) {
            list = decoded['data'] as List<dynamic>;
          } else if (decoded['students'] is List) {
            list = decoded['students'] as List<dynamic>;
          }
        } else if (decoded is List) {
          list = decoded;
        }
        return list
            .whereType<Map<String, dynamic>>()
            .map((item) => StudentModel.fromJson(item))
            .toList();
      }
    } catch (e) {
      debugPrint('StudentApiService.fetchExportStudents error: $e');
    }
    return [];
  }

  /// Exports student records as a CSV file via GET /api/admin/students/export?format=csv
  Future<List<int>> exportStudentsCsv({
    String? search,
    String? course,
    String? courseId,
    String? status,
  }) async {
    final Map<String, String> queryParams = {
      'format': 'csv',
    };
    if (search != null && search.trim().isNotEmpty) {
      queryParams['search'] = search.trim();
    }
    final effectiveCourse = (courseId != null &&
            courseId.trim().isNotEmpty &&
            courseId != 'All' &&
            courseId != 'All Courses')
        ? courseId.trim()
        : (course != null &&
                course.trim().isNotEmpty &&
                course != 'All' &&
                course != 'All Courses')
            ? course.trim()
            : null;
    if (effectiveCourse != null) {
      queryParams['courseId'] = effectiveCourse;
      queryParams['course_id'] = effectiveCourse;
      queryParams['course'] = effectiveCourse;
    }
    if (status != null &&
        status.trim().isNotEmpty &&
        status != 'All' &&
        status != 'All Status') {
      queryParams['status'] = status.trim();
    }

    final baseUri = Uri.parse(ApiConstants.adminStudentsExport);
    final url = Uri(
      scheme: baseUri.scheme,
      host: baseUri.host,
      port: baseUri.hasPort ? baseUri.port : null,
      path: baseUri.path,
      queryParameters: queryParams,
    );

    debugPrint('API URL (GET Export Students CSV): $url');

    try {
      final headers = await _getHeaders();
      headers['Accept'] = 'text/csv, application/json';
      final response = await http
          .get(url, headers: headers)
          .timeout(const Duration(seconds: 25));
      debugPrint('STATUS (GET Export Students CSV): ${response.statusCode}');

      if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
        return response.bodyBytes;
      } else if (response.statusCode == 401) {
        await _handleUnauthorized(response);
        throw const UnauthorizedException();
      } else if (response.statusCode == 403) {
        throw Exception('Access denied. Admin privileges required.');
      } else {
        var message =
            'Failed to export students (${response.statusCode}).';
        try {
          final decoded = json.decode(response.body);
          if (decoded is Map) {
            message =
                (decoded['message'] ?? decoded['error'] ?? message).toString();
          }
        } catch (_) {}
        throw Exception(message);
      }
    } catch (e) {
      debugPrint('StudentApiService.exportStudentsCsv error: $e');
      rethrow;
    }
  }

  /// Persists a student's subscription record to the backend `Subscription`
  /// collection via `PUT /api/students/:studentId/subscription` (with `POST`
  /// fallback) so Student Portal `/api/student/subscription/status` sees the
  /// assigned plan and dates.
  Future<Map<String, dynamic>?> syncStudentSubscription({
    required String studentId,
    required String plan,
    DateTime? startDate,
    DateTime? expiryDate,
    bool isNew = false,
  }) async {
    final cleanId = studentId.trim();
    if (cleanId.isEmpty) return null;

    final url = Uri.parse(ApiConstants.studentSubscription(cleanId));
    final headers = await _getHeaders();
    final body = json.encode({
      'plan': plan.trim(),
      if (startDate != null) 'startDate': startDate.toUtc().toIso8601String(),
      if (expiryDate != null) 'expiryDate': expiryDate.toUtc().toIso8601String(),
    });

    final firstResp = isNew
        ? await _clientPost(url, headers, body).timeout(const Duration(seconds: 20))
        : await _clientPut(url, headers, body).timeout(const Duration(seconds: 20));

    var response = firstResp;
    if (response.statusCode == 404 || response.statusCode == 405) {
      response = isNew
          ? await _clientPut(url, headers, body).timeout(const Duration(seconds: 20))
          : await _clientPost(url, headers, body).timeout(const Duration(seconds: 20));
    }

    if (response.statusCode == 200 || response.statusCode == 201) {
      final decoded = json.decode(response.body);
      if (decoded is Map<String, dynamic>) {
        final data = decoded['data'];
        if (data is Map<String, dynamic>) return data;
        return decoded;
      }
      return null;
    }

    var message = 'Failed to sync student subscription (${response.statusCode}).';
    try {
      final decoded = json.decode(response.body);
      if (decoded is Map) {
        message = (decoded['message'] ?? decoded['error'] ?? message).toString();
      }
    } catch (_) {}
    throw Exception(message);
  }

  /// Persists an admin renewal via `POST /api/students/:studentId/subscription/renew`.
  Future<Map<String, dynamic>?> renewStudentSubscription({
    required String studentId,
    required String plan,
    required String paymentStatus,
    required String paymentMethod,
    required String transactionRef,
    required DateTime renewalDate,
    DateTime? expiryDate,
  }) async {
    final cleanId = studentId.trim();
    if (cleanId.isEmpty) return null;

    final url = Uri.parse(ApiConstants.studentSubscriptionRenew(cleanId));
    final headers = await _getHeaders();
    final body = json.encode({
      'plan': plan.trim(),
      'paymentStatus': paymentStatus.trim(),
      'paymentMethod': paymentMethod.trim(),
      'transactionRef': transactionRef.trim(),
      'renewalDate': renewalDate.toUtc().toIso8601String(),
      if (expiryDate != null) 'expiryDate': expiryDate.toUtc().toIso8601String(),
    });

    final response =
        await _clientPost(url, headers, body).timeout(const Duration(seconds: 20));

    if (response.statusCode == 200 || response.statusCode == 201) {
      invalidateCache();
      final decoded = json.decode(response.body);
      if (decoded is Map<String, dynamic>) {
        final data = decoded['data'];
        if (data is Map<String, dynamic>) return data;
        return decoded;
      }
      return null;
    }

    var message = 'Failed to renew student subscription (${response.statusCode}).';
    try {
      final decoded = json.decode(response.body);
      if (decoded is Map) {
        message = (decoded['message'] ?? decoded['error'] ?? message).toString();
      }
    } catch (_) {}
    throw Exception(message);
  }

  /// Exports student records as file bytes from GET /api/admin/students/export
  Future<List<int>> exportStudentsBytes({
    String? search,
    String? course,
    String? status,
  }) async {
    try {
      return await exportStudentsCsv(
        search: search,
        course: course,
        status: status,
      );
    } catch (e) {
      debugPrint('StudentApiService.exportStudentsBytes error: $e');
      return [];
    }
  }
}
