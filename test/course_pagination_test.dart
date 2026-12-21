import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:homeopathy/admin/screens/courses/admin_course_management_screen.dart';
import 'package:homeopathy/admin/screens/courses/provider/course_provider.dart';
import 'package:homeopathy/admin/widgets/common/admin_pagination.dart';
import 'package:homeopathy/services/course_api_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _courseJson(int index, {String status = 'Published'}) => {
  '_id': 'id_$index',
  'courseId': 'CRS-$index',
  'courseTitle': 'Homeopathy Course $index',
  'instructor': 'Dr. Test',
  'category': 'Organon',
  'price': 999,
  'duration': '10 hrs',
  'status': status,
  'totalModules': 3,
  'totalDurationMinutes': 120,
};

void main() {
  late Directory hiveDir;

  setUpAll(() {
    hiveDir = Directory.systemTemp.createTempSync('wca_course_pag_test_');
    Hive.init(hiveDir.path);
  });

  tearDownAll(() async {
    await Hive.close();
    if (hiveDir.existsSync()) {
      hiveDir.deleteSync(recursive: true);
    }
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({'admin_token': 'test-token'});
  });

  test(
    'CourseApiService.getCoursesPaginated forwards query params and parses pagination/counts',
    () async {
      Uri? capturedUri;
      final client = MockClient((request) async {
        capturedUri = request.url;
        return http.Response(
          jsonEncode({
            'success': true,
            'data': List.generate(
              20,
              (i) => _courseJson(i + 1, status: i < 15 ? 'Published' : 'Draft'),
            ),
            'pagination': {
              'page': 1,
              'limit': 20,
              'total': 25,
              'totalPages': 2,
            },
            'total': 25,
            'publishedCount': 15,
          }),
          200,
        );
      });

      final service = CourseApiService(client: client);
      final result = await service.getCoursesPaginated(
        page: 1,
        limit: 20,
        search: 'organon',
        category: 'Organon',
      );

      expect(capturedUri?.queryParameters['page'], '1');
      expect(capturedUri?.queryParameters['limit'], '20');
      expect(capturedUri?.queryParameters['search'], 'organon');
      expect(capturedUri?.queryParameters['category'], 'Organon');
      expect(capturedUri?.queryParameters.containsKey('all'), isFalse);
      expect(result.courses.length, 20);
      expect(result.pagination.total, 25);
      expect(result.pagination.totalPages, 2);
      expect(result.publishedCount, 15);
    },
  );

  test(
    'CourseApiService.getCourses defaults to all=true so dropdown callers are not capped at 20',
    () async {
      Uri? capturedUri;
      final client = MockClient((request) async {
        capturedUri = request.url;
        return http.Response(
          jsonEncode({
            'success': true,
            'data': List.generate(25, (i) => _courseJson(i + 1)),
            'total': 25,
          }),
          200,
        );
      });

      final service = CourseApiService(client: client);
      final courses = await service.getCourses();

      expect(capturedUri?.queryParameters['all'], 'true');
      expect(courses.length, 25);
    },
  );

  test(
    'CourseProvider tracks DB totalCourses, publishedCount, page navigation, and showAll',
    () async {
      final requestedUris = <Uri>[];
      final client = MockClient((request) async {
        requestedUris.add(request.url);
        if (request.url.path.endsWith('/enrollment-counts')) {
          return http.Response(jsonEncode({'success': true, 'data': []}), 200);
        }
        final isAll = request.url.queryParameters['all'] == 'true';
        final page = int.tryParse(request.url.queryParameters['page'] ?? '1') ?? 1;
        final data = isAll
            ? List.generate(25, (i) => _courseJson(i + 1))
            : (page == 2
                  ? List.generate(5, (i) => _courseJson(21 + i, status: 'Draft'))
                  : List.generate(20, (i) => _courseJson(i + 1)));
        return http.Response(
          jsonEncode({
            'success': true,
            'data': data,
            'pagination': {
              'page': isAll ? 1 : page,
              'limit': isAll ? 25 : 20,
              'total': 25,
              'totalPages': isAll ? 1 : 2,
            },
            'total': 25,
            'publishedCount': 18,
          }),
          200,
        );
      });

      final provider = CourseProvider(
        apiService: CourseApiService(client: client),
      );

      await provider.fetchCourses();
      expect(provider.courses.length, 20);
      expect(provider.totalCourses, 25);
      expect(provider.publishedCount, 18);
      expect(provider.totalPages, 2);
      expect(provider.hasNextPage, isTrue);
      expect(provider.hasPreviousPage, isFalse);

      await provider.nextPage();
      expect(provider.currentPage, 2);
      expect(provider.courses.length, 5);
      expect(provider.totalCourses, 25);
      expect(provider.hasNextPage, isFalse);
      expect(provider.hasPreviousPage, isTrue);

      await provider.setShowAll(true);
      expect(provider.showAll, isTrue);
      expect(provider.courses.length, 25);
      expect(
        requestedUris.any((u) => u.queryParameters['all'] == 'true'),
        isTrue,
      );
    },
  );

  testWidgets(
    'AdminCourseManagementScreen displays DB totalCourses and AdminPagination controls',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(2200, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final client = MockClient((request) async {
        if (request.url.path.endsWith('/enrollment-counts')) {
          return http.Response(jsonEncode({'success': true, 'data': []}), 200);
        }
        return http.Response(
          jsonEncode({
            'success': true,
            'data': List.generate(20, (i) => _courseJson(i + 1)),
            'pagination': {
              'page': 1,
              'limit': 20,
              'total': 25,
              'totalPages': 2,
            },
            'total': 25,
            'publishedCount': 18,
          }),
          200,
        );
      });

      final provider = CourseProvider(
        apiService: CourseApiService(client: client),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ChangeNotifierProvider<CourseProvider>.value(
            value: provider,
            child: const AdminCourseManagementScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('25'), findsOneWidget);
      expect(find.text('18 Active'), findsOneWidget);
      expect(find.byType(AdminPagination), findsOneWidget);
      expect(find.text('Page 1 of 2'), findsOneWidget);
      expect(find.text('Showing 1 to 20 of 25 entries'), findsOneWidget);
      expect(find.text('Load all (25)'), findsOneWidget);
    },
  );
}
