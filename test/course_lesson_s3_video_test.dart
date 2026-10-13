import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/models/video_part_model.dart';
import 'package:homeopathy/services/course_api_service.dart';
import 'package:homeopathy/utils/document_viewer_utils.dart';

void main() {
  group('Course Lesson S3 Video Deserialization & Sanitization', () {
    test('1. VideoPartModel deserializes clean S3 video parts correctly', () {
      final json = {
        'id': 'vp-101',
        'title': 'lecture1.mp4',
        's3Key': 'videos/1791519287084-lecture1.mp4',
        'storageProvider': 's3',
        'size': 52428800, // 50MB
        'contentType': 'video/mp4',
        'url': '',
      };

      final model = VideoPartModel.fromJson(json);

      expect(model.title, 'lecture1.mp4');
      expect(model.s3Key, 'videos/1791519287084-lecture1.mp4');
      expect(model.storageProvider, 's3');
      expect(model.size, 52428800);
      expect(model.url, 'videos/1791519287084-lecture1.mp4');
    });

    test('2. VideoPartModel deserializes Mongoose _doc nested video parts correctly', () {
      final json = {
        '__parentArray': [],
        r'$__': {},
        '_doc': {
          '_id': 'vp-102',
          'title': 'screen-capture.mp4',
          's3Key': 'videos/1791519287084-screen-capture.mp4',
          'storageProvider': 's3',
          'size': 10485760,
          'url': '',
        },
        'url': '',
      };

      final model = VideoPartModel.fromJson(json);

      expect(model.title, 'screen-capture.mp4');
      expect(model.s3Key, 'videos/1791519287084-screen-capture.mp4');
      expect(model.storageProvider, 's3');
      expect(model.size, 10485760);
      expect(model.url, 'videos/1791519287084-screen-capture.mp4');
    });

    test('3. CourseApiService.sanitizeLessonData extracts _doc and preserves S3 properties', () {
      final lessonRaw = {
        '_id': 'les-1',
        'name': 'Introduction to Organon',
        's3Key': 'videos/1791519287084-intro.mp4',
        'storageProvider': 's3',
        'videoParts': [
          {
            '_doc': {
              'title': 'intro.mp4',
              's3Key': 'videos/1791519287084-intro.mp4',
              'storageProvider': 's3',
              'size': 20971520,
              'url': '',
            },
            'url': '',
          }
        ],
        'pdfNotes': [],
        'attachments': [],
      };

      final sanitized = CourseApiService.sanitizeLessonData(lessonRaw);

      expect(sanitized['s3Key'], 'videos/1791519287084-intro.mp4');
      expect(sanitized['storageProvider'], 's3');
      final videoParts = sanitized['videoParts'] as List;
      expect(videoParts.length, 1);
      final firstVp = videoParts[0] as Map<String, dynamic>;
      expect(firstVp['title'], 'intro.mp4');
      expect(firstVp['s3Key'], 'videos/1791519287084-intro.mp4');
      expect(firstVp['storageProvider'], 's3');
      expect(firstVp['size'], 20971520);
    });

    test('4. CourseApiService.sanitizeLessonData synthesizes videoParts if empty but lesson has s3Key', () {
      final lessonRaw = {
        '_id': 'les-2',
        'name': 'Miasms Lecture',
        's3Key': 'videos/1791519287084-miasms.mp4',
        'storageProvider': 's3',
        'videoParts': [],
        'pdfNotes': [],
        'attachments': [],
      };

      final sanitized = CourseApiService.sanitizeLessonData(lessonRaw);

      final videoParts = sanitized['videoParts'] as List;
      expect(videoParts.length, 1);
      final firstVp = videoParts[0] as Map<String, dynamic>;
      expect(firstVp['title'], 'Miasms Lecture');
      expect(firstVp['s3Key'], 'videos/1791519287084-miasms.mp4');
      expect(firstVp['storageProvider'], 's3');
    });

    test('5. CourseApiService.formatRemoteItems preserves S3 metadata on upload payloads', () {
      final items = [
        {
          'title': 'Part 1.mp4',
          's3Key': 'videos/1791519287084-part1.mp4',
          'storageProvider': 's3',
          'contentType': 'video/mp4',
          'fileSize': 104857600,
          'uploadStatus': 'completed',
        }
      ];

      final formatted = CourseApiService.formatRemoteItems(items);

      expect(formatted.length, 1);
      expect(formatted[0]['s3Key'], 'videos/1791519287084-part1.mp4');
      expect(formatted[0]['storageProvider'], 's3');
      expect(formatted[0]['title'], 'Part 1.mp4');
      expect(formatted[0]['contentType'], 'video/mp4');
      expect(formatted[0]['fileSize'], 104857600);
      expect(formatted[0]['uploadStatus'], 'completed');
    });

    test('6. Editing a lesson preserves its S3 key, fileName, and uploadStatus in payloads', () {
      final existingLesson = {
        '_id': 'les-edit-1',
        'lessonTitle': 'Organon Philosophy',
        's3Key': 'videos/1791519287084-organon.mp4',
        'storageProvider': 's3',
        'videoParts': [
          {
            'title': 'organon_part1.mp4',
            'fileName': 'organon_part1.mp4',
            'originalFileName': 'organon_part1.mp4',
            's3Key': 'videos/1791519287084-organon.mp4',
            'storageProvider': 's3',
            'size': 62914560,
            'fileSize': 62914560,
            'uploadStatus': 'completed',
            'url': '',
          }
        ],
      };

      final sanitized = CourseApiService.sanitizeLessonData(existingLesson);
      final formattedVideoParts = CourseApiService.formatRemoteItems(
        sanitized['videoParts'] as List<dynamic>,
      );

      expect(formattedVideoParts.length, 1);
      final vp = formattedVideoParts[0];
      expect(vp['s3Key'], 'videos/1791519287084-organon.mp4');
      expect(vp['storageProvider'], 's3');
      expect(vp['fileName'], 'organon_part1.mp4');
      expect(vp['uploadStatus'], 'completed');
      expect(vp['fileSize'], 62914560);
      expect(sanitized['s3Key'], 'videos/1791519287084-organon.mp4');
    });

    test('7. CourseModuleItem.fromJson and typedLessons display saved video after reload', () {
      final moduleJson = {
        '_id': 'mod-101',
        'moduleName': 'Foundations',
        'lessons': [
          {
            '_id': 'les-mod-1',
            'lessonTitle': 'Introductory Session',
            's3Key': 'videos/1791519287084-intro.mp4',
            'storageProvider': 's3',
            'videoParts': [], // Empty parts list from DB
          }
        ],
      };

      final module = CourseModuleItem.fromJson(moduleJson);
      expect(module.typedLessons.length, 1);
      final lesson = module.typedLessons.first;
      expect(lesson.lessonTitle, 'Introductory Session');
      expect(lesson.hasVideo, isTrue);
      expect(lesson.videoParts.length, 1);
      expect(lesson.videoParts.first['s3Key'], 'videos/1791519287084-intro.mp4');
      expect(lesson.videoParts.first['storageProvider'], 's3');
    });

    test('8. Play requests extract S3 keys correctly and validate access parameters', () {
      // Direct S3 key
      final key1 = DocumentViewerUtils.extractS3VideoKey('videos/1791519287084-video.mp4');
      expect(key1, 'videos/1791519287084-video.mp4');

      // Full AWS S3 URL
      final key2 = DocumentViewerUtils.extractS3VideoKey(
        'https://whitecoat-media-prod.s3.ap-south-1.amazonaws.com/videos/1791519287084-video.mp4',
      );
      expect(key2, 'videos/1791519287084-video.mp4');

      // General S3 key helper
      final pdfKey = DocumentViewerUtils.extractS3Key('pdfs/notes-part1.pdf');
      expect(pdfKey, 'pdfs/notes-part1.pdf');

      // Security check: Directory traversal attempt is rejected
      expect(
        () => CourseApiService().getS3MediaAccessUrl('../malicious/path.mp4', courseId: 'CRS-000075'),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('9. ArgumentError thrown for invalid S3 media keys in getS3MediaAccessUrl', () {
      expect(
        () => CourseApiService().getS3MediaAccessUrl('http://insecure-media.com/vid.mp4'),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => CourseApiService().getS3MediaAccessUrl('videos//double-slash.mp4'),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('10. Existing PDFs, assignments, attachments, and multiple video parts are preserved without loss or duplication', () {
      final multiResourceLesson = {
        '_id': 'les-multi',
        'lessonTitle': 'Comprehensive Lesson',
        'videoParts': [
          {'title': 'Part 1', 's3Key': 'videos/part1.mp4', 'storageProvider': 's3'},
          {'title': 'Part 2', 's3Key': 'videos/part2.mp4', 'storageProvider': 's3'},
        ],
        'pdfNotes': [
          {'title': 'Notes 1', 'url': 'https://api.whitecoat.academy/uploads/notes1.pdf'},
          {'title': 'Notes 2', 'url': 'https://api.whitecoat.academy/uploads/notes2.pdf'},
        ],
        'assignmentFiles': [
          {'title': 'Assignment 1', 'url': 'https://api.whitecoat.academy/uploads/task1.pdf'},
        ],
        'attachments': [
          {'title': 'Extra 1', 'url': 'https://api.whitecoat.academy/uploads/extra1.pdf'},
        ],
      };

      final sanitized = CourseApiService.sanitizeLessonData(multiResourceLesson);

      final videoParts = sanitized['videoParts'] as List;
      final pdfNotes = sanitized['pdfNotes'] as List;
      final assignmentFiles = sanitized['assignmentFiles'] as List;
      final attachments = sanitized['attachments'] as List;

      expect(videoParts.length, 2);
      expect(videoParts[0]['s3Key'], 'videos/part1.mp4');
      expect(videoParts[1]['s3Key'], 'videos/part2.mp4');

      expect(pdfNotes.length, 2);
      expect(pdfNotes[0]['title'], 'Notes 1');
      expect(pdfNotes[1]['title'], 'Notes 2');

      expect(assignmentFiles.length, 1);
      expect(attachments.length, 1);

      // Verify serialization does not duplicate or drop remote items
      final formattedVps = CourseApiService.formatRemoteItems(videoParts);
      final formattedPdfs = CourseApiService.formatRemoteItems(pdfNotes);
      expect(formattedVps.length, 2);
      expect(formattedPdfs.length, 2);
    });
  });
}
