import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:homeopathy/core/constants/api_constants.dart';
import 'package:homeopathy/services/auth_service.dart';

class ExamApiService {
  Future<String?> _getToken() async {
    String? token = await AuthService().getToken();
    if (token == null || token.trim().isEmpty) {
      try {
        final prefs = await SharedPreferences.getInstance();
        token = prefs.getString('admin_token') ??
            prefs.getString('auth_token') ??
            prefs.getString('token');
      } catch (e) {
        debugPrint('[ExamApiService] Error retrieving fallback token: $e');
      }
    }
    return (token != null && token.trim().isNotEmpty) ? token.trim() : null;
  }

  // Extract MCQs from PDF, Image, or Spreadsheet files with automatic field key fallback
  Future<Map<String, dynamic>> extractMcqs(PlatformFile pickedFile) async {
    final candidateKeys = ['document', 'file', 'questionFile'];
    String? lastErrorMsg;

    for (final fieldKey in candidateKeys) {
      try {
        return await _uploadWithKey(pickedFile, fieldKey);
      } catch (e) {
        lastErrorMsg = e.toString().replaceFirst('Exception: ', '');
        if (lastErrorMsg.toLowerCase().contains('unexpected field')) {
          debugPrint(
            '[ExamApiService] Key "$fieldKey" received "Unexpected field". Retrying with next key candidate...',
          );
          continue;
        }
        rethrow;
      }
    }

    throw Exception(lastErrorMsg ?? 'Extraction Failed');
  }

  Future<Map<String, dynamic>> _uploadWithKey(
    PlatformFile pickedFile,
    String fileFieldName,
  ) async {
    final url = Uri.parse(ApiConstants.extractMcqs);
    debugPrint('API URL (POST Multipart): $url');

    String fullFileName = pickedFile.name.trim();
    final String extension = (pickedFile.extension ??
            (fullFileName.contains('.')
                ? fullFileName.split('.').last
                : 'pdf'))
        .toLowerCase();

    if (!fullFileName.toLowerCase().endsWith('.$extension')) {
      fullFileName = '$fullFileName.$extension';
    }

    final bytes = pickedFile.bytes;
    final byteLength = bytes?.length ?? pickedFile.size;

    MediaType getMediaType(String ext) {
      switch (ext) {
        case 'png':
          return MediaType('image', 'png');
        case 'jpg':
        case 'jpeg':
          return MediaType('image', 'jpeg');
        case 'webp':
          return MediaType('image', 'webp');
        case 'csv':
          return MediaType('text', 'csv');
        case 'xlsx':
          return MediaType(
            'application',
            'vnd.openxmlformats-officedocument.spreadsheetml.sheet',
          );
        case 'xls':
          return MediaType('application', 'vnd.ms-excel');
        case 'pdf':
        default:
          return MediaType('application', 'pdf');
      }
    }

    final mediaType = getMediaType(extension);

    debugPrint('========== MULTIPART UPLOAD DETAILS ==========');
    debugPrint('Selected File Name : $fullFileName');
    debugPrint('Extension          : $extension');
    debugPrint('MIME Type          : ${mediaType.mimeType}');
    debugPrint('Byte Length        : $byteLength bytes');
    debugPrint('Field Name         : $fileFieldName');
    debugPrint('Is Flutter Web     : $kIsWeb');
    debugPrint('=============================================');

    try {
      final request = http.MultipartRequest('POST', url);

      // Attach headers
      request.headers['Accept'] = 'application/json';

      final token = await _getToken();
      if (token != null && token.isNotEmpty) {
        request.headers['Authorization'] = 'Bearer $token';
        debugPrint('[ExamApiService] Authorization header attached');
      } else {
        debugPrint('[ExamApiService] WARNING: No token found!');
        throw Exception(
          'Authentication required. Bearer token missing. Please log in again.',
        );
      }

      // Attach file under current candidate field key
      if (kIsWeb || bytes != null) {
        if (bytes == null) {
          throw Exception('File bytes are not available for upload.');
        }
        request.files.add(
          http.MultipartFile.fromBytes(
            fileFieldName,
            bytes,
            filename: fullFileName,
            contentType: mediaType,
          ),
        );
      } else if (!kIsWeb && pickedFile.path != null) {
        request.files.add(
          await http.MultipartFile.fromPath(
            fileFieldName,
            pickedFile.path!,
            filename: fullFileName,
            contentType: mediaType,
          ),
        );
      } else {
        throw Exception('Neither file path nor file bytes are available.');
      }

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      debugPrint('STATUS (POST Multipart): ${streamedResponse.statusCode}');
      debugPrint('RAW RESPONSE (POST Multipart): ${response.body}');

      Map<String, dynamic> responseData = {};
      try {
        if (response.body.isNotEmpty) {
          final decoded = json.decode(response.body);
          if (decoded is Map<String, dynamic>) {
            responseData = decoded;
          }
        }
      } catch (e) {
        debugPrint('Error decoding response JSON: $e');
      }

      if (streamedResponse.statusCode == 401) {
        throw Exception(
          'Authentication required. Session expired or Bearer token missing. Please log in again.',
        );
      }

      if (streamedResponse.statusCode == 403) {
        throw Exception('Access forbidden (403). Admin permissions required.');
      }

      if (streamedResponse.statusCode == 200 ||
          streamedResponse.statusCode == 201) {
        if (responseData['success'] == true ||
            responseData.containsKey('questions') ||
            responseData.containsKey('data')) {
          return responseData;
        } else {
          final errorMessage = responseData['message'] ??
              responseData['error'] ??
              responseData['details'] ??
              'Failed to extract MCQs from file';
          throw Exception(errorMessage.toString());
        }
      } else {
        final errorMessage = responseData['message'] ??
            responseData['error'] ??
            responseData['details'] ??
            (response.body.isNotEmpty
                ? response.body
                : 'Extraction Failed (${streamedResponse.statusCode})');
        throw Exception(errorMessage.toString());
      }
    } catch (e) {
      debugPrint('Error in _uploadWithKey ($fileFieldName): $e');
      rethrow;
    }
  }

  // Save Grand Mock Exam
  Future<Map<String, dynamic>> saveGrandMock({
    required String title,
    String testType = 'grand_mock',
    required double marksPerQuestion,
    double negativeMarks = 0.0,
    required int durationMinutes,
    required int totalQuestions,
    required List<Map<String, dynamic>> questions,
    String? courseId,
    String? moduleId,
  }) async {
    final url = Uri.parse(ApiConstants.grandMock);

    final token = await _getToken();
    if (token == null || token.isEmpty) {
      throw Exception(
        'Authentication required. Bearer token missing. Please log in again.',
      );
    }

    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'Authorization': 'Bearer $token',
    };

    final double normalizedNegativeMark = negativeMarks.abs();
    final String normalizedTestType =
        (testType == 'Course Test' || testType == 'course_test')
            ? 'course_test'
            : 'grand_mock';

    final body = json.encode({
      'title': title,
      'testType': normalizedTestType,
      'marksPerQuestion': marksPerQuestion,
      'negativeMark': normalizedNegativeMark,
      'negativeMarks': normalizedNegativeMark,
      'durationMinutes': durationMinutes,
      'totalQuestions': totalQuestions,
      'questions': questions,
      if (courseId != null && courseId.isNotEmpty) 'courseId': courseId,
      if (courseId != null && courseId.isNotEmpty) 'course': courseId,
      if (moduleId != null && moduleId.isNotEmpty) 'moduleId': moduleId,
      if (moduleId != null && moduleId.isNotEmpty) 'module': moduleId,
    });

    debugPrint('API URL (POST JSON): $url');
    debugPrint('BODY (POST JSON): $body');

    try {
      final response = await http.post(url, headers: headers, body: body);

      debugPrint('STATUS (POST JSON): ${response.statusCode}');
      debugPrint('RAW RESPONSE (POST JSON): ${response.body}');

      Map<String, dynamic> responseData = {};
      try {
        if (response.body.isNotEmpty) {
          final decoded = json.decode(response.body);
          if (decoded is Map<String, dynamic>) {
            responseData = decoded;
          }
        }
      } catch (e) {
        debugPrint('Error parsing saveGrandMock response: $e');
      }

      if (response.statusCode == 401) {
        throw Exception(
          'Authentication required. Session expired or Bearer token missing. Please log in again.',
        );
      }

      if (response.statusCode == 403) {
        throw Exception('Access forbidden (403). Admin permissions required.');
      }

      if (response.statusCode == 200 || response.statusCode == 201) {
        if (responseData.isNotEmpty && responseData['success'] == false) {
          final msg = responseData['message'] ??
              responseData['error'] ??
              'Failed to save exam';
          throw Exception(msg);
        }
        return responseData;
      } else {
        final errorMessage = responseData['message'] ??
            responseData['error'] ??
            (response.body.isNotEmpty
                ? response.body
                : 'Server error (${response.statusCode})');
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('Error in saveGrandMock: $e');
      rethrow;
    }
  }
}
