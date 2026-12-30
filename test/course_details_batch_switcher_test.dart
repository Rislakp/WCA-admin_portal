import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:homeopathy/admin/screens/courses/course_details_screen.dart';
import 'package:homeopathy/admin/screens/courses/provider/course_provider.dart';
import 'package:homeopathy/models/course_enrollment_count.dart';
import 'package:homeopathy/models/course_model.dart';
import 'package:homeopathy/services/course_api_service.dart';
import 'package:homeopathy/utils/course_batch_deduplicator.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StubCourseApiService extends CourseApiService {
  final List<CourseModel> catalog;
  final Map<String, int> enrollments;

  _StubCourseApiService(this.catalog, this.enrollments)
      : super(
          client: MockClient((req) async => http.Response('[]', 200)),
        );

  @override
  Future<List<CourseModel>> getCourses({
    int? page,
    int? limit,
    String? search,
    String? status,
    String? category,
    bool? all,
  }) async {
    return catalog;
  }

  @override
  Future<CourseModel> getCourseById(String id) async {
    return catalog.firstWhere((c) => c.id == id, orElse: () => catalog.first);
  }

  @override
  Future<List<CourseModuleItem>> getModules(String courseId) async {
    if (courseId == 'crs-kpsc-b2') {
      return [
        CourseModuleItem(
          id: 'mod-b2-1',
          title: 'Batch 2 Module · Advanced Repertory',
          lessons: const [
            {'_id': 'les-b2-1', 'title': 'Batch 2 Intro Lecture'},
          ],
        ),
      ];
    }
    return [
      CourseModuleItem(
        id: 'mod-b1-1',
        title: 'Base Module · Foundations',
        lessons: const [
          {'_id': 'les-b1-1', 'title': 'Base Intro Lecture'},
        ],
      ),
    ];
  }

  @override
  Future<List<Map<String, dynamic>>> getLessons({
    required String courseId,
    required String moduleId,
  }) async {
    return const [];
  }

  @override
  Future<List<CourseEnrollmentCount>> getCourseEnrollmentCounts() async {
    return enrollments.entries
        .map(
          (e) => CourseEnrollmentCount(
            courseId: e.key,
            courseName: e.key,
            enrolledStudentCount: e.value,
          ),
        )
        .toList();
  }
}

class _StubCourseProvider extends CourseProvider {
  final List<CourseModel> _catalog;
  final Map<String, int> _enrollments;

  _StubCourseProvider(this._catalog, this._enrollments)
      : super(apiService: _StubCourseApiService(_catalog, _enrollments));

  @override
  List<CourseModel> get courses => _catalog;

  @override
  List<CourseModel> get allCourses => _catalog;

  @override
  int? getKnownEnrollmentCount(String courseId) => _enrollments[courseId];

  @override
  Future<void> refreshEnrollmentCounts() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory hiveDir;

  setUpAll(() async {
    hiveDir = Directory.systemTemp.createTempSync('wca_batch_switcher_test_');
    Hive.init(hiveDir.path);
    await Hive.openBox('authBox');
  });

  tearDownAll(() async {
    await Hive.close();
    if (hiveDir.existsSync()) {
      hiveDir.deleteSync(recursive: true);
    }
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({'admin_token': 'admin-jwt-123'});
  });

  final baseCourse = CourseModel.fromJson({
    '_id': 'mongo-kpsc-1',
    'courseId': 'crs-kpsc',
    'courseTitle': 'KPSC',
    'instructor': 'Dr. Nair',
    'price': 4999,
    'duration': '6 Months',
    'status': 'Published',
    'createdAt': '2026-01-01T00:00:00.000Z',
  });
  final batch2 = CourseModel.fromJson({
    '_id': 'mongo-kpsc-2',
    'courseId': 'crs-kpsc-b2',
    'courseTitle': 'KPSC — Batch 2',
    'sourceCourseId': 'mongo-kpsc-1',
    'batchTag': 'Batch 2',
    'instructor': 'Dr. Nair',
    'price': 5999,
    'duration': '8 Months',
    'status': 'Published',
    'createdAt': '2026-05-01T00:00:00.000Z',
  });
  final batch3Draft = CourseModel.fromJson({
    '_id': 'mongo-kpsc-3',
    'courseId': 'crs-kpsc-b3',
    'courseTitle': 'KPSC — Batch 3',
    'sourceCourseId': 'mongo-kpsc-1',
    'batchTag': 'Batch 3',
    'isDraft': true,
    'status': 'Draft',
    'createdAt': '2026-09-01T00:00:00.000Z',
  });
  final unrelatedCourse = CourseModel.fromJson({
    '_id': 'mongo-aiapget',
    'courseId': 'crs-aiapget',
    'courseTitle': 'AIAPGET',
    'status': 'Published',
  });

  final catalog = [baseCourse, batch2, batch3Draft, unrelatedCourse];
  final enrollments = {'crs-kpsc': 12, 'crs-kpsc-b2': 35, 'crs-kpsc-b3': 0};

  test('CourseBatchDeduplicator.findCourseFamily returns base + batches including drafts in ascending order', () {
    final family = CourseBatchDeduplicator.findCourseFamily(catalog, baseCourse);
    expect(
      family.map((c) => c.id).toList(),
      ['crs-kpsc', 'crs-kpsc-b2', 'crs-kpsc-b3'],
    );
  });

  for (final entry in <String, Size>{
    'phone_390x844': const Size(390, 844),
    'tablet_768x1024': const Size(768, 1024),
    'desktop_1280x900': const Size(1280, 900),
  }.entries) {
    testWidgets(
      'CourseDetailsScreen renders Course Content and Add Module directly without batch dropdown or New Batch on ${entry.key}',
      (tester) async {
        tester.view.physicalSize = entry.value;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final provider = _StubCourseProvider(catalog, enrollments);

        final mockHttp = MockClient((req) async {
          if (req.url.host.contains('fonts.gstatic.com')) {
            return http.Response('Not Found', 404);
          }
          return http.Response(jsonEncode({'success': true, 'data': []}), 200);
        });

        await http.runWithClient(() async {
          await tester.pumpWidget(
            MaterialApp(
              home: ChangeNotifierProvider<CourseProvider>.value(
                value: provider,
                child: CourseDetailsScreen(
                  course: baseCourse,
                  onBack: () {},
                  onEditLesson: (_, [_]) {},
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Course Content'), findsOneWidget);
          expect(find.text('Base Module · Foundations'), findsOneWidget);
          expect(find.text('Add Module'), findsOneWidget);

          expect(
            find.byKey(const ValueKey('course_details_batch_dropdown')),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey('course_details_new_batch_button')),
            findsNothing,
          );
          expect(find.text('New Batch'), findsNothing);
          expect(find.text('Create New Batch'), findsNothing);
          expect(tester.takeException(), isNull);
        }, () => mockHttp);
      },
    );
  }
}
