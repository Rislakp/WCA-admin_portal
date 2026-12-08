import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/admin/models/admin_menu_item.dart';
import 'package:homeopathy/admin/providers/drawer_provider.dart';
import 'package:homeopathy/admin/screens/activity_history/activity_history_screen.dart';
import 'package:homeopathy/admin/screens/activity_history/models/activity_log_model.dart';
import 'package:homeopathy/admin/screens/activity_history/models/student_portal_details_models.dart';
import 'package:homeopathy/admin/screens/activity_history/provider/activity_history_provider.dart';
import 'package:homeopathy/admin/screens/activity_history/service/activity_history_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ActivityLogModel & IST formatting', () {
    test('converts UTC ISO timestamps deterministically to IST', () {
      final entry = ActivityLogModel.fromJson({
        'id': 'log-1',
        'actorType': 'student',
        'actorId': 'stu-1',
        'actorName': 'Dr. Amina',
        'actorEmail': 'amina@example.com',
        'actionType': 'lesson_viewed',
        'category': 'lesson_view',
        'title': 'Lesson viewed',
        'description': 'Dr. Amina opened PART 2 in KPSC',
        'metadata': {'courseName': 'KPSC', 'lessonTitle': 'PART 2'},
        'timestamp': '2026-12-01T09:00:00.000Z',
      });

      expect(entry.isStudent, isTrue);
      expect(entry.formattedISTDateTime, '01 Dec 2026, 02:30:00 PM IST');
      expect(
        entry.relativeTime(now: DateTime.utc(2026, 12, 1, 9, 1, 0)),
        '1 min ago',
      );
    });
  });

  group('ActivityHistoryProvider & ActivityHistoryScreen', () {
    testWidgets(
      'loads Student History, filters by date/type, and switches to Admin History tab',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final requestedUris = <Uri>[];
        final client = MockClient((http.Request request) async {
          requestedUris.add(request.url);
          final tab = request.url.queryParameters['tab'] ?? 'student';
          if (tab == 'admin') {
            return http.Response(
              json.encode({
                'success': true,
                'data': [
                  {
                    'id': 'adm-1',
                    'actorType': 'admin',
                    'actorId': 'admin-1',
                    'actorName': 'Super Admin',
                    'actorEmail': 'admin@whitecoat.academy',
                    'actionType': 'course_created',
                    'category': 'course',
                    'title': 'Course created',
                    'description': 'Created course "KPSC" (Published)',
                    'metadata': {'courseName': 'KPSC'},
                    'timestamp': DateTime.now()
                        .toUtc()
                        .subtract(const Duration(minutes: 5))
                        .toIso8601String(),
                  },
                ],
                'pagination': {
                  'page': 1,
                  'limit': 20,
                  'total': 1,
                  'totalPages': 1,
                  'hasMore': false,
                },
              }),
              200,
            );
          }

          return http.Response(
            json.encode({
              'success': true,
              'data': [
                {
                  'id': 'stu-1',
                  'actorType': 'student',
                  'actorId': 'student-42',
                  'actorName': 'Dr. Priya Nair',
                  'actorEmail': 'priya@example.com',
                  'actionType': 'lesson_viewed',
                  'category': 'lesson_view',
                  'title': 'Lesson viewed',
                  'description': 'Dr. Priya Nair opened PART 2 in KPSC',
                  'metadata': {'courseName': 'KPSC', 'lessonTitle': 'PART 2'},
                  'timestamp': DateTime.now()
                      .toUtc()
                      .subtract(const Duration(minutes: 1))
                      .toIso8601String(),
                },
              ],
              'pagination': {
                'page': 1,
                'limit': 20,
                'total': 1,
                'totalPages': 1,
                'hasMore': false,
              },
            }),
            200,
          );
        });

        final service = ActivityHistoryService(
          client: client,
          tokenResolver: () async => 'test-admin-jwt',
        );
        final provider = ActivityHistoryProvider(service: service);
        final drawerProvider = DrawerProvider()
          ..selectMenu(AdminMenuItem.activityHistory);

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<DrawerProvider>.value(
                value: drawerProvider,
              ),
              ChangeNotifierProvider<ActivityHistoryProvider>.value(
                value: provider,
              ),
            ],
            child: const MaterialApp(
              home: Scaffold(body: ActivityHistoryScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Verify Student History tab and entry
        expect(find.text('Activity & Audit History'), findsOneWidget);
        expect(find.text('Student History'), findsOneWidget);
        expect(find.text('Admin History'), findsOneWidget);
        expect(
          find.text('Dr. Priya Nair opened PART 2 in KPSC'),
          findsOneWidget,
        );
        expect(find.text('Course: KPSC'), findsOneWidget);
        expect(find.text('Lesson: PART 2'), findsOneWidget);
        expect(find.text('1 min ago'), findsOneWidget);
        expect(
          find.text('Showing 1-1 of 1 records (Page 1 of 1)'),
          findsOneWidget,
        );

        // Apply Today filter chip
        await tester.tap(find.text('Today'));
        await tester.pumpAndSettle();
        final latestHistoryRequest = requestedUris.lastWhere(
          (uri) => uri.path.endsWith('/admin/history'),
        );
        expect(latestHistoryRequest.queryParameters['from'], isNotNull);
        expect(latestHistoryRequest.queryParameters['to'], isNotNull);

        // Switch to Admin History tab
        await tester.tap(find.text('Admin History'));
        await tester.pumpAndSettle();

        expect(requestedUris.last.queryParameters['tab'], 'admin');
        expect(find.text('Created course "KPSC" (Published)'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('shows clean error state and retries when API fails', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final failClient = MockClient(
        (_) async => http.Response(
          json.encode({'success': false, 'message': 'Database unavailable'}),
          500,
        ),
      );
      final service = ActivityHistoryService(
        client: failClient,
        tokenResolver: () async => 'test-admin-jwt',
      );
      final provider = ActivityHistoryProvider(service: service);

      await tester.pumpWidget(
        ChangeNotifierProvider<ActivityHistoryProvider>.value(
          value: provider,
          child: const MaterialApp(
            home: Scaffold(body: ActivityHistoryScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Database unavailable'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('No student history records found'), findsOneWidget);
    });

    test(
      'resolveDateRange computes exact IST Today UTC boundaries across midnight',
      () async {
        final provider = ActivityHistoryProvider(
          service: ActivityHistoryService(
            client: MockClient(
              (_) async => http.Response('{"success":true,"data":[]}', 200),
            ),
            tokenResolver: () async => 'test-token',
          ),
        );
        await provider.setDatePreset(HistoryDatePreset.today);
        // 2026-12-01 10:32:00Z == 2026-12-01 16:02:00 IST
        final range = provider.resolveDateRange(
          now: DateTime.utc(2026, 12, 1, 10, 32, 0),
        );
        expect(range.from, DateTime.utc(2026, 11, 30, 18, 30, 0, 0));
        expect(range.to, DateTime.utc(2026, 12, 1, 18, 29, 59, 999));

        // Event created at 2026-12-01 00:30:00 IST (= 2026-11-30 19:00:00Z)
        final earlyIstEvent = DateTime.utc(2026, 11, 30, 19, 0, 0);
        expect(
          earlyIstEvent.isAfter(range.from!) &&
              earlyIstEvent.isBefore(range.to!),
          isTrue,
        );
      },
    );

    testWidgets(
      'Admin History filters by Course Test and Today IST and renders Course Test entry',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final requestedUris = <Uri>[];
        final client = MockClient((http.Request request) async {
          requestedUris.add(request.url);
          final tab = request.url.queryParameters['tab'];
          final type = request.url.queryParameters['type'];
          if (tab == 'admin' && type == 'course_test') {
            return http.Response(
              json.encode({
                'success': true,
                'data': [
                  {
                    'id': 'exam-log-1',
                    'actorType': 'admin',
                    'actorId': 'admin-1',
                    'actorName': 'Super Admin',
                    'actorEmail': 'admin@whitecoat.academy',
                    'actionType': 'course_test_published',
                    'category': 'exam',
                    'title': 'Course Test published',
                    'description':
                        'Published Course Test "Materia Medica Unit 1" (20 questions)',
                    'metadata': {
                      'testType': 'course_test',
                      'examTitle': 'Materia Medica Unit 1',
                      'courseName': 'BHMS 1',
                    },
                    'timestamp': DateTime.now().toUtc().toIso8601String(),
                  },
                ],
                'pagination': {
                  'page': 1,
                  'limit': 20,
                  'total': 1,
                  'totalPages': 1,
                  'hasMore': false,
                },
              }),
              200,
            );
          }

          return http.Response(
            json.encode({
              'success': true,
              'data': [],
              'pagination': {
                'page': 1,
                'limit': 20,
                'total': 0,
                'totalPages': 1,
                'hasMore': false,
              },
            }),
            200,
          );
        });

        final service = ActivityHistoryService(
          client: client,
          tokenResolver: () async => 'test-admin-jwt',
        );
        final provider = ActivityHistoryProvider(service: service);

        await tester.pumpWidget(
          ChangeNotifierProvider<ActivityHistoryProvider>.value(
            value: provider,
            child: const MaterialApp(
              home: Scaffold(body: ActivityHistoryScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Admin History'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Today'));
        await tester.pumpAndSettle();

        await tester.tap(find.byType(DropdownButtonFormField<String>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Course Test').last);
        await tester.pumpAndSettle();

        final lastQuery = requestedUris.last.queryParameters;
        expect(lastQuery['tab'], 'admin');
        expect(lastQuery['type'], 'course_test');
        expect(lastQuery['from'], isNotNull);
        expect(lastQuery['to'], isNotNull);
        expect(find.text('Course Test published'), findsOneWidget);
        expect(
          find.text(
            'Published Course Test "Materia Medica Unit 1" (20 questions)',
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Integrated Student Portal 4 Sections in ActivityHistory', () {
    test(
      'groupCourseLessonActivities collapses repeated progress ticks while keeping distinct completions',
      () {
        final t1 = DateTime.utc(2026, 12, 1, 9, 0, 0);
        final t2 = DateTime.utc(2026, 12, 1, 9, 1, 0);
        final t3 = DateTime.utc(2026, 12, 1, 9, 2, 0);

        final res = groupCourseLessonActivities([
          ActivityLogModel(
            id: 'p1',
            actorType: 'student',
            actorId: 'stu-1',
            actorName: 'Dr. Amina',
            actorEmail: 'amina@example.com',
            actionType: 'lesson_progressed',
            category: 'lesson_view',
            title: 'Lesson viewed',
            description: 'Dr. Amina watched PART 2 in KPSC',
            metadata: {'courseName': 'KPSC', 'lessonTitle': 'PART 2'},
            timestamp: t1,
          ),
          ActivityLogModel(
            id: 'p2',
            actorType: 'student',
            actorId: 'stu-1',
            actorName: 'Dr. Amina',
            actorEmail: 'amina@example.com',
            actionType: 'lesson_progressed',
            category: 'lesson_view',
            title: 'Lesson viewed',
            description: 'Dr. Amina watched PART 2 in KPSC',
            metadata: {'courseName': 'KPSC', 'lessonTitle': 'PART 2'},
            timestamp: t2,
          ),
          ActivityLogModel(
            id: 'p3',
            actorType: 'student',
            actorId: 'stu-1',
            actorName: 'Dr. Amina',
            actorEmail: 'amina@example.com',
            actionType: 'lesson_progressed',
            category: 'lesson_view',
            title: 'Lesson viewed',
            description: 'Dr. Amina watched PART 2 in KPSC',
            metadata: {'courseName': 'KPSC', 'lessonTitle': 'PART 2'},
            timestamp: t3,
          ),
          ActivityLogModel(
            id: 'c1',
            actorType: 'student',
            actorId: 'stu-1',
            actorName: 'Dr. Amina',
            actorEmail: 'amina@example.com',
            actionType: 'lesson_completed',
            category: 'lesson_view',
            title: 'Lesson completed',
            description: 'Dr. Amina completed PART 2 in KPSC',
            metadata: {'courseName': 'KPSC', 'lessonTitle': 'PART 2'},
            timestamp: t3.add(const Duration(seconds: 30)),
          ),
        ]);

        expect(res.rawCount, 4);
        expect(res.collapsedCount, 2);
        expect(res.items.length, 2);
        expect(res.items.first.primary.actionType, 'lesson_completed');
        expect(res.items.last.primary.actionType, 'lesson_progressed');
        expect(res.items.last.occurrenceCount, 3);
      },
    );

    testWidgets(
      'omits Student Activity & Exam Breakdown card, its 4 tabs, and Unavailable session rows while keeping Student History feed intact',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 960);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final client = MockClient((http.Request request) async {
          if (request.url.path.endsWith('/admin/history')) {
            return http.Response(
              json.encode({
                'success': true,
                'data': [
                  {
                    'id': 'auth-1',
                    'actorType': 'student',
                    'actorId': '507f1f77bcf86cd799439011',
                    'actorName': 'Dr. Amina Khan',
                    'actorEmail': 'amina@example.com',
                    'actionType': 'login',
                    'category': 'login',
                    'title': 'Student logged in',
                    'description': 'Dr. Amina Khan logged into Student Portal',
                    'metadata': {
                      'ipAddress': '203.0.113.10',
                      'userAgent': 'Chrome 130',
                    },
                    'timestamp': '2026-12-01T09:00:00.000Z',
                  },
                  {
                    'id': 'vid-1',
                    'actorType': 'student',
                    'actorId': '507f1f77bcf86cd799439011',
                    'actorName': 'Dr. Amina Khan',
                    'actorEmail': 'amina@example.com',
                    'actionType': 'video_watched',
                    'category': 'lesson_view',
                    'title': 'Watched video',
                    'description': 'Watched Organon Lecture',
                    'metadata': {
                      'courseName': 'KPSC',
                      'lessonTitle': 'Organon Lecture',
                      'watchedPercent': 90,
                      'incrementSeconds': 45,
                    },
                    'timestamp': '2026-12-01T09:05:00.000Z',
                  },
                ],
                'pagination': {
                  'page': 1,
                  'limit': 20,
                  'total': 2,
                  'totalPages': 1,
                  'hasMore': false,
                },
              }),
              200,
            );
          }

          return http.Response(json.encode({'success': true, 'data': []}), 200);
        });

        final service = ActivityHistoryService(
          client: client,
          tokenResolver: () async => 'test-admin-jwt',
        );
        final provider = ActivityHistoryProvider(service: service);

        await tester.pumpWidget(
          ChangeNotifierProvider<ActivityHistoryProvider>.value(
            value: provider,
            child: const MaterialApp(
              home: Scaffold(body: ActivityHistoryScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Removed breakdown section, tabs, and Unavailable session rows must not appear
        expect(find.textContaining('Student Activity & Exam Breakdown'), findsNothing);
        expect(find.textContaining('Student Details:'), findsNothing);
        expect(find.textContaining('Course & Lesson Activity'), findsNothing);
        expect(find.textContaining('Course Test History'), findsNothing);
        expect(find.textContaining('Grand Mock Test History'), findsNothing);
        expect(find.text(kUnavailableFromApi), findsNothing);

        // Activity cards, granular labels, and non-study metadata chips still render normally
        expect(find.text('Student logged in'), findsOneWidget);
        expect(find.text('Watched Organon Lecture'), findsOneWidget);
        expect(find.text('Video Watched'), findsOneWidget);
        expect(find.text('Watched: 90%'), findsOneWidget);
        expect(find.text('Study Time: 45s'), findsNothing);
        expect(find.text('Study Time'), findsNothing);
        expect(find.text('Showing 1-2 of 2 records (Page 1 of 1)'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    test('distinguishes Course Test vs Grand Mock Test across testType, source, actionType, course metadata, and title fallback', () {
      final courseByTestType = ActivityLogModel.fromJson({
        'id': 'ex-1',
        'actorType': 'student',
        'actionType': 'exam_submitted',
        'category': 'exam',
        'title': 'Exam submitted',
        'metadata': {'testType': 'course_test', 'examTitle': 'Unit Assessment'},
        'timestamp': '2026-12-01T10:00:00.000Z',
      });
      final grandByTestType = ActivityLogModel.fromJson({
        'id': 'ex-2',
        'actorType': 'student',
        'actionType': 'exam_submitted',
        'category': 'exam',
        'title': 'Exam submitted',
        'metadata': {'testType': 'grand_mock', 'examTitle': 'Full Syllabus Test'},
        'timestamp': '2026-12-01T10:05:00.000Z',
      });
      final courseByCourseMeta = ActivityLogModel.fromJson({
        'id': 'ex-3',
        'actorType': 'student',
        'actionType': 'exam_started',
        'category': 'exam',
        'title': 'Exam started',
        'metadata': {'courseName': 'BHMS 2', 'examTitle': 'Assessment 1'},
        'timestamp': '2026-12-01T10:10:00.000Z',
      });
      final grandBySourceFallback = ActivityLogModel.fromJson({
        'id': 'ex-4',
        'actorType': 'student',
        'actionType': 'exam_submitted',
        'category': 'exam',
        'title': 'Submitted exam',
        'metadata': {'source': 'grand_mock', 'examTitle': 'All India Mock'},
        'timestamp': '2026-12-01T10:15:00.000Z',
      });
      final grandByTitleFallback = ActivityLogModel.fromJson({
        'id': 'ex-5',
        'actorType': 'admin',
        'actionType': 'exam_published',
        'category': 'exam',
        'title': 'Exam published',
        'description': 'Published Grand Mock Exam "Final Simulation"',
        'metadata': {},
        'timestamp': '2026-12-01T10:20:00.000Z',
      });

      expect(courseByTestType.examActivityKind, ExamActivityKind.courseTest);
      expect(courseByTestType.resolvedExamTypeLabel, 'Course Test');
      expect(grandByTestType.examActivityKind, ExamActivityKind.grandMock);
      expect(grandByTestType.resolvedExamTypeLabel, 'Grand Mock Test');
      expect(courseByCourseMeta.examActivityKind, ExamActivityKind.courseTest);
      expect(grandBySourceFallback.examActivityKind, ExamActivityKind.grandMock);
      expect(grandByTitleFallback.examActivityKind, ExamActivityKind.grandMock);
      expect(
        studentHistoryTypeOptions.any((o) => o.value == 'course_test' && o.label == 'Course Test'),
        isTrue,
      );
      expect(
        studentHistoryTypeOptions.any((o) => o.value == 'grand_mock' && o.label == 'Grand Mock Test'),
        isTrue,
      );
      expect(
        adminHistoryTypeOptions.any((o) => o.value == 'course_test' && o.label == 'Course Test'),
        isTrue,
      );
      expect(
        adminHistoryTypeOptions.any((o) => o.value == 'grand_mock' && o.label == 'Grand Mock Test'),
        isTrue,
      );
      expect(
        studentHistoryTypeOptions.any(
          (o) =>
              o.value == 'study_time_recorded' ||
              o.label == 'Study Time' ||
              o.value == 'live_class' ||
              o.label == 'Live Class' ||
              o.value == 'exam',
        ),
        isFalse,
      );
      expect(
        adminHistoryTypeOptions.any(
          (o) => o.value == 'live_class' || o.label == 'Live Classes' || o.value == 'exam',
        ),
        isFalse,
      );
    });

    testWidgets(
      'displays separate Course Test and Grand Mock Test badges cleanly while omitting study time cards/chips',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final client = MockClient((http.Request request) async {
          return http.Response(
            json.encode({
              'success': true,
              'data': [
                {
                  'id': 'ct-sub-1',
                  'actorType': 'student',
                  'actorName': 'Dr. Amina Khan',
                  'actorEmail': 'amina@example.com',
                  'actionType': 'exam_submitted',
                  'category': 'exam',
                  'title': 'Exam submitted',
                  'description': 'Submitted Organon Chapter Assessment',
                  'metadata': {
                    'testType': 'course_test',
                    'examTitle': 'Organon Chapter Assessment',
                    'courseName': 'BHMS 1',
                    'score': 18,
                    'totalMarks': 20,
                  },
                  'timestamp': '2026-12-01T09:30:00.000Z',
                },
                {
                  'id': 'gm-sub-1',
                  'actorType': 'student',
                  'actorName': 'Dr. Arjun Verma',
                  'actorEmail': 'arjun@example.com',
                  'actionType': 'exam_submitted',
                  'category': 'exam',
                  'title': 'Exam submitted',
                  'description': 'Submitted AIAPGET Full Mock',
                  'metadata': {
                    'testType': 'grand_mock',
                    'examTitle': 'AIAPGET Full Mock',
                    'score': 140,
                    'totalMarks': 200,
                  },
                  'timestamp': '2026-12-01T09:45:00.000Z',
                },
                {
                  'id': 'study-1',
                  'actorType': 'student',
                  'actorName': 'Dr. Amina Khan',
                  'actorEmail': 'amina@example.com',
                  'actionType': 'study_time_recorded',
                  'category': 'lesson_view',
                  'title': 'Lesson interaction',
                  'description': 'Opened Repertory Lesson',
                  'metadata': {
                    'courseName': 'BHMS 1',
                    'incrementSeconds': 180,
                    'activeTimeSeconds': 180,
                  },
                  'timestamp': '2026-12-01T09:50:00.000Z',
                },
              ],
              'pagination': {
                'page': 1,
                'limit': 20,
                'total': 3,
                'totalPages': 1,
                'hasMore': false,
              },
            }),
            200,
          );
        });

        final service = ActivityHistoryService(
          client: client,
          tokenResolver: () async => 'test-admin-jwt',
        );
        final provider = ActivityHistoryProvider(service: service);

        await tester.pumpWidget(
          ChangeNotifierProvider<ActivityHistoryProvider>.value(
            value: provider,
            child: const MaterialApp(
              home: Scaffold(body: ActivityHistoryScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Course Test'), findsOneWidget);
        expect(find.text('Grand Mock Test'), findsOneWidget);
        expect(find.text('Exam: Organon Chapter Assessment'), findsOneWidget);
        expect(find.text('Exam: AIAPGET Full Mock'), findsOneWidget);
        expect(find.text('Score: 18 / 20'), findsOneWidget);
        expect(find.text('Score: 140 / 200'), findsOneWidget);
        expect(find.textContaining('Study Time'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'handles empty Student History, null/missing actor fields & metadata, dropdown changes, and tab switching without crashing',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        int scenario = 0; // 0 = empty data, 1 = sparse/null fields
        final client = MockClient((http.Request request) async {
          final path = request.url.path;
          final tab = request.url.queryParameters['tab'] ?? 'student';

          if (path.endsWith('/admin/history') && tab == 'admin') {
            return http.Response(
              json.encode({
                'success': true,
                'data': [
                  {
                    'id': 'adm-sparse-1',
                    'actorType': 'admin',
                    'actorName': 'Admin',
                    'actionType': 'course_updated',
                    'category': 'course',
                    'title': 'Course updated',
                    'description': 'Updated course metadata',
                    'metadata': null,
                    'timestamp': '2026-12-01T08:00:00.000Z',
                  },
                ],
                'pagination': {
                  'page': 1,
                  'limit': 20,
                  'total': 1,
                  'totalPages': 1,
                  'hasMore': false,
                },
              }),
              200,
            );
          }

          if (path.endsWith('/admin/history')) {
            if (scenario == 0) {
              return http.Response(
                json.encode({
                  'success': true,
                  'data': [],
                  'pagination': {
                    'page': 1,
                    'limit': 20,
                    'total': 0,
                    'totalPages': 0,
                    'hasMore': false,
                  },
                }),
                200,
              );
            }
            return http.Response(
              json.encode({
                'success': true,
                'data': [
                  {
                    'id': 'stu-sparse-1',
                    'actorType': 'student',
                    'actorId': null,
                    'actorName': null,
                    'actorEmail': null,
                    'actionType': 'lesson_viewed',
                    'category': 'lesson_view',
                    'title': 'Lesson viewed',
                    'description': null,
                    'metadata': null,
                    'timestamp': '2026-12-01T09:15:00.000Z',
                  },
                  {
                    'id': 'stu-sparse-2',
                    'actorType': 'student',
                    'actorId': 'null',
                    'actionType': 'exam_started',
                    'category': 'exam',
                    'title': 'Exam started',
                    'description': 'Started test',
                    'timestamp': '2026-12-01T09:20:00.000Z',
                  },
                ],
                'pagination': {
                  'page': 1,
                  'limit': 20,
                  'total': 2,
                  'totalPages': 1,
                  'hasMore': false,
                },
              }),
              200,
            );
          }

          return http.Response(json.encode({'success': true, 'data': []}), 200);
        });

        final service = ActivityHistoryService(
          client: client,
          tokenResolver: () async => 'test-admin-jwt',
        );
        final provider = ActivityHistoryProvider(service: service);

        await tester.pumpWidget(
          ChangeNotifierProvider<ActivityHistoryProvider>.value(
            value: provider,
            child: const MaterialApp(
              home: Scaffold(body: ActivityHistoryScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Scenario 0: Empty state renders cleanly without breakdown panel
        expect(find.text('No student history records found'), findsOneWidget);
        expect(find.textContaining('Student Activity & Exam Breakdown'), findsNothing);
        expect(tester.takeException(), isNull);

        // Scenario 1: Load sparse items with null actorId/actorEmail/actorName/metadata
        scenario = 1;
        await provider.loadHistory();
        await tester.pumpAndSettle();

        expect(find.text('Lesson viewed'), findsOneWidget);
        expect(find.text('Exam started'), findsOneWidget);

        // Dropdown change -> Clear Filters -> Select again -> Switch to Admin History directly -> Switch back
        await tester.tap(find.byType(DropdownButtonFormField<String>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Lesson & Course Views').last);
        await tester.pumpAndSettle();
        expect(provider.selectedType, 'lesson_view');

        await tester.tap(find.text('Clear Filters'));
        await tester.pumpAndSettle();
        expect(provider.selectedType, 'all');

        await tester.tap(find.byType(DropdownButtonFormField<String>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Lesson & Course Views').last);
        await tester.pumpAndSettle();
        expect(provider.selectedType, 'lesson_view');

        await tester.tap(find.text('Admin History'));
        await tester.pumpAndSettle();
        expect(provider.selectedType, 'all');
        expect(find.text('Course updated'), findsOneWidget);

        await tester.tap(find.text('Student History'));
        await tester.pumpAndSettle();
        expect(find.text('Lesson viewed'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    test('focused student timeline follows every backend page', () async {
      final requestedPages = <String?>[];
      final service = ActivityHistoryService(
        client: MockClient((request) async {
          final page = request.url.queryParameters['page'] ?? '1';
          requestedPages.add(page);
          return http.Response(
            json.encode({
              'success': true,
              'data': [
                {
                  'id': 'log-$page',
                  'actorType': 'student',
                  'actorId': 'stu-1',
                  'actorName': 'Student One',
                  'actorEmail': 'student@example.com',
                  'actionType': 'video_watched',
                  'category': 'lesson_view',
                  'title': 'Video watched',
                  'description': 'Watched a video',
                  'metadata': const {},
                  'timestamp': '2026-11-10T09:00:00.000Z',
                },
              ],
              'pagination': {
                'page': int.parse(page),
                'limit': 100,
                'total': 501,
                'totalPages': 6,
                'hasNextPage': page != '6',
              },
            }),
            200,
          );
        }),
        tokenResolver: () async => 'test-admin-jwt',
      );

      final timeline = await service.fetchStudentTimeline(
        actorId: 'stu-1',
        email: 'student@example.com',
      );

      expect(requestedPages, ['1', '2', '3', '4', '5', '6']);
      expect(timeline, hasLength(6));
    });

    test(
      'examActivityKind detects multi-course courseIds while ignoring unani courseId',
      () {
        final multiCourseEntry = ActivityLogModel(
          id: 'ct-multi',
          actorType: 'student',
          actorId: 'stu-1',
          actorName: 'Dr. Meera',
          actorEmail: 'meera@example.com',
          actionType: 'exam_submitted',
          category: 'exam',
          title: 'Exam submitted',
          description: 'Submitted Organon Unit Test',
          metadata: const {
            'examId': 'exam-1',
            'examTitle': 'Organon Unit Test',
            'courseIds': ['CRS-000066'],
          },
          timestamp: DateTime.utc(2026, 12, 1, 9, 0, 0),
        );
        expect(multiCourseEntry.examActivityKind, ExamActivityKind.courseTest);
        expect(multiCourseEntry.resolvedExamTypeLabel, 'Course Test');

        final unaniGrandMockEntry = ActivityLogModel(
          id: 'gm-unani',
          actorType: 'student',
          actorId: 'stu-2',
          actorName: 'Dr. Ali',
          actorEmail: 'ali@example.com',
          actionType: 'exam_submitted',
          category: 'exam',
          title: 'Grand Mock submitted',
          description: 'Submitted Unani Grand Mock Test 2026',
          metadata: const {
            'examId': 'exam-unani',
            'examTitle': 'Unani Grand Mock Test 2026',
            'testType': 'grand_mock',
            'courseId': 'unani',
          },
          timestamp: DateTime.utc(2026, 12, 1, 10, 0, 0),
        );
        expect(unaniGrandMockEntry.examActivityKind, ExamActivityKind.grandMock);
      },
    );

    test(
      'adminHistoryTypeOptions exposes edit and delete filters alongside Course Test & Grand Mock',
      () {
        expect(
          adminHistoryTypeOptions.any(
            (o) => o.value == 'exam_updated' && o.label == 'Exam Updated',
          ),
          isTrue,
        );
        expect(
          adminHistoryTypeOptions.any(
            (o) => o.value == 'exam_deleted' && o.label == 'Exam Deleted',
          ),
          isTrue,
        );
        expect(
          adminHistoryTypeOptions.any((o) => o.value == 'updated'),
          isTrue,
        );
        expect(
          adminHistoryTypeOptions.any((o) => o.value == 'deleted'),
          isTrue,
        );
      },
    );

    testWidgets(
      'Admin History renders Edited and Deleted exam badges and deleted item metadata clearly',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 960);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final client = MockClient((http.Request request) async {
          if (request.url.queryParameters['tab'] == 'admin') {
            return http.Response(
              json.encode({
                'success': true,
                'data': [
                  {
                    'id': 'adm-edit-1',
                    'actorType': 'admin',
                    'actorId': 'adm-1',
                    'actorName': 'Dr. Admin',
                    'actorEmail': 'admin@whitecoat.academy',
                    'actionType': 'exam_updated',
                    'category': 'exam',
                    'title': 'Exam updated',
                    'description':
                        'Updated Course Test "Materia Medica Test 1" (title)',
                    'metadata': {
                      'examId': 'ex-1',
                      'examTitle': 'Materia Medica Test 1',
                      'testType': 'course_test',
                      'courseName': 'BHMS 1',
                      'updatedFields': ['title'],
                    },
                    'timestamp': '2026-12-01T10:15:00.000Z',
                  },
                  {
                    'id': 'adm-del-1',
                    'actorType': 'admin',
                    'actorId': 'adm-1',
                    'actorName': 'Dr. Admin',
                    'actorEmail': 'admin@whitecoat.academy',
                    'actionType': 'exam_deleted',
                    'category': 'exam',
                    'title': 'Exam deleted',
                    'description':
                        'Deleted Grand Mock Test "Old Mock Exam 2025"',
                    'metadata': {
                      'examId': 'ex-2',
                      'examTitle': 'Old Mock Exam 2025',
                      'deletedTitle': 'Old Mock Exam 2025',
                      'deletedType': 'Grand Mock Test',
                      'testType': 'grand_mock',
                    },
                    'timestamp': '2026-12-01T10:00:00.000Z',
                  },
                ],
                'pagination': {
                  'page': 1,
                  'limit': 20,
                  'total': 2,
                  'totalPages': 1,
                  'hasMore': false,
                },
              }),
              200,
            );
          }
          return http.Response(
            json.encode({
              'success': true,
              'data': const [],
              'pagination': {
                'page': 1,
                'limit': 20,
                'total': 0,
                'totalPages': 1,
                'hasMore': false,
              },
            }),
            200,
          );
        });

        final service = ActivityHistoryService(
          client: client,
          tokenResolver: () async => 'test-admin-jwt',
        );
        final provider = ActivityHistoryProvider(service: service);

        await tester.pumpWidget(
          ChangeNotifierProvider<ActivityHistoryProvider>.value(
            value: provider,
            child: const MaterialApp(
              home: Scaffold(body: ActivityHistoryScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Admin History'));
        await tester.pumpAndSettle();

        expect(find.text('Exam updated'), findsOneWidget);
        expect(find.text('Exam deleted'), findsOneWidget);
        expect(find.text('Edited'), findsOneWidget);
        expect(find.text('Deleted'), findsOneWidget);
        expect(find.text('Course Test'), findsOneWidget);
        expect(find.text('Grand Mock Test'), findsOneWidget);
        expect(find.text('Updated Fields: title'), findsOneWidget);
        expect(
          find.text('Deleted (Grand Mock Test): Old Mock Exam 2025'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}
