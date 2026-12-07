import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:homeopathy/core/constants/api_constants.dart';
import 'package:homeopathy/services/auth_service.dart';
import 'package:homeopathy/services/exam_browser_upload_transport.dart';

class ExamApiService {
  ExamApiService({
    http.Client? httpClient,
    Future<String?> Function()? tokenProvider,
    BrowserMultipartUploadTransport? browserUploadTransport,
    bool? useBrowserUploadTransport,
    this.pollInterval = const Duration(seconds: 2),
    this.maxPollAttempts = 150,
  }) : _httpClient = httpClient,
       _tokenProvider = tokenProvider,
       _browserUploadTransport =
           browserUploadTransport ?? createBrowserMultipartUploadTransport(),
       _useBrowserUploadTransport = useBrowserUploadTransport ?? kIsWeb;

  final http.Client? _httpClient;
  final Future<String?> Function()? _tokenProvider;
  final BrowserMultipartUploadTransport? _browserUploadTransport;
  final bool _useBrowserUploadTransport;
  final Duration pollInterval;
  final int maxPollAttempts;

  static const int maxExtractionUploadBytes = 15 * 1024 * 1024;
  static const List<String> allowedExtractionExtensions = [
    'pdf',
    'docx',
    'png',
    'jpg',
    'jpeg',
    'webp',
    'csv',
    'xlsx',
    'xls',
    'txt',
  ];

  static String extractExtension(PlatformFile pickedFile) {
    final name = pickedFile.name.trim();
    final rawExt =
        pickedFile.extension ??
        (name.contains('.') ? name.split('.').last : '');
    return rawExt.toLowerCase().trim();
  }

  static void validateExtractionFile(PlatformFile pickedFile) {
    final ext = extractExtension(pickedFile);
    if (!allowedExtractionExtensions.contains(ext)) {
      throw Exception(
        'Unsupported file format: ${ext.isEmpty ? '(unknown)' : '.$ext'}. Allowed formats: PDF, DOCX, Images (PNG, JPG, WEBP), Spreadsheets (CSV, XLSX, XLS), Text (.txt).',
      );
    }
    final byteLength = pickedFile.bytes?.length ?? pickedFile.size;
    if (byteLength > maxExtractionUploadBytes) {
      throw Exception(
        'Selected file exceeds the 15 MB upload limit (${(byteLength / (1024 * 1024)).toStringAsFixed(1)} MB). Please upload a smaller file.',
      );
    }
  }

  Future<String?> _getToken() async {
    if (_tokenProvider != null) {
      final provided = await _tokenProvider();
      if (provided != null && provided.trim().isNotEmpty) {
        return provided.trim();
      }
      return null;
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
        debugPrint('[ExamApiService] Error retrieving fallback token: $e');
      }
    }
    return (token != null && token.trim().isNotEmpty) ? token.trim() : null;
  }

  static final Map<String, Future<Map<String, dynamic>>> _inFlightExtractions =
      {};

  // Extract MCQs from PDF, Image, or Spreadsheet files with automatic field key fallback
  Future<Map<String, dynamic>> extractMcqs(PlatformFile pickedFile) =>
      extractMcqsWithProgress(pickedFile);

  Future<Map<String, dynamic>> extractMcqsWithProgress(
    PlatformFile pickedFile, {
    void Function(String status, int percent, String message)? onProgress,
  }) async {
    validateExtractionFile(pickedFile);
    final cacheKey = '${pickedFile.name}_${pickedFile.size}';
    if (_inFlightExtractions.containsKey(cacheKey)) {
      debugPrint(
        '[ExamApiService] Deduplicating in-flight extractMcqs request for $cacheKey',
      );
      return _inFlightExtractions[cacheKey]!;
    }

    final future = _extractMcqsInternal(pickedFile, onProgress: onProgress);
    _inFlightExtractions[cacheKey] = future;
    return future.whenComplete(() {
      _inFlightExtractions.remove(cacheKey);
    });
  }

  Future<Map<String, dynamic>> _extractMcqsInternal(
    PlatformFile pickedFile, {
    void Function(String status, int percent, String message)? onProgress,
  }) async {
    final candidateKeys = ['document', 'file', 'questionFile'];
    String? lastErrorMsg;

    for (final fieldKey in candidateKeys) {
      try {
        return await _uploadWithKey(
          pickedFile,
          fieldKey,
          onProgress: onProgress,
        );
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
    String fileFieldName, {
    void Function(String status, int percent, String message)? onProgress,
  }) async {
    final url = Uri.parse(ApiConstants.extractMcqs);
    debugPrint('API URL (POST Multipart): $url');

    String fullFileName = pickedFile.name.trim();
    final String extension =
        (pickedFile.extension ??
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
        case 'docx':
          return MediaType(
            'application',
            'vnd.openxmlformats-officedocument.wordprocessingml.document',
          );
        case 'txt':
          return MediaType('text', 'plain');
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
        throw Exception('Please log in first. Your session may have expired.');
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

      final bool useBrowserUploadProgress =
          _useBrowserUploadTransport &&
          onProgress != null &&
          _browserUploadTransport != null;
      int statusCode;
      String responseBody;

      if (useBrowserUploadProgress) {
        final browserTransport = _browserUploadTransport;
        final browserBytes = bytes;
        if (browserBytes == null) {
          throw Exception('File bytes are not available for browser upload.');
        }
        final browserResponse = await browserTransport.send(
          BrowserMultipartUploadRequest(
            url: url,
            headers: request.headers,
            fieldName: fileFieldName,
            bytes: browserBytes,
            fileName: fullFileName,
            contentType: mediaType.mimeType,
          ),
          onProgress: (progress) {
            if (progress.total <= 0) return;
            final percent = ((progress.loaded / progress.total) * 100)
                .round()
                .clamp(0, 100)
                .toInt();
            onProgress(
              'uploading',
              progress.isComplete ? 100 : percent,
              progress.isComplete
                  ? 'Upload complete. Starting extraction...'
                  : 'Uploading document ($percent%)...',
            );
          },
        );
        statusCode = browserResponse.statusCode;
        responseBody = browserResponse.body;
      } else {
        final http.BaseRequest outgoingRequest;
        if (onProgress != null) {
          final totalBytes = request.contentLength;
          final byteStream = request.finalize();
          final streamed = http.StreamedRequest('POST', url);
          streamed.headers.addAll(request.headers);
          streamed.contentLength = totalBytes;
          int sentBytes = 0;
          int lastPct = -1;
          onProgress('uploading', 0, 'Uploading document...');
          byteStream.listen(
            (chunk) {
              sentBytes += chunk.length;
              streamed.sink.add(chunk);
              if (totalBytes > 0) {
                final pct = ((sentBytes / totalBytes) * 99)
                    .floor()
                    .clamp(0, 99)
                    .toInt();
                if (pct > lastPct) {
                  lastPct = pct;
                  onProgress('uploading', pct, 'Uploading document ($pct%)...');
                }
              }
            },
            onDone: () => streamed.sink.close(),
            onError: (e, st) => streamed.sink.addError(e, st),
            cancelOnError: true,
          );
          outgoingRequest = streamed;
        } else {
          outgoingRequest = request;
        }

        final client = _httpClient ?? http.Client();
        final ownsClient = _httpClient == null;
        try {
          final streamedResponse = await client
              .send(outgoingRequest)
              .timeout(const Duration(seconds: 180));
          final response = await http.Response.fromStream(streamedResponse);
          statusCode = streamedResponse.statusCode;
          responseBody = response.body;
        } finally {
          if (ownsClient) client.close();
        }
      }

      debugPrint('STATUS (POST Multipart): $statusCode');
      debugPrint('RAW RESPONSE (POST Multipart): $responseBody');

      Map<String, dynamic> responseData = {};
      try {
        if (responseBody.isNotEmpty) {
          final decoded = json.decode(responseBody);
          if (decoded is Map<String, dynamic>) {
            responseData = decoded;
          }
        }
      } catch (e) {
        debugPrint('Error decoding response JSON: $e');
      }

      if (statusCode == 401) {
        throw Exception(
          'Authentication required. Session expired or Bearer token missing. Please log in again.',
        );
      }

      if (statusCode == 403) {
        throw Exception('Access forbidden (403). Admin permissions required.');
      }

      if (statusCode == 202) {
        final rawJobId = responseData['jobId']?.toString().trim() ?? '';
        if (responseData['success'] != false && rawJobId.isNotEmpty) {
          final progress = responseData['progress'] is Map
              ? responseData['progress'] as Map
              : const {};
          final initialPercent =
              int.tryParse((progress['percent'] ?? '5').toString()) ?? 5;
          final initialMsg =
              (progress['message'] ?? 'Queued for background extraction...')
                  .toString();
          onProgress?.call('queued', initialPercent, initialMsg);
          return await _pollExtractionJob(
            jobId: rawJobId,
            token: token,
            onProgress: onProgress,
          );
        }
        throw Exception(
          (responseData['message'] ??
                  responseData['error'] ??
                  'Background extraction job did not return a valid jobId.')
              .toString(),
        );
      }

      if (statusCode == 200 || statusCode == 201) {
        if (responseData['success'] == true ||
            responseData.containsKey('questions') ||
            responseData.containsKey('data')) {
          return responseData;
        } else {
          final errorMessage =
              responseData['message'] ??
              responseData['error'] ??
              responseData['details'] ??
              'Failed to extract MCQs from file';
          throw Exception(errorMessage.toString());
        }
      } else {
        final errorMessage =
            responseData['message'] ??
            responseData['error'] ??
            responseData['details'] ??
            (responseBody.isNotEmpty
                ? responseBody
                : (statusCode == 502
                      ? 'Backend service is temporarily unavailable (502 Bad Gateway). Please retry in a moment.'
                      : statusCode == 503
                      ? 'Backend service is temporarily unavailable (503 Service Unavailable). Please retry shortly.'
                      : statusCode == 504
                      ? 'Gateway timeout (504). Please retry.'
                      : 'Extraction Failed ($statusCode)'));
        throw Exception(errorMessage.toString());
      }
    } catch (e) {
      debugPrint('Error in _uploadWithKey ($fileFieldName): $e');
      rethrow;
    }
  }

  Future<Map<String, dynamic>> _pollExtractionJob({
    required String jobId,
    required String token,
    void Function(String status, int percent, String message)? onProgress,
  }) async {
    final statusUrl = Uri.parse(ApiConstants.extractJobStatus(jobId));
    final client = _httpClient ?? http.Client();
    final ownsClient = _httpClient == null;
    int consecutiveErrors = 0;

    try {
      for (int attempt = 0; attempt < maxPollAttempts; attempt++) {
        if (pollInterval > Duration.zero) {
          await Future.delayed(pollInterval);
        }
        late final http.Response res;
        try {
          res = await client
              .get(
                statusUrl,
                headers: {
                  'Accept': 'application/json',
                  'Authorization': 'Bearer $token',
                },
              )
              .timeout(const Duration(seconds: 20));
          consecutiveErrors = 0;
        } catch (e) {
          consecutiveErrors++;
          if (consecutiveErrors >= 3) {
            throw Exception(
              'Network error while polling extraction status: $e',
            );
          }
          continue;
        }

        if (res.statusCode == 401) {
          throw Exception('Session expired while polling extraction status.');
        }
        if (res.statusCode == 403 || res.statusCode == 404) {
          throw Exception('Extraction job unavailable (${res.statusCode}).');
        }
        if (res.statusCode != 200) {
          consecutiveErrors++;
          if (consecutiveErrors >= 3) {
            throw Exception(
              'Extraction status check failed (${res.statusCode}).',
            );
          }
          continue;
        }

        final data = json.decode(res.body);
        if (data is! Map<String, dynamic>) continue;
        final status = (data['status'] ?? '').toString().toLowerCase();
        final progress = data['progress'] is Map
            ? data['progress'] as Map
            : const {};
        final percent =
            int.tryParse((progress['percent'] ?? '0').toString()) ?? 0;
        final msg = (progress['message'] ?? 'Processing document...')
            .toString();
        onProgress?.call(status, percent, msg);

        if (status == 'completed') {
          return data;
        }
        if (status == 'failed') {
          throw Exception((data['error'] ?? msg).toString());
        }
      }
      throw Exception(
        'Extraction timed out while waiting for background job completion.',
      );
    } finally {
      if (ownsClient) {
        client.close();
      }
    }
  }

  // Save Grand Mock Exam
  Future<Map<String, dynamic>> saveGrandMock({
    required String title,
    String status = 'Published',
    String? examId,
    String testType = 'grand_mock',
    required double marksPerQuestion,
    double negativeMarks = 0.0,
    required int durationMinutes,
    required int totalQuestions,
    required List<Map<String, dynamic>> questions,
    String? extractionSessionId,
    String? courseId,
    List<String>? courseIds,
    String? moduleId,
    List<String>? moduleIds,
  }) async {
    final double normalizedNegativeMark = negativeMarks.abs();
    final String normalizedTestType =
        (testType.trim().toLowerCase() == 'course_test' ||
            testType.trim().toLowerCase() == 'course test' ||
            testType.trim().toLowerCase() == 'course')
        ? 'course_test'
        : 'grand_mock';

    final selectedCourseIds = (courseIds ?? [?courseId])
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();
    final selectedModuleIds = (moduleIds ?? [?moduleId])
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();
    if (normalizedTestType == 'course_test' && selectedCourseIds.isEmpty) {
      throw Exception(
        'A valid courseId is required when creating a Course Test.',
      );
    }

    // Dynamic Endpoint Routing:
    // Route to general exams endpoint (/api/exams) when testType is course_test or courseId is present.
    // Route to /api/exams/grand-mock only when testType is grand_mock without courseId.
    final bool isCourseExam =
        normalizedTestType == 'course_test' || selectedCourseIds.isNotEmpty;

    final String targetEndpoint = isCourseExam
        ? ApiConstants.exams
        : ApiConstants.grandMock;

    final cleanExamId = examId?.trim();
    final isUpdate = examId != null;
    if (isUpdate && (cleanExamId == null || cleanExamId.isEmpty)) {
      throw Exception('A valid exam ID is required to update an exam.');
    }
    final url = Uri.parse(
      isUpdate ? '$targetEndpoint/$cleanExamId' : targetEndpoint,
    );

    final token = await _getToken();
    if (token == null || token.isEmpty) {
      throw Exception('Please log in first. Your session may have expired.');
    }

    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'Authorization': 'Bearer $token',
    };

    final Map<String, dynamic> payloadMap = {
      'title': title,
      'status': status,
      'testType': normalizedTestType,
      'marksPerQuestion': marksPerQuestion,
      'negativeMark': normalizedNegativeMark,
      'negativeMarks': normalizedNegativeMark,
      'durationMinutes': durationMinutes,
      'totalQuestions': totalQuestions,
      if (extractionSessionId != null && extractionSessionId.trim().isNotEmpty)
        'extractionSessionId': extractionSessionId.trim(),
      'questions': questions,
    };

    if (normalizedTestType == 'course_test' && selectedCourseIds.isNotEmpty) {
      payloadMap['courseIds'] = selectedCourseIds;
      payloadMap['courses'] = selectedCourseIds;
      payloadMap['registeredCourseIds'] = selectedCourseIds;
      payloadMap['courseId'] = selectedCourseIds.first;
      payloadMap['course'] = selectedCourseIds.first;
      payloadMap['moduleIds'] = selectedModuleIds;
      payloadMap['modules'] = selectedModuleIds;
      // Preserve compatibility with older clients and readers.
      payloadMap['moduleId'] = selectedModuleIds.isEmpty
          ? null
          : selectedModuleIds.first;
      payloadMap['module'] = selectedModuleIds.isEmpty
          ? null
          : selectedModuleIds.first;
    }

    final body = json.encode(payloadMap);

    debugPrint('API URL (${isUpdate ? 'PUT' : 'POST'} JSON): $url');
    debugPrint('BODY (${isUpdate ? 'PUT' : 'POST'} JSON): $body');

    try {
      final response = isUpdate
          ? await http.put(url, headers: headers, body: body)
          : await http.post(url, headers: headers, body: body);

      debugPrint(
        'STATUS (${isUpdate ? 'PUT' : 'POST'} JSON): ${response.statusCode}',
      );
      debugPrint(
        'RAW RESPONSE (${isUpdate ? 'PUT' : 'POST'} JSON): ${response.body}',
      );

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
          final msg =
              responseData['message'] ??
              responseData['error'] ??
              'Failed to save exam';
          throw Exception(msg);
        }
        return responseData;
      } else {
        final errorMessage =
            responseData['message'] ??
            responseData['error'] ??
            (response.body.isNotEmpty
                ? response.body
                : (response.statusCode == 502
                      ? 'Backend service is temporarily unavailable (502 Bad Gateway). The server may be restarting. Please retry in a moment.'
                      : response.statusCode == 503
                      ? 'Backend service is temporarily unavailable (503 Service Unavailable). Please retry shortly.'
                      : response.statusCode == 504
                      ? 'Gateway timeout (504). The backend server took too long to respond. Please retry.'
                      : 'Server error (${response.statusCode})'));
        throw Exception(errorMessage);
      }
    } catch (e) {
      debugPrint('Error in saveGrandMock: $e');
      rethrow;
    }
  }

  /// Calls the backend's dedicated authorized review endpoint:
  /// `POST /api/exams/:examId/questions/:questionId/review`.
  ///
  /// Reviewer identity (`reviewedBy`) and timestamp (`reviewedAt`) are assigned
  /// exclusively by the backend from the authenticated admin token.
  Future<Map<String, dynamic>> reviewExamQuestion({
    required String examId,
    required String questionId,
    bool approved = true,
    Map<String, dynamic>? questionPayload,
  }) async {
    final cleanExamId = examId.trim();
    final cleanQuestionId = questionId.trim();
    if (cleanExamId.isEmpty || cleanQuestionId.isEmpty) {
      throw Exception(
        'Both examId and questionId are required to submit a backend review.',
      );
    }

    final token = await _getToken();
    if (token == null || token.isEmpty) {
      throw Exception('Please log in first. Your session may have expired.');
    }

    final url = Uri.parse(
      '${ApiConstants.exams}/$cleanExamId/questions/$cleanQuestionId/review',
    );
    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'Authorization': 'Bearer $token',
    };

    final bodyMap = <String, dynamic>{
      ...?questionPayload,
      'approved': approved,
    };
    bodyMap.remove('reviewedBy');
    bodyMap.remove('reviewedAt');

    final response = await http
        .post(url, headers: headers, body: json.encode(bodyMap))
        .timeout(const Duration(seconds: 30));

    Map<String, dynamic> responseData = {};
    try {
      if (response.body.isNotEmpty) {
        final decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic>) {
          responseData = decoded;
        }
      }
    } catch (_) {}

    if (response.statusCode == 401) {
      throw Exception(
        'Authentication required. Session expired or Bearer token missing.',
      );
    }
    if (response.statusCode == 403) {
      throw Exception(
        'Access forbidden (403). Admin role required to review questions.',
      );
    }
    if (response.statusCode == 200 || response.statusCode == 201) {
      if (responseData['success'] == false) {
        throw Exception(
          (responseData['message'] ??
                  responseData['error'] ??
                  'Question review failed')
              .toString(),
        );
      }
      return responseData;
    }

    final errorMessage =
        responseData['message'] ??
        responseData['error'] ??
        (response.body.isNotEmpty
            ? response.body
            : 'Question review failed (${response.statusCode})');
    throw Exception(errorMessage.toString());
  }

  /// Adds a single question to an existing saved exam (`POST /api/exams/:examId/questions`).
  Future<Map<String, dynamic>> addQuestionToExam({
    required String examId,
    required Map<String, dynamic> questionPayload,
  }) async {
    final cleanExamId = examId.trim();
    if (cleanExamId.isEmpty) {
      throw Exception('A valid exam ID is required to add a question.');
    }
    final token = await _getToken();
    if (token == null || token.isEmpty) {
      throw Exception('Please log in first. Your session may have expired.');
    }

    final url = Uri.parse('${ApiConstants.exams}/$cleanExamId/questions');
    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'Authorization': 'Bearer $token',
    };

    final bodyMap = Map<String, dynamic>.from(questionPayload)
      ..remove('_id')
      ..remove('reviewedBy')
      ..remove('reviewedAt');

    final response = await http
        .post(url, headers: headers, body: json.encode(bodyMap))
        .timeout(const Duration(seconds: 30));

    Map<String, dynamic> responseData = {};
    try {
      if (response.body.isNotEmpty) {
        final decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic>) {
          responseData = decoded;
        }
      }
    } catch (_) {}

    if (response.statusCode == 401) {
      throw Exception(
        'Authentication required. Session expired or Bearer token missing.',
      );
    }
    if (response.statusCode == 403) {
      throw Exception('Access forbidden (403). Admin permissions required.');
    }
    if (response.statusCode == 200 || response.statusCode == 201) {
      if (responseData['success'] == false) {
        throw Exception(
          (responseData['message'] ??
                  responseData['error'] ??
                  'Failed to add question')
              .toString(),
        );
      }
      return responseData;
    }

    final errorMessage =
        responseData['message'] ??
        responseData['error'] ??
        (response.body.isNotEmpty
            ? response.body
            : 'Failed to add question (${response.statusCode})');
    throw Exception(errorMessage.toString());
  }
}
