import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:homeopathy/admin/models/course_management_model.dart';
import 'package:homeopathy/admin/screens/activity_history/service/activity_history_service.dart';
import 'package:homeopathy/admin/screen/course/widget/version_history_card.dart';
import 'package:homeopathy/admin/screens/courses/course_details_screen.dart';
import 'package:homeopathy/admin/screens/courses/provider/course_provider.dart';
import 'package:homeopathy/models/course_enrollment_count.dart';
import 'package:homeopathy/models/course_model.dart';
import 'package:homeopathy/services/course_api_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StubCourseApiService extends CourseApiService {
  final List<CourseModel> catalog;
  _StubCourseApiService(this.catalog)
    : super(client: MockClient((_) async => http.Response('[]', 200)));

  @override
  Future<List<CourseModel>> getCourses({
    int? page,
    int? limit,
    String? search,
    String? status,
    String? category,
    bool? all,
  }) async => catalog;

  @override
  Future<CourseModel> getCourseById(String id) async =>
      catalog.firstWhere((c) => c.id == id, orElse: () => catalog.first);

  @override
  Future<List<CourseModuleItem>> getModules(String courseId) async => const [];

  @override
  Future<List<Map<String, dynamic>>> getLessons({
    required String courseId,
    required String moduleId,
  }) async => const [];

  @override
  Future<List<CourseEnrollmentCount>> getCourseEnrollmentCounts() async =>
      const [];
}

class _StubCourseProvider extends CourseProvider {
  final List<CourseModel> _catalog;
  _StubCourseProvider(this._catalog)
    : super(apiService: _StubCourseApiService(_catalog));

  @override
  List<CourseModel> get courses => _catalog;

  @override
  List<CourseModel> get allCourses => _catalog;

  @override
  int? getKnownEnrollmentCount(String courseId) => 12;

  @override
  Future<void> refreshEnrollmentCounts() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory hiveDir;

  setUpAll(() async {
    hiveDir = Directory.systemTemp.createTempSync('wca_vh_overflow_test_');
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

  final course = CourseModel.fromJson({
    '_id': 'mongo-kpsc-long-001',
    'courseId': 'CRS-KPSC-COMPREHENSIVE-2027-MASTER-BATCH',
    'courseTitle':
        'KPSC Comprehensive Homoeopathy Mastery Batch 2027 — Extended Syllabus',
    'instructor': 'Dr. Aparna Nair',
    'price': 5999,
    'duration': '12 Months',
    'status': 'Published',
  });

  final historyPayload = {
    'success': true,
    'data': [
      {
        '_id': 'hist-1',
        'actorType': 'admin',
        'actorName':
            'Dr. White Coat Administrator (Source: KPSC Batch Publishing Pipeline)',
        'actionType': 'course_published',
        'category': 'course',
        'title': 'Course published',
        'description':
            'Published course "KPSC Comprehensive Homoeopathy Mastery Batch 2027 — Extended Syllabus" with full module access',
        'timestamp': '2026-12-30T11:20:00.000Z',
        'formattedDateIST': '30 Dec 2026, 04:50 PM IST',
        'metadata': {
          'courseId': 'CRS-KPSC-COMPREHENSIVE-2027-MASTER-BATCH',
          'courseName':
              'KPSC Comprehensive Homoeopathy Mastery Batch 2027 — Extended Syllabus',
        },
      },
      {
        '_id': 'hist-2',
        'actorType': 'admin',
        'actorName':
            'super_long_admin_actor_identifier_whitecoatacademy@example.com',
        'actionType': 'course_updated',
        'category': 'course',
        'title': 'Course updated',
        'description':
            'Updated_KPSC_2027_Very_Long_Unbroken_Course_Title_For_Overflow_Verification',
        'timestamp': '2026-12-29T05:00:00.000Z',
        'formattedDateIST': '29 Dec 2026, 10:30 AM IST',
        'metadata': {'courseId': 'CRS-KPSC-COMPREHENSIVE-2027-MASTER-BATCH'},
      },
    ],
    'pagination': {'page': 1, 'limit': 100, 'total': 2, 'totalPages': 1},
  };

  for (final entry in <String, Size>{
    'phone_360x800': const Size(360, 800),
    'tablet_768x1024': const Size(768, 1024),
    'narrow_right_panel_920x900': const Size(920, 900),
    'desktop_1280x800': const Size(1280, 800),
  }.entries) {
    testWidgets(
      'CourseDetailsScreen Version History card renders long titles, timestamps, and actors without overflow on ${entry.key}',
      (tester) async {
        tester.view.physicalSize = entry.value;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final provider = _StubCourseProvider([course]);
        final mockHttp = MockClient((req) async {
          if (req.url.host.contains('fonts.gstatic.com')) {
            return http.Response('Not Found', 404);
          }
          if (req.url.path.contains('history')) {
            return http.Response(
              jsonEncode(historyPayload),
              200,
              headers: const {'content-type': 'application/json; charset=utf-8'},
            );
          }
          return http.Response(
            jsonEncode({'success': true, 'data': []}),
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        });

        await http.runWithClient(() async {
          await tester.pumpWidget(
            MaterialApp(
              home: ChangeNotifierProvider<CourseProvider>.value(
                value: provider,
                child: CourseDetailsScreen(
                  course: course,
                  onBack: () {},
                  onEditLesson: (_, [_]) {},
                  activityHistoryService: ActivityHistoryService(
                    client: mockHttp,
                    tokenResolver: () async => 'admin-jwt-123',
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Version History'), findsOneWidget);
          expect(find.text('2 events'), findsOneWidget);
          expect(
            find.textContaining('Published course "KPSC Comprehensive'),
            findsOneWidget,
          );
          expect(find.text('30 Dec 2026, 04:50 PM IST'), findsOneWidget);
          expect(
            find.textContaining('Dr. White Coat Administrator'),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        }, () => mockHttp);
      },
    );
  }

  testWidgets(
    'VersionHistoryCard wraps long course actions and author/timestamp labels in narrow 180px panel without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(400, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Center(
                child: SizedBox(
                  width: 180,
                  child: VersionHistoryCard(
                    history: [
                      VersionHistoryItem(
                        id: 'history-overflow-test',
                        action:
                            'Published KPSC Comprehensive Homoeopathy Batch 2027 Curriculum',
                        author:
                            'Dr. Administrator (Source: Batch Cloning Pipeline)',
                        timestamp: '30 Dec 2026, 04:55 PM IST',
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Version History'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
