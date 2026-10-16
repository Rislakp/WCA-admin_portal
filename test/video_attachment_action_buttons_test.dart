import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/admin/screens/courses/widgets/recorded_video_part_item.dart';
import 'package:homeopathy/admin/theme/admin_theme.dart';
import 'package:homeopathy/core/theme/app_colors.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Video Attachment Action Buttons Theme Verification', () {
    testWidgets('1. VideoAttachmentDownloadButton matches primary theme color in light mode', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.light(),
          home: Scaffold(
            body: VideoAttachmentDownloadButton(
              onPressed: () {},
            ),
          ),
        ),
      );

      // Verify button icon and label are rendered
      final iconFinder = find.byIcon(Icons.download_rounded);
      final textFinder = find.text('Download');
      expect(iconFinder, findsOneWidget);
      expect(textFinder, findsOneWidget);

      // Verify Icon color matches AppColors.primary
      final Icon iconWidget = tester.widget(iconFinder);
      expect(iconWidget.color, AppColors.primary);
      expect(iconWidget.color, isNot(AppColors.textSecondary));

      // Verify Text color matches AppColors.primary
      final Text textWidget = tester.widget(textFinder);
      expect(textWidget.style?.color, AppColors.primary);
      expect(textWidget.style?.color, isNot(AppColors.textSecondary));

      // Verify TextButton foregroundColor style
      final TextButton button = tester.widget(find.byType(TextButton));
      expect(button.style?.foregroundColor?.resolve({}), AppColors.primary);
    });

    testWidgets('2. VideoAttachmentDownloadButton matches theme color in dark mode', (tester) async {
      final darkTheme = AdminTheme.darkTheme;
      await tester.pumpWidget(
        MaterialApp(
          theme: darkTheme,
          home: Scaffold(
            body: VideoAttachmentDownloadButton(
              onPressed: () {},
            ),
          ),
        ),
      );

      final expectedColor = darkTheme.colorScheme.primary;

      final Icon iconWidget = tester.widget(find.byIcon(Icons.download_rounded));
      expect(iconWidget.color, expectedColor);

      final Text textWidget = tester.widget(find.text('Download'));
      expect(textWidget.style?.color, expectedColor);
    });

    testWidgets('3. VideoAttachmentDownloadButton renders disabled state properly', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.light(),
          home: const Scaffold(
            body: VideoAttachmentDownloadButton(
              onPressed: null,
            ),
          ),
        ),
      );

      final Icon iconWidget = tester.widget(find.byIcon(Icons.download_rounded));
      expect(iconWidget.color, isNot(AppColors.primary));

      final Text textWidget = tester.widget(find.text('Download'));
      expect(textWidget.style?.color, isNot(AppColors.primary));

      final TextButton button = tester.widget(find.byType(TextButton));
      expect(button.onPressed, isNull);
    });

    testWidgets('4. VideoAttachmentPlayButton maintains AppColors.primary styling', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.light(),
          home: Scaffold(
            body: VideoAttachmentPlayButton(
              onPressed: () {},
            ),
          ),
        ),
      );

      final iconFinder = find.byIcon(Icons.play_arrow_rounded);
      final textFinder = find.text('Play');
      expect(iconFinder, findsOneWidget);
      expect(textFinder, findsOneWidget);

      final Icon iconWidget = tester.widget(iconFinder);
      expect(iconWidget.color, AppColors.primary);

      final Text textWidget = tester.widget(textFinder);
      expect(textWidget.style?.color, AppColors.primary);
    });

    testWidgets('5. RecordedVideoPartItem displays video metadata, Play button and themed Download button', (tester) async {
      bool playTapped = false;
      bool downloadTapped = false;

      final testVideoPart = {
        'title': 'Anatomy Lecture Part 1',
        'subtitle': '45 mins • 320 MB • MP4',
        'url': 'https://s3.amazonaws.com/whitecoat/lecture1.mp4',
        'size': 335544320,
        'format': 'mp4',
      };

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.light(),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 600,
                child: RecordedVideoPartItem(
                  videoPart: testVideoPart,
                  courseId: 'course_123',
                  onPlay: () {
                    playTapped = true;
                  },
                  onDownload: () {
                    downloadTapped = true;
                  },
                ),
              ),
            ),
          ),
        ),
      );

      // Verify filename and metadata are preserved
      expect(find.text('Anatomy Lecture Part 1'), findsOneWidget);
      expect(find.textContaining('320.00 MB'), findsOneWidget);

      // Verify Play button
      final playBtnFinder = find.widgetWithText(TextButton, 'Play');
      expect(playBtnFinder, findsOneWidget);
      await tester.tap(playBtnFinder);
      expect(playTapped, isTrue);

      // Verify Download button
      final downloadBtnFinder = find.widgetWithText(TextButton, 'Download');
      expect(downloadBtnFinder, findsOneWidget);

      // Check Download button color is AppColors.primary (NOT grey AppColors.textSecondary)
      final Icon downloadIcon = tester.widget(find.byIcon(Icons.download_rounded));
      expect(downloadIcon.color, AppColors.primary);
      expect(downloadIcon.color, isNot(AppColors.textSecondary));

      final Text downloadText = tester.widget(find.text('Download'));
      expect(downloadText.style?.color, AppColors.primary);
      expect(downloadText.style?.color, isNot(AppColors.textSecondary));

      await tester.tap(downloadBtnFinder);
      expect(downloadTapped, isTrue);
    });

    testWidgets('6. RecordedVideoPartItem responsive narrow layout wraps action buttons', (tester) async {
      final testVideoPart = {
        'title': 'Pathology Demo',
        'subtitle': '12 mins • 80 MB • WebM',
        'url': 'https://s3.amazonaws.com/whitecoat/demo.webm',
      };

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.light(),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 320, // narrow constraint < 450
                child: RecordedVideoPartItem(
                  videoPart: testVideoPart,
                  courseId: 'course_123',
                  onPlay: () {},
                  onDownload: () {},
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.byType(Wrap), findsOneWidget);
      expect(find.text('Play'), findsOneWidget);
      expect(find.text('Download'), findsOneWidget);

      // Verify Download icon is still theme primary in narrow mode
      final Icon downloadIcon = tester.widget(find.byIcon(Icons.download_rounded));
      expect(downloadIcon.color, AppColors.primary);
    });
  });
}
