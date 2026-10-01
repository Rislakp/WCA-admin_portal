import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:homeopathy/models/course_model.dart';
import 'package:homeopathy/services/course_api_service.dart';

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
}
