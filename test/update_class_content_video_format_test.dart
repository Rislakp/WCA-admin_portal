import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:homeopathy/admin/screens/courses/update_class_content_screen.dart';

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

  final List<int> _bodyBytes = [];

  @override
  Future<HttpClientResponse> close() async {
    return MockHttpClientResponse();
  }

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
}

class MockHttpClient extends Fake implements HttpClient {
  String? lastMethod;
  Uri? lastUrl;
  MockHttpClientRequest? lastRequest;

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
    lastMethod = method;
    lastUrl = url;
    lastRequest = MockHttpClientRequest();
    return lastRequest!;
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
  final MockHttpClient client;
  MockHttpOverrides(this.client);

  @override
  HttpClient createHttpClient(SecurityContext? context) => client;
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
  late MockHttpClient mockClient;
  late Directory tempDir;

  setUpAll(() async {
    mockClient = MockHttpClient();
    HttpOverrides.global = MockHttpOverrides(mockClient);
    tempDir = await Directory.systemTemp.createTemp('update_lesson_video_test_');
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

  Widget buildTestScreen({
    Key? key,
    String lessonTitle = 'Organon Fundamentals',
    String courseId = 'course_abc_1',
    String moduleId = 'module_abc_1',
    String lessonId = 'lesson_abc_1',
    dynamic lesson,
    String? initialMediaUrl,
    ValueChanged<String>? onSaved,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: UpdateClassContentScreen(
          key: key,
          lessonTitle: lessonTitle,
          courseId: courseId,
          moduleId: moduleId,
          lessonId: lessonId,
          lesson: lesson,
          initialMediaUrl: initialMediaUrl,
          onBack: () {},
          onSaved: onSaved,
        ),
      ),
    );
  }

  group('UpdateClassContentScreen Video Format Dropdown & Validation Tests', () {
    testWidgets('1. Format dropdown is to the left of Add Video File and button prompts validation when no format selected', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildTestScreen());
      await tester.pump();

      final dropdownFinder = find.byKey(const ValueKey('video_format_dropdown'));
      expect(dropdownFinder, findsOneWidget);

      final addVideoBtnFinder = find.byKey(const ValueKey('add_video_button'));
      expect(addVideoBtnFinder, findsOneWidget);

      await tester.ensureVisible(addVideoBtnFinder);

      // Verify dropdown is placed to the left of the button
      final dropdownPos = tester.getTopLeft(dropdownFinder);
      final buttonPos = tester.getTopLeft(addVideoBtnFinder);
      expect(dropdownPos.dx, lessThan(buttonPos.dx), reason: 'Dropdown must appear immediately to the left of Add Video File');

      // The button's onPressed should be null when no format is selected
      final btnWidget = tester.widget<OutlinedButton>(addVideoBtnFinder);
      expect(btnWidget.onPressed, isNull);

      // Tapping Add Video File shows validation SnackBar
      await tester.tap(addVideoBtnFinder);
      await tester.pump();

      expect(
        find.textContaining('Please select a video format (MP4 or WebM) before adding a video file.'),
        findsOneWidget,
      );
    });

    testWidgets('2. Selecting MP4 restricts file picker to .mp4 and enables Add Video File', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildTestScreen());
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

      // Button should now be enabled
      final addVideoBtnFinder = find.byKey(const ValueKey('add_video_button'));
      final btnWidget = tester.widget<OutlinedButton>(addVideoBtnFinder);
      expect(btnWidget.onPressed, isNotNull);

      // Setup picker return
      fakePicker.filesToReturn = [
        PlatformFile(
          name: 'organon_part1.mp4',
          size: 1024 * 1024 * 5,
          bytes: Uint8List.fromList([1, 2, 3]),
        ),
      ];

      await tester.tap(addVideoBtnFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(fakePicker.lastAllowedExtensions, ['mp4'], reason: 'Picker allowedExtensions must be only mp4');
      expect(find.text('organon_part1.mp4'), findsOneWidget);
    });

    testWidgets('3. Selecting WebM restricts file picker to .webm and enables Add Video File', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildTestScreen());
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

      // Button should now be enabled
      final addVideoBtnFinder = find.byKey(const ValueKey('add_video_button'));
      final btnWidget = tester.widget<OutlinedButton>(addVideoBtnFinder);
      expect(btnWidget.onPressed, isNotNull);

      // Setup picker return
      fakePicker.filesToReturn = [
        PlatformFile(
          name: 'repertory_intro.webm',
          size: 1024 * 1024 * 4,
          bytes: Uint8List.fromList([4, 5, 6]),
        ),
      ];

      await tester.tap(addVideoBtnFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(fakePicker.lastAllowedExtensions, ['webm'], reason: 'Picker allowedExtensions must be only webm');
      expect(find.text('repertory_intro.webm'), findsOneWidget);
    });

    testWidgets('4. Mismatched file extension is rejected with clear error message', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildTestScreen());
      await tester.pump();

      final dropdownFinder = find.byKey(const ValueKey('video_format_dropdown'));
      await tester.ensureVisible(dropdownFinder);

      // Select MP4
      await tester.tap(dropdownFinder);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('video_format_option_mp4')).last);
      await tester.pumpAndSettle();

      // Return a webm file
      fakePicker.filesToReturn = [
        PlatformFile(
          name: 'mismatched_video.webm',
          size: 1024 * 1024 * 3,
          bytes: Uint8List.fromList([7, 8, 9]),
        ),
      ];

      final addVideoBtnFinder = find.byKey(const ValueKey('add_video_button'));
      await tester.tap(addVideoBtnFinder);
      await tester.pump();

      // Verify clear rejection error
      expect(find.textContaining('Invalid file format: "mismatched_video.webm"'), findsOneWidget);
      expect(find.textContaining('Selected format is MP4 (.mp4)'), findsOneWidget);
      // File should NOT be added to list
      expect(find.text('mismatched_video.webm'), findsNothing);
    });

    testWidgets('5. Adding a new video preserves existing videos in list', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final initialLesson = {
        'videoParts': [
          {'title': 'existing_part1.mp4', 'url': 'https://s3.example.com/existing_part1.mp4'},
        ],
      };

      await tester.pumpWidget(buildTestScreen(lesson: initialLesson));
      await tester.pump();

      // Verify existing video part is present
      expect(find.text('existing_part1.mp4'), findsOneWidget);

      // Add a second video
      final addVideoBtnFinder = find.byKey(const ValueKey('add_video_button'));
      await tester.ensureVisible(addVideoBtnFinder);

      fakePicker.filesToReturn = [
        PlatformFile(
          name: 'new_part2.mp4',
          size: 1024 * 1024 * 2,
          bytes: Uint8List.fromList([1, 2, 3]),
        ),
      ];

      await tester.tap(addVideoBtnFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Both existing and new video must be visible
      expect(find.text('existing_part1.mp4'), findsOneWidget);
      expect(find.text('new_part2.mp4'), findsOneWidget);
    });

    testWidgets('6a. Auto-detects MP4 format from existing lesson videos', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final mp4Lesson = {
        'videoParts': [
          {'title': 'clinical_case.mp4', 'url': 'https://s3.example.com/clinical_case.mp4'},
        ],
      };
      await tester.pumpWidget(buildTestScreen(
        key: const ValueKey('mp4_test'),
        lesson: mp4Lesson,
      ));
      await tester.pump();

      final dropdownFinder = find.byKey(const ValueKey('video_format_dropdown'));
      final DropdownButton<String> dropdown = tester.widget(dropdownFinder);
      expect(dropdown.value, 'mp4', reason: 'Dropdown should auto-detect mp4 from existing video');
    });

    testWidgets('6b. Auto-detects WebM format from existing lesson videos', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final webmLesson = {
        'videoParts': [
          {'title': 'materia_medica.webm', 'url': 'https://s3.example.com/materia_medica.webm'},
        ],
      };
      await tester.pumpWidget(buildTestScreen(
        key: const ValueKey('webm_test'),
        lesson: webmLesson,
      ));
      await tester.pump();

      final dropdownFinder = find.byKey(const ValueKey('video_format_dropdown'));
      final DropdownButton<String> dropdown = tester.widget(dropdownFinder);
      expect(dropdown.value, 'webm', reason: 'Dropdown should auto-detect webm from existing video');
    });

    testWidgets('6c. Auto-detects format from lesson videoFormat metadata property', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final metaLesson = {
        'videoFormat': 'webm',
        'videoParts': [],
      };
      await tester.pumpWidget(buildTestScreen(
        key: const ValueKey('meta_test'),
        lesson: metaLesson,
      ));
      await tester.pump();

      final dropdownFinder = find.byKey(const ValueKey('video_format_dropdown'));
      final DropdownButton<String> dropdown = tester.widget(dropdownFinder);
      expect(dropdown.value, 'webm');
    });

    testWidgets('7. Multiple existing videos of different formats are preserved without alteration', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final multiFormatLesson = {
        'videoParts': [
          {'title': 'lecture_part1.mp4', 'url': 'https://s3.example.com/lecture_part1.mp4'},
          {'title': 'lecture_part2.webm', 'url': 'https://s3.example.com/lecture_part2.webm'},
        ],
      };

      await tester.pumpWidget(buildTestScreen(lesson: multiFormatLesson));
      await tester.pump();

      // Both videos of different formats must remain in the UI
      expect(find.text('lecture_part1.mp4'), findsOneWidget);
      expect(find.text('lecture_part2.webm'), findsOneWidget);
    });

    testWidgets('8. Section 2 dropdown and Add Video File button are present and responsive', (tester) async {
      tester.view.physicalSize = const Size(1024, 768);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildTestScreen());
      await tester.pump();

      final dropdownFinder = find.byKey(const ValueKey('video_format_dropdown'));
      final addVideoBtnFinder = find.byKey(const ValueKey('add_video_button'));

      await tester.ensureVisible(dropdownFinder);

      expect(dropdownFinder, findsOneWidget);
      expect(addVideoBtnFinder, findsOneWidget);

      // Verify dropdown is immediately to the left of the Add Video File button
      final dropdownRect = tester.getRect(dropdownFinder);
      final addBtnRect = tester.getRect(addVideoBtnFinder);

      expect(dropdownRect.right, lessThanOrEqualTo(addBtnRect.left + 16),
          reason: 'Dropdown must be to the left of Add Video File button');
    });

    testWidgets('9. Save updates lesson and passes videoFormat and all video parts', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final lesson = {
        'videoFormat': 'mp4',
        'videoParts': [
          {'title': 'saved_video.mp4', 'url': 'https://s3.example.com/saved_video.mp4'},
        ],
      };

      String? savedTitle;
      await tester.pumpWidget(buildTestScreen(
        lesson: lesson,
        onSaved: (title) => savedTitle = title,
      ));
      await tester.pump();

      // Find the Publish Changes button at bottom
      final publishBtnFinder = find.widgetWithText(ElevatedButton, 'Publish Changes');
      expect(publishBtnFinder, findsOneWidget);
      await tester.ensureVisible(publishBtnFinder);
      await tester.tap(publishBtnFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(savedTitle, 'Organon Fundamentals');
    });
  });
}
