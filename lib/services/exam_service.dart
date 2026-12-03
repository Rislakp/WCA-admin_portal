import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:homeopathy/core/constants/api_constants.dart';
import 'package:homeopathy/models/exam_detail_model.dart';
import 'package:homeopathy/models/exam_summary_model.dart';
import 'package:homeopathy/models/pagination_meta.dart';
import 'package:homeopathy/services/auth_service.dart';
import 'package:homeopathy/admin/models/academic_exam_result_model.dart';

/// Service responsible for managing exam API requests.
class ExamService {
  final http.Client? client;
  final String? _authTokenOverride;

  ExamService({this.client, String? authToken})
    : _authTokenOverride = authToken;

  static String get _grandMockBaseUrl => ApiConstants.grandMock;

  /// Timeout for all requests. 15s covers standard network delay while preventing UI freeze.
  static const Duration _timeout = Duration(seconds: 15);

  static final Map<String, Future<List<ExamSummaryModel>>> _inFlightExams = {};
  static final Map<String, List<ExamSummaryModel>> _cachedExams = {};
  static final Map<String, DateTime> _cachedExamsTime = {};
  static final Map<String, Future<ExamDetailModel>> _inFlightDetails = {};

  static void invalidateCache() {
    _cachedExams.clear();
    _cachedExamsTime.clear();
  }

  /// Retrieves authorization headers with Bearer token, with SharedPreferences fallback.
  Future<Map<String, String>> _getAuthHeaders() async {
    final tokenOverride = _authTokenOverride;
    if (tokenOverride != null && tokenOverride.trim().isNotEmpty) {
      return {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Authorization': 'Bearer ${tokenOverride.trim()}',
      };
    }
    String? token = await AuthService().getToken();
    if (token == null || token.trim().isEmpty) {
      try {
        final prefs = await SharedPreferences.getInstance();
        token =
            prefs.getString('admin_token') ??
            prefs.getString('auth_token') ??
            prefs.getString('token');
      } catch (e) {
        debugPrint('[ExamService] Error retrieving fallback token: $e');
      }
    }

    final String? cleanToken = (token != null && token.trim().isNotEmpty)
        ? token.trim()
        : null;

    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (cleanToken != null) 'Authorization': 'Bearer $cleanToken',
    };
  }

  /// Fetches the list of all created Grand Mock exams with in-flight deduplication and caching.
  Future<List<ExamSummaryModel>> getGrandMockExams({
    String? testType,
    bool forceRefresh = false,
  }) async {
    final String cleanType = testType?.trim().toLowerCase() ?? '';
    final String cacheKey = cleanType;

    if (!forceRefresh && _cachedExams.containsKey(cacheKey)) {
      final cacheTime = _cachedExamsTime[cacheKey];
      if (cacheTime != null &&
          DateTime.now().difference(cacheTime).inSeconds < 60) {
        return List<ExamSummaryModel>.from(_cachedExams[cacheKey]!);
      }
    }

    if (_inFlightExams.containsKey(cacheKey)) {
      debugPrint(
        '[ExamService] Deduplicating in-flight getGrandMockExams request: $cacheKey',
      );
      return _inFlightExams[cacheKey]!;
    }

    final future = _loadGrandMockExamsInternal(cleanType);
    _inFlightExams[cacheKey] = future;
    try {
      final result = await future;
      _cachedExams[cacheKey] = result;
      _cachedExamsTime[cacheKey] = DateTime.now();
      return result;
    } finally {
      _inFlightExams.remove(cacheKey);
    }
  }

  Future<List<ExamSummaryModel>> _loadGrandMockExamsInternal(
    String cleanType,
  ) async {
    final bool isCourseQuery =
        cleanType == 'course_test' ||
        cleanType == 'course test' ||
        cleanType == 'course';
    final bool isGrandMockQuery =
        cleanType == 'grand_mock' ||
        cleanType == 'grand mock test' ||
        cleanType == 'grand mock';

    // Route dynamically:
    // When querying all exams (admin test history overview) or course tests, target ApiConstants.exams (/api/exams).
    // When explicitly querying grand mocks, target ApiConstants.grandMock (/api/exams/grand-mock).
    final String targetEndpoint = isGrandMockQuery
        ? ApiConstants.grandMock
        : ApiConstants.exams;

    final queryParams = <String, String>{};
    if (isCourseQuery) {
      queryParams['testType'] = 'course_test';
    } else if (isGrandMockQuery) {
      queryParams['testType'] = 'grand_mock';
    }

    final Map<String, String> headers = await _getAuthHeaders();

    if (!headers.containsKey('Authorization')) {
      throw Exception('Please log in first. Your session may have expired.');
    }

    try {
      final results = <ExamSummaryModel>[];
      var page = 1;
      var totalPages = 1;
      while (page <= totalPages) {
        final url = Uri.parse(targetEndpoint).replace(
          queryParameters: {...queryParams, 'page': '$page', 'limit': '100'},
        );
        final clientGet = client?.get ?? http.get;
        final response = await clientGet(
          url,
          headers: headers,
        ).timeout(_timeout);

        Map<String, dynamic> responseData = {};
        if (response.body.isNotEmpty) {
          final decoded = json.decode(response.body);
          if (decoded is Map<String, dynamic>) {
            responseData = decoded;
          } else if (response.statusCode == 200) {
            throw const FormatException(
              'Unexpected exam catalog response format.',
            );
          }
        }

        if (response.statusCode == 401) {
          throw Exception(
            'Authentication required. Session expired or Bearer token missing. Please log in again.',
          );
        }
        if (response.statusCode == 403) {
          throw Exception(
            'Access forbidden (403). Admin permissions required.',
          );
        }
        if (response.statusCode != 200) {
          final status = response.statusCode;
          final fallbackMsg = status == 502
              ? 'Backend service is temporarily unavailable (502 Bad Gateway). The server may be restarting. Please retry in a moment.'
              : status == 503
              ? 'Backend service is temporarily unavailable (503 Service Unavailable). Please retry shortly.'
              : status == 504
              ? 'Gateway timeout (504). The backend server took too long to respond. Please retry.'
              : status == 429
              ? 'Too many requests (429). Please retry in a moment.'
              : 'Failed to fetch Grand Mock exams (Status: $status).';
          throw Exception(
            responseData['message'] as String? ??
                responseData['error'] as String? ??
                fallbackMsg,
          );
        }

        final rawExams = responseData['data'] ?? responseData['exams'];
        if (rawExams is! List) {
          throw Exception(
            responseData['message'] as String? ??
                'Failed to fetch Grand Mock exams.',
          );
        }
        results.addAll(
          rawExams.whereType<Map>().map(
            (item) =>
                ExamSummaryModel.fromJson(Map<String, dynamic>.from(item)),
          ),
        );

        final pagination = responseData['pagination'];
        totalPages = pagination is Map
            ? int.tryParse('${pagination['totalPages'] ?? 1}') ?? 1
            : 1;
        if (page < totalPages && rawExams.isEmpty) {
          throw StateError(
            'The exam catalog reported another page but returned no exams.',
          );
        }
        page++;
      }
      return results;
    } on SocketException {
      throw Exception(
        'Unable to connect to the server. Please check your internet connection.',
      );
    } on TimeoutException {
      throw Exception(
        'The server is taking too long to respond. '
        'This usually means the backend is starting up — please wait a moment and retry.',
      );
    } catch (e) {
      debugPrint('Error in ExamService.getGrandMockExams: $e');
      rethrow;
    }
  }

  /// Fetches the complete details and questions for a specific Grand Mock exam by its [id].
  ///
  Future<ExamDetailModel> getExamDetailsById(String id) {
    final cleanId = id.trim();
    if (_inFlightDetails.containsKey(cleanId)) {
      debugPrint(
        '[ExamService] Deduplicating in-flight getExamDetailsById: $cleanId',
      );
      return _inFlightDetails[cleanId]!;
    }
    final future = _loadExamDetailsByIdInternal(cleanId);
    _inFlightDetails[cleanId] = future;
    return future.whenComplete(() {
      _inFlightDetails.remove(cleanId);
    });
  }

  /// Fetches result rows scoped to a single academic exam for Admin Test History.
  Future<AdminExamResultsResponse> getAdminExamResults(
    String examId, {
    int page = 1,
    int limit = 20,
    String search = '',
  }) async {
    final cleanExamId = examId.trim();
    if (cleanExamId.isEmpty) {
      throw ArgumentError.value(examId, 'examId', 'Must not be empty');
    }

    final queryParams = {
      'page': '$page',
      'limit': '$limit',
      if (search.trim().isNotEmpty) 'search': search.trim(),
    };

    final candidateUrls = [
      Uri.parse(
        ApiConstants.adminExamResults(cleanExamId),
      ).replace(queryParameters: queryParams),
      Uri.parse(
        ApiConstants.adminExamResultsAlt(cleanExamId),
      ).replace(queryParameters: queryParams),
    ];
    final headers = await _getAuthHeaders();
    if (!headers.containsKey('Authorization')) {
      throw Exception('Please log in first. Your session may have expired.');
    }

    http.Response? lastResponse;
    dynamic lastDecoded;

    for (var i = 0; i < candidateUrls.length; i++) {
      final url = candidateUrls[i];
      try {
        final clientGet = client?.get ?? http.get;
        final response = await clientGet(
          url,
          headers: headers,
        ).timeout(_timeout);
        lastResponse = response;

        dynamic decoded;
        if (response.body.isNotEmpty) {
          try {
            decoded = json.decode(response.body);
          } catch (_) {
            decoded = null;
          }
        }
        lastDecoded = decoded;

        if (response.statusCode == 200) {
          List<dynamic>? rows;
          dynamic paginationData;
          int? total;
          int? studentsAttended;
          int? totalAttempts;
          int? totalQuestions;
          int? durationMinutes;
          String? examTitle;
          String? examTestType;
          String? examStatus;

          if (decoded is List) {
            rows = decoded;
          } else if (decoded is Map) {
            total = _parseSafeInt(decoded['total'] ?? decoded['count']);
            studentsAttended = _parseSafeInt(
              decoded['studentsAttended'] ??
                  decoded['students_attended'] ??
                  decoded['attended'],
            );
            totalAttempts = _parseSafeInt(
              decoded['totalAttempts'] ??
                  decoded['total_attempts'] ??
                  decoded['attempts'] ??
                  decoded['total'],
            );
            totalQuestions = _parseSafeInt(
              decoded['totalQuestions'] ?? decoded['total_questions'],
            );
            durationMinutes = _parseSafeInt(
              decoded['durationMinutes'] ??
                  decoded['duration_minutes'] ??
                  decoded['duration'],
            );

            final examObj = decoded['exam'];
            if (examObj is Map) {
              examTitle = examObj['title']?.toString();
              examTestType =
                  examObj['testType']?.toString() ??
                  examObj['type']?.toString();
              examStatus = examObj['status']?.toString();
              totalQuestions ??= _parseSafeInt(
                examObj['totalQuestions'] ?? examObj['total_questions'],
              );
              durationMinutes ??= _parseSafeInt(
                examObj['durationMinutes'] ??
                    examObj['duration_minutes'] ??
                    examObj['duration'],
              );
              studentsAttended ??= _parseSafeInt(
                examObj['studentsAttended'] ?? examObj['students_attended'],
              );
            }

            final data = decoded['data'];
            paginationData = decoded['pagination'] ?? decoded['meta'];
            if (data is List) {
              rows = data;
            } else if (decoded['results'] is List) {
              rows = decoded['results'] as List<dynamic>;
            } else if (decoded['students'] is List) {
              rows = decoded['students'] as List<dynamic>;
            } else if (data is Map) {
              paginationData ??= data['pagination'] ?? data['meta'];
              if (data['results'] is List) {
                rows = data['results'] as List<dynamic>;
              } else if (data['items'] is List) {
                rows = data['items'] as List<dynamic>;
              } else if (data['students'] is List) {
                rows = data['students'] as List<dynamic>;
              }
            }
            rows ??= decoded['items'] is List
                ? decoded['items'] as List<dynamic>
                : null;
          }

          if (rows == null) {
            throw Exception(
              'The exam results response did not contain a result list.',
            );
          }

          final results = rows
              .whereType<Map>()
              .map(
                (row) => AcademicExamResultModel.fromJson(
                  Map<String, dynamic>.from(row),
                ),
              )
              .toList();
          return AdminExamResultsResponse(
            data: results,
            pagination: PaginationMeta.fromJson(
              paginationData,
              defaultLimit: limit,
              fallbackTotal: total ?? results.length,
            ),
            total: total,
            studentsAttended: studentsAttended,
            totalAttempts: totalAttempts,
            totalQuestions: totalQuestions,
            durationMinutes: durationMinutes,
            examTitle: examTitle,
            examTestType: examTestType,
            examStatus: examStatus,
            rawResponse: decoded is Map
                ? Map<String, dynamic>.from(decoded)
                : null,
          );
        } else if (response.statusCode == 404 && i + 1 < candidateUrls.length) {
          // Fall back to alternative candidate route if primary is 404
          continue;
        } else {
          break;
        }
      } on SocketException {
        throw Exception(
          'Unable to connect to the server. Please check your internet connection.',
        );
      } on TimeoutException {
        throw Exception(
          'The server is taking too long to respond. Please retry.',
        );
      }
    }

    if (lastResponse == null) {
      throw Exception(
        'Unable to fetch exam results. Please check your internet connection.',
      );
    }

    if (lastResponse.statusCode == 401) {
      throw Exception('Please log in first. Your session may have expired.');
    }

    if (lastResponse.statusCode == 403) {
      throw Exception(
        'Access forbidden (403). Admin permissions required to view results.',
      );
    }

    if (lastResponse.statusCode == 404) {
      final responseMap = lastDecoded is Map ? lastDecoded : const {};
      final serverMsg = (responseMap['message'] ?? responseMap['error'])
          ?.toString();
      if (serverMsg != null &&
          serverMsg.toLowerCase().contains('academic exam not found')) {
        throw Exception(
          'Academic exam not found. The exam may have been removed.',
        );
      }
      throw Exception('Exam results not found for this test.');
    }

    if (lastResponse.statusCode >= 500) {
      final status = lastResponse.statusCode;
      if (status == 502) {
        throw Exception(
          'Backend service is temporarily unavailable (502 Bad Gateway). Please retry in a moment.',
        );
      } else if (status == 503) {
        throw Exception(
          'Backend service is temporarily unavailable (503 Service Unavailable). Please retry shortly.',
        );
      } else if (status == 504) {
        throw Exception(
          'Gateway timeout (504). The server took too long to respond. Please retry.',
        );
      }
      throw Exception('Server error ($status). Please try again later.');
    }

    final responseMap = lastDecoded is Map ? lastDecoded : const {};
    final message =
        responseMap['message']?.toString() ??
        responseMap['error']?.toString() ??
        'Failed to fetch exam results (Status: ${lastResponse.statusCode}).';
    throw Exception(message);
  }

  Future<ExamDetailModel> _loadExamDetailsByIdInternal(String id) async {
    final Map<String, String> headers = await _getAuthHeaders();

    if (!headers.containsKey('Authorization')) {
      throw Exception('Please log in first. Your session may have expired.');
    }

    final candidateUrls = [
      Uri.parse('$_grandMockBaseUrl/$id'),
      Uri.parse('${ApiConstants.exams}/$id'),
    ];

    http.Response? response;
    Map<String, dynamic> responseData = {};

    for (final url in candidateUrls) {
      try {
        final res = await http.get(url, headers: headers).timeout(_timeout);
        response = res;

        responseData = {};
        if (res.body.isNotEmpty) {
          try {
            final decoded = json.decode(res.body);
            if (decoded is Map<String, dynamic>) {
              responseData = decoded;
            }
          } catch (e) {
            debugPrint('JSON decode error in getExamDetailsById: $e');
          }
        }

        if (res.statusCode == 200) {
          final bool isSuccess = responseData['success'] == true;
          if ((isSuccess || responseData['data'] != null) &&
              responseData['data'] is Map) {
            return ExamDetailModel.fromJson(
              responseData['data'] as Map<String, dynamic>,
            );
          } else if (responseData.containsKey('questions')) {
            return ExamDetailModel.fromJson(responseData);
          }
        } else if (res.statusCode == 404) {
          continue;
        } else {
          break;
        }
      } on SocketException {
        rethrow;
      } on TimeoutException {
        rethrow;
      } catch (e) {
        debugPrint('Error fetching exam details from $url: $e');
      }
    }

    if (response == null) {
      throw Exception('Failed to fetch Grand Mock Exam details.');
    }

    switch (response.statusCode) {
      case 200:
        final bool isSuccess = responseData['success'] == true;
        if ((isSuccess || responseData['data'] != null) &&
            responseData['data'] is Map) {
          return ExamDetailModel.fromJson(
            responseData['data'] as Map<String, dynamic>,
          );
        } else if (responseData.containsKey('questions')) {
          return ExamDetailModel.fromJson(responseData);
        } else {
          final String message =
              responseData['message'] as String? ??
              'Failed to parse Grand Mock Exam details.';
          throw Exception(message);
        }

      case 401:
        throw Exception(
          'Authentication required. Session expired or Bearer token missing. Please log in again.',
        );

      case 403:
        throw Exception('Access forbidden (403). Admin permissions required.');

      case 400:
        final String message =
            responseData['message'] as String? ?? 'Invalid Exam ID format.';
        throw Exception(message);

      case 404:
        final String message =
            responseData['message'] as String? ?? 'Grand Mock Exam not found.';
        throw Exception(message);

      case 500:
        final String message =
            responseData['message'] as String? ??
            'Failed to fetch Grand Mock Exam details.';
        throw Exception(message);

      default:
        final status = response.statusCode;
        final String fallbackMsg = status == 502
            ? 'Backend service is temporarily unavailable (502 Bad Gateway). The server may be restarting. Please retry in a moment.'
            : status == 503
            ? 'Backend service is temporarily unavailable (503 Service Unavailable). Please retry shortly.'
            : status == 504
            ? 'Gateway timeout (504). The backend server took too long to respond. Please retry.'
            : status == 429
            ? 'Too many requests (429). Please retry in a moment.'
            : 'Server returned error code: $status';
        final String message =
            responseData['message'] as String? ??
            responseData['error'] as String? ??
            fallbackMsg;
        throw Exception(message);
    }
  }

  /// Deletes a Grand Mock Exam by ID.
  ///
  /// Throws an [Exception] if deletion fails or if a network error occurs.
  Future<bool> deleteExam(String id) async {
    final Map<String, String> headers = await _getAuthHeaders();

    if (!headers.containsKey('Authorization')) {
      throw Exception('Please log in first. Your session may have expired.');
    }

    final candidateUrls = [
      Uri.parse('$_grandMockBaseUrl/$id'),
      Uri.parse('${ApiConstants.exams}/$id'),
    ];

    http.Response? response;
    Map<String, dynamic> responseData = {};

    for (final url in candidateUrls) {
      debugPrint('API URL (DELETE Exam): $url');
      try {
        final res = await http.delete(url, headers: headers).timeout(_timeout);
        response = res;

        responseData = {};
        if (res.body.isNotEmpty) {
          try {
            final decoded = json.decode(res.body);
            if (decoded is Map<String, dynamic>) {
              responseData = decoded;
            }
          } catch (e) {
            debugPrint('JSON decode error in deleteExam: $e');
          }
        }

        if (res.statusCode == 200 || res.statusCode == 204) {
          if (responseData.isNotEmpty && responseData['success'] == false) {
            final String errorMessage =
                responseData['message'] as String? ??
                'Failed to delete Grand Mock exam.';
            throw Exception(errorMessage);
          }
          return true;
        } else if (res.statusCode == 404) {
          continue;
        } else {
          break;
        }
      } on SocketException {
        rethrow;
      } on TimeoutException {
        rethrow;
      } catch (e) {
        debugPrint('Error deleting exam via $url: $e');
      }
    }

    if (response == null) {
      throw Exception('Failed to delete test.');
    }

    if (response.statusCode == 401) {
      throw Exception(
        'Authentication required. Session expired or Bearer token missing. Please log in again.',
      );
    }

    if (response.statusCode == 403) {
      throw Exception('Access forbidden (403). Admin permissions required.');
    }

    final String errorMessage =
        responseData['message'] as String? ??
        responseData['error'] as String? ??
        'Failed to delete test (Status: ${response.statusCode}).';
    throw Exception(errorMessage);
  }

  static int? _parseSafeInt(dynamic val) {
    if (val == null) return null;
    if (val is int) return val;
    if (val is num) return val.toInt();
    return int.tryParse(val.toString().trim());
  }
}
