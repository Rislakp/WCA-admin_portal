import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/admin/screens/unani/exams/widgets/unani_structured_question_widgets.dart';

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
}
