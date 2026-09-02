import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:homeopathy/core/constants/api_constants.dart';
import 'package:homeopathy/services/auth_service.dart';

class ExamApiService {
  Future<String?> _getToken() async {
    return await AuthService().getToken();
  }

  // Extract MCQs from PDF, Image, or Spreadsheet files
  Future<Map<String, dynamic>> extractMcqs(PlatformFile pickedFile) async {
    final url = Uri.parse(ApiConstants.extractMcqs);
    debugPrint('API URL (POST Multipart): $url');

    final String fileName = pickedFile.name;
    final String extension = (pickedFile.extension ??
        (fileName.contains('.') ? fileName.split('.').last : 'pdf')).toLowerCase();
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
          return MediaType('application', 'vnd.openxmlformats-officedocument.spreadsheetml.sheet');
        case 'xls':
          return MediaType('application', 'vnd.ms-excel');
        case 'pdf':
        default:
          return MediaType('application', 'pdf');
      }
    }

    final mediaType = getMediaType(extension);

    debugPrint('========== MULTIPART UPLOAD DETAILS ==========');
    debugPrint('Selected File Name : $fileName');
    debugPrint('Extension          : $extension');
    debugPrint('MIME Type          : ${mediaType.mimeType}');
    debugPrint('Byte Length        : $byteLength bytes');
    debugPrint('Is Flutter Web     : $kIsWeb');
    debugPrint('=============================================');

    try {
      final request = http.MultipartRequest('POST', url);

      final token = await _getToken();
      if (token != null && token.isNotEmpty) {
        request.headers['Authorization'] = 'Bearer $token';
        debugPrint('[ExamApiService] Authorization header attached (token length: ${token.length})');
      } else {
        debugPrint('[ExamApiService] WARNING: No token found — Authorization header will be missing!');
      }

      if (kIsWeb || bytes != null) {
        if (bytes == null) {
          throw Exception('File bytes are not available for upload.');
        }
        // Attach file bytes under 'file' and 'pdf' fields for backend compatibility
        request.files.add(
          http.MultipartFile.fromBytes(
            'file',
            bytes,
            filename: fileName,
            contentType: mediaType,
          ),
        );
        request.files.add(
          http.MultipartFile.fromBytes(
            'pdf',
            bytes,
            filename: fileName,
            contentType: mediaType,
          ),
        );
      } else {
        if (pickedFile.path != null) {
          request.files.add(
            await http.MultipartFile.fromPath(
              'file',
              pickedFile.path!,
              filename: fileName,
              contentType: mediaType,
            ),
          );
          request.files.add(
            await http.MultipartFile.fromPath(
              'pdf',
              pickedFile.path!,
              filename: fileName,
              contentType: mediaType,
            ),
          );
        } else {
          throw Exception('Neither file path nor file bytes are available.');
        }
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

      if (streamedResponse.statusCode == 200 || streamedResponse.statusCode == 201) {
        if (responseData['success'] == true ||
            responseData.containsKey('questions') ||
            responseData.containsKey('data')) {
          return responseData;
        } else {
          final errorMessage = responseData['message'] ??
              responseData['error'] ??
              'Failed to extract MCQs from file';
          throw Exception(errorMessage);
        }
      } else {
        final errorMessage = responseData['message'] ??
            responseData['error'] ??
            (response.body.isNotEmpty
                ? response.body
                : 'Server error (${streamedResponse.statusCode})');
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('Error in extractMcqs: $e');
      rethrow;
    }
  }

  // Save Grand Mock Exam
  Future<Map<String, dynamic>> saveGrandMock({
    required String title,
    required double marksPerQuestion,
    double negativeMarks = 0.0,
    required int durationMinutes,
    required int totalQuestions,
    required List<Map<String, dynamic>> questions,
  }) async {
    final url = Uri.parse(ApiConstants.grandMock);

    final token = await _getToken();
    final headers = {
      'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };

    final double normalizedNegativeMark = negativeMarks.abs();

    final body = json.encode({
      'title': title,
      'marksPerQuestion': marksPerQuestion,
      'negativeMark': normalizedNegativeMark,
      'negativeMarks': normalizedNegativeMark,
      'durationMinutes': durationMinutes,
      'totalQuestions': totalQuestions,
      'questions': questions,
    });

    debugPrint('API URL (POST JSON): $url');
    debugPrint('BODY (POST JSON): $body');

    try {
      final response = await http.post(
        url,
        headers: headers,
        body: body,
      );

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
