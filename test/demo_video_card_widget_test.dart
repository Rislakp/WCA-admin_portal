import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/admin/screen/course/widget/demo_video_card.dart';
import 'package:homeopathy/models/demo_video_model.dart';

void main() {
  testWidgets('DemoVideoCard renders fallback placeholder when no thumbnail exists', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: DemoVideoCard(
            title: 'Test Demo Video',
            duration: '10:00',
          ),
        ),
      ),
    );

    expect(find.text('Test Demo Video'), findsOneWidget);
    expect(find.text('00:00 / 10:00'), findsOneWidget);
    // Find centered play icon overlay + button icon
    expect(find.byIcon(Icons.play_arrow_rounded), findsNWidgets(2));
    // No Image widget since no thumbnail or video url
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('DemoVideoCard renders Image.network when demo has Cloudinary videoUrl', (WidgetTester tester) async {
    final demo = DemoVideo(
      id: 'demo-1',
      title: 'Course Demo Video',
      description: 'Intro video',
      videoUrl: 'https://res.cloudinary.com/vadgpisw/video/upload/v1789644455/homeopathy-media/videos/demo.mp4',
      courseId: 'CRS-001',
    );

    expect(
      demo.effectiveThumbnailUrl,
      equals('https://res.cloudinary.com/vadgpisw/video/upload/so_0/homeopathy-media/videos/demo.jpg'),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DemoVideoCard(
            demo: demo,
          ),
        ),
      ),
    );

    expect(find.text('Course Demo Video'), findsOneWidget);
    // Image.network is rendered
    expect(find.byType(Image), findsOneWidget);
    // Overlay play icon and Preview Demo Video button icon
    expect(find.byIcon(Icons.play_arrow_rounded), findsNWidgets(2));
  });
}
