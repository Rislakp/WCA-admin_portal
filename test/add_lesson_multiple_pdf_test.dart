import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:file_picker/file_picker.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:homeopathy/admin/screens/courses/course_view/add_lessons/add_lesson_dialog.dart';

class MockFilePicker extends FilePicker {
  List<PlatformFile>? nextFiles;
  bool? lastAllowMultiple;
  List<String>? lastAllowedExtensions;
  int pickCallCount = 0;

  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = true,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
    int? compressionQuality,
  }) async {
    pickCallCount++;
    lastAllowMultiple = allowMultiple;
    lastAllowedExtensions = allowedExtensions;
    if (nextFiles == null) return null;
    return FilePickerResult(nextFiles!);
  }

  @override
  Future<bool?> clearTemporaryFiles() async => true;

  @override
  Future<String?> getDirectoryPath({
    String? dialogTitle,
    bool lockParentWindow = false,
    String? initialDirectory,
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

  late MockFilePicker mockPicker;
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('add_lesson_pdf_test_');
    Hive.init(tempDir.path);
    final box = await Hive.openBox('authBox');
    await box.put('token', 'test_token');
    await box.put('admin_token', 'test_token');
    await box.put('auth_token', 'test_token');
  });

  tearDownAll(() async {
    await Hive.close();
    if (tempDir.existsSync()) {
      try {
        tempDir.deleteSync(recursive: true);
      } catch (_) {}
    }
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'admin_token': 'test_token',
      'auth_token': 'test_token',
    });
    mockPicker = MockFilePicker();
    FilePicker.platform = mockPicker;
  });

  Widget buildTestDialog({
    bool isEdit = false,
    dynamic lesson,
    List<LessonAttachmentItem>? initialAttachments,
    Function(Map<String, dynamic>)? onUpdate,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: Center(
          child: AddLessonDialog(
            isEdit: isEdit,
            courseId: 'CRS-TEST',
            courseTitle: 'Test Course',
            initialModuleId: 'MOD-1',
            initialModuleTitle: 'Module 1',
            initialLessonId: isEdit ? 'LES-1' : null,
            initialLessonTitle: isEdit ? 'Existing Lesson' : null,
            lesson: lesson,
            initialAttachments: initialAttachments,
            onUpdate: onUpdate,
          ),
        ),
      ),
    );
  }

  Future<void> runWithOverflowIgnored(
    WidgetTester tester,
    Future<void> Function() testBody,
  ) async {
    tester.view.physicalSize = const Size(1920, 2400);
    tester.view.devicePixelRatio = 1.0;
    final defaultOnError = FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails details) {
      if (details.exceptionAsString().contains('overflowed') ||
          details.exceptionAsString().contains('RenderFlex')) {
        return;
      }
      defaultOnError?.call(details);
    };
    try {
      await testBody();
    } finally {
      FlutterError.onError = defaultOnError;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      while (tester.takeException() != null) {}
    }
  }

  Future<void> scrollAndTapAddPdf(WidgetTester tester) async {
    final addButton = find.text("Add PDF Notes");
    await tester.dragUntilVisible(
      addButton,
      find.byType(SingleChildScrollView).first,
      const Offset(0, -300),
    );
    await tester.pump();
    await tester.tap(addButton, warnIfMissed: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  group('AddLessonDialog Multiple PDF Support', () {
    testWidgets('1. Selecting one PDF adds it to the list and displays its row',
        (tester) async {
      await runWithOverflowIgnored(tester, () async {
        mockPicker.nextFiles = [
          PlatformFile(
            name: 'notes_part1.pdf',
            size: 1024,
            bytes: Uint8List.fromList([1, 2, 3]),
          ),
        ];

        await tester.pumpWidget(buildTestDialog());
        await tester.pump();

        await scrollAndTapAddPdf(tester);

        expect(mockPicker.lastAllowMultiple, isTrue);
        expect(find.text("3. PDF Notes & Study Documents (1)"), findsOneWidget);
        expect(find.text("notes_part1.pdf"), findsOneWidget);
      });
    });

    testWidgets(
        '2. Selecting multiple PDFs in one action adds all files and configures allowMultiple: true',
        (tester) async {
      await runWithOverflowIgnored(tester, () async {
        mockPicker.nextFiles = [
          PlatformFile(name: 'file_a.pdf', size: 1024, bytes: Uint8List(10)),
          PlatformFile(name: 'file_b.pdf', size: 2048, bytes: Uint8List(20)),
          PlatformFile(name: 'file_c.pdf', size: 4096, bytes: Uint8List(40)),
        ];

        await tester.pumpWidget(buildTestDialog());
        await tester.pump();

        await scrollAndTapAddPdf(tester);

        expect(mockPicker.lastAllowMultiple, isTrue);
        expect(find.text("3. PDF Notes & Study Documents (3)"), findsOneWidget);
        expect(find.text("file_a.pdf"), findsOneWidget);
        expect(find.text("file_b.pdf"), findsOneWidget);
        expect(find.text("file_c.pdf"), findsOneWidget);
      });
    });

    testWidgets(
        '3. Adding two PDFs in separate selection actions appends rather than replaces',
        (tester) async {
      await runWithOverflowIgnored(tester, () async {
        mockPicker.nextFiles = [
          PlatformFile(
              name: 'first_lecture.pdf', size: 1024, bytes: Uint8List(10)),
        ];

        await tester.pumpWidget(buildTestDialog());
        await tester.pump();

        await scrollAndTapAddPdf(tester);

        expect(find.text("3. PDF Notes & Study Documents (1)"), findsOneWidget);
        expect(find.text("first_lecture.pdf"), findsOneWidget);

        mockPicker.nextFiles = [
          PlatformFile(
              name: 'second_lecture.pdf', size: 2048, bytes: Uint8List(20)),
        ];

        await scrollAndTapAddPdf(tester);

        expect(find.text("3. PDF Notes & Study Documents (2)"), findsOneWidget);
        expect(find.text("first_lecture.pdf"), findsOneWidget);
        expect(find.text("second_lecture.pdf"), findsOneWidget);
      });
    });

    testWidgets(
        '4. Duplicate entries are prevented when same file is picked again or event fires twice',
        (tester) async {
      await runWithOverflowIgnored(tester, () async {
        mockPicker.nextFiles = [
          PlatformFile(
              name: 'clinical_notes.pdf', size: 1024, bytes: Uint8List(10)),
        ];

        await tester.pumpWidget(buildTestDialog());
        await tester.pump();

        await scrollAndTapAddPdf(tester);

        expect(find.text("3. PDF Notes & Study Documents (1)"), findsOneWidget);

        mockPicker.nextFiles = [
          PlatformFile(
              name: 'clinical_notes.pdf', size: 1024, bytes: Uint8List(10)),
        ];

        await scrollAndTapAddPdf(tester);

        expect(find.text("3. PDF Notes & Study Documents (1)"), findsOneWidget);
        expect(find.text("clinical_notes.pdf"), findsOneWidget);
      });
    });

    testWidgets(
        '5. Removing one PDF leaves other PDFs selected and visible',
        (tester) async {
      await runWithOverflowIgnored(tester, () async {
        mockPicker.nextFiles = [
          PlatformFile(name: 'keep_me.pdf', size: 1024, bytes: Uint8List(10)),
          PlatformFile(
              name: 'delete_me.pdf', size: 2048, bytes: Uint8List(20)),
        ];

        await tester.pumpWidget(buildTestDialog());
        await tester.pump();

        await scrollAndTapAddPdf(tester);

        expect(find.text("3. PDF Notes & Study Documents (2)"), findsOneWidget);
        expect(find.text("keep_me.pdf"), findsOneWidget);
        expect(find.text("delete_me.pdf"), findsOneWidget);

        final removeButtons = find.byTooltip("Remove PDF");
        expect(removeButtons, findsNWidgets(2));

        await tester.tap(removeButtons.last);
        await tester.pump();

        expect(find.text("3. PDF Notes & Study Documents (1)"), findsOneWidget);
        expect(find.text("keep_me.pdf"), findsOneWidget);
        expect(find.text("delete_me.pdf"), findsNothing);
      });
    });

    testWidgets(
        '6. Edit mode preserves already attached PDFs and allows adding more PDFs',
        (tester) async {
      await runWithOverflowIgnored(tester, () async {
        final existingPdfs = [
          LessonAttachmentItem(
            name: 'existing_guide.pdf',
            category: 'PDF Notes',
            secureUrl: 'https://storage.example/existing_guide.pdf',
            publicId: 'pdf-exist-1',
            isUploaded: true,
          ),
        ];

        await tester.pumpWidget(buildTestDialog(
          isEdit: true,
          initialAttachments: existingPdfs,
        ));
        await tester.pump();

        await tester.dragUntilVisible(
          find.text("3. PDF Notes & Study Documents (1)"),
          find.byType(SingleChildScrollView).first,
          const Offset(0, -300),
        );
        await tester.pump();

        expect(find.text("3. PDF Notes & Study Documents (1)"), findsOneWidget);
        expect(find.text("existing_guide.pdf"), findsOneWidget);

        mockPicker.nextFiles = [
          PlatformFile(
              name: 'supplemental_notes.pdf',
              size: 3000,
              bytes: Uint8List(30)),
        ];

        await scrollAndTapAddPdf(tester);

        expect(find.text("3. PDF Notes & Study Documents (2)"), findsOneWidget);
        expect(find.text("existing_guide.pdf"), findsOneWidget);
        expect(find.text("supplemental_notes.pdf"), findsOneWidget);
      });
    });

    testWidgets(
        '7. Lesson retains multiple PDFs with separate rows and actions',
        (tester) async {
      await runWithOverflowIgnored(tester, () async {
        mockPicker.nextFiles = [
          PlatformFile(
              name: 'module1_handout.pdf', size: 1024, bytes: Uint8List(10)),
          PlatformFile(
              name: 'module1_reference.pdf', size: 2048, bytes: Uint8List(20)),
        ];

        await tester.pumpWidget(buildTestDialog());
        await tester.pump();

        await scrollAndTapAddPdf(tester);

        expect(find.text("module1_handout.pdf"), findsOneWidget);
        expect(find.text("module1_reference.pdf"), findsOneWidget);
        expect(find.text("3. PDF Notes & Study Documents (2)"), findsOneWidget);

        expect(find.byTooltip("Replace PDF File"), findsNWidgets(2));
        expect(find.byTooltip("Remove PDF"), findsNWidgets(2));
      });
    });
  });
}
