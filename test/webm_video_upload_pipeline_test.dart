import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:homeopathy/admin/screens/courses/course_view/add_lessons/add_lesson_dialog.dart';
import 'package:homeopathy/models/video_part_model.dart';
import 'package:homeopathy/services/s3_media_upload_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class RecordedHttpRequest {
  final String method;
  final Uri uri;
  final Map<String, List<String>> headers;
  final String body;

  RecordedHttpRequest({
    required this.method,
    required this.uri,
    required this.headers,
    required this.body,
  });
}

class PipelineMockHttpHeaders extends Fake implements HttpHeaders {
  final Map<String, List<String>> _headers = {};

  @override
  ContentType? contentType;

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    _headers[name.toLowerCase()] = [value.toString()];
  }

  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {
    _headers.putIfAbsent(name.toLowerCase(), () => []).add(value.toString());
  }

  @override
  List<String>? operator [](String name) => _headers[name.toLowerCase()];

  @override
  String? value(String name) => _headers[name.toLowerCase()]?.firstOrNull;

  @override
  void forEach(void Function(String name, List<String> values) action) {
    _headers.forEach(action);
  }

  @override
  void remove(String name, Object value) {
    _headers[name.toLowerCase()]?.remove(value.toString());
  }

  @override
  void removeAll(String name) {
    _headers.remove(name.toLowerCase());
  }
}

class PipelineMockHttpResponse extends Fake implements HttpClientResponse {
  final int _statusCode;
  final HttpHeaders _responseHeaders;
  final Stream<List<int>> _stream;

  PipelineMockHttpResponse({
    this._statusCode = 200,
    required Map<String, dynamic> responseData,
    Map<String, String>? customHeaders,
  })  : _responseHeaders = _buildHeaders(customHeaders),
        _stream = Stream<List<int>>.value(utf8.encode(jsonEncode(responseData)));

  @override
  Stream<S> cast<S>() => _stream.cast<S>();

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) =>
      _stream.listen(
        onData,
        onError: onError,
        onDone: onDone,
        cancelOnError: cancelOnError,
      );

  static HttpHeaders _buildHeaders(Map<String, String>? customHeaders) {
    final h = PipelineMockHttpHeaders();
    h.set('content-type', 'application/json');
    if (customHeaders != null) {
      customHeaders.forEach((k, v) => h.set(k, v));
    }
    return h;
  }

  @override
  int get statusCode => _statusCode;

  @override
  int get contentLength => -1;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  bool get isRedirect => false;

  @override
  bool get persistentConnection => true;

  @override
  String get reasonPhrase => _statusCode == 200 ? 'OK' : 'Error';

  @override
  List<RedirectInfo> get redirects => const [];

  @override
  HttpHeaders get headers => _responseHeaders;
}

class PipelineMockHttpRequest extends Fake implements HttpClientRequest {
  final String _method;
  final Uri _url;
  final List<RecordedHttpRequest> _recorder;
  final List<int> _bodyBytes = [];
  final PipelineMockHttpResponse Function(RecordedHttpRequest) _responseBuilder;

  PipelineMockHttpRequest(
    this._method,
    this._url,
    this._recorder,
    this._responseBuilder,
  );

  @override
  final HttpHeaders headers = PipelineMockHttpHeaders();

  @override
  bool followRedirects = true;

  @override
  int maxRedirects = 5;

  @override
  int contentLength = -1;

  @override
  bool bufferOutput = true;

  @override
  bool persistentConnection = true;

  @override
  void add(List<int> data) {
    _bodyBytes.addAll(data);
  }

  @override
  void write(Object? obj) {
    if (obj != null) {
      _bodyBytes.addAll(utf8.encode(obj.toString()));
    }
  }

  @override
  Future addStream(Stream<List<int>> stream) async {
    await for (final chunk in stream) {
      _bodyBytes.addAll(chunk);
    }
  }

  @override
  void abort([Object? exception, StackTrace? stackTrace]) {}

  @override
  Future<HttpClientResponse> close() async {
    final recorded = RecordedHttpRequest(
      method: _method,
      uri: _url,
      headers: (headers as PipelineMockHttpHeaders)._headers,
      body: utf8.decode(_bodyBytes, allowMalformed: true),
    );
    _recorder.add(recorded);
    return _responseBuilder(recorded);
  }
}

class PipelineMockHttpClient extends Fake implements HttpClient {
  final List<RecordedHttpRequest> recordedRequests = [];
  bool rejectNextInitiate = false;
  String rejectMessage = 'WebM file rejected by storage provider';
  String currentKey = 'courses/mod1/recorded_lesson.webm';

  @override
  bool autoUncompress = true;

  @override
  Duration? connectionTimeout;

  @override
  Duration idleTimeout = const Duration(seconds: 15);

  @override
  int? maxConnectionsPerHost;

  @override
  String? userAgent;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    return PipelineMockHttpRequest(method, url, recordedRequests, (req) {
      final path = req.uri.path;

      // S3 Multipart Initiate
      if (path.contains('s3-upload/multipart/initiate')) {
        if (rejectNextInitiate) {
          return PipelineMockHttpResponse(
            statusCode: 400,
            responseData: {
              'success': false,
              'message': rejectMessage,
              'error': rejectMessage,
            },
          );
        }
        try {
          final parsedBody = jsonDecode(req.body);
          if (parsedBody is Map && parsedBody['fileName'] != null) {
            currentKey = 'courses/mod1/${parsedBody['fileName']}';
          }
        } catch (_) {}
        return PipelineMockHttpResponse(
          responseData: {
            'success': true,
            'status': 'success',
            'uploadId': 'upload_id_webm_123',
            's3Key': currentKey,
            'key': currentKey,
          },
        );
      }

      // S3 Multipart Part URL
      if (path.contains('s3-upload/multipart/part-url')) {
        return PipelineMockHttpResponse(
          responseData: {
            'success': true,
            'uploadUrl': 'http://localhost/upload/part/1',
            'url': 'http://localhost/upload/part/1',
          },
        );
      }

      // S3 PUT part
      if (req.method == 'PUT' && !path.contains('lessons')) {
        return PipelineMockHttpResponse(
          responseData: {},
          customHeaders: {'etag': '"mock-etag-part-1"'},
        );
      }

      // S3 Multipart Complete
      if (path.contains('s3-upload/multipart/complete')) {
        return PipelineMockHttpResponse(
          responseData: {
            'success': true,
            'status': 'success',
            's3Key': currentKey,
            'key': currentKey,
            'url': 'https://s3.example.com/$currentKey',
            'secureUrl': 'https://s3.example.com/$currentKey',
          },
        );
      }

      // Course lesson API (POST / PUT)
      if (path.contains('lessons')) {
        return PipelineMockHttpResponse(
          responseData: {
            'success': true,
            'status': 'success',
            'data': {
              'id': 'les_test_webm',
              'lessonTitle': 'WebM Test Lesson',
            },
          },
        );
      }

      return PipelineMockHttpResponse(responseData: {'success': true});
    });
  }

  @override
  Future<HttpClientRequest> postUrl(Uri url) async => openUrl('POST', url);
  @override
  Future<HttpClientRequest> getUrl(Uri url) async => openUrl('GET', url);
  @override
  Future<HttpClientRequest> putUrl(Uri url) async => openUrl('PUT', url);
  @override
  Future<HttpClientRequest> deleteUrl(Uri url) async => openUrl('DELETE', url);
  @override
  void close({bool force = false}) {}
}

class PipelineMockHttpOverrides extends HttpOverrides {
  final PipelineMockHttpClient client;
  PipelineMockHttpOverrides(this.client);

  @override
  HttpClient createHttpClient(SecurityContext? context) => client;
}

class PipelineFakeFilePicker extends FilePicker {
  List<PlatformFile>? filesToReturn;
  List<String>? lastAllowedExtensions;
  FileType? lastFileType;
  bool lastAllowMultiple = false;

  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = true,
    int compressionQuality = 30,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async {
    lastFileType = type;
    lastAllowedExtensions = allowedExtensions;
    lastAllowMultiple = allowMultiple;
    if (filesToReturn == null) return null;
    return FilePickerResult(filesToReturn!);
  }

  @override
  Future<bool?> clearTemporaryFiles() async => null;
  @override
  Future<String?> getDirectoryPath({
    String? dialogTitle,
    String? initialDirectory,
    bool lockParentWindow = false,
    bool initialDirectoryCanBeNull = true,
  }) async =>
      null;
  @override
  Future<String?> saveFile({
    String? dialogTitle,
    String? fileName,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Uint8List? bytes,
    bool lockParentWindow = false,
  }) async =>
      null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PipelineMockHttpClient mockHttpClient;
  late PipelineFakeFilePicker fakePicker;
  late Directory tempDir;

  setUpAll(() async {
    mockHttpClient = PipelineMockHttpClient();
    HttpOverrides.global = PipelineMockHttpOverrides(mockHttpClient);
    tempDir = await Directory.systemTemp.createTemp('webm_upload_test_');
    Hive.init(tempDir.path);
    final box = await Hive.openBox('authBox');
    await box.put('token', 'mock_auth_token_webm');
    SharedPreferences.setMockInitialValues({
      'admin_token': 'mock_auth_token_webm',
      'auth_token': 'mock_auth_token_webm',
      'token': 'mock_auth_token_webm',
    });
  });

  tearDownAll(() async {
    HttpOverrides.global = null;
    await Hive.close();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  setUp(() {
    mockHttpClient.recordedRequests.clear();
    mockHttpClient.rejectNextInitiate = false;
    fakePicker = PipelineFakeFilePicker();
    FilePicker.platform = fakePicker;
  });

  Widget buildTestDialog({
    bool isEdit = false,
    String? initialLessonTitle = 'WebM Masterclass Lesson',
    List<LessonAttachmentItem>? initialAttachments,
    dynamic lesson,
    Function(Map<String, dynamic>)? onUpdate,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 800,
            height: 1000,
            child: AddLessonDialog(
              isEdit: isEdit,
              courseId: 'course_webm_123',
              initialModuleId: 'mod_webm_1',
              initialLessonId: isEdit ? 'lesson_webm_1' : null,
              initialLessonTitle: initialLessonTitle,
              initialAttachments: initialAttachments,
              lesson: lesson,
              onUpdate: onUpdate,
            ),
          ),
        ),
      ),
    );
  }

  group('WebM Video Upload Pipeline & Integration Suite', () {
    setUpAll(() {
      AddLessonDialog.enableWebmFormat = true;
    });
    tearDownAll(() {
      AddLessonDialog.enableWebmFormat = false;
    });

    test('1. S3MediaUploadService detects video/webm for WebM files and video/mp4 for MP4 files', () async {
      final webmFile = PlatformFile(
        name: 'clinical_case.webm',
        size: 1024 * 1024 * 10,
        bytes: Uint8List.fromList(List.generate(1024 * 1024 * 10, (i) => i % 256)),
      );

      final resultWebm = await S3MediaUploadService.instance.uploadVideo(
        file: webmFile,
      );

      expect(resultWebm['contentType'], 'video/webm',
          reason: 'WebM must send video/webm and never video/mp4');
      expect(resultWebm['storageProvider'], 's3');
      expect(resultWebm['fileName'], 'clinical_case.webm');

      // Verify multipart initiate payload contained video/webm
      final initiateReq = mockHttpClient.recordedRequests.firstWhere(
        (r) => r.uri.path.contains('s3-upload/multipart/initiate'),
      );
      final body = jsonDecode(initiateReq.body) as Map<String, dynamic>;
      expect(body['contentType'], 'video/webm');
      expect(body['fileName'], 'clinical_case.webm');
      expect(body['fileSize'], 1024 * 1024 * 10);

      // Now verify MP4 sends video/mp4
      final mp4File = PlatformFile(
        name: 'pathology_lecture.mp4',
        size: 1024 * 1024 * 5,
        bytes: Uint8List.fromList(List.generate(1024 * 1024 * 5, (i) => i % 256)),
      );

      mockHttpClient.recordedRequests.clear();
      final resultMp4 = await S3MediaUploadService.instance.uploadVideo(
        file: mp4File,
      );

      expect(resultMp4['contentType'], 'video/mp4');
      expect(resultMp4['fileName'], 'pathology_lecture.mp4');

      final initiateReqMp4 = mockHttpClient.recordedRequests.firstWhere(
        (r) => r.uri.path.contains('s3-upload/multipart/initiate'),
      );
      final bodyMp4 = jsonDecode(initiateReqMp4.body) as Map<String, dynamic>;
      expect(bodyMp4['contentType'], 'video/mp4');
      expect(bodyMp4['fileName'], 'pathology_lecture.mp4');
    });

    test('2. VideoPartModel displays WebM Video subtitle for WebM files without duration', () {
      final webmPart = VideoPartModel.fromJson({
        'title': 'recorded_surgery.webm',
        'fileName': 'recorded_surgery.webm',
        's3Key': 'courses/mod1/recorded_surgery.webm',
        'storageProvider': 's3',
        'contentType': 'video/webm',
        'size': 1024 * 1024 * 15, // 15 MB
      });

      expect(webmPart.displaySubtitle, '15.00 MB • WebM Video');

      final mp4Part = VideoPartModel.fromJson({
        'title': 'recorded_surgery.mp4',
        'fileName': 'recorded_surgery.mp4',
        's3Key': 'courses/mod1/recorded_surgery.mp4',
        'storageProvider': 's3',
        'contentType': 'video/mp4',
        'size': 1024 * 1024 * 20, // 20 MB
      });

      expect(mp4Part.displaySubtitle, '20.00 MB • MP4 Video');
    });

    testWidgets('3. AddLessonDialog: WebM selection routes to S3 multipart upload with video/webm', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildTestDialog());
      await tester.pump();

      // Open dropdown and select WebM
      final dropdownFinder = find.byKey(const ValueKey('video_format_dropdown'));
      await tester.ensureVisible(dropdownFinder);
      await tester.tap(dropdownFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      final webmOptionFinder = find.byKey(const ValueKey('video_format_option_webm')).last;
      await tester.tap(webmOptionFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      // Return a WebM file from picker
      fakePicker.filesToReturn = [
        PlatformFile(
          name: 'cardiology_part1.webm',
          size: 1024 * 1024 * 9,
          bytes: Uint8List.fromList(List.generate(1024 * 1024 * 9, (i) => i % 256)),
        ),
      ];

      final chooseBtnFinder = find.widgetWithText(OutlinedButton, 'Choose Videos');
      await tester.ensureVisible(chooseBtnFinder);
      await tester.tap(chooseBtnFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 600));

      // Filename preserved
      expect(find.text('cardiology_part1.webm'), findsOneWidget);

      // Verify S3 Multipart Initiate was sent with contentType: video/webm
      final initiateReq = mockHttpClient.recordedRequests.firstWhere(
        (r) => r.uri.path.contains('s3-upload/multipart/initiate'),
      );
      final body = jsonDecode(initiateReq.body) as Map<String, dynamic>;
      expect(body['fileName'], 'cardiology_part1.webm');
      expect(body['contentType'], 'video/webm');
    });

    testWidgets('4. AddLessonDialog: Submitting WebM lesson submits videoFormat and s3Key correctly', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      Map<String, dynamic>? updatedLesson;

      await tester.pumpWidget(buildTestDialog(
        onUpdate: (data) {
          updatedLesson = data;
        },
      ));
      await tester.pump();

      // Select WebM format
      final dropdownFinder = find.byKey(const ValueKey('video_format_dropdown'));
      await tester.ensureVisible(dropdownFinder);
      await tester.tap(dropdownFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.tap(find.byKey(const ValueKey('video_format_option_webm')).last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      // Pick WebM file
      fakePicker.filesToReturn = [
        PlatformFile(
          name: 'neuro_demo.webm',
          size: 1024 * 1024 * 8,
          bytes: Uint8List.fromList(List.generate(1024 * 1024 * 8, (i) => i % 256)),
        ),
      ];

      final chooseBtnFinder = find.widgetWithText(OutlinedButton, 'Choose Videos');
      await tester.ensureVisible(chooseBtnFinder);
      await tester.tap(chooseBtnFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 600));

      // Clear recorded requests to isolate the API submission
      mockHttpClient.recordedRequests.clear();

      // Click Add Lesson
      final addBtnFinder = find.widgetWithText(ElevatedButton, 'Add Lesson');
      await tester.ensureVisible(addBtnFinder);
      await tester.tap(addBtnFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // Verify onUpdate payload
      expect(updatedLesson, isNotNull);
      expect(updatedLesson!['videoFormat'], 'webm');
      expect(updatedLesson!['s3Key'], contains('.webm'));
      expect(updatedLesson!['storageProvider'], 's3');

      // Verify the POST request to /lessons
      final postReq = mockHttpClient.recordedRequests.firstWhere(
        (r) => r.method == 'POST' && r.uri.path.contains('lessons'),
      );
      final body = jsonDecode(postReq.body) as Map<String, dynamic>;
      expect(body['videoFormat'], 'webm');
      expect(body['storageProvider'], 's3');
      expect(body['s3Key'], contains('.webm'));
      final parts = body['videoParts'] as List;
      expect(parts.isNotEmpty, isTrue);
      expect(parts[0]['fileName'], 'neuro_demo.webm');
      expect(parts[0]['videoFormat'], 'webm');
    });

    testWidgets('5. Edit Lesson: Replacing existing video with WebM preserves .webm and uploads via S3 multipart', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      Map<String, dynamic>? updatedLesson;

      final existingLesson = {
        'id': 'lesson_webm_1',
        'title': 'Existing Orthopedics Lesson',
        'lessonType': 'Recorded Video',
        'courseId': 'course_webm_123',
        'moduleId': 'mod_webm_1',
        'videoParts': [
          {
            'name': 'old_lecture.mp4',
            'title': 'old_lecture.mp4',
            'url': 'https://s3.example.com/old_lecture.mp4',
            's3Key': 'courses/mod1/old_lecture.mp4',
            'storageProvider': 's3',
          }
        ],
      };

      await tester.pumpWidget(buildTestDialog(
        isEdit: true,
        lesson: existingLesson,
        onUpdate: (data) {
          updatedLesson = data;
        },
      ));
      await tester.pump();

      // Switch output format to WebM
      final dropdownFinder = find.byKey(const ValueKey('video_format_dropdown'));
      await tester.ensureVisible(dropdownFinder);
      await tester.tap(dropdownFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.tap(find.byKey(const ValueKey('video_format_option_webm')).last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      // Setup picker for replacement WebM file
      fakePicker.filesToReturn = [
        PlatformFile(
          name: 'updated_ortho.webm',
          size: 1024 * 1024 * 12,
          bytes: Uint8List.fromList(List.generate(1024 * 1024 * 12, (i) => i % 256)),
        ),
      ];

      // Tap Replace Video button (tooltip "Replace Video File")
      final replaceBtnFinder = find.byTooltip('Replace Video File');
      await tester.ensureVisible(replaceBtnFinder);
      await tester.tap(replaceBtnFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.text('updated_ortho.webm'), findsOneWidget);

      // Verify S3 initiate sent updated_ortho.webm and video/webm
      final initiateReq = mockHttpClient.recordedRequests.firstWhere(
        (r) => r.uri.path.contains('s3-upload/multipart/initiate'),
      );
      final body = jsonDecode(initiateReq.body) as Map<String, dynamic>;
      expect(body['fileName'], 'updated_ortho.webm');
      expect(body['contentType'], 'video/webm');

      // Click Update button to save
      mockHttpClient.recordedRequests.clear();
      final updateBtnFinder = find.widgetWithText(ElevatedButton, 'Update');
      await tester.ensureVisible(updateBtnFinder);
      await tester.tap(updateBtnFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(updatedLesson, isNotNull);
      expect(updatedLesson!['videoFormat'], 'webm');
      expect(updatedLesson!['videoParts'][0]['fileName'], 'updated_ortho.webm');
      expect(updatedLesson!['videoParts'][0]['videoFormat'], 'webm');
    });

    testWidgets('6. Rejection by backend shows clear error without silent fallback', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      // Configure mock server to reject WebM multipart initiate
      mockHttpClient.rejectNextInitiate = true;
      mockHttpClient.rejectMessage = 'Storage provider rejected WebM format';

      await tester.pumpWidget(buildTestDialog());
      await tester.pump();

      final dropdownFinder = find.byKey(const ValueKey('video_format_dropdown'));
      await tester.ensureVisible(dropdownFinder);
      await tester.tap(dropdownFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.tap(find.byKey(const ValueKey('video_format_option_webm')).last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      fakePicker.filesToReturn = [
        PlatformFile(
          name: 'rejected_file.webm',
          size: 1024 * 1024 * 4,
          bytes: Uint8List.fromList(List.generate(1024 * 1024 * 4, (i) => i % 256)),
        ),
      ];

      final chooseBtnFinder = find.widgetWithText(OutlinedButton, 'Choose Videos');
      await tester.ensureVisible(chooseBtnFinder);
      await tester.tap(chooseBtnFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));

      // Error message is displayed in the UI
      expect(find.textContaining('Storage provider rejected WebM format'), findsOneWidget);

      // Verify it did NOT attempt to call Cloudinary upload endpoint
      final cloudinaryReqs = mockHttpClient.recordedRequests.where(
        (r) => r.uri.host.contains('cloudinary'),
      );
      expect(cloudinaryReqs, isEmpty, reason: 'Must not silently fallback to Cloudinary');
    });
  });
}
