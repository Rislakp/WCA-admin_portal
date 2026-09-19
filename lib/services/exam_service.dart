import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:homeopathy/core/constants/api_constants.dart';
import 'package:homeopathy/models/exam_detail_model.dart';
import 'package:homeopathy/models/exam_summary_model.dart';
import 'package:homeopathy/services/auth_service.dart';

/// Service responsible for managing exam API requests.
class ExamService {
  static String get _grandMockBaseUrl => ApiConstants.grandMock;

  /// Timeout for all requests. 50 s covers Render cold-start (~30-45 s).
  static const Duration _timeout = Duration(seconds: 50);

  /// Retrieves authorization headers with Bearer token, with SharedPreferences fallback.
  Future<Map<String, String>> _getAuthHeaders() async {
    String? token = await AuthService().getToken();
    if (token == null || token.trim().isEmpty) {
      try {
        final prefs = await SharedPreferences.getInstance();
        token = prefs.getString('admin_token') ??
            prefs.getString('auth_token') ??
            prefs.getString('token');
      } catch (e) {
        debugPrint('[ExamService] Error retrieving fallback token: $e');
      }
    }

    final String? cleanToken =
        (token != null && token.trim().isNotEmpty) ? token.trim() : null;

    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (cleanToken != null) 'Authorization': 'Bearer $cleanToken',
    };
  }

  /// Fetches the list of all created Grand Mock exams.
  ///
  /// Includes Authorization header with Bearer token.
  /// Throws an [Exception] if token is missing, status is 401/403/non-200,
  /// or if a network error occurs.
  Future<List<ExamSummaryModel>> getGrandMockExams({String? testType}) async {
    final String cleanType = testType?.trim().toLowerCase() ?? '';
    final bool isCourseQuery = cleanType == 'course_test' || cleanType == 'course test' || cleanType == 'course';
    final bool isGrandMockQuery = cleanType == 'grand_mock' || cleanType == 'grand mock test' || cleanType == 'grand mock';

    // Route dynamically:
    // When querying all exams (admin test history overview) or course tests, target ApiConstants.exams (/api/exams).
    // When explicitly querying grand mocks, target ApiConstants.grandMock (/api/exams/grand-mock).
    final String targetEndpoint = isGrandMockQuery
        ? ApiConstants.grandMock
        : ApiConstants.exams;

    Uri url = Uri.parse(targetEndpoint);
    if (isCourseQuery) {
      url = url.replace(queryParameters: {'testType': 'course_test'});
    } else if (isGrandMockQuery) {
      url = url.replace(queryParameters: {'testType': 'grand_mock'});
    }

    final Map<String, String> headers = await _getAuthHeaders();

    if (!headers.containsKey('Authorization')) {
      throw Exception(
        'Authentication required. Bearer token missing. Please log in again.',
      );
    }

    try {
      final response = await http.get(url, headers: headers).timeout(_timeout);

      Map<String, dynamic> responseData = {};
      if (response.body.isNotEmpty) {
        try {
          final decoded = json.decode(response.body);
          if (decoded is Map<String, dynamic>) {
            responseData = decoded;
          }
        } catch (e) {
          debugPrint('JSON decode error in getGrandMockExams: $e');
        }
      }

      if (response.statusCode == 401) {
        throw Exception(
          'Authentication required. Session expired or Bearer token missing. Please log in again.',
        );
      }

      if (response.statusCode == 403) {
        throw Exception('Access forbidden (403). Admin permissions required.');
      }

      if (response.statusCode == 200) {
        final bool isSuccess = responseData['success'] == true;
        if (isSuccess && responseData['data'] is List) {
          final List<dynamic> dataList = responseData['data'] as List<dynamic>;
          return dataList
              .map(
                (item) =>
                    ExamSummaryModel.fromJson(item as Map<String, dynamic>),
              )
              .toList();
        } else if (responseData['data'] is List) {
          final List<dynamic> dataList = responseData['data'] as List<dynamic>;
          return dataList
              .map(
                (item) =>
                    ExamSummaryModel.fromJson(item as Map<String, dynamic>),
              )
              .toList();
        } else {
          final String errorMessage = responseData['message'] as String? ??
              'Failed to fetch Grand Mock exams.';
          throw Exception(errorMessage);
        }
      } else {
        final String errorMessage = responseData['message'] as String? ??
            responseData['error'] as String? ??
            'Failed to fetch Grand Mock exams (Status: ${response.statusCode}).';
        throw Exception(errorMessage);
      }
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
  /// Includes Authorization header with Bearer token.
  Future<ExamDetailModel> getExamDetailsById(String id) async {
    final Uri url = Uri.parse('$_grandMockBaseUrl/$id');
    final Map<String, String> headers = await _getAuthHeaders();

    if (!headers.containsKey('Authorization')) {
      throw Exception(
        'Authentication required. Bearer token missing. Please log in again.',
      );
    }

    try {
      final response = await http.get(url, headers: headers).timeout(_timeout);

      Map<String, dynamic> responseData = {};
      if (response.body.isNotEmpty) {
        try {
          final decoded = json.decode(response.body);
          if (decoded is Map<String, dynamic>) {
            responseData = decoded;
          }
        } catch (e) {
          debugPrint('JSON decode error in getExamDetailsById: $e');
        }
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
            final String message = responseData['message'] as String? ??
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
          final String message = responseData['message'] as String? ??
              'Grand Mock Exam not found.';
          throw Exception(message);

        case 500:
          final String message = responseData['message'] as String? ??
              'Failed to fetch Grand Mock Exam details.';
          throw Exception(message);

        default:
          final String message = responseData['message'] as String? ??
              responseData['error'] as String? ??
              'Server returned error code: ${response.statusCode}';
          throw Exception(message);
      }
    } on SocketException {
      throw Exception(
        'Unable to connect to the server. Please check your internet connection.',
      );
    } on TimeoutException {
      throw Exception(
        'The server is taking too long to respond. Please try again.',
      );
    } catch (e) {
      debugPrint('Error in ExamService.getExamDetailsById: $e');
      rethrow;
    }
  }

  /// Deletes a Grand Mock Exam by ID.
  ///
  /// Throws an [Exception] if deletion fails or if a network error occurs.
  Future<bool> deleteExam(String id) async {
    final Uri url = Uri.parse('$_grandMockBaseUrl/$id');
    final Map<String, String> headers = await _getAuthHeaders();

    if (!headers.containsKey('Authorization')) {
      throw Exception(
        'Authentication required. Bearer token missing. Please log in again.',
      );
    }

    debugPrint('API URL (DELETE Exam): $url');

    try {
      final response =
          await http.delete(url, headers: headers).timeout(_timeout);

      debugPrint('STATUS (DELETE Exam): ${response.statusCode}');
      debugPrint('RESPONSE (DELETE Exam): ${response.body}');

      Map<String, dynamic> responseData = {};
      if (response.body.isNotEmpty) {
        try {
          final decoded = json.decode(response.body);
          if (decoded is Map<String, dynamic>) {
            responseData = decoded;
          }
        } catch (e) {
          debugPrint('JSON decode error in deleteExam: $e');
        }
      }

      if (response.statusCode == 401) {
        throw Exception(
          'Authentication required. Session expired or Bearer token missing. Please log in again.',
        );
      }

      if (response.statusCode == 403) {
        throw Exception('Access forbidden (403). Admin permissions required.');
      }

      if (response.statusCode == 200 || response.statusCode == 204) {
        if (responseData.isNotEmpty && responseData['success'] == false) {
          final String errorMessage = responseData['message'] as String? ??
              'Failed to delete Grand Mock exam.';
          throw Exception(errorMessage);
        }
        return true;
      } else {
        final String errorMessage = responseData['message'] as String? ??
            responseData['error'] as String? ??
            'Failed to delete test (Status: ${response.statusCode}).';
        throw Exception(errorMessage);
      }
    } on SocketException {
      throw Exception(
        'Unable to connect to the server. Please check your internet connection.',
      );
    } on TimeoutException {
      throw Exception(
        'The server is taking too long to respond. Please try again.',
      );
    } catch (e) {
      debugPrint('Error in ExamService.deleteExam: $e');
      rethrow;
    }
  }
}
