import 'dart:async';
import 'dart:convert';
import 'package:homeopathy/admin/screens/students/model/student_model.dart';
import 'package:homeopathy/models/exam_summary_model.dart';
import 'package:http/http.dart' as http;
import '../../../../core/constants/api_constants.dart';
import '../../../../services/auth_service.dart';
import '../models/activity_log_model.dart';
import '../models/student_portal_details_models.dart';

typedef AdminTokenResolver = Future<String?> Function();

class ActivityHistoryService {
  ActivityHistoryService({
    http.Client? client,
    AdminTokenResolver? tokenResolver,
  }) : _client = client ?? http.Client(),
       _tokenResolver = tokenResolver ?? _defaultResolveToken;

  final http.Client _client;
  final AdminTokenResolver _tokenResolver;
  static const Duration _timeout = Duration(seconds: 20);

  bool _isUnaniOnlyStudent(StudentModel student) {
    final names = <String>[
      ...student.enrolledCourses.map((course) => course.title),
      student.course,
    ].map((name) => name.trim().toLowerCase()).where((name) => name.isNotEmpty);
    final courseNames = names.toList();
    return courseNames.isNotEmpty &&
        courseNames.every((name) => name.contains('unani'));
  }

  static Future<String?> _defaultResolveToken() async {
    final adminToken = await AdminStorage.getAdminToken();
    if (adminToken != null && adminToken.trim().isNotEmpty) {
      return adminToken.trim();
    }
    final fallbackToken = await AuthService().getToken();
    if (fallbackToken != null && fallbackToken.trim().isNotEmpty) {
      return fallbackToken.trim();
    }
    return null;
  }

  Future<ActivityHistoryPageResult> fetchHistory({
    required HistoryTab tab,
    DateTime? from,
    DateTime? to,
    String search = '',
    String type = 'all',
    String sort = 'newest',
    int page = 1,
    int limit = 20,
  }) async {
    final token = await _tokenResolver();
    if (token == null || token.isEmpty) {
      throw Exception('Admin authentication required. Please log in.');
    }

    final queryParams = <String, String>{
      'tab': tab.apiValue,
      'page': '$page',
      'limit': '$limit',
      'sort': sort,
    };
    if (from != null) {
      queryParams['from'] = from.toUtc().toIso8601String();
    }
    if (to != null) {
      queryParams['to'] = to.toUtc().toIso8601String();
    }
    if (search.trim().isNotEmpty) {
      queryParams['search'] = search.trim();
    }
    if (type.trim().isNotEmpty && type.trim().toLowerCase() != 'all') {
      queryParams['type'] = type.trim();
    }

    final uri = Uri.parse(
      ApiConstants.adminHistory,
    ).replace(queryParameters: queryParams);

    try {
      final response = await _client
          .get(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(_timeout);

      if (response.statusCode == 200) {
        final decoded = json.decode(response.body);
        if (decoded is! Map<String, dynamic>) {
          throw Exception('Unexpected history response format.');
        }
        final rawItems = decoded['data'];
        if (rawItems is! List || rawItems.any((item) => item is! Map)) {
          throw const FormatException(
            'The activity response did not contain a valid record list.',
          );
        }
        final items = rawItems
            .map(
              (e) => ActivityLogModel.fromJson(
                Map<String, dynamic>.from(e as Map),
              ),
            )
            .toList();
        final rawPagination = decoded['pagination'];
        final pagination = rawPagination is Map
            ? ActivityHistoryPagination.fromJson(
                Map<String, dynamic>.from(rawPagination),
              )
            : ActivityHistoryPagination(
                page: page,
                limit: limit,
                total: items.length,
              );
        return ActivityHistoryPageResult(items: items, pagination: pagination);
      }

      if (response.statusCode == 401) {
        throw Exception(
          'Session expired or unauthorized. Please log in again.',
        );
      }
      if (response.statusCode == 403) {
        throw Exception('Access forbidden (403). Admin permissions required.');
      }

      String message =
          'Failed to fetch activity history (Status: ${response.statusCode}).';
      try {
        final decoded = json.decode(response.body);
        if (decoded is Map) {
          final serverMessage = decoded['message'] ?? decoded['error'];
          if (serverMessage != null &&
              serverMessage.toString().trim().isNotEmpty) {
            message = serverMessage.toString().trim();
          }
        }
      } catch (_) {}
      throw Exception(message);
    } on TimeoutException {
      throw Exception('Request timed out while loading activity history.');
    }
  }

  /// Searches matching academic students from `GET /api/admin/students?search=...`.
  Future<List<StudentModel>> searchStudentCandidates(
    String searchQuery, {
    int limit = 25,
  }) async {
    final cleanSearch = searchQuery.trim();
    if (cleanSearch.isEmpty) return const [];
    final token = await _tokenResolver();
    if (token == null || token.isEmpty) {
      throw Exception('Admin authentication required. Please log in.');
    }

    final uri = Uri.parse(ApiConstants.adminStudents).replace(
      queryParameters: {
        'page': '1',
        'limit': '${limit.clamp(1, 25)}',
        'search': cleanSearch,
      },
    );
    final response = await _client
        .get(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            'Authorization': 'Bearer $token',
          },
        )
        .timeout(_timeout);
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw Exception('Admin permissions are required to search students.');
    }
    if (response.statusCode != 200) {
      throw Exception(
        'Failed to search students (Status: ${response.statusCode}).',
      );
    }

    final decoded = json.decode(response.body);
    if (decoded is Map && decoded['data'] is List) {
      return (decoded['data'] as List)
          .whereType<Map>()
          .map((m) => StudentModel.fromJson(Map<String, dynamic>.from(m)))
          .where((s) => !_isUnaniOnlyStudent(s))
          .toList();
    }
    throw Exception('Unexpected student search response format.');
  }

  /// Fetches all matching activity records across the backend's paginated feed.
  Future<List<ActivityLogModel>> fetchStudentTimeline({
    String? actorId,
    String? studentId,
    String? email,
    String? name,
    DateTime? from,
    DateTime? to,
    String type = 'all',
    String sort = 'newest',
    int pageLimit = 100,
    int? maxPages,
  }) async {
    final cleanActorId = (actorId ?? '').trim().toLowerCase();
    final cleanStudentId = (studentId ?? '').trim().toLowerCase();
    final cleanEmail = (email ?? '').trim().toLowerCase();
    final cleanName = (name ?? '').trim().toLowerCase();

    final searchTerms = <String>[
      if (cleanEmail.isNotEmpty) cleanEmail,
      if (cleanName.isNotEmpty && cleanName != cleanEmail) cleanName,
      if (cleanActorId.isNotEmpty &&
          cleanActorId != cleanEmail &&
          cleanActorId != cleanName)
        cleanActorId,
    ];
    if (searchTerms.isEmpty && cleanActorId.isEmpty && cleanStudentId.isEmpty) {
      return const [];
    }

    final collected = <ActivityLogModel>[];
    final seenKeys = <String>{};

    Future<void> collectForQuery(String query) async {
      for (int page = 1; maxPages == null || page <= maxPages; page++) {
        final pageResult = await fetchHistory(
          tab: HistoryTab.student,
          from: from,
          to: to,
          search: query,
          type: type,
          sort: sort,
          page: page,
          limit: pageLimit,
        );
        for (final item in pageResult.items) {
          final itemId = (item.actorId ?? '').trim().toLowerCase();
          final itemEmail = item.actorEmail.trim().toLowerCase();
          final itemName = item.actorName.trim().toLowerCase();
          final matchesId =
              (cleanActorId.isNotEmpty && itemId == cleanActorId) ||
              (cleanStudentId.isNotEmpty && itemId == cleanStudentId);
          final matchesEmail = cleanEmail.isNotEmpty && itemEmail == cleanEmail;
          final matchesLegacyName =
              itemId.isEmpty &&
              itemEmail.isEmpty &&
              cleanName.isNotEmpty &&
              itemName == cleanName;
          final noSpecificIdentity =
              cleanActorId.isEmpty &&
              cleanStudentId.isEmpty &&
              cleanEmail.isEmpty;

          if (matchesId ||
              matchesEmail ||
              matchesLegacyName ||
              noSpecificIdentity) {
            final dedupKey = item.id.isNotEmpty
                ? item.id
                : '${item.actionType}|${item.title}|${item.timestamp.toIso8601String()}';
            if (seenKeys.add(dedupKey)) {
              collected.add(item);
            }
          }
        }
        if (!pageResult.pagination.hasNextPage ||
            page >= pageResult.pagination.totalPages) {
          break;
        }
        if (pageResult.items.isEmpty) {
          throw StateError(
            'The activity API reported another page but returned no records.',
          );
        }
      }
    }

    if (searchTerms.isNotEmpty) {
      await collectForQuery(searchTerms.first);
    } else {
      await collectForQuery('');
    }
    // Fallback by name for legacy Activity rows where email was not indexed
    if (collected.isEmpty &&
        cleanEmail.isNotEmpty &&
        cleanName.isNotEmpty &&
        cleanEmail != cleanName) {
      await collectForQuery(cleanName);
    }

    collected.sort(
      (a, b) => sort == 'oldest'
          ? a.timestamp.compareTo(b.timestamp)
          : b.timestamp.compareTo(a.timestamp),
    );
    return collected;
  }

  /// Resolves student profile from existing admin student APIs (`GET /api/admin/students/:id`
  /// or `GET /api/admin/students?search=...`). Returns `null` when unavailable or ambiguous.
  Future<StudentModel?> fetchStudentProfile({
    String? studentId,
    String? searchQuery,
  }) async {
    final token = await _tokenResolver();
    if (token == null || token.isEmpty) {
      throw Exception('Admin authentication required. Please log in.');
    }
    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'Authorization': 'Bearer $token',
    };

    final cleanId = (studentId ?? '').trim();
    if (cleanId.isNotEmpty) {
      final uri = Uri.parse(ApiConstants.adminStudentById(cleanId));
      final response = await _client
          .get(uri, headers: headers)
          .timeout(_timeout);
      if (response.statusCode == 200) {
        final decoded = json.decode(response.body);
        if (decoded is Map) {
          final data = decoded['data'] ?? decoded['student'];
          if (data is Map) {
            return StudentModel.fromJson(Map<String, dynamic>.from(data));
          }
        }
        throw const FormatException(
          'Unexpected student profile response format.',
        );
      } else if (response.statusCode != 404) {
        throw Exception(
          'Failed to load student profile (Status: ${response.statusCode}).',
        );
      }
    }

    final cleanSearch = (searchQuery ?? '').trim();
    if (cleanSearch.isNotEmpty) {
      final candidates = await searchStudentCandidates(cleanSearch, limit: 25);
      if (candidates.isNotEmpty) {
        final target = cleanSearch.toLowerCase();
        final exact = candidates.where((s) {
          return s.id.trim().toLowerCase() == target ||
              s.studentId.trim().toLowerCase() == target ||
              s.email.trim().toLowerCase() == target ||
              s.name.trim().toLowerCase() == target;
        }).toList();
        if (exact.isNotEmpty) return exact.first;
        if (candidates.length == 1) return candidates.first;
      }
    }

    return null;
  }

  /// Fetches the complete academic exams catalog (`GET /api/exams`) so Course Test
  /// vs Grand Mock Test classification & course/module names are accurate.
  Future<Map<String, ExamSummaryModel>> fetchAcademicExamsMap() async {
    final token = await _tokenResolver();
    if (token == null || token.isEmpty) {
      throw Exception('Admin authentication required. Please log in.');
    }
    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'Authorization': 'Bearer $token',
    };

    final map = <String, ExamSummaryModel>{};
    for (int page = 1; ; page++) {
      final uri = Uri.parse(
        ApiConstants.exams,
      ).replace(queryParameters: {'page': '$page', 'limit': '100'});
      final response = await _client
          .get(uri, headers: headers)
          .timeout(_timeout);
      if (response.statusCode != 200) {
        throw Exception(
          'Failed to load exam catalog (Status: ${response.statusCode}).',
        );
      }
      final decoded = json.decode(response.body);
      if (decoded is! Map) {
        throw const FormatException('Unexpected exam catalog response format.');
      }

      final dynamic rawList = decoded['exams'] ?? decoded['data'];
      if (rawList is! List) {
        throw const FormatException('Exam catalog response has no exam list.');
      }
      if (rawList.any((row) => row is! Map)) {
        throw const FormatException('Exam catalog contains an invalid exam.');
      }
      if (rawList.isEmpty) {
        break;
      }
      for (final row in rawList.whereType<Map>()) {
        final exam = ExamSummaryModel.fromJson(Map<String, dynamic>.from(row));
        if (exam.id.isNotEmpty) {
          map[exam.id] = exam;
        }
      }

      final pag = decoded['pagination'];
      final totalPages = pag is Map
          ? int.tryParse('${pag['totalPages'] ?? 1}') ?? 1
          : 1;
      if (page >= totalPages) break;
    }
    return map;
  }

  /// Fetches per-student exam attempts from existing `GET /api/admin/students/:id/results`.
  Future<List<StudentExamHistoryItem>> fetchStudentExamHistory(
    String studentId, {
    Map<String, ExamSummaryModel>? examsById,
  }) async {
    final cleanId = studentId.trim();
    if (cleanId.isEmpty) return const [];
    final token = await _tokenResolver();
    if (token == null || token.isEmpty) {
      throw Exception('Admin authentication required. Please log in.');
    }

    final uri = Uri.parse(ApiConstants.adminStudentResults(cleanId));
    final response = await _client
        .get(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            'Authorization': 'Bearer $token',
          },
        )
        .timeout(_timeout);

    if (response.statusCode == 200) {
      final decoded = json.decode(response.body);
      final rawList = (decoded is Map
          ? (decoded['data'] ?? decoded['results'])
          : null);
      if (rawList is List) {
        if (rawList.any((row) => row is! Map)) {
          throw const FormatException(
            'Student exam history contains an invalid attempt.',
          );
        }
        return rawList
            .whereType<Map>()
            .map(
              (row) => StudentExamHistoryItem.tryFromJson(
                Map<String, dynamic>.from(row),
                examsById: examsById,
              ),
            )
            .whereType<StudentExamHistoryItem>()
            .toList();
      }
      throw const FormatException(
        'Student exam history response did not contain a result list.',
      );
    }
    if (response.statusCode == 401) {
      throw Exception('Session expired or unauthorized. Please log in again.');
    }
    throw Exception(
      'Failed to load student exam history (Status: ${response.statusCode}).',
    );
  }
}
