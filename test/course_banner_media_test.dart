import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:homeopathy/models/course_model.dart';
import 'package:homeopathy/services/course_api_service.dart';
import 'package:homeopathy/utils/document_viewer_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('course_banner_media_');
    Hive.init(tempDir.path);
    await Hive.openBox('authBox');
  });

  tearDownAll(() async {
    await Hive.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  const thumbnailMedia = <String, dynamic>{
    'storageProvider': 's3',
    's3Key': 'images/course-1-banner.png',
    'url': 'https://media.example.test/banner.png',
  };

  CourseModel courseWithMedia() => CourseModel(
    id: 'course-1',
    title: 'Banner Course',
    instructor: 'Admin',
    price: 10,
    duration: '6 months',
    students: 0,
    status: 'Published',
    description: 'Course description',
    image: 'menu_book',
    courseBanner: 'https://media.example.test/banner.png',
    thumbnailMedia: thumbnailMedia,
  );

  test('CourseModel preserves thumbnailMedia through JSON and copyWith', () {
    final model = courseWithMedia();
    final parsed = CourseModel.fromJson(model.toJson());

    expect(model.toJson()['thumbnailMedia'], thumbnailMedia);
    expect(parsed.thumbnailMedia, thumbnailMedia);
    expect(parsed.bannerMedia, thumbnailMedia);
    expect(parsed.copyWith(title: 'Edited').thumbnailMedia, thumbnailMedia);
    expect(parsed.copyWith(clearBannerMedia: true).thumbnailMedia, isNull);
    expect(CourseModel.fromJson({'thumbnailMedia': null}).thumbnailMedia, isNull);
    expect(
      CourseModel.fromJson({'bannerMedia': thumbnailMedia}).thumbnailMedia,
      thumbnailMedia,
    );
  });

  test('parses a signed S3 banner returned by the course API', () {
    final course = CourseModel.fromJson({
      'courseId': 'course-1',
      'courseTitle': 'Banner Course',
      'courseBanner': 'https://media.example.test/signed-banner.png',
      'thumbnailMedia': thumbnailMedia,
      'image': 'menu_book',
    });

    expect(course.courseBanner, 'https://media.example.test/signed-banner.png');
    expect(course.thumbnailMedia?['s3Key'], 'images/course-1-banner.png');
    expect(course.toJson(), isNot(contains('bannerUrl')));
    expect(course.toJson(), isNot(contains('thumbnail')));
  });

  test('extracts S3 video keys without converting legacy media', () {
    const key =
        'videos/1790869459766-e523705a-Recording-2026-08-20-135459.mp4';

    expect(DocumentViewerUtils.extractS3VideoKey(key), key);
    expect(
      DocumentViewerUtils.extractS3VideoKey(
        'https://whitecoat-media-prod.s3.us-east-1.amazonaws.com/$key',
      ),
      key,
    );
    expect(
      DocumentViewerUtils.extractS3VideoKey(
        'https://res.cloudinary.com/example/video/upload/legacy.mp4',
      ),
      isNull,
    );
    expect(
      DocumentViewerUtils.extractS3VideoKey(
        'https://homeopathybackend-1.onrender.com/uploads/videos/legacy.mp4',
      ),
      isNull,
    );
  });

  test('requests fresh signed S3 access URL using the backend endpoint', () async {
    const key =
        'videos/1790869459766-e523705a-Recording-2026-08-20-135459.mp4';
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      return http.Response(
        jsonEncode({
          'success': true,
          's3Key': key,
          'expiresIn': 900,
          'url':
              'https://whitecoat-media-prod.s3.us-east-1.amazonaws.com/$key?X-Amz-Algorithm=AWS4-HMAC-SHA256&X-Amz-Signature=test-signature&X-Amz-Expires=900',
        }),
        200,
      );
    });

    final signedUrl = await http.runWithClient(
      () => CourseApiService().getS3MediaAccessUrl(key),
      () => client,
    );

    expect(requests, hasLength(1));
    expect(requests.single.method, 'GET');
    expect(
      requests.single.url.path,
      '/api/s3-upload/media/access-url',
    );
    expect(requests.single.url.queryParameters['s3Key'], key);
    expect(requests.single.headers.keys, isNot(contains('AWS_ACCESS_KEY_ID')));
    expect(requests.single.headers.keys, isNot(contains('AWS_SECRET_ACCESS_KEY')));
    expect(Uri.parse(signedUrl).queryParameters['X-Amz-Signature'], 'test-signature');
  });

  test('course create and update requests use canonical S3 media fields', () async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      requests.add(request);
      return http.Response(
        jsonEncode({
          'data': {
            ...body,
            'courseId': 'course-1',
            'courseTitle': body['courseTitle'] ?? 'Banner Course',
            'instructor': body['instructor'] ?? 'Admin',
            'category': body['category'] ?? '',
            'price': body['price'] ?? 10,
            'duration': body['duration'] ?? '6 months',
            'students': 0,
            'status': body['status'] ?? 'Published',
            'description': body['description'] ?? 'Course description',
            'image': 'menu_book',
          },
        }),
        request.method == 'POST' ? 201 : 200,
      );
    });
    final service = CourseApiService();
    final legacyCourse = CourseModel(
      id: 'legacy-course',
      title: 'Legacy Banner Course',
      instructor: 'Admin',
      price: 10,
      duration: '6 months',
      students: 0,
      status: 'Published',
      description: 'Legacy Cloudinary image',
      image: 'menu_book',
      courseBanner: 'https://res.cloudinary.com/example/image/upload/banner.png',
    );

    await http.runWithClient(() async {
      final created = await service.createCourse(course: courseWithMedia());
      await service.updateCourse(course: created.copyWith(title: 'Updated'));
      await service.updateCourse(
        course: created.copyWith(clearBannerMedia: true),
      );
      await service.createCourse(course: legacyCourse);
    }, () => client);

    expect(requests, hasLength(4));
    expect(requests[0].method, 'POST');
    expect(requests[1].method, 'PUT');
    expect(requests[2].method, 'PUT');
    final createdBody = jsonDecode(requests[0].body) as Map<String, dynamic>;
    final updatedBody = jsonDecode(requests[1].body) as Map<String, dynamic>;
    final clearedBody = jsonDecode(requests[2].body) as Map<String, dynamic>;
    final legacyBody = jsonDecode(requests[3].body) as Map<String, dynamic>;
    expect(createdBody['thumbnailMedia'], thumbnailMedia);
    expect(updatedBody['thumbnailMedia'], thumbnailMedia);
    expect(clearedBody, containsPair('thumbnailMedia', null));
    expect(createdBody, isNot(contains('bannerMedia')));
    expect(createdBody, isNot(contains('thumbnail')));
    expect(createdBody, isNot(contains('bannerUrl')));
    expect(legacyBody['courseBanner'], legacyCourse.courseBanner);
    expect(legacyBody, isNot(contains('thumbnailMedia')));
  });

  test('lesson create preserves S3 video and PDF keys in request metadata', () async {
    const videoKey = 'videos/module-video.mp4';
    const pdfKey = 'pdfs/module-notes.pdf';
    late Map<String, dynamic> requestBody;
    final client = MockClient((request) async {
      requestBody = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {
            '_id': 'lesson-1',
            'lessonTitle': 'S3 lesson',
            'videoParts': requestBody['videoParts'],
            'pdfNotes': requestBody['pdfNotes'],
          },
        }),
        201,
      );
    });

    await http.runWithClient(
      () => CourseApiService().addLesson(
        courseId: 'CRS-000040',
        moduleId: 'module-1',
        lessonTitle: 'S3 lesson',
        lessonType: 'Recorded Video',
        videoParts: const [
          {
            'storageProvider': 's3',
            's3Key': videoKey,
            'resourceType': 'video',
            'contentType': 'video/mp4',
            'title': 'module-video.mp4',
          },
        ],
        pdfNotes: const [
          {
            'storageProvider': 's3',
            's3Key': pdfKey,
            'resourceType': 'pdf',
            'contentType': 'application/pdf',
            'title': 'module-notes.pdf',
          },
        ],
      ),
      () => client,
    );

    final videoParts = requestBody['videoParts'] as List;
    final pdfNotes = requestBody['pdfNotes'] as List;
    expect(videoParts.single['storageProvider'], 's3');
    expect(videoParts.single['s3Key'], videoKey);
    expect(videoParts.single.containsKey('url'), isFalse);
    expect(pdfNotes.single['storageProvider'], 's3');
    expect(pdfNotes.single['s3Key'], pdfKey);
    expect(pdfNotes.single.containsKey('url'), isFalse);
    expect(requestBody['mediaUrlOrPath'], '');
  });
}
