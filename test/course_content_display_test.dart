import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/admin/screens/courses/course_view/widgets/unified_lesson_action_modal.dart';
import 'package:homeopathy/services/course_api_service.dart';
import 'package:homeopathy/utils/document_viewer_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('DocumentViewerUtils Meeting & Content Validation', () {
    test('isMeetingUrl detects meeting platforms and rejects regular media', () {
      expect(DocumentViewerUtils.isMeetingUrl('https://meet.google.com/abc-defg-hij'), isTrue);
      expect(DocumentViewerUtils.isMeetingUrl('https://us04web.zoom.us/j/123456789'), isTrue);
      expect(DocumentViewerUtils.isMeetingUrl('https://teams.microsoft.com/l/meetup-join/123'), isTrue);
      expect(DocumentViewerUtils.isMeetingUrl('https://whitecoat.webex.com/meet/drsmith'), isTrue);
      expect(DocumentViewerUtils.isMeetingUrl('https://meet.jit.si/WhitecoatClass'), isTrue);

      expect(DocumentViewerUtils.isMeetingUrl('https://s3.amazonaws.com/bucket/lecture.mp4'), isFalse);
      expect(DocumentViewerUtils.isMeetingUrl('https://s3.amazonaws.com/bucket/notes.pdf'), isFalse);
      expect(DocumentViewerUtils.isMeetingUrl(''), isFalse);
      expect(DocumentViewerUtils.isMeetingUrl(null), isFalse);
    });

    test('hasValidResourceContent rejects phantom objects and meeting URLs', () {
      const meetingLink = 'https://meet.google.com/xyz-uvwx-rst';

      // Rejects empty/placeholder maps
      expect(DocumentViewerUtils.hasValidResourceContent({}), isFalse);
      expect(DocumentViewerUtils.hasValidResourceContent({'url': '', 's3Key': ''}), isFalse);
      expect(DocumentViewerUtils.hasValidResourceContent({'title': 'Part 1'}), isFalse);

      // Rejects meeting link passed as resource
      expect(DocumentViewerUtils.hasValidResourceContent(
        {'url': meetingLink},
        meetingUrl: meetingLink,
      ), isFalse);
      expect(DocumentViewerUtils.hasValidResourceContent(
        {'fileOrLink': meetingLink},
      ), isFalse);

      // Accepts valid video/document resources
      expect(DocumentViewerUtils.hasValidResourceContent({
        'url': 'https://s3.amazonaws.com/whitecoat/lecture.mp4',
        'title': 'Lecture 1',
      }), isTrue);
      expect(DocumentViewerUtils.hasValidResourceContent({
        's3Key': 'courses/module1/notes.pdf',
        'title': 'Module Notes',
      }), isTrue);
      expect(DocumentViewerUtils.hasValidResourceContent({
        'public_id': 'cloudinary_doc_123',
      }), isTrue);
    });

    test('getDocumentUrl ignores meeting links and extracts genuine document paths', () {
      expect(getDocumentUrl('https://meet.google.com/test-room'), '');
      expect(getDocumentUrl({
        'url': 'https://meet.google.com/test-room',
        'fileOrLink': 'https://meet.google.com/test-room',
      }), '');

      final docUrl = getDocumentUrl({
        'url': 'https://s3.amazonaws.com/whitecoat/handout.pdf',
        'title': 'Handout',
      });
      expect(docUrl, 'https://s3.amazonaws.com/whitecoat/handout.pdf');
    });
  });

  group('CourseApiService Sanitization Cases', () {
    test('Case 1: Lesson with only a meeting link sanitizes without video or PDF phantoms', () {
      final rawLesson = {
        'id': 'lesson-1',
        'title': 'Live Doubt Session',
        'type': 'live_class',
        'mediaUrlOrPath': 'https://meet.google.com/abc-defg-hij',
        'fileOrLink': 'https://meet.google.com/abc-defg-hij',
        'videoParts': [],
        'pdfNotes': [],
        'attachments': [],
      };

      final sanitized = CourseApiService.sanitizeLessonMap(rawLesson);

      expect(sanitized['meetingUrl'], 'https://meet.google.com/abc-defg-hij');
      expect((sanitized['videoParts'] as List), isEmpty);
      expect((sanitized['pdfNotes'] as List), isEmpty);
      expect((sanitized['attachments'] as List), isEmpty);
    });

    test('Case 2: Lesson with only video has videoParts and empty documents/meetingUrl', () {
      final rawLesson = {
        'id': 'lesson-2',
        'title': 'Recorded Surgery Video',
        'type': 'video',
        'videoParts': [
          {
            'title': 'Part 1: Incision',
            'url': 'https://s3.amazonaws.com/whitecoat/surgery1.mp4',
            'duration': 180,
          }
        ],
        'pdfNotes': [],
        'attachments': [],
      };

      final sanitized = CourseApiService.sanitizeLessonMap(rawLesson);

      expect((sanitized['videoParts'] as List).length, 1);
      expect((sanitized['pdfNotes'] as List), isEmpty);
      expect((sanitized['attachments'] as List), isEmpty);
      expect(sanitized['meetingUrl'], '');
    });

    test('Case 3: Lesson with only a document has pdfNotes and empty videos/meetingUrl', () {
      final rawLesson = {
        'id': 'lesson-3',
        'title': 'Materia Medica Notes',
        'type': 'pdf',
        'pdfNotes': [
          {
            'name': 'MateriaMedicaChapter1.pdf',
            'url': 'https://s3.amazonaws.com/whitecoat/mm_ch1.pdf',
            'size': 1024000,
          }
        ],
        'videoParts': [],
        'attachments': [],
      };

      final sanitized = CourseApiService.sanitizeLessonMap(rawLesson);

      expect((sanitized['videoParts'] as List), isEmpty);
      expect((sanitized['pdfNotes'] as List).length, 1);
      expect((sanitized['attachments'] as List), isEmpty);
      expect(sanitized['meetingUrl'], '');
    });

    test('Case 4: Lesson with a video and a document preserves both valid items', () {
      final rawLesson = {
        'id': 'lesson-4',
        'title': 'Clinical Anatomy with Slides',
        'type': 'video',
        'videoParts': [
          {
            'title': 'Anatomy Lecture Part 1',
            'url': 'https://s3.amazonaws.com/whitecoat/anatomy1.mp4',
          }
        ],
        'pdfNotes': [
          {
            'name': 'AnatomySlides.pdf',
            'url': 'https://s3.amazonaws.com/whitecoat/anatomy_slides.pdf',
          }
        ],
      };

      final sanitized = CourseApiService.sanitizeLessonMap(rawLesson);

      expect((sanitized['videoParts'] as List).length, 1);
      expect((sanitized['pdfNotes'] as List).length, 1);
      expect(sanitized['meetingUrl'], '');
    });

    test('Case 5: Lesson with no content yields empty arrays and no meeting link', () {
      final rawLesson = {
        'id': 'lesson-5',
        'title': 'Empty Draft Lesson',
        'type': 'lecture',
        'videoParts': [],
        'pdfNotes': [],
        'attachments': [],
      };

      final sanitized = CourseApiService.sanitizeLessonMap(rawLesson);

      expect((sanitized['videoParts'] as List), isEmpty);
      expect((sanitized['pdfNotes'] as List), isEmpty);
      expect((sanitized['attachments'] as List), isEmpty);
      expect(sanitized['meetingUrl'], '');
    });
  });

  group('UnifiedLessonActionModal UI Widget Display Verification', () {
    testWidgets('Case 1: Lesson with only meeting link shows meeting link and Open Link, hides video and document sections', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return ElevatedButton(
                  onPressed: () {
                    UnifiedLessonActionModal.showViewModal(
                      context: context,
                      title: 'Live Q&A Session',
                      type: 'LIVE CLASS',
                      duration: '45 mins',
                      status: 'Published',
                      isLocked: false,
                      meetingUrl: 'https://meet.google.com/abc-defg-hij',
                      videos: [],
                      pdfs: [],
                      assignments: [],
                    );
                  },
                  child: const Text('Open Modal'),
                );
              },
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Modal'));
      await tester.pumpAndSettle();

      // Meeting link section and Open Link button are present
      expect(find.text('Live Class Stream / Meeting Link'), findsOneWidget);
      expect(find.text('https://meet.google.com/abc-defg-hij'), findsOneWidget);
      expect(find.text('Open Link'), findsOneWidget);

      // Video and PDF sections and actions are completely hidden
      expect(find.textContaining('Videos List'), findsNothing);
      expect(find.textContaining('Recorded Video Parts'), findsNothing);
      expect(find.text('Play'), findsNothing);

      expect(find.textContaining('PDFs & Notes'), findsNothing);
      expect(find.textContaining('Assignments & Tasks'), findsNothing);
      expect(find.byIcon(Icons.visibility_outlined), findsNothing);
      expect(find.byIcon(Icons.download_rounded), findsNothing);
    });

    testWidgets('Case 2: Lesson with only video shows video section and Play button, hides meeting and document sections', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return ElevatedButton(
                  onPressed: () {
                    UnifiedLessonActionModal.showViewModal(
                      context: context,
                      title: 'Homeopathy Fundamentals',
                      type: 'VIDEO',
                      duration: '15 mins',
                      status: 'Published',
                      isLocked: false,
                      videos: [
                        {
                          'title': 'Part 1: Introduction',
                          'url': 'https://s3.amazonaws.com/whitecoat/video1.mp4',
                          'size': '15.00 MB',
                        }
                      ],
                      pdfs: [],
                      assignments: [],
                    );
                  },
                  child: const Text('Open Modal'),
                );
              },
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Modal'));
      await tester.pumpAndSettle();

      // Video section & Play button present
      expect(find.textContaining('Videos List (1)'), findsOneWidget);
      expect(find.text('Part 1: Introduction'), findsOneWidget);
      expect(find.text('Play'), findsOneWidget);

      // Meeting link and document sections hidden
      expect(find.text('Live Class Stream / Meeting Link'), findsNothing);
      expect(find.text('Open Link'), findsNothing);
      expect(find.textContaining('PDFs & Notes'), findsNothing);
      expect(find.textContaining('Assignments & Tasks'), findsNothing);
    });

    testWidgets('Case 3: Lesson with only document shows document section and Preview/Download, hides video and meeting', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return ElevatedButton(
                  onPressed: () {
                    UnifiedLessonActionModal.showViewModal(
                      context: context,
                      title: 'Prescription Guide',
                      type: 'PDF',
                      duration: '10 pages',
                      status: 'Published',
                      isLocked: false,
                      videos: [],
                      pdfs: [
                        {
                          'title': 'PrescriptionGuide.pdf',
                          'url': 'https://s3.amazonaws.com/whitecoat/guide.pdf',
                          'size': '2.4 MB',
                        }
                      ],
                      assignments: [],
                    );
                  },
                  child: const Text('Open Modal'),
                );
              },
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Modal'));
      await tester.pumpAndSettle();

      // PDF section and preview/download icons present
      expect(find.textContaining('PDFs & Notes (1)'), findsOneWidget);
      expect(find.text('PrescriptionGuide.pdf'), findsOneWidget);
      expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);
      expect(find.byIcon(Icons.download_rounded), findsOneWidget);

      // Video and meeting sections hidden
      expect(find.textContaining('Videos List'), findsNothing);
      expect(find.text('Play'), findsNothing);
      expect(find.text('Live Class Stream / Meeting Link'), findsNothing);
    });

    testWidgets('Case 4: Lesson with video and document shows both sections and no meeting section', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return ElevatedButton(
                  onPressed: () {
                    UnifiedLessonActionModal.showViewModal(
                      context: context,
                      title: 'Hybrid Lesson',
                      type: 'VIDEO',
                      duration: '20 mins',
                      status: 'Published',
                      isLocked: false,
                      videos: [
                        {
                          'title': 'Part 1: Lecture',
                          'url': 'https://s3.amazonaws.com/whitecoat/lecture.mp4',
                        }
                      ],
                      pdfs: [
                        {
                          'title': 'LectureHandout.pdf',
                          'url': 'https://s3.amazonaws.com/whitecoat/handout.pdf',
                        }
                      ],
                      assignments: [],
                    );
                  },
                  child: const Text('Open Modal'),
                );
              },
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Modal'));
      await tester.pumpAndSettle();

      // Both video and PDF present
      expect(find.textContaining('Videos List (1)'), findsOneWidget);
      expect(find.text('Play'), findsOneWidget);
      expect(find.textContaining('PDFs & Notes (1)'), findsOneWidget);
      expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);

      // Meeting link section absent
      expect(find.text('Live Class Stream / Meeting Link'), findsNothing);
      expect(find.text('Open Link'), findsNothing);
    });

    testWidgets('Case 5: Lesson with no content shows empty state message and no action buttons', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return ElevatedButton(
                  onPressed: () {
                    UnifiedLessonActionModal.showViewModal(
                      context: context,
                      title: 'Draft Empty Lesson',
                      type: 'LECTURE',
                      duration: '0 mins',
                      status: 'Draft',
                      isLocked: false,
                      videos: [],
                      pdfs: [],
                      assignments: [],
                    );
                  },
                  child: const Text('Open Modal'),
                );
              },
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Modal'));
      await tester.pumpAndSettle();

      // Clean empty state message present
      expect(find.text('No content or resources added to this lesson yet.'), findsOneWidget);

      // No sections or action buttons
      expect(find.textContaining('Videos List'), findsNothing);
      expect(find.textContaining('PDFs & Notes'), findsNothing);
      expect(find.textContaining('Assignments & Tasks'), findsNothing);
      expect(find.text('Live Class Stream / Meeting Link'), findsNothing);
      expect(find.text('Play'), findsNothing);
      expect(find.text('Open Link'), findsNothing);
      expect(find.byIcon(Icons.visibility_outlined), findsNothing);
      expect(find.byIcon(Icons.download_rounded), findsNothing);
    });
  });
}
