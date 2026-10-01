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

  const bannerMedia = <String, dynamic>{
    'storageProvider': 's3',
    's3Key': 'courses/course-1/banner.png',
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
    bannerMedia: bannerMedia,
  );

  test('CourseModel preserves bannerMedia through JSON and copyWith', () {
    final model = courseWithMedia();
    final parsed = CourseModel.fromJson(model.toJson());

    expect(model.toJson()['bannerMedia'], bannerMedia);
    expect(parsed.bannerMedia, bannerMedia);
    expect(parsed.copyWith(title: 'Edited').bannerMedia, bannerMedia);
    expect(parsed.copyWith(clearBannerMedia: true).bannerMedia, isNull);
    expect(CourseModel.fromJson({'bannerMedia': null}).bannerMedia, isNull);
  });

  test('course create and update requests send bannerMedia once', () async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      requests.add(request as http.Request);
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

    await http.runWithClient(() async {
      final created = await service.createCourse(course: courseWithMedia());
      await service.updateCourse(course: created.copyWith(title: 'Updated'));
      await service.updateCourse(
        course: created.copyWith(clearBannerMedia: true),
      );
    }, () => client);

    expect(requests, hasLength(3));
    expect(requests[0].method, 'POST');
    expect(requests[1].method, 'PUT');
    expect(requests[2].method, 'PUT');
    expect(jsonDecode(requests[0].body)['bannerMedia'], bannerMedia);
    expect(jsonDecode(requests[1].body)['bannerMedia'], bannerMedia);
    expect(jsonDecode(requests[2].body), containsPair('bannerMedia', null));
  });
}
