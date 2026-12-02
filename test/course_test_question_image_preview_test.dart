import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/admin/screens/grandmocktest/exams_screen.dart';
import 'package:homeopathy/admin/screens/grandmocktest/provider/test_provider.dart';
import 'package:provider/provider.dart';

Future<Uint8List> _createPngBytes(int width, int height) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    Paint()..color = const Color(0xFF1E88E5),
  );
  canvas.drawRect(
    Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    Paint()
      ..color = const Color(0xFFE53935)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4,
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  return byteData!.buffer.asUint8List();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpExamBuilderWithImage(
    WidgetTester tester, {
    required Uint8List imageBytes,
    String testType = 'course_test',
    int currentStep = 0,
    Size physicalSize = const Size(1280, 900),
  }) async {
    tester.view.physicalSize = physicalSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final provider = GrandMockProvider();
    provider.setTestType(testType);
    provider.questions.add(
      AdminMCQQuestion(
        question: 'Identify the finding in the question image.',
        options: ['Option A', 'Option B', 'Option C', 'Option D'],
        correctAnswer: 0,
        marks: 1.0,
        imageBytes: imageBytes,
      ),
    );
    provider.setStep(currentStep);

    await tester.pumpWidget(
      MaterialApp(
        home: ChangeNotifierProvider<GrandMockProvider>.value(
          value: provider,
          child: const GrandMockPage(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  void expectContainPreview(
    WidgetTester tester, {
    required Size sourceSize,
    required double expectedHeight,
  }) {
    final imageFinder = find.byType(Image);
    expect(imageFinder, findsOneWidget);

    final imageWidget = tester.widget<Image>(imageFinder);
    expect(imageWidget.fit, BoxFit.contain);
    expect(imageWidget.alignment, Alignment.center);
    expect(imageWidget.height, expectedHeight);

    final previewContainerFinder = find.ancestor(
      of: imageFinder,
      matching: find.byType(Container),
    );
    final previewContainer = tester.widget<Container>(
      previewContainerFinder.first,
    );
    expect(previewContainer.color, Colors.white);
    expect(previewContainer.alignment, Alignment.center);

    final containerBox = tester.renderObject<RenderBox>(
      previewContainerFinder.first,
    );
    expect(containerBox.size.height, expectedHeight);
    expect(containerBox.size.width, greaterThan(0));

    final fitted = applyBoxFit(BoxFit.contain, sourceSize, containerBox.size);
    expect(fitted.source, sourceSize);
    expect(
      fitted.destination.width,
      lessThanOrEqualTo(containerBox.size.width + 0.01),
    );
    expect(
      fitted.destination.height,
      lessThanOrEqualTo(containerBox.size.height + 0.01),
    );
    expect(
      fitted.destination.width / fitted.destination.height,
      closeTo(sourceSize.width / sourceSize.height, 0.01),
    );
    expect(tester.takeException(), isNull);
  }

  final cases = <String, Size>{
    'Landscape image (800x400)': const Size(800, 400),
    'Portrait image (400x800)': const Size(400, 800),
    'Square image (500x500)': const Size(500, 500),
    'Very wide image (2400x120)': const Size(2400, 120),
    'High-resolution image (2400x1800)': const Size(2400, 1800),
  };

  group('Course Test & Grand Mock Builder Upload File - Question Image Preview', () {
    for (final testType in const ['course_test', 'grand_mock']) {
      final expectedHeader = testType == 'course_test'
          ? 'Course Test Builder'
          : 'Grand Mock Test Builder';

      for (final entry in cases.entries) {
        testWidgets(
          '$expectedHeader: ${entry.key} renders uncropped with BoxFit.contain on white background',
          (WidgetTester tester) async {
            final bytes = await tester.runAsync(
              () => _createPngBytes(
                entry.value.width.toInt(),
                entry.value.height.toInt(),
              ),
            );
            expect(bytes, isNotNull);

            await pumpExamBuilderWithImage(
              tester,
              imageBytes: bytes!,
              testType: testType,
              currentStep: 0,
            );

            expect(find.text(expectedHeader), findsOneWidget);
            expect(find.text('Upload File'), findsOneWidget);

            expectContainPreview(
              tester,
              sourceSize: entry.value,
              expectedHeight: 120,
            );
          },
        );
      }
    }
  });

  group('Course Test & Grand Mock Builder MCQ Preview & Edit - Question Image Rendering', () {
    for (final testType in const ['course_test', 'grand_mock']) {
      final expectedHeader = testType == 'course_test'
          ? 'Course Test Builder'
          : 'Grand Mock Test Builder';

      for (final entry in cases.entries) {
        testWidgets(
          '$expectedHeader (MCQ Preview & Edit): ${entry.key} renders complete image with BoxFit.contain',
          (WidgetTester tester) async {
            final bytes = await tester.runAsync(
              () => _createPngBytes(
                entry.value.width.toInt(),
                entry.value.height.toInt(),
              ),
            );
            expect(bytes, isNotNull);

            await pumpExamBuilderWithImage(
              tester,
              imageBytes: bytes!,
              testType: testType,
              currentStep: 2,
            );

            expect(find.text(expectedHeader), findsOneWidget);
            expect(find.text('MCQ Preview & Edit'), findsOneWidget);

            expectContainPreview(
              tester,
              sourceSize: entry.value,
              expectedHeight: 220,
            );
          },
        );
      }

      testWidgets(
        '$expectedHeader (MCQ Preview & Edit): image stays fully visible on layout resize',
        (WidgetTester tester) async {
          const sourceSize = Size(2400, 120);
          final bytes = await tester.runAsync(
            () => _createPngBytes(
              sourceSize.width.toInt(),
              sourceSize.height.toInt(),
            ),
          );
          expect(bytes, isNotNull);

          await pumpExamBuilderWithImage(
            tester,
            imageBytes: bytes!,
            testType: testType,
            currentStep: 2,
            physicalSize: const Size(1280, 900),
          );
          expectContainPreview(
            tester,
            sourceSize: sourceSize,
            expectedHeight: 220,
          );

          tester.view.physicalSize = const Size(720, 844);
          await tester.pump();
          expectContainPreview(
            tester,
            sourceSize: sourceSize,
            expectedHeight: 220,
          );
        },
      );
    }
  });
}
