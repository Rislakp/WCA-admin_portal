import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/models/video_part_model.dart';
import 'package:homeopathy/services/course_api_service.dart';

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
  });
}
