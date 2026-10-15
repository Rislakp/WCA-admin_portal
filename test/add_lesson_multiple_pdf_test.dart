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
      'url': 'https://s3.example.com/mock.pdf',
      'secureUrl': 'https://s3.example.com/mock.pdf',
      's3Key': 'courses/mod1/mock.pdf',
      'key': 'courses/mod1/mock.pdf',
      'data': {
        'uploadUrl': 'http://localhost/upload',
        'url': 'https://s3.example.com/mock.pdf',
        'secureUrl': 'https://s3.example.com/mock.pdf',
        's3Key': 'courses/mod1/mock.pdf',
        'key': 'courses/mod1/mock.pdf',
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
    tempDir = await Directory.systemTemp.createTemp('add_lesson_pdf_test_');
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
            height: 900,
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

  group('AddLessonDialog Multiple PDF Selection & Management', () {
    testWidgets('1. Sequential PDF selection appends files and keeps both visible', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildTestDialog());
      await tester.pump();

      final addPdfBtn = find.widgetWithText(OutlinedButton, 'Add PDF Notes');
      expect(addPdfBtn, findsOneWidget);
      await tester.ensureVisible(addPdfBtn);

      // Step A: Pick first PDF
      fakePicker.filesToReturn = [
        PlatformFile(
          name: 'question demo.pdf',
          size: 1024,
          bytes: Uint8List.fromList([1, 2, 3]),
        ),
      ];
      await tester.tap(addPdfBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('question demo.pdf'), findsOneWidget);
      expect(find.text('3. PDF Notes & Study Documents (1)'), findsOneWidget);
      expect(fakePicker.lastAllowMultiple, isTrue, reason: 'File picker must allow multiple files');

      // Step B: Pick second PDF in a separate picker action
      fakePicker.filesToReturn = [
        PlatformFile(
          name: 'second.pdf',
          size: 2048,
          bytes: Uint8List.fromList([4, 5, 6]),
        ),
      ];
      await tester.ensureVisible(addPdfBtn);
      await tester.tap(addPdfBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // Both PDFs must now be visible as separate entries!
      expect(find.text('question demo.pdf'), findsOneWidget, reason: 'First PDF must remain visible');
      expect(find.text('second.pdf'), findsOneWidget, reason: 'Second PDF must be visible');
      expect(find.text('3. PDF Notes & Study Documents (2)'), findsOneWidget);

      // Step C: Pick third PDF in another separate picker action
      fakePicker.filesToReturn = [
        PlatformFile(
          name: 'third_notes.pdf',
          size: 4096,
          bytes: Uint8List.fromList([7, 8, 9]),
        ),
      ];
      await tester.ensureVisible(addPdfBtn);
      await tester.tap(addPdfBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('question demo.pdf'), findsOneWidget);
      expect(find.text('second.pdf'), findsOneWidget);
      expect(find.text('third_notes.pdf'), findsOneWidget);
      expect(find.text('3. PDF Notes & Study Documents (3)'), findsOneWidget);
    });

    testWidgets('2. Multi-file picker action adds all selected PDFs simultaneously', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildTestDialog());
      await tester.pump();

      final addPdfBtn = find.widgetWithText(OutlinedButton, 'Add PDF Notes');
      await tester.ensureVisible(addPdfBtn);

      // Return multiple files in a single pick action
      fakePicker.filesToReturn = [
        PlatformFile(name: 'doc_alpha.pdf', size: 100),
        PlatformFile(name: 'doc_beta.pdf', size: 200),
        PlatformFile(name: 'doc_gamma.pdf', size: 300),
      ];

      await tester.tap(addPdfBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('doc_alpha.pdf'), findsOneWidget);
      expect(find.text('doc_beta.pdf'), findsOneWidget);
      expect(find.text('doc_gamma.pdf'), findsOneWidget);
      expect(find.text('3. PDF Notes & Study Documents (3)'), findsOneWidget);
    });

    testWidgets('3. Duplicate prevention does not add identical PDF twice', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildTestDialog());
      await tester.pump();

      final addPdfBtn = find.widgetWithText(OutlinedButton, 'Add PDF Notes');
      await tester.ensureVisible(addPdfBtn);

      fakePicker.filesToReturn = [
        PlatformFile(name: 'unique_doc.pdf', size: 1024),
      ];
      await tester.tap(addPdfBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('3. PDF Notes & Study Documents (1)'), findsOneWidget);

      // Attempt to pick the exact same file again
      fakePicker.filesToReturn = [
        PlatformFile(name: 'unique_doc.pdf', size: 1024),
      ];
      await tester.ensureVisible(addPdfBtn);
      await tester.tap(addPdfBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // Should still be 1 item, not duplicated
      expect(find.text('3. PDF Notes & Study Documents (1)'), findsOneWidget);
      expect(find.text('unique_doc.pdf'), findsOneWidget);
    });

    testWidgets('4. Individual removal deletes only the targeted PDF and leaves others intact', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildTestDialog());
      await tester.pump();

      final addPdfBtn = find.widgetWithText(OutlinedButton, 'Add PDF Notes');
      await tester.ensureVisible(addPdfBtn);

      fakePicker.filesToReturn = [
        PlatformFile(name: 'keep_1.pdf', size: 100),
        PlatformFile(name: 'delete_me.pdf', size: 200),
        PlatformFile(name: 'keep_2.pdf', size: 300),
      ];
      await tester.tap(addPdfBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('3. PDF Notes & Study Documents (3)'), findsOneWidget);

      // Find the remove button for delete_me.pdf (index 1)
      final removeButtons = find.byTooltip('Remove PDF');
      expect(removeButtons, findsNWidgets(3));

      // Tap remove button for the middle PDF
      await tester.tap(removeButtons.at(1));
      await tester.pump();

      // Verified: delete_me.pdf is gone, keep_1 and keep_2 remain
      expect(find.text('3. PDF Notes & Study Documents (2)'), findsOneWidget);
      expect(find.text('keep_1.pdf'), findsOneWidget);
      expect(find.text('delete_me.pdf'), findsNothing);
      expect(find.text('keep_2.pdf'), findsOneWidget);
    });

    testWidgets('5. Edit Lesson loads existing PDFs and appends newly selected PDFs without overwrite', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final existingPdfs = [
        LessonAttachmentItem(
          id: 'existing_pdf_1',
          name: 'Organon_Ch1.pdf',
          category: 'PDF Notes',
          secureUrl: 'https://s3.example.com/organon_ch1.pdf',
          s3Metadata: {'s3Key': 'courses/mod1/organon_ch1.pdf'},
          isUploaded: true,
        ),
        LessonAttachmentItem(
          id: 'existing_pdf_2',
          name: 'Materia_Medica.pdf',
          category: 'PDF Notes',
          secureUrl: 'https://s3.example.com/materia.pdf',
          s3Metadata: {'s3Key': 'courses/mod1/materia.pdf'},
          isUploaded: true,
        ),
      ];

      await tester.pumpWidget(buildTestDialog(
        isEdit: true,
        initialAttachments: existingPdfs,
      ));
      await tester.pump();

      // Both existing PDFs must be loaded
      expect(find.text('3. PDF Notes & Study Documents (2)'), findsOneWidget);
      expect(find.text('Organon_Ch1.pdf'), findsOneWidget);
      expect(find.text('Materia_Medica.pdf'), findsOneWidget);

      // Add a third PDF during edit
      final addPdfBtn = find.widgetWithText(OutlinedButton, 'Add PDF Notes');
      await tester.ensureVisible(addPdfBtn);

      fakePicker.filesToReturn = [
        PlatformFile(name: 'Repertory_Addon.pdf', size: 5000),
      ];
      await tester.tap(addPdfBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // All 3 PDFs must be displayed!
      expect(find.text('3. PDF Notes & Study Documents (3)'), findsOneWidget);
      expect(find.text('Organon_Ch1.pdf'), findsOneWidget);
      expect(find.text('Materia_Medica.pdf'), findsOneWidget);
      expect(find.text('Repertory_Addon.pdf'), findsOneWidget);
    });

    testWidgets('6. Saving lesson passes all accumulated PDFs in payload data structure', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      Map<String, dynamic>? updatedResult;

      final preloadedAttachments = [
        LessonAttachmentItem(
          id: 'pdf_saved_1',
          name: 'first_lecture.pdf',
          category: 'PDF Notes',
          secureUrl: 'https://s3.example.com/first_lecture.pdf',
          s3Metadata: {'s3Key': 'courses/mod1/first_lecture.pdf'},
          isUploaded: true,
        ),
        LessonAttachmentItem(
          id: 'pdf_saved_2',
          name: 'second_lecture.pdf',
          category: 'PDF Notes',
          secureUrl: 'https://s3.example.com/second_lecture.pdf',
          s3Metadata: {'s3Key': 'courses/mod1/second_lecture.pdf'},
          isUploaded: true,
        ),
      ];

      await tester.pumpWidget(buildTestDialog(
        isEdit: true,
        initialAttachments: preloadedAttachments,
        onUpdate: (data) {
          updatedResult = data;
        },
      ));
      await tester.pump();

      // Tap Update button
      final updateBtn = find.widgetWithText(ElevatedButton, 'Update');
      expect(updateBtn, findsOneWidget);
      await tester.ensureVisible(updateBtn);
      await tester.tap(updateBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(updatedResult, isNotNull);
      final pdfNotes = updatedResult!['pdfNotes'] as List;
      expect(pdfNotes.length, 2);
      expect(pdfNotes.any((p) => p['title'] == 'first_lecture.pdf'), isTrue);
      expect(pdfNotes.any((p) => p['title'] == 'second_lecture.pdf'), isTrue);
    });
  });
}
