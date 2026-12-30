import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/admin/screens/unani/exams/provider/unani_exam_provider.dart';
import 'package:homeopathy/admin/screens/unani/exams/widgets/unani_question_builder.dart';
import 'package:homeopathy/admin/screens/unani/exams/widgets/unani_structured_question_widgets.dart';
import 'package:provider/provider.dart';

Future<Uint8List> _createSolidPng(int width, int height) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    Paint()..color = const Color(0xFF1E40AF),
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
  return byteData!.buffer.asUint8List();
}

void main() {
  // 1x1 transparent PNG
  final samplePng = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
  );

  testWidgets('UnaniQuestionImageView uses BoxFit.contain and supports tap-to-zoom', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SizedBox(
              width: 240,
              height: 120,
              child: UnaniQuestionImageView(
                bytes: samplePng,
                maxHeight: 480,
              ),
            ),
          ),
        ),
      ),
    );

    final imageWidget = tester.widget<Image>(find.byType(Image));
    expect(imageWidget.fit, BoxFit.contain);

    // Tap to open InteractiveViewer zoom dialog
    await tester.tap(find.byType(UnaniQuestionImageView));
    await tester.pumpAndSettle();

    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(find.byTooltip('Close preview'), findsOneWidget);

    await tester.tap(find.byTooltip('Close preview'));
    await tester.pumpAndSettle();

    expect(find.byType(InteractiveViewer), findsNothing);
  });

  testWidgets('UnaniQuestionImageView renders tall table/diagram image unclipped when maxHeight is omitted', (tester) async {
    late Uint8List tallPng;
    await tester.runAsync(() async {
      tallPng = await _createSolidPng(400, 600);
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SizedBox(
              width: 300,
              child: UnaniQuestionImageView(bytes: tallPng),
            ),
          ),
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    final size = tester.getSize(find.byType(UnaniQuestionImageView));
    // At 300px width, a 400x600 image scales proportionally to 300x450 without 360px/120px clipping
    expect(size.width, 300);
    expect(size.height, greaterThan(400));
  });

  testWidgets('Full Q18 card in UnaniQuestionBuilder renders wide/tall table image with zero vertical clipping and keeps Change/Remove Image controls', (tester) async {
    tester.view.physicalSize = const Size(1280, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    late Uint8List tablePng;
    await tester.runAsync(() async {
      tablePng = await _createSolidPng(600, 900);
    });

    final provider = UnaniExamProvider(autoLoad: false);
    for (int i = 1; i <= 17; i++) {
      await provider.addSingleQuestion(
        UnaniMCQQuestion(
          questionNumber: i,
          question: 'Question $i',
          options: ['A', 'B', 'C', 'D'],
          correctAnswer: 0,
          marks: 4.0,
        ),
      );
    }
    await provider.addSingleQuestion(
      UnaniMCQQuestion(
        questionNumber: 18,
        questionType: 'image_based',
        question: 'Match List I with List II (Q18)',
        options: ['A-I, B-II', 'A-II, B-I', 'A-III, B-IV', 'A-IV, B-III'],
        correctAnswer: 0,
        marks: 4.0,
        imageBytes: tablePng,
      ),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<UnaniExamProvider>.value(
        value: provider,
        child: MaterialApp(
          home: Scaffold(
            body: UnaniQuestionBuilder(onContinue: () {}),
          ),
        ),
      ),
    );

    await tester.scrollUntilVisible(
      find.text('Q18'),
      500,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    expect(find.text('Q18'), findsOneWidget);
    expect(find.text('Change Image'), findsOneWidget);
    expect(find.text('Remove Image'), findsOneWidget);

    final imageViewFinder = find.byType(UnaniQuestionImageView);
    expect(imageViewFinder, findsOneWidget);

    final imageWidget = tester.widget<Image>(
      find.descendant(of: imageViewFinder, matching: find.byType(Image)),
    );
    expect(imageWidget.fit, BoxFit.contain);

    final renderedSize = tester.getSize(imageViewFinder);
    final imageRect = tester.getRect(
      find.descendant(of: imageViewFinder, matching: find.byType(Image)),
    );
    final cardRect = tester.getRect(
      find.ancestor(of: imageViewFinder, matching: find.byType(Container)).first,
    );

    // Centered horizontally (horizontal inset > 0 on both sides, capped at maxWidth 520)
    expect(imageRect.left - cardRect.left, greaterThan(0));
    expect(cardRect.right - imageRect.right, greaterThan(0));
    expect(imageRect.width, lessThanOrEqualTo(520));
    expect(renderedSize.height, greaterThanOrEqualTo(imageRect.width * 1.4));

    // Tap-to-zoom InteractiveViewer works on centered image
    await tester.tap(imageViewFinder);
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);
    await tester.tap(find.byTooltip('Close preview'));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsNothing);
  });
}
