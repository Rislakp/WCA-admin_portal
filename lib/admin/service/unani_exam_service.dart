import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:homeopathy/core/constants/api_constants.dart';
import 'package:homeopathy/services/auth_service.dart';
import 'package:homeopathy/admin/screens/unani/test_history/models/unani_test_history_model.dart';
import 'package:homeopathy/admin/screens/unani/test_history/models/unani_test_detail_model.dart';
import 'package:homeopathy/admin/screens/unani/test_history/models/unani_rank_model.dart';
import 'package:homeopathy/services/cloudinary_upload_service.dart';
import 'package:homeopathy/services/exam_browser_upload_transport.dart';

class UnaniExamServiceException implements Exception {
  final String message;
  final int? statusCode;
  final dynamic responseData;

  const UnaniExamServiceException(
    this.message, {
    this.statusCode,
    this.responseData,
  });

  @override
  String toString() => message;
}

class UnaniExamService {
  static const Duration _timeout = Duration(seconds: 50);
  static const int maxUploadBytes = 15 * 1024 * 1024;
  static const List<String> supportedExtractionExtensions = <String>[
    'pdf',
    'docx',
    'txt',
    'png',
    'jpg',
    'jpeg',
    'webp',
    'csv',
    'xlsx',
    'xls',
  ];
  static String? _authTokenOverride;

  final http.Client? _injectedClient;
  final BrowserMultipartUploadTransport? _browserUploadTransport;
  final bool _useBrowserUploadTransport;

  UnaniExamService({
    http.Client? client,
    BrowserMultipartUploadTransport? browserUploadTransport,
    bool? useBrowserUploadTransport,
  }) : _injectedClient = client,
       _browserUploadTransport =
           browserUploadTransport ?? createBrowserMultipartUploadTransport(),
       _useBrowserUploadTransport = useBrowserUploadTransport ?? kIsWeb;

  Future<http.Response> _get(Uri url, Map<String, String> headers) {
    final client = _injectedClient;
    final future = client != null
        ? client.get(url, headers: headers)
        : http.get(url, headers: headers);
    return future.timeout(_timeout);
  }

  Future<http.Response> _post(
    Uri url,
    Map<String, String> headers,
    Object body,
  ) {
    final client = _injectedClient;
    final future = client != null
        ? client.post(url, headers: headers, body: body)
        : http.post(url, headers: headers, body: body);
    return future.timeout(_timeout);
  }

  /// Optional override for testing or manual token provisioning
  static void setAuthToken(String? token) {
    _authTokenOverride = token;
  }

  /// Standardized network logging for Unani Admin Exam operations.
  /// Never prints Authorization token.
  void _logNetwork(String method, Uri url, int statusCode, String responseBody) {
    debugPrint('[UNANI ADMIN EXAM]\nMETHOD: $method\nURL: $url\nSTATUS: $statusCode\nRESPONSE: $responseBody');
  }

  /// Retrieves authorization headers with Bearer token.
  Future<Map<String, String>> _getAuthHeaders() async {
    String? token = _authTokenOverride;
    if (token != null && token.trim().isNotEmpty) {
      return {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Authorization': 'Bearer ${token.trim()}',
      };
    }

    try {
      token = await AuthService().getAdminToken();
      token ??= await AuthService().getToken();
    } catch (e) {
      debugPrint('[UnaniExamService] Token lookup note: $e');
    }

    if (token == null || token.trim().isEmpty) {
      try {
        final prefs = await SharedPreferences.getInstance();
        token = prefs.getString('admin_token') ??
            prefs.getString('auth_token') ??
            prefs.getString('token');
      } catch (e) {
        debugPrint('[UnaniExamService] Fallback token note: $e');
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

  /// Handles common HTTP status codes and parses errors into [UnaniExamServiceException].
  void _handleHttpError(http.Response response, String actionDescription) {
    dynamic decoded;
    try {
      decoded = json.decode(response.body);
    } catch (_) {
      decoded = null;
    }

    final String? serverMsg = (decoded is Map)
        ? (decoded['message'] ?? decoded['error'] ?? decoded['msg'])?.toString()
        : null;

    switch (response.statusCode) {
      case 401:
        throw UnaniExamServiceException(
          serverMsg ?? 'Unauthorized (401): Session expired or invalid token. Please log in again.',
          statusCode: 401,
          responseData: decoded,
        );
      case 403:
        throw UnaniExamServiceException(
          serverMsg ?? 'Forbidden (403): You do not have permission to perform this action.',
          statusCode: 403,
          responseData: decoded,
        );
      case 404:
        throw UnaniExamServiceException(
          serverMsg ?? 'Not Found (404): The requested Unani exam resource was not found.',
          statusCode: 404,
          responseData: decoded,
        );
      case 422:
        throw UnaniExamServiceException(
          serverMsg ?? 'Validation Error (422): Please check your submitted Unani exam data.',
          statusCode: 422,
          responseData: decoded,
        );
      case 500:
        throw UnaniExamServiceException(
          serverMsg ?? 'Internal Server Error (500): Failed to $actionDescription on server.',
          statusCode: 500,
          responseData: decoded,
        );
      default:
        throw UnaniExamServiceException(
          serverMsg ?? 'Failed to $actionDescription (Status ${response.statusCode}).',
          statusCode: response.statusCode,
          responseData: decoded,
        );
    }
  }

  /// GET /api/unani-exams
  /// Fetches Unani exams (Grand Mock Tests) for courseId: "unani".
  Future<List<Map<String, dynamic>>> getUnaniExams({
    int page = 1,
    int limit = 20,
    bool all = false,
    String? search,
  }) async {
    final queryParams = <String, String>{};
    if (all) {
      queryParams['all'] = 'true';
    } else {
      queryParams['page'] = '$page';
      queryParams['limit'] = '$limit';
    }
    if (search != null && search.trim().isNotEmpty) {
      queryParams['search'] = search.trim();
    }

    final Uri url = Uri.parse(
      ApiConstants.unaniExams,
    ).replace(queryParameters: queryParams);

    try {
      final headers = await _getAuthHeaders();
      final response = await _get(url, headers);
      _logNetwork('GET', url, response.statusCode, response.body);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic>) {
          final rawData = decoded['data'] ?? decoded['exams'];
          if (rawData is List) {
            return rawData.whereType<Map<String, dynamic>>().toList();
          }
        } else if (decoded is List) {
          return decoded.whereType<Map<String, dynamic>>().toList();
        }
        return [];
      } else {
        _handleHttpError(response, 'fetch Unani exams');
        return [];
      }
    } on SocketException {
      throw const UnaniExamServiceException(
        'Unable to connect to server. Please check your internet connection.',
      );
    } on TimeoutException {
      throw const UnaniExamServiceException(
        'Request timed out. The server may be starting up, please try again.',
      );
    } on http.ClientException catch (e) {
      throw UnaniExamServiceException('Network error: ${e.message}');
    } catch (e) {
      if (e is UnaniExamServiceException) rethrow;
      throw UnaniExamServiceException('Unexpected error fetching Unani exams: $e');
    }
  }

  /// GET /api/unani-exams/:id
  /// Fetches details of a single Unani exam including full question list.
  Future<Map<String, dynamic>> getUnaniExamById(String id) async {
    final Uri url = Uri.parse(ApiConstants.unaniExamById(id));

    try {
      final headers = await _getAuthHeaders();
      final response = await http.get(url, headers: headers).timeout(_timeout);
      _logNetwork('GET', url, response.statusCode, response.body);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic>) {
          final rawData = decoded['data'] ?? decoded['exam'];
          if (rawData is Map<String, dynamic>) {
            return rawData;
          }
          return decoded;
        }
        return {};
      } else {
        _handleHttpError(response, 'fetch Unani exam details');
        return {};
      }
    } on SocketException {
      throw const UnaniExamServiceException(
        'Unable to connect to server. Please check your internet connection.',
      );
    } on TimeoutException {
      throw const UnaniExamServiceException('Request timed out. Please try again.');
    } catch (e) {
      if (e is UnaniExamServiceException) rethrow;
      throw UnaniExamServiceException('Error fetching Unani exam details: $e');
    }
  }

  /// POST /api/exams/extract-mcqs (Unani-owned extraction with HTTP 200 & 202 polling).
  Future<Map<String, dynamic>> extractUnaniMcqs(
    PlatformFile file, {
    void Function(String)? onProgress,
    void Function(int percent, String message)? onProgressPercent,
    Duration pollInterval = const Duration(seconds: 3),
    int maxPollAttempts = 120,
  }) async {
    final fileName = file.name.trim().isNotEmpty ? file.name.trim() : 'unani_paper.pdf';
    final ext = fileName.contains('.') ? fileName.split('.').last.toLowerCase() : '';
    if (!supportedExtractionExtensions.contains(ext)) {
      throw UnaniExamServiceException(
        'Unsupported file type ".$ext". Supported formats: ${supportedExtractionExtensions.join(', ')}.',
      );
    }

    final bytes = file.bytes;
    final fileSize = bytes?.length ?? file.size;
    if (fileSize > maxUploadBytes) {
      throw const UnaniExamServiceException(
        'File exceeds the 15 MB upload limit. Please compress or split the document.',
      );
    }

    final url = Uri.parse(ApiConstants.extractMcqs);
    final headers = await _getAuthHeaders();
    headers.remove('Content-Type');

    final request = http.MultipartRequest('POST', url);
    request.headers.addAll(headers);
    request.fields['courseId'] = 'unani';

    final mediaType = _resolveMediaType(ext);
    if (bytes != null && bytes.isNotEmpty) {
      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: fileName,
          contentType: mediaType,
        ),
      );
    } else if (!kIsWeb && file.path != null && file.path!.isNotEmpty) {
      request.files.add(
        await http.MultipartFile.fromPath(
          'file',
          file.path!,
          filename: fileName,
          contentType: mediaType,
        ),
      );
    } else {
      throw const UnaniExamServiceException(
        'Selected file has no readable content.',
      );
    }

    onProgress?.call('Uploading document...');
    onProgressPercent?.call(0, 'Uploading document...');

    late final int statusCode;
    late final String responseBody;
    final bool useBrowserUpload =
        _useBrowserUploadTransport &&
        _browserUploadTransport != null &&
        _injectedClient == null &&
        bytes != null &&
        bytes.isNotEmpty;

    if (useBrowserUpload) {
      final browserRes = await _browserUploadTransport.send(
        BrowserMultipartUploadRequest(
          url: url,
          headers: request.headers,
          fieldName: 'file',
          bytes: bytes,
          fileName: fileName,
          contentType: mediaType.mimeType,
        ),
        onProgress: (progress) {
          if (progress.total <= 0) return;
          final pct = ((progress.loaded / progress.total) * 100)
              .round()
              .clamp(0, 100);
          final msg = progress.isComplete
              ? 'Upload complete. Starting extraction...'
              : 'Uploading document ($pct%)...';
          onProgress?.call(msg);
          onProgressPercent?.call(progress.isComplete ? 100 : pct, msg);
        },
      );
      statusCode = browserRes.statusCode;
      responseBody = browserRes.body;
    } else if (_injectedClient == null && onProgressPercent != null) {
      final totalBytes = request.contentLength;
      final byteStream = request.finalize();
      final streamedReq = http.StreamedRequest('POST', url);
      streamedReq.headers.addAll(request.headers);
      streamedReq.contentLength = totalBytes;
      int sentBytes = 0;
      int lastPct = -1;
      byteStream.listen(
        (chunk) {
          sentBytes += chunk.length;
          streamedReq.sink.add(chunk);
          if (totalBytes > 0) {
            final pct = ((sentBytes / totalBytes) * 99).floor().clamp(0, 99);
            if (pct != lastPct) {
              lastPct = pct;
              final msg = 'Uploading document ($pct%)...';
              onProgress?.call(msg);
              onProgressPercent(pct, msg);
            }
          }
        },
        onError: streamedReq.sink.addError,
        onDone: () {
          onProgress?.call('Upload complete. Starting extraction...');
          onProgressPercent(100, 'Upload complete. Starting extraction...');
          streamedReq.sink.close();
        },
        cancelOnError: true,
      );
      final streamed = await streamedReq.send().timeout(
        const Duration(seconds: 120),
      );
      final response = await http.Response.fromStream(streamed);
      statusCode = response.statusCode;
      responseBody = response.body;
    } else {
      final http.StreamedResponse streamed;
      if (_injectedClient != null) {
        streamed = await _injectedClient
            .send(request)
            .timeout(const Duration(seconds: 120));
      } else {
        streamed = await request.send().timeout(const Duration(seconds: 120));
      }
      final response = await http.Response.fromStream(streamed);
      statusCode = response.statusCode;
      responseBody = response.body;
    }

    _logNetwork('POST', url, statusCode, responseBody);

    dynamic decoded;
    try {
      decoded = json.decode(responseBody);
    } catch (_) {
      decoded = null;
    }

    if (statusCode == 202 &&
        decoded is Map<String, dynamic> &&
        decoded['success'] == true &&
        decoded['jobId'] != null &&
        decoded['jobId'].toString().trim().isNotEmpty) {
      final jobId = decoded['jobId'].toString().trim();
      onProgress?.call('Document queued. Extracting Unani questions...');
      onProgressPercent?.call(0, 'Document queued. Extracting Unani questions...');
      return _pollUnaniExtractionJob(
        jobId,
        onProgress: onProgress,
        onProgressPercent: onProgressPercent,
        pollInterval: pollInterval,
        maxPollAttempts: maxPollAttempts,
      );
    }

    if (statusCode >= 200 && statusCode < 300) {
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
      if (decoded is List) {
        return {'success': true, 'questions': decoded};
      }
      return {'success': true, 'questions': const []};
    }

    _handleHttpError(
      http.Response(responseBody, statusCode),
      'extract Unani questions',
    );
    return {};
  }

  Future<Map<String, dynamic>> _pollUnaniExtractionJob(
    String jobId, {
    void Function(String)? onProgress,
    void Function(int percent, String message)? onProgressPercent,
    Duration pollInterval = const Duration(seconds: 3),
    int maxPollAttempts = 120,
  }) async {
    final pollUrl = Uri.parse(ApiConstants.extractJobStatus(jobId));
    for (int attempt = 1; attempt <= maxPollAttempts; attempt++) {
      if (attempt > 1) {
        await Future<void>.delayed(pollInterval);
      }
      final headers = await _getAuthHeaders();
      final response = await _get(pollUrl, headers);
      _logNetwork('GET', pollUrl, response.statusCode, response.body);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic>) {
          final status = (decoded['status'] ?? decoded['state'] ?? '')
              .toString()
              .toLowerCase();
          final progressMap = decoded['progress'] is Map
              ? decoded['progress'] as Map
              : const {};
          final rawPercent = progressMap['percent'] ?? decoded['percent'];
          final percent = (int.tryParse(rawPercent?.toString() ?? '') ?? 0)
              .clamp(0, 100);
          final progressMsg =
              (progressMap['message'] ?? decoded['message'])?.toString().trim();
          final effectiveMsg = (progressMsg != null && progressMsg.isNotEmpty)
              ? progressMsg
              : 'Extracting Unani questions...';
          onProgress?.call(effectiveMsg);
          onProgressPercent?.call(percent, effectiveMsg);
          if (status == 'completed' || status == 'done' || status == 'success') {
            final result = decoded['result'];
            if (result is Map<String, dynamic>) {
              return result;
            }
            return decoded;
          }
          if (status == 'failed' || status == 'error') {
            throw UnaniExamServiceException(
              (decoded['error'] ?? decoded['message'] ?? 'Extraction job failed.')
                  .toString(),
              statusCode: 500,
              responseData: decoded,
            );
          }
        }
      } else if (response.statusCode >= 400 && response.statusCode < 500) {
        _handleHttpError(response, 'poll Unani extraction job');
      }
    }
    throw const UnaniExamServiceException(
      'Extraction timed out while waiting for server processing.',
    );
  }

  MediaType _resolveMediaType(String ext) {
    switch (ext) {
      case 'pdf':
        return MediaType('application', 'pdf');
      case 'docx':
        return MediaType(
          'application',
          'vnd.openxmlformats-officedocument.wordprocessingml.document',
        );
      case 'txt':
        return MediaType('text', 'plain');
      case 'csv':
        return MediaType('text', 'csv');
      case 'xlsx':
        return MediaType(
          'application',
          'vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        );
      case 'xls':
        return MediaType('application', 'vnd.ms-excel');
      case 'png':
        return MediaType('image', 'png');
      case 'webp':
        return MediaType('image', 'webp');
      case 'jpg':
      case 'jpeg':
      default:
        return MediaType('image', 'jpeg');
    }
  }

  /// POST /api/unani-exams
  /// Creates a new Unani Exam with questions.
  /// Always forces courseId: "unani" and examType: "grand_mock_test".
  Future<Map<String, dynamic>> createUnaniExam(Map<String, dynamic> examData) async {
    final Uri url = Uri.parse(ApiConstants.unaniExams);

    final payload = Map<String, dynamic>.from(examData);
    payload['courseId'] = 'unani';
    payload['examType'] = 'grand_mock_test';
    final questionsList = payload['questions'] as List?;
    payload['totalQuestions'] ??= questionsList?.length ?? 0;

    try {
      final headers = await _getAuthHeaders();
      final bodyStr = json.encode(payload);
      final response = await _post(url, headers, bodyStr);
      _logNetwork('POST', url, response.statusCode, response.body);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic>) {
          final rawData = decoded['data'] ?? decoded['exam'];
          if (rawData is Map<String, dynamic>) {
            return rawData;
          }
          return decoded;
        }
        return {};
      } else {
        _handleHttpError(response, 'create Unani exam');
        return {};
      }
    } on SocketException {
      throw const UnaniExamServiceException(
        'Unable to connect to server. Please check your internet connection.',
      );
    } on TimeoutException {
      throw const UnaniExamServiceException('Request timed out. Please try again.');
    } catch (e) {
      if (e is UnaniExamServiceException) rethrow;
      throw UnaniExamServiceException('Failed to create Unani exam: $e');
    }
  }

  /// PUT /api/unani-exams/:id
  /// Updates an existing Unani exam details.
  Future<Map<String, dynamic>> updateUnaniExam(
    String id,
    Map<String, dynamic> examData,
  ) async {
    final Uri url = Uri.parse(ApiConstants.unaniExamById(id));

    final payload = Map<String, dynamic>.from(examData);
    payload['courseId'] = 'unani';
    payload['examType'] = 'grand_mock_test';
    final questionsList = payload['questions'] as List?;
    payload['totalQuestions'] ??= questionsList?.length ?? 0;

    try {
      final headers = await _getAuthHeaders();
      final bodyStr = json.encode(payload);
      final response = await http
          .put(url, headers: headers, body: bodyStr)
          .timeout(_timeout);
      _logNetwork('PUT', url, response.statusCode, response.body);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic>) {
          final rawData = decoded['data'] ?? decoded['exam'];
          if (rawData is Map<String, dynamic>) {
            return rawData;
          }
          return decoded;
        }
        return {};
      } else {
        _handleHttpError(response, 'update Unani exam');
        return {};
      }
    } on SocketException {
      throw const UnaniExamServiceException(
        'Unable to connect to server. Please check your internet connection.',
      );
    } on TimeoutException {
      throw const UnaniExamServiceException('Request timed out. Please try again.');
    } catch (e) {
      if (e is UnaniExamServiceException) rethrow;
      throw UnaniExamServiceException('Failed to update Unani exam: $e');
    }
  }

  /// DELETE /api/unani-exams/:id
  /// Deletes a Unani exam by ID.
  Future<bool> deleteUnaniExam(String id) async {
    final Uri url = Uri.parse(ApiConstants.unaniExamById(id));

    try {
      final headers = await _getAuthHeaders();
      final response = await http.delete(url, headers: headers).timeout(_timeout);
      _logNetwork('DELETE', url, response.statusCode, response.body);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return true;
      } else {
        _handleHttpError(response, 'delete Unani exam');
        return false;
      }
    } on SocketException {
      throw const UnaniExamServiceException(
        'Unable to connect to server. Please check your internet connection.',
      );
    } on TimeoutException {
      throw const UnaniExamServiceException('Request timed out. Please try again.');
    } catch (e) {
      if (e is UnaniExamServiceException) rethrow;
      throw UnaniExamServiceException('Failed to delete Unani exam: $e');
    }
  }

  /// POST /api/unani-exams/:id/start
  /// Starts or previews a Unani exam (if required for admin testing).
  Future<Map<String, dynamic>> startUnaniExam(String id) async {
    final Uri url = Uri.parse(ApiConstants.unaniExamStart(id));

    try {
      final headers = await _getAuthHeaders();
      final response = await http.post(url, headers: headers).timeout(_timeout);
      _logNetwork('POST', url, response.statusCode, response.body);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic>) {
          return (decoded['data'] is Map<String, dynamic>)
              ? decoded['data'] as Map<String, dynamic>
              : decoded;
        }
        return {};
      } else {
        _handleHttpError(response, 'start Unani exam');
        return {};
      }
    } on SocketException {
      throw const UnaniExamServiceException(
        'Unable to connect to server. Please check your internet connection.',
      );
    } on TimeoutException {
      throw const UnaniExamServiceException('Request timed out. Please try again.');
    } catch (e) {
      if (e is UnaniExamServiceException) rethrow;
      throw UnaniExamServiceException('Failed to start Unani exam: $e');
    }
  }

  /// POST /api/unani-exams/:examId/questions
  /// Adds a single question to an existing Unani exam.
  Future<Map<String, dynamic>> addQuestion(
    String examId,
    Map<String, dynamic> questionData,
  ) async {
    final Uri url = Uri.parse(ApiConstants.unaniExamQuestions(examId));

    try {
      final headers = await _getAuthHeaders();
      final response = await http
          .post(url, headers: headers, body: json.encode(questionData))
          .timeout(_timeout);
      _logNetwork('POST', url, response.statusCode, response.body);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic>) {
          return (decoded['data'] is Map<String, dynamic>)
              ? decoded['data'] as Map<String, dynamic>
              : decoded;
        }
        return {};
      } else {
        _handleHttpError(response, 'add question');
        return {};
      }
    } on SocketException {
      throw const UnaniExamServiceException(
        'Unable to connect to server. Please check your internet connection.',
      );
    } on TimeoutException {
      throw const UnaniExamServiceException('Request timed out. Please try again.');
    } catch (e) {
      if (e is UnaniExamServiceException) rethrow;
      throw UnaniExamServiceException('Failed to add question: $e');
    }
  }

  /// POST /api/unani-exams/:examId/questions/bulk
  /// Adds multiple questions in bulk to an existing Unani exam.
  Future<Map<String, dynamic>> bulkAddQuestions(
    String examId,
    List<Map<String, dynamic>> questions,
  ) async {
    final Uri url = Uri.parse(ApiConstants.unaniExamBulkQuestions(examId));

    try {
      final headers = await _getAuthHeaders();
      final response = await http
          .post(
            url,
            headers: headers,
            body: json.encode({'questions': questions}),
          )
          .timeout(_timeout);
      _logNetwork('POST', url, response.statusCode, response.body);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic>) {
          return (decoded['data'] is Map<String, dynamic>)
              ? decoded['data'] as Map<String, dynamic>
              : decoded;
        }
        return {};
      } else {
        _handleHttpError(response, 'bulk add questions');
        return {};
      }
    } on SocketException {
      throw const UnaniExamServiceException(
        'Unable to connect to server. Please check your internet connection.',
      );
    } on TimeoutException {
      throw const UnaniExamServiceException('Request timed out. Please try again.');
    } catch (e) {
      if (e is UnaniExamServiceException) rethrow;
      throw UnaniExamServiceException('Failed to bulk add questions: $e');
    }
  }

  /// PUT /api/unani-exams/:examId/questions/:questionId
  /// Updates a specific question in an existing Unani exam.
  Future<Map<String, dynamic>> updateQuestion(
    String examId,
    String questionId,
    Map<String, dynamic> questionData,
  ) async {
    final Uri url = Uri.parse(
      ApiConstants.unaniExamQuestionById(examId, questionId),
    );

    try {
      final headers = await _getAuthHeaders();
      final response = await http
          .put(url, headers: headers, body: json.encode(questionData))
          .timeout(_timeout);
      _logNetwork('PUT', url, response.statusCode, response.body);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic>) {
          return (decoded['data'] is Map<String, dynamic>)
              ? decoded['data'] as Map<String, dynamic>
              : decoded;
        }
        return {};
      } else {
        _handleHttpError(response, 'update question');
        return {};
      }
    } on SocketException {
      throw const UnaniExamServiceException(
        'Unable to connect to server. Please check your internet connection.',
      );
    } on TimeoutException {
      throw const UnaniExamServiceException('Request timed out. Please try again.');
    } catch (e) {
      if (e is UnaniExamServiceException) rethrow;
      throw UnaniExamServiceException('Failed to update question: $e');
    }
  }

  /// DELETE /api/unani-exams/:examId/questions/:questionId
  /// Deletes a specific question from an existing Unani exam.
  Future<bool> deleteQuestion(String examId, String questionId) async {
    final Uri url = Uri.parse(
      ApiConstants.unaniExamQuestionById(examId, questionId),
    );

    try {
      final headers = await _getAuthHeaders();
      final response = await http.delete(url, headers: headers).timeout(_timeout);
      _logNetwork('DELETE', url, response.statusCode, response.body);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return true;
      } else {
        _handleHttpError(response, 'delete question');
        return false;
      }
    } on SocketException {
      throw const UnaniExamServiceException(
        'Unable to connect to server. Please check your internet connection.',
      );
    } on TimeoutException {
      throw const UnaniExamServiceException('Request timed out. Please try again.');
    } catch (e) {
      if (e is UnaniExamServiceException) rethrow;
      throw UnaniExamServiceException('Failed to delete question: $e');
    }
  }

  /// GET /api/unani-exams/history
  /// Fetches paginated Unani Grand Mock Exam history with optional search query.
  /// Strict check: Only courseId == "unani" and examType == "grand_mock_test" are returned.
  Future<UnaniTestHistoryResponse> getUnaniExamHistory({
    int page = 1,
    int limit = 10,
    String? search,
  }) async {
    final queryParams = <String, String>{
      'page': page.toString(),
      'limit': limit.toString(),
    };
    if (search != null && search.trim().isNotEmpty) {
      queryParams['search'] = search.trim();
    }

    final baseUri = Uri.parse(ApiConstants.unaniExamHistory);
    final url = baseUri.replace(queryParameters: queryParams);

    try {
      final headers = await _getAuthHeaders();
      final response = await http.get(url, headers: headers).timeout(_timeout);
      _logNetwork('GET', url, response.statusCode, response.body);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic>) {
          return UnaniTestHistoryResponse.fromJson(decoded);
        } else if (decoded is List) {
          return UnaniTestHistoryResponse.fromJson({'success': true, 'data': decoded});
        }
        return UnaniTestHistoryResponse(
          success: true,
          tests: [],
          total: 0,
          page: page,
          limit: limit,
        );
      } else {
        _handleHttpError(response, 'fetch Unani test history');
        return UnaniTestHistoryResponse(
          success: false,
          tests: [],
          total: 0,
          page: page,
          limit: limit,
        );
      }
    } on SocketException {
      throw const UnaniExamServiceException(
        'Unable to connect to server. Please check your internet connection.',
      );
    } on TimeoutException {
      throw const UnaniExamServiceException(
        'Request timed out. The server may be starting up, please try again.',
      );
    } on http.ClientException catch (e) {
      throw UnaniExamServiceException('Network error: ${e.message}');
    } catch (e) {
      if (e is UnaniExamServiceException) rethrow;
      throw UnaniExamServiceException('Unexpected error fetching Unani test history: $e');
    }
  }

  /// GET /api/unani-exams/history/:examId
  /// Fetches single Unani Grand Mock Exam details with questions.
  Future<UnaniTestDetailModel> getUnaniExamHistoryById(String examId) async {
    final Uri url = Uri.parse(ApiConstants.unaniExamHistoryById(examId));

    try {
      final headers = await _getAuthHeaders();
      final response = await http.get(url, headers: headers).timeout(_timeout);
      _logNetwork('GET', url, response.statusCode, response.body);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = json.decode(response.body);
        if (decoded is! Map<String, dynamic>) {
          throw const UnaniExamServiceException('Invalid Unani test detail response');
        }

        final rawData = decoded['data'];
        if (rawData is Map<String, dynamic>) {
          return UnaniTestDetailModel.fromJson(rawData);
        } else if (rawData is Map) {
          return UnaniTestDetailModel.fromJson(Map<String, dynamic>.from(rawData));
        } else {
          return UnaniTestDetailModel.fromJson(decoded);
        }
      } else {
        _handleHttpError(response, 'fetch Unani test details');
        throw UnaniExamServiceException('Failed to fetch Unani test details (Status: ${response.statusCode})');
      }
    } on SocketException {
      throw const UnaniExamServiceException(
        'Unable to connect to server. Please check your internet connection.',
      );
    } on TimeoutException {
      throw const UnaniExamServiceException('Request timed out. Please try again.');
    } catch (e) {
      if (e is UnaniExamServiceException) rethrow;
      throw UnaniExamServiceException('Error fetching Unani test details: $e');
    }
  }

  /// GET /api/unani-exams/:examId/rank
  /// Fetches student ranking list for a specific Unani exam.
  Future<UnaniExamRankResponse> getUnaniExamRank(String examId) async {
    final Uri url = Uri.parse(ApiConstants.unaniExamRank(examId));

    try {
      final headers = await _getAuthHeaders();
      final response = await http.get(url, headers: headers).timeout(_timeout);
      _logNetwork('GET', url, response.statusCode, response.body);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic>) {
          return UnaniExamRankResponse.fromJson(decoded);
        }
        return UnaniExamRankResponse(success: true, rankings: []);
      } else {
        _handleHttpError(response, 'fetch Unani exam rankings');
        return UnaniExamRankResponse(success: false, rankings: []);
      }
    } on SocketException {
      throw const UnaniExamServiceException(
        'Unable to connect to server. Please check your internet connection.',
      );
    } on TimeoutException {
      throw const UnaniExamServiceException('Request timed out. Please try again.');
    } catch (e) {
      if (e is UnaniExamServiceException) rethrow;
      throw UnaniExamServiceException('Error fetching Unani exam rankings: $e');
    }
  }

  /// DELETE /api/unani-exams/history/:examId
  /// Deletes a Unani exam history record.
  Future<bool> deleteUnaniExamHistory(String examId) async {
    final Uri url = Uri.parse(ApiConstants.unaniExamHistoryById(examId));

    try {
      final headers = await _getAuthHeaders();
      final response = await http.delete(url, headers: headers).timeout(_timeout);
      _logNetwork('DELETE', url, response.statusCode, response.body);

      debugPrint('[UnaniExamService] DELETE history response ${response.statusCode}');
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return true;
      } else {
        _handleHttpError(response, 'delete Unani test history');
        return false;
      }
    } on SocketException {
      throw const UnaniExamServiceException(
        'Unable to connect to server. Please check your internet connection.',
      );
    } on TimeoutException {
      throw const UnaniExamServiceException('Request timed out. Please try again.');
    } catch (e) {
      if (e is UnaniExamServiceException) rethrow;
      throw UnaniExamServiceException('Failed to delete Unani test: $e');
    }
  }

  /// Uploads a student's profile image to storage and returns the secure URL.
  Future<String> uploadStudentProfileImageBytes({
    required String studentId,
    required Uint8List bytes,
    required String fileName,
  }) async {
    try {
      final String uploadedUrl = await CloudinaryUploadService.uploadQuestionImage(
        bytes: bytes,
        fileName: 'student_${studentId}_$fileName',
        folder: 'student_profiles',
      );
      return uploadedUrl;
    } catch (e) {
      debugPrint('[UnaniExamService] Cloudinary direct upload error: $e');
      rethrow;
    }
  }

  /// Updates a student's profile image URL on the backend database.
  Future<bool> updateStudentProfileImage({
    required String studentId,
    required String imageUrl,
    String? examId,
  }) async {
    final cleanId = studentId.trim();
    if (cleanId.isEmpty) return false;

    final headers = await _getAuthHeaders();
    final body = json.encode({
      'studentId': cleanId,
      'profileImage': imageUrl,
      'imageUrl': imageUrl,
      'avatar': imageUrl,
    });

    // 1. Dedicated Unani Exam Rank Image endpoint if examId provided: PUT /api/unani-exams/:examId/rank-image
    if (examId != null && examId.trim().isNotEmpty) {
      try {
        final rankImageUrl = Uri.parse(ApiConstants.unaniExamRankImage(examId.trim()));
        debugPrint('[UnaniExamService] PUT unani rank-image: $rankImageUrl');
        final response = await http.put(rankImageUrl, headers: headers, body: body).timeout(_timeout);
        if (response.statusCode >= 200 && response.statusCode < 300) {
          return true;
        }
      } catch (e) {
        debugPrint('[UnaniExamService] PUT rank-image note: $e');
      }
    }

    // 2. Try dedicated avatar route: PUT /api/admin/students/:id/avatar
    try {
      final avatarUrl = Uri.parse(ApiConstants.adminStudentAvatar(cleanId));
      debugPrint('[UnaniExamService] PUT avatar: $avatarUrl');
      final response = await http.put(avatarUrl, headers: headers, body: body).timeout(_timeout);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return true;
      }
    } catch (e) {
      debugPrint('[UnaniExamService] PUT avatar note: $e');
    }

    // 3. Fallback to standard admin student update route: PUT /api/admin/students/:id
    try {
      final fallbackUrl = Uri.parse(ApiConstants.adminStudentById(cleanId));
      debugPrint('[UnaniExamService] PUT student fallback: $fallbackUrl');
      final response = await http.put(fallbackUrl, headers: headers, body: body).timeout(_timeout);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return true;
      }
    } catch (e) {
      debugPrint('[UnaniExamService] PUT student fallback error: $e');
    }

    return false;
  }

  /// Removes a student's profile image on the backend database.
  Future<bool> deleteStudentProfileImage(String studentId, {String? examId}) async {
    final cleanId = studentId.trim();
    if (cleanId.isEmpty) return false;

    final headers = await _getAuthHeaders();

    // 1. Dedicated Unani Exam Rank Image endpoint if examId provided: DELETE /api/unani-exams/:examId/rank-image
    if (examId != null && examId.trim().isNotEmpty) {
      try {
        final rankImageUrl = Uri.parse(ApiConstants.unaniExamRankImage(examId.trim()));
        debugPrint('[UnaniExamService] DELETE unani rank-image: $rankImageUrl');
        final req = http.Request('DELETE', rankImageUrl);
        req.headers.addAll(headers);
        req.body = json.encode({'studentId': cleanId});
        final streamed = await req.send().timeout(_timeout);
        final response = await http.Response.fromStream(streamed);
        if (response.statusCode >= 200 && response.statusCode < 300) {
          return true;
        }
      } catch (e) {
        debugPrint('[UnaniExamService] DELETE rank-image note: $e');
      }
    }

    // 2. Try dedicated avatar DELETE route: DELETE /api/admin/students/:id/avatar
    try {
      final avatarUrl = Uri.parse(ApiConstants.adminStudentAvatar(cleanId));
      debugPrint('[UnaniExamService] DELETE avatar: $avatarUrl');
      final response = await http.delete(avatarUrl, headers: headers).timeout(_timeout);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return true;
      }
    } catch (e) {
      debugPrint('[UnaniExamService] DELETE avatar note: $e');
    }

    // 3. Fallback to PUT with empty profileImage
    try {
      final fallbackUrl = Uri.parse(ApiConstants.adminStudentById(cleanId));
      final body = json.encode({
        'profileImage': '',
        'avatar': '',
      });
      debugPrint('[UnaniExamService] DELETE fallback via PUT: $fallbackUrl');
      final response = await http.put(fallbackUrl, headers: headers, body: body).timeout(_timeout);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return true;
      }
    } catch (e) {
      debugPrint('[UnaniExamService] DELETE fallback error: $e');
    }

    return false;
  }
}
