import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:homeopathy/services/auth_service.dart';
import 'package:homeopathy/models/pagination_meta.dart';
import 'package:homeopathy/utils/perf_logger.dart';
import '../core/constants/api_constants.dart';
import '../admin/screens/faculty/model/faculty_model.dart';
import '../admin/screens/faculty/utils/faculty_trace.dart';

class FacultyApiService {
  FacultyApiService({
    http.Client? client,
    Future<String?> Function()? tokenProvider,
  }) : _client = client,
       _tokenProvider = tokenProvider;

  final http.Client? _client;
  final Future<String?> Function()? _tokenProvider;

  static String get _adminFacultyUrl => '${ApiConstants.baseUrl}/admin/faculty';

  Future<Map<String, String>> _getHeaders() async {
    final token = await (_tokenProvider?.call() ?? AuthService().getToken());
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null && token.trim().isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  static final Map<String, Future<PaginatedResponse<FacultyModel>>> _inFlightFetch = {};
  static final Map<String, PaginatedResponse<FacultyModel>> _cache = {};
  static final Map<String, DateTime> _cacheTime = {};

  /// Invalidates all cached faculty responses
  static void invalidateCache() {
    _cache.clear();
    _cacheTime.clear();
  }

  /// Fetches a list of faculty members with in-flight deduplication and caching.
  Future<PaginatedResponse<FacultyModel>> fetchFaculty({
    int page = 1,
    int limit = 20,
    String? search,
    String? department,
    String? status,
    bool forceRefresh = false,
  }) async {
    final cacheKey = '$page|$limit|${search ?? ''}|${department ?? ''}|${status ?? ''}';

    if (!forceRefresh && _cache.containsKey(cacheKey)) {
      final cacheTimestamp = _cacheTime[cacheKey];
      if (cacheTimestamp != null &&
          DateTime.now().difference(cacheTimestamp).inSeconds < 60) {
        return _cache[cacheKey]!;
      }
    }

    if (!forceRefresh && _inFlightFetch.containsKey(cacheKey)) {
      debugPrint('[FacultyApiService] Deduplicating in-flight fetchFaculty request: $cacheKey');
      return _inFlightFetch[cacheKey]!;
    }

    final future = _fetchFacultyInternal(
      page: page,
      limit: limit,
      search: search,
      department: department,
      status: status,
    );

    _inFlightFetch[cacheKey] = future;
    try {
      final result = await future;
      // A forced refresh may have replaced this future while it was running.
      // Older responses must not overwrite the newer result in the cache.
      if (identical(_inFlightFetch[cacheKey], future)) {
        _cache[cacheKey] = result;
        _cacheTime[cacheKey] = DateTime.now();
      }
      return result;
    } finally {
      if (identical(_inFlightFetch[cacheKey], future)) {
        _inFlightFetch.remove(cacheKey);
      }
    }
  }

  Future<PaginatedResponse<FacultyModel>> _fetchFacultyInternal({
    int page = 1,
    int limit = 20,
    String? search,
    String? department,
    String? status,
  }) async {
    final Map<String, String> queryParams = {
      'page': page.toString(),
      'limit': limit.toString(),
    };

    if (search != null && search.trim().isNotEmpty) {
      queryParams['search'] = search.trim();
    }
    if (department != null && department.trim().isNotEmpty && department != 'All Departments') {
      queryParams['department'] = department.trim();
    }
    if (status != null && status.trim().isNotEmpty && status != 'All Status') {
      queryParams['status'] = status.trim();
    }

    final baseUri = Uri.parse(_adminFacultyUrl);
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
      final response = await (_client?.get(url, headers: headers) ?? http.get(url, headers: headers))
          .timeout(const Duration(seconds: 15));
      stopwatch.stop();
      PerfLogger.logApi('GET', url.toString(), stopwatch.elapsed, statusCode: response.statusCode);

      if (response.statusCode == 200) {
        final Map<String, dynamic> responseData = json.decode(response.body);
        List<dynamic> list = [];
        dynamic rawPagination;

        if (responseData['data'] is Map<String, dynamic>) {
          final dataMap = responseData['data'] as Map<String, dynamic>;
          if (dataMap['faculty'] is List) {
            list = dataMap['faculty'] as List;
          } else if (dataMap['faculties'] is List) {
            list = dataMap['faculties'] as List;
          } else if (dataMap['data'] is List) {
            list = dataMap['data'] as List;
          }
          rawPagination = dataMap['pagination'] ?? dataMap['meta'];
        } else if (responseData['data'] is List) {
          list = responseData['data'] as List;
        } else if (responseData['faculty'] is List) {
          list = responseData['faculty'] as List;
        } else if (responseData['faculties'] is List) {
          list = responseData['faculties'] as List;
        }

        rawPagination ??= responseData['pagination'] ?? responseData['meta'];
        final facultyList = list.map((item) {
          final json = item as Map<String, dynamic>;
          final member = FacultyModel.fromJson(json);
          if (member.id == '6ab235367673467c98bb3829' ||
              member.id == '6ab0e514c4462b7d9aa36fbf') {
            debugPrint('[FACULTY TRACE 001] API avatarUrl=${describeFacultyTraceValue(json['avatarUrl']?.toString())}');
            traceFacultyObject('[FACULTY TRACE 001] MODEL', member);
          }
          return member;
        }).toList();
        for (final member in facultyList.where((member) =>
            member.id == '6ab235367673467c98bb3829' ||
            member.id == '6ab0e514c4462b7d9aa36fbf')) {
          debugPrint('[FACULTY TRACE 001] model.profileImage=${describeFacultyTraceValue(member.profileImage)}');
        }
        final pagination = PaginationMeta.fromJson(rawPagination, defaultLimit: limit, fallbackTotal: facultyList.length);

        return PaginatedResponse<FacultyModel>(
          data: facultyList,
          pagination: pagination,
        );
      }
    } catch (e) {
      debugPrint('FacultyApiService.fetchFaculty error: $e');
    }

    // Return seed mock data if API call is offline or unavailable
    final seed = getSeedFaculty();
    return PaginatedResponse<FacultyModel>(
      data: seed,
      pagination: PaginationMeta(page: 1, limit: limit, total: seed.length, totalPages: 1),
    );
  }

  /// Create a new faculty member via API POST endpoint.
  Future<FacultyModel> createFaculty({
    required String fullName,
    required String email,
    required String phoneNumber,
    required String department,
    required String role,
    required String status,
    required String qualification,
    String? profileImage,
  }) async {
    final url = Uri.parse(_adminFacultyUrl);
    final headers = await _getHeaders();
    final body = json.encode({
      'fullName': fullName,
      'name': fullName,
      'email': email,
      'phoneNumber': phoneNumber,
      'phone': phoneNumber,
      'department': department,
      'role': role,
      'status': status,
      'qualification': qualification,
      if (profileImage != null && profileImage.trim().isNotEmpty) 'avatarUrl': profileImage.trim(),
    });

    final response = await http.post(url, headers: headers, body: body);

    if (response.statusCode == 201 || response.statusCode == 200) {
      invalidateCache();
      final decoded = json.decode(response.body);
      final item = decoded['data'] ?? decoded['faculty'] ?? decoded;
      if (item is Map<String, dynamic>) {
        return FacultyModel.fromJson(item);
      }
      return FacultyModel(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        name: fullName,
        email: email,
        phone: phoneNumber,
        department: department,
        role: role,
        status: status,
        qualification: qualification,
        profileImage: profileImage,
        joinedDate: DateTime.now(),
      );
    } else {
      String errorMessage = 'Failed to create faculty member (${response.statusCode})';
      try {
        final errorData = json.decode(response.body);
        if (errorData is Map<String, dynamic>) {
          errorMessage = errorData['message'] ?? errorData['error'] ?? errorData['msg'] ?? errorMessage;
        }
      } catch (_) {}
      throw Exception(errorMessage);
    }
  }

  /// Add new faculty member (wrapper around [createFaculty]).
  Future<FacultyModel> addFaculty(FacultyModel faculty) async {
    return createFaculty(
      fullName: faculty.name,
      email: faculty.email,
      phoneNumber: faculty.phone,
      department: faculty.department,
      role: faculty.role,
      status: faculty.status,
      qualification: faculty.qualification ?? '',
      profileImage: faculty.profileImage,
    );
  }

  /// Update existing faculty member via API PUT endpoint /admin/faculty/:id.
  Future<FacultyModel> updateFacultyById({
    required String id,
    required String fullName,
    required String email,
    required String phoneNumber,
    required String department,
    required String role,
    required String status,
    required String qualification,
    String? profileImage,
  }) async {
    final url = Uri.parse('$_adminFacultyUrl/$id');
    final headers = await _getHeaders();
    final body = json.encode({
      'fullName': fullName,
      'name': fullName,
      'email': email,
      'phoneNumber': phoneNumber,
      'phone': phoneNumber,
      'department': department,
      'role': role,
      'status': status,
      'qualification': qualification,
      if (profileImage != null) 'avatarUrl': profileImage.trim(),
    });

    final avatarForLog = profileImage == null
        ? '(not supplied)'
        : profileImage.length > 512
            ? '${profileImage.substring(0, 80)}... (${profileImage.length} chars)'
            : profileImage;
    debugPrint('[FACULTY IMAGE] PUT ${url.toString()}');
    debugPrint('[FACULTY IMAGE] PUT body facultyId=$id avatarUrl=$avatarForLog');
    final stopwatch = Stopwatch()..start();
    final response = await (_client?.put(url, headers: headers, body: body) ??
        http.put(url, headers: headers, body: body));
    stopwatch.stop();
    debugPrint('[FACULTY IMAGE] PUT response status=${response.statusCode} time=${stopwatch.elapsedMilliseconds}ms');

    if (response.statusCode == 200 || response.statusCode == 201) {
      invalidateCache();
      final decoded = json.decode(response.body);
      final item = decoded['data'] ?? decoded['faculty'] ?? decoded;
      if (item is Map<String, dynamic>) {
        final returned = FacultyModel.fromJson(item);
        debugPrint('[FACULTY IMAGE] PUT response ID=${returned.id}, avatarUrl=${returned.profileImage ?? '(none)'}');
        return returned;
      }
      return FacultyModel(
        id: id,
        name: fullName,
        email: email,
        phone: phoneNumber,
        department: department,
        role: role,
        status: status,
        qualification: qualification,
        profileImage: profileImage,
        joinedDate: DateTime.now(),
      );
    } else {
      String errorMessage = 'Failed to update faculty member (${response.statusCode})';
      try {
        final errorData = json.decode(response.body);
        if (errorData is Map<String, dynamic>) {
          errorMessage = errorData['message'] ?? errorData['error'] ?? errorData['msg'] ?? errorMessage;
        }
      } catch (_) {}
      throw Exception(errorMessage);
    }
  }

  /// Update existing faculty member (wrapper around [updateFacultyById]).
  Future<FacultyModel> updateFaculty(FacultyModel faculty) async {
    return updateFacultyById(
      id: faculty.id,
      fullName: faculty.name,
      email: faculty.email,
      phoneNumber: faculty.phone,
      department: faculty.department,
      role: faculty.role,
      status: faculty.status,
      qualification: faculty.qualification ?? '',
      profileImage: faculty.profileImage,
    );
  }

  /// Delete faculty member by ID via DELETE /admin/faculty/:id.
  Future<bool> deleteFaculty(String id) async {
    final url = Uri.parse('$_adminFacultyUrl/$id');
    try {
      final headers = await _getHeaders();
      final response = await http.delete(url, headers: headers);
      if (response.statusCode == 200 || response.statusCode == 204) {
        invalidateCache();
        return true;
      } else {
        String errorMessage = 'Failed to delete faculty member (${response.statusCode})';
        try {
          final errorData = json.decode(response.body);
          if (errorData is Map<String, dynamic>) {
            errorMessage = errorData['message'] ?? errorData['error'] ?? errorData['msg'] ?? errorMessage;
          }
        } catch (_) {}
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('FacultyApiService.deleteFaculty error: $e');
      rethrow;
    }
  }

  /// Seed mock faculty data
  static List<FacultyModel> getSeedFaculty() {
    return [
      FacultyModel(
        id: 'f1',
        name: 'Dr. Samuel Hahnemann',
        email: 'samuel.h@homeopathy.edu',
        phone: '+1 (555) 101-2020',
        department: 'Classical Homeopathy',
        role: 'Department Head',
        status: 'Active',
        qualification: 'MD (Hom), PhD',
        dateOfBirth: '1975-04-10',
        joinedDate: DateTime(2020, 1, 15),
        totalClasses: 45,
      ),
      FacultyModel(
        id: 'f2',
        name: 'Dr. James Kent',
        email: 'james.kent@homeopathy.edu',
        phone: '+1 (555) 202-3030',
        department: 'Repertory',
        role: 'Senior Professor',
        status: 'Active',
        qualification: 'MD (Hom)',
        dateOfBirth: '1980-08-22',
        joinedDate: DateTime(2021, 3, 10),
        totalClasses: 38,
      ),
      FacultyModel(
        id: 'f3',
        name: 'Dr. Margaret Tyler',
        email: 'margaret.tyler@homeopathy.edu',
        phone: '+1 (555) 303-4040',
        department: 'Materia Medica',
        role: 'Senior Professor',
        status: 'On Leave',
        qualification: 'MD (Hom), FRCP',
        dateOfBirth: '1982-11-05',
        joinedDate: DateTime(2021, 7, 01),
        totalClasses: 29,
      ),
      FacultyModel(
        id: 'f4',
        name: 'Dr. Constantine Hering',
        email: 'c.hering@homeopathy.edu',
        phone: '+1 (555) 404-5050',
        department: 'Organon of Medicine',
        role: 'Associate Professor',
        status: 'Active',
        qualification: 'MD (Hom)',
        dateOfBirth: '1986-02-14',
        joinedDate: DateTime(2022, 2, 20),
        totalClasses: 31,
      ),
      FacultyModel(
        id: 'f5',
        name: 'Dr. Boenninghausen',
        email: 'c.boenning@homeopathy.edu',
        phone: '+1 (555) 505-6060',
        department: 'Pharmacy',
        role: 'Lecturer',
        status: 'Inactive',
        qualification: 'BHMS, M.Sc',
        dateOfBirth: '1990-06-30',
        joinedDate: DateTime(2023, 5, 12),
        totalClasses: 18,
      ),
    ];
  }
}
