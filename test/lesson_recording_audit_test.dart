
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/utils/document_viewer_utils.dart';
import 'package:homeopathy/services/course_api_service.dart';
import 'package:homeopathy/admin/screens/courses/update_class_content_screen.dart';

void main() {
  group('DocumentViewerUtils & Lesson Sanitization Tests', () {
    test('isMeetingUrl correctly detects meeting urls and rejects media/slugs', () {
      expect(DocumentViewerUtils.isMeetingUrl('https://meet.google.com/ukm-sjrf-knf'), isTrue);
      expect(DocumentViewerUtils.isMeetingUrl('https://zoom.us/j/123456789'), isTrue);
      expect(DocumentViewerUtils.isMeetingUrl('https://media.whitecoat.academy/videos/test.mp4'), isFalse);
      expect(DocumentViewerUtils.isMeetingUrl('https://whitecoat-media-prod.s3.amazonaws.com/test.mp4'), isFalse);
      expect(DocumentViewerUtils.isMeetingUrl('ukm-sjrf-knf'), isFalse);
    });

    test('isMediaOrRecordingUrl correctly detects media urls', () {
      expect(DocumentViewerUtils.isMediaOrRecordingUrl('https://media.whitecoat.academy/videos/test.mp4'), isTrue);
      expect(DocumentViewerUtils.isMediaOrRecordingUrl('https://whitecoat-media-prod.s3.amazonaws.com/test.mp4'), isTrue);
      expect(DocumentViewerUtils.isMediaOrRecordingUrl('test.webm'), isTrue);
      expect(DocumentViewerUtils.isMediaOrRecordingUrl('https://meet.google.com/ukm-sjrf-knf'), isFalse);
    });

    test('isValidVideoS3Key rejects meeting slugs and pdfs', () {
      expect(DocumentViewerUtils.isValidVideoS3Key('ukm-sjrf-knf'), isFalse);
      expect(DocumentViewerUtils.isValidVideoS3Key('homeopathy/materials/sample.pdf'), isFalse);
      expect(DocumentViewerUtils.isValidVideoS3Key('videos/123-test.mp4'), isTrue);
      expect(DocumentViewerUtils.isValidVideoS3Key('demo-videos/intro.m4v'), isTrue);
    });

    test('Case 1: PART 1- ANATOMY (MP4 in meetingUrl) sanitization', () {
      final raw = {
        'id': '6af544194f9afd8b33e4ebdd',
        'lessonTitle': 'PART 1- ANATOMY',
        'type': 'Recorded Video',
        'meetingUrl': 'https://media.whitecoat.academy/videos/1794458033689-test.mp4',
        's3Key': 'videos/1794458033689-test.mp4',
        'videoParts': [
          {
            'title': 'CVS ANATOMY.mp4',
            's3Key': 'videos/1794458033689-test.mp4',
            'secure_url': 'https://media.whitecoat.academy/videos/1794458033689-test.mp4',
          }
        ],
      };

      final sanitized = CourseApiService.sanitizeLessonMap(raw);
      expect(sanitized['meetingUrl'], isEmpty);
      expect(sanitized['videoUrl'], isNotEmpty);
      expect(sanitized['videoParts'], hasLength(1));
    });

    test('Case 2: PART 2 (Live class with meeting link and slug s3Key) sanitization', () {
      final raw = {
        'id': '6aeddf6d22378ff1db3fea3d',
        'lessonTitle': 'PART 2',
        'type': 'Live Class',
        'meetingUrl': 'https://meet.google.com/ukm-sjrf-knf',
        's3Key': 'ukm-sjrf-knf',
        'videoParts': [
          {
            'title': 'PART 2',
            'url': '',
            'secure_url': '',
            's3Key': '',
          }
        ],
      };

      final sanitized = CourseApiService.sanitizeLessonMap(raw);
      expect(sanitized['meetingUrl'], equals('https://meet.google.com/ukm-sjrf-knf'));
      expect(sanitized['videoParts'], isEmpty);
      expect(sanitized['videoUrl'], isEmpty);
    });

    test('Case 3: AIAPGET part-6 (Video + PDF) sanitization', () {
      final raw = {
        'id': '6adf190d2cea39ee852c3d07',
        'lessonTitle': 'AIAPGET part-6',
        'type': 'Recorded Video',
        'meetingUrl': 'https://media.whitecoat.academy/pdfs/1793327164690-sample.pdf',
        's3Key': 'videos/1793003835374-test.mp4',
        'videoParts': [
          {
            'title': 'pharmacy-6.mp4',
            's3Key': 'videos/1793003835374-test.mp4',
            'secure_url': 'https://media.whitecoat.academy/videos/1793003835374-test.mp4',
          }
        ],
        'pdfNotes': [
          {
            'title': 'Notes.pdf',
            'url': 'https://media.whitecoat.academy/pdfs/1793327164690-sample.pdf',
          }
        ]
      };

      final sanitized = CourseApiService.sanitizeLessonMap(raw);
      expect(sanitized['meetingUrl'], isEmpty);
      expect(sanitized['videoUrl'], equals('https://media.whitecoat.academy/videos/1793003835374-test.mp4'));
      expect(sanitized['videoParts'], hasLength(1));
      expect(sanitized['pdfNotes'], hasLength(1));
    });

    test('Case 4: MM WEEK 1 (PDF only) sanitization', () {
      final raw = {
        'id': '6ac5de3ce8a3829089c9edc1',
        'lessonTitle': 'MM WEEK 1',
        'type': 'PDF Notes',
        'meetingUrl': '',
        's3Key': '',
        'videoParts': [],
        'pdfNotes': [
          {
            'title': 'Week1.pdf',
            'url': 'https://media.whitecoat.academy/pdfs/week1.pdf',
          }
        ]
      };

      final sanitized = CourseApiService.sanitizeLessonMap(raw);
      expect(sanitized['meetingUrl'], isEmpty);
      expect(sanitized['videoParts'], isEmpty);
      expect(sanitized['videoUrl'], isEmpty);
      expect(sanitized['pdfNotes'], hasLength(1));
    });
  });

  group('Desktop UpdateClassContentScreen Initialization Tests', () {
    testWidgets('Desktop: Signed CloudFront PDF URL in mediaUrlOrPath does not appear in Live Class field', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));

      final Map<String, dynamic> lessonData = {
        'id': '6ad4c0601d1d06b448ce3785',
        'title': 'BTP-2',
        'type': 'PDF Notes',
        'meetingUrl': '',
        'mediaUrlOrPath': 'https://media.whitecoat.academy/courses/BT2-notes.pdf?Expires=1763533800&Key-Pair-Id=K123&Signature=abc',
        'pdfNotes': [
          {
            'title': 'BT2-notes.pdf',
            'url': 'https://media.whitecoat.academy/courses/BT2-notes.pdf?Expires=1763533800&Key-Pair-Id=K123&Signature=abc',
          }
        ]
      };

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: UpdateClassContentScreen(
              lessonTitle: 'BTP-2',
              lesson: lessonData,
              initialMediaUrl: lessonData['mediaUrlOrPath']?.toString(),
              initialMeetingUrl: null,
              onBack: () {},
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      final liveClassField = find.byWidgetPredicate((widget) {
        if (widget is TextField) {
          final decoration = widget.decoration;
          return decoration?.hintText?.contains('Google Meet') ?? false;
        }
        return false;
      });

      expect(liveClassField, findsOneWidget);
      final textField = tester.widget<TextField>(liveClassField);
      expect(textField.controller?.text, isEmpty);
    });

    testWidgets('Desktop: PDF CloudFront URL mistakenly in meetingUrl is stripped and does not appear in Live Class field', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));

      final Map<String, dynamic> lessonData = {
        'id': '6adf190d2cea39ee852c3d07',
        'title': 'part-6',
        'type': 'Recorded Video',
        'meetingUrl': 'https://media.whitecoat.academy/pdfs/notes.pdf?Expires=1763533800&Key-Pair-Id=K123&Signature=abc',
        'mediaUrlOrPath': 'https://media.whitecoat.academy/videos/video.mp4',
        'videoParts': [
          {
            'title': 'video.mp4',
            'url': 'https://media.whitecoat.academy/videos/video.mp4',
          }
        ],
        'pdfNotes': [
          {
            'title': 'notes.pdf',
            'url': 'https://media.whitecoat.academy/pdfs/notes.pdf',
          }
        ]
      };

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: UpdateClassContentScreen(
              lessonTitle: 'part-6',
              lesson: lessonData,
              initialMeetingUrl: lessonData['meetingUrl']?.toString(),
              initialMediaUrl: lessonData['mediaUrlOrPath']?.toString(),
              onBack: () {},
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      final liveClassField = find.byWidgetPredicate((widget) {
        if (widget is TextField) {
          final decoration = widget.decoration;
          return decoration?.hintText?.contains('Google Meet') ?? false;
        }
        return false;
      });

      expect(liveClassField, findsOneWidget);
      final textField = tester.widget<TextField>(liveClassField);
      expect(textField.controller?.text, isEmpty);
    });

    testWidgets('Desktop: Genuine Google Meet link correctly populates Live Class field', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));

      final Map<String, dynamic> lessonData = {
        'id': '6aeddf6d22378ff1db3fea3d',
        'title': 'Live Q&A Session',
        'type': 'Live Class',
        'meetingUrl': 'https://meet.google.com/ukm-sjrf-knf',
      };

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: UpdateClassContentScreen(
              lessonTitle: 'Live Q&A Session',
              lesson: lessonData,
              initialMeetingUrl: 'https://meet.google.com/ukm-sjrf-knf',
              onBack: () {},
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      final liveClassField = find.byWidgetPredicate((widget) {
        if (widget is TextField) {
          final decoration = widget.decoration;
          return decoration?.hintText?.contains('Google Meet') ?? false;
        }
        return false;
      });

      expect(liveClassField, findsOneWidget);
      final textField = tester.widget<TextField>(liveClassField);
      expect(textField.controller?.text, equals('https://meet.google.com/ukm-sjrf-knf'));
    });
  });
}
