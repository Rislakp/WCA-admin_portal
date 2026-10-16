import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:homeopathy/admin/screens/courses/course_view/add_lessons/add_lesson_dialog.dart';

class MockHttpHeaders extends Fake implements HttpHeaders {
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

class MockHttpClientResponse extends Fake implements HttpClientResponse {
  @override
  int get statusCode => 200;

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
  String get reasonPhrase => 'OK';

  @override
  List<RedirectInfo> get redirects => const [];

  @override
  final HttpHeaders headers = MockHttpHeaders();

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    final responseBody = utf8.encode(jsonEncode({
      'success': true,
      'status': 'success',
      'uploadUrl': 'http://localhost/upload',
      'url': 'https://s3.example.com/mock_video.mp4',
      'secureUrl': 'https://s3.example.com/mock_video.mp4',
      's3Key': 'courses/mod1/mock_video.mp4',
      'key': 'courses/mod1/mock_video.mp4',
      'data': {
        'uploadUrl': 'http://localhost/upload',
        'url': 'https://s3.example.com/mock_video.mp4',
        'secureUrl': 'https://s3.example.com/mock_video.mp4',
        's3Key': 'courses/mod1/mock_video.mp4',
        'key': 'courses/mod1/mock_video.mp4',
      },
    }));
    return Stream<List<int>>.value(responseBody).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }
}

class MockHttpClientRequest extends Fake implements HttpClientRequest {
  @override
  final HttpHeaders headers = MockHttpHeaders();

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
  Future<HttpClientResponse> close() async {
    return MockHttpClientResponse();
  }

  @override
  void add(List<int> data) {}

  @override
  void write(Object? obj) {}

  @override
  Future addStream(Stream<List<int>> stream) async {
    await stream.drain();
  }

  @override
  void abort([Object? exception, StackTrace? stackTrace]) {}
}

class MockHttpClient extends Fake implements HttpClient {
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
    return MockHttpClientRequest();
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

class MockHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => MockHttpClient();
}

class FakeFilePicker extends FilePicker {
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
  }) async => null;

  @override
  Future<String?> saveFile({
    String? dialogTitle,
    String? fileName,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Uint8List? bytes,
    bool lockParentWindow = false,
  }) async => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeFilePicker fakePicker;
  late Directory tempDir;

  setUpAll(() async {
    HttpOverrides.global = MockHttpOverrides();
    tempDir = await Directory.systemTemp.createTemp('add_lesson_video_test_');
    Hive.init(tempDir.path);
    final box = await Hive.openBox('authBox');
    await box.put('token', 'mock_auth_token');
    SharedPreferences.setMockInitialValues({
      'admin_token': 'mock_auth_token',
      'auth_token': 'mock_auth_token',
      'token': 'mock_auth_token',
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
    fakePicker = FakeFilePicker();
    FilePicker.platform = fakePicker;
  });

  Widget buildTestDialog({
    bool isEdit = false,
    String? initialLessonTitle = 'Test Masterclass Lesson',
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
              courseId: 'course_test_123',
              initialModuleId: 'mod_test_1',
              initialLessonId: isEdit ? 'lesson_test_1' : null,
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

  group('AddLessonDialog Video Format Dropdown & File Picker Validation', () {
    testWidgets('1. Dropdown exists immediately left of Choose Videos and button is disabled or prompts validation if tapped without format', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildTestDialog());
      await tester.pump();

      // Find the format dropdown
      final dropdownFinder = find.byKey(const ValueKey('video_format_dropdown'));
      expect(dropdownFinder, findsOneWidget);

      // Find the Choose Videos button
      final chooseBtnFinder = find.widgetWithText(OutlinedButton, 'Choose Videos');
      expect(chooseBtnFinder, findsOneWidget);

      await tester.ensureVisible(chooseBtnFinder);

      // The button's onPressed should be null when no format is selected
      final btnWidget = tester.widget<OutlinedButton>(chooseBtnFinder);
      expect(btnWidget.onPressed, isNull, reason: 'Choose Videos button must be disabled until format is selected');

      // Tapping Choose Videos when no format is selected displays the validation message
      await tester.tap(chooseBtnFinder);
      await tester.pump();

      expect(
        find.textContaining('Please select a video format'),
        findsOneWidget,
        reason: 'Should display validation message prompting admin to select format',
      );
    });

    testWidgets('2. Selecting MP4 allows picking only .mp4 files', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildTestDialog());
      await tester.pump();

      final dropdownFinder = find.byKey(const ValueKey('video_format_dropdown'));
      await tester.ensureVisible(dropdownFinder);

      // Open dropdown and select MP4
      await tester.tap(dropdownFinder);
      await tester.pumpAndSettle();

      final mp4OptionFinder = find.byKey(const ValueKey('video_format_option_mp4')).last;
      expect(mp4OptionFinder, findsOneWidget);
      await tester.tap(mp4OptionFinder);
      await tester.pumpAndSettle();

      // Choose Videos button should now be enabled
      final chooseBtnFinder = find.widgetWithText(OutlinedButton, 'Choose Videos');
      await tester.ensureVisible(chooseBtnFinder);
      final btnWidget = tester.widget<OutlinedButton>(chooseBtnFinder);
      expect(btnWidget.onPressed, isNotNull);

      // Set fake file picker to return an mp4 file
      fakePicker.filesToReturn = [
        PlatformFile(
          name: 'anatomy_lecture.mp4',
          size: 1024 * 1024 * 5,
          bytes: Uint8List.fromList([1, 2, 3]),
        ),
      ];

      await tester.tap(chooseBtnFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(fakePicker.lastAllowedExtensions, ['mp4'], reason: 'Picker allowedExtensions must be only mp4');
      expect(find.text('anatomy_lecture.mp4'), findsOneWidget);
    });

    testWidgets('3. Selecting WebM allows picking only .webm files', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildTestDialog());
      await tester.pump();

      final dropdownFinder = find.byKey(const ValueKey('video_format_dropdown'));
      await tester.ensureVisible(dropdownFinder);

      // Open dropdown and select WebM
      await tester.tap(dropdownFinder);
      await tester.pumpAndSettle();

      final webmOptionFinder = find.byKey(const ValueKey('video_format_option_webm')).last;
      expect(webmOptionFinder, findsOneWidget);
      await tester.tap(webmOptionFinder);
      await tester.pumpAndSettle();

      // Choose Videos button should be enabled
      final chooseBtnFinder = find.widgetWithText(OutlinedButton, 'Choose Videos');
      await tester.ensureVisible(chooseBtnFinder);
      final btnWidget = tester.widget<OutlinedButton>(chooseBtnFinder);
      expect(btnWidget.onPressed, isNotNull);

      // Set fake file picker to return a webm file
      fakePicker.filesToReturn = [
        PlatformFile(
          name: 'pathology_demo.webm',
          size: 1024 * 1024 * 4,
          bytes: Uint8List.fromList([4, 5, 6]),
        ),
      ];

      await tester.tap(chooseBtnFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(fakePicker.lastAllowedExtensions, ['webm'], reason: 'Picker allowedExtensions must be only webm');
      expect(find.text('pathology_demo.webm'), findsOneWidget);
    });

    testWidgets('4. Mismatched file extension shows clear error and does not upload', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildTestDialog());
      await tester.pump();

      final dropdownFinder = find.byKey(const ValueKey('video_format_dropdown'));
      await tester.ensureVisible(dropdownFinder);

      // Select MP4
      await tester.tap(dropdownFinder);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('video_format_option_mp4')).last);
      await tester.pumpAndSettle();

      // Simulate file picker returning a mismatched file (.webm)
      fakePicker.filesToReturn = [
        PlatformFile(
          name: 'wrong_file.webm',
          size: 1024 * 1024 * 2,
          bytes: Uint8List.fromList([7, 8, 9]),
        ),
      ];

      final chooseBtnFinder = find.widgetWithText(OutlinedButton, 'Choose Videos');
      await tester.ensureVisible(chooseBtnFinder);
      await tester.tap(chooseBtnFinder);
      await tester.pump();

      // Verify clear error message is shown
      expect(find.textContaining('Invalid file format'), findsOneWidget);
      // Verify wrong file is NOT attached
      expect(find.text('wrong_file.webm'), findsNothing);
    });

    testWidgets('5. Cancelling the file picker preserves state cleanly', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildTestDialog());
      await tester.pump();

      final dropdownFinder = find.byKey(const ValueKey('video_format_dropdown'));
      await tester.ensureVisible(dropdownFinder);

      // Select WebM
      await tester.tap(dropdownFinder);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('video_format_option_webm')).last);
      await tester.pumpAndSettle();

      // User cancels picker (returns null)
      fakePicker.filesToReturn = null;

      final chooseBtnFinder = find.widgetWithText(OutlinedButton, 'Choose Videos');
      await tester.ensureVisible(chooseBtnFinder);
      await tester.tap(chooseBtnFinder);
      await tester.pump();

      // No error and state preserved
      expect(find.textContaining('Invalid file format'), findsNothing);
      expect(find.text('No Video File Selected Yet'), findsOneWidget);
    });

    testWidgets('6. Edit Lesson pre-populates existing video format and preserves video preview', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final existingLesson = {
        'id': 'lesson_test_1',
        'title': 'Existing Surgery Lesson',
        'lessonType': 'Recorded Video',
        'videoParts': [
          {
            'name': 'surgery_part1.mp4',
            'title': 'surgery_part1.mp4',
            'url': 'https://s3.example.com/surgery_part1.mp4',
            'secureUrl': 'https://s3.example.com/surgery_part1.mp4',
            's3Key': 'courses/mod1/surgery_part1.mp4',
            'storageProvider': 's3',
          }
        ],
      };

      await tester.pumpWidget(buildTestDialog(
        isEdit: true,
        lesson: existingLesson,
      ));
      await tester.pump();

      final dropdownFinder = find.byKey(const ValueKey('video_format_dropdown'));
      await tester.ensureVisible(dropdownFinder);

      // Dropdown should be auto-detected as mp4
      final dropdown = tester.widget<DropdownButton<String>>(dropdownFinder);
      expect(dropdown.value, 'mp4');

      // Video preview should display the existing video name
      expect(find.text('surgery_part1.mp4'), findsOneWidget);
    });

    testWidgets('7. Saving lesson preserves existing video and lesson data structure', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      Map<String, dynamic>? updatedLesson;

      final existingLesson = {
        'id': 'lesson_test_1',
        'title': 'Existing Surgery Lesson',
        'lessonType': 'Recorded Video',
        'courseId': 'course_test_123',
        'moduleId': 'mod_test_1',
        'videoParts': [
          {
            'name': 'surgery_part1.mp4',
            'title': 'surgery_part1.mp4',
            'url': 'https://s3.example.com/surgery_part1.mp4',
            'secureUrl': 'https://s3.example.com/surgery_part1.mp4',
            's3Key': 'courses/mod1/surgery_part1.mp4',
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

      // Find Update button
      final saveBtnFinder = find.widgetWithText(ElevatedButton, 'Update');
      await tester.ensureVisible(saveBtnFinder);
      await tester.tap(saveBtnFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Callback or update executed
      expect(updatedLesson, isNotNull);
      expect(updatedLesson!['videoParts'], isNotEmpty);
      expect(updatedLesson!['videoParts'][0]['title'], 'surgery_part1.mp4');
    });

    testWidgets('8. Section 2 dropdown and Choose Videos button are present and responsive', (tester) async {
      tester.view.physicalSize = const Size(1024, 768);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildTestDialog());
      await tester.pump();

      final dropdownFinder = find.byKey(const ValueKey('video_format_dropdown'));
      final chooseBtnFinder = find.widgetWithText(OutlinedButton, 'Choose Videos');

      await tester.ensureVisible(dropdownFinder);

      expect(dropdownFinder, findsOneWidget);
      expect(chooseBtnFinder, findsOneWidget);

      // Verify dropdown is immediately to the left of the choose videos button
      final dropdownRect = tester.getRect(dropdownFinder);
      final chooseBtnRect = tester.getRect(chooseBtnFinder);

      expect(dropdownRect.right, lessThanOrEqualTo(chooseBtnRect.left + 16),
          reason: 'Dropdown must be to the left of Choose Videos button');
    });

    testWidgets('9. WEBM video with MP4 selected displays actual WEBM format truthfully and passes MP4 to API', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      Map<String, dynamic>? updatedLesson;

      final webmLesson = {
        'id': 'lesson_webm_1',
        'title': 'Pathology WEBM Lecture',
        'lessonType': 'Recorded Video',
        'courseId': 'course_test_123',
        'moduleId': 'mod_test_1',
        'videoParts': [
          {
            'name': 'pathology_microscope.webm',
            'title': 'pathology_microscope.webm',
            'url': 'https://s3.example.com/pathology_microscope.webm',
            'secureUrl': 'https://s3.example.com/pathology_microscope.webm',
            's3Key': 'courses/mod1/pathology_microscope.webm',
            'storageProvider': 's3',
          }
        ],
      };

      await tester.pumpWidget(buildTestDialog(
        isEdit: true,
        lesson: webmLesson,
        onUpdate: (data) {
          updatedLesson = data;
        },
      ));
      await tester.pump();

      // Dropdown should be initially detected as webm
      final dropdownFinder = find.byKey(const ValueKey('video_format_dropdown'));
      await tester.ensureVisible(dropdownFinder);
      expect(tester.widget<DropdownButton<String>>(dropdownFinder).value, 'webm');

      // Actual format badge must display WEBM
      final badgeFinder = find.byKey(const ValueKey('video_actual_format_badge'));
      expect(badgeFinder, findsOneWidget);
      expect(find.descendant(of: badgeFinder, matching: find.text('WEBM')), findsOneWidget);

      // Status initially shows matching output format
      expect(find.text('Output format: WEBM'), findsOneWidget);

      // Admin changes output format to MP4
      await tester.tap(dropdownFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      final mp4OptionFinder = find.byKey(const ValueKey('video_format_option_mp4')).last;
      await tester.tap(mp4OptionFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      // Dropdown value is now mp4
      expect(tester.widget<DropdownButton<String>>(dropdownFinder).value, 'mp4');

      // Actual format badge still truthfully displays WEBM (no fake conversion!)
      expect(find.descendant(of: badgeFinder, matching: find.text('WEBM')), findsOneWidget);
      expect(find.descendant(of: badgeFinder, matching: find.text('MP4')), findsNothing);

      // Status section explains that transcoding is required server-side
      expect(find.text('Uploaded: WEBM • Selected Output: MP4 (Transcoding required server-side)'), findsOneWidget);

      // When saving the lesson, selected output format is passed to API
      final saveBtnFinder = find.widgetWithText(ElevatedButton, 'Update');
      await tester.ensureVisible(saveBtnFinder);
      await tester.tap(saveBtnFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(updatedLesson, isNotNull);
      expect(updatedLesson!['videoParts'][0]['videoFormat'], 'mp4');
    });

    testWidgets('10. MP4 video with WEBM selected displays actual MP4 format truthfully and passes WEBM to API', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      Map<String, dynamic>? updatedLesson;

      final mp4Lesson = {
        'id': 'lesson_mp4_1',
        'title': 'Anatomy MP4 Lecture',
        'lessonType': 'Recorded Video',
        'courseId': 'course_test_123',
        'moduleId': 'mod_test_1',
        'videoParts': [
          {
            'name': 'anatomy_dissection.mp4',
            'title': 'anatomy_dissection.mp4',
            'url': 'https://s3.example.com/anatomy_dissection.mp4',
            'secureUrl': 'https://s3.example.com/anatomy_dissection.mp4',
            's3Key': 'courses/mod1/anatomy_dissection.mp4',
            'storageProvider': 's3',
          }
        ],
      };

      await tester.pumpWidget(buildTestDialog(
        isEdit: true,
        lesson: mp4Lesson,
        onUpdate: (data) {
          updatedLesson = data;
        },
      ));
      await tester.pump();

      // Dropdown should be initially detected as mp4
      final dropdownFinder = find.byKey(const ValueKey('video_format_dropdown'));
      await tester.ensureVisible(dropdownFinder);
      expect(tester.widget<DropdownButton<String>>(dropdownFinder).value, 'mp4');

      // Actual format badge must display MP4
      final badgeFinder = find.byKey(const ValueKey('video_actual_format_badge'));
      expect(badgeFinder, findsOneWidget);
      expect(find.descendant(of: badgeFinder, matching: find.text('MP4')), findsOneWidget);

      // Status initially shows matching output format
      expect(find.text('Output format: MP4'), findsOneWidget);

      // Admin changes output format to WebM
      await tester.tap(dropdownFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      final webmOptionFinder = find.byKey(const ValueKey('video_format_option_webm')).last;
      await tester.tap(webmOptionFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      // Dropdown value is now webm
      expect(tester.widget<DropdownButton<String>>(dropdownFinder).value, 'webm');

      // Actual format badge still truthfully displays MP4 (no fake conversion!)
      expect(find.descendant(of: badgeFinder, matching: find.text('MP4')), findsOneWidget);
      expect(find.descendant(of: badgeFinder, matching: find.text('WEBM')), findsNothing);

      // Status section explains that transcoding is required server-side
      expect(find.text('Uploaded: MP4 • Selected Output: WEBM (Transcoding required server-side)'), findsOneWidget);

      // When saving the lesson, selected output format is passed to API
      final saveBtnFinder = find.widgetWithText(ElevatedButton, 'Update');
      await tester.ensureVisible(saveBtnFinder);
      await tester.tap(saveBtnFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(updatedLesson, isNotNull);
      expect(updatedLesson!['videoParts'][0]['videoFormat'], 'webm');
    });
  });
}
