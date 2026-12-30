import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:homeopathy/admin/screens/courses/course_details_screen.dart';
import 'package:homeopathy/admin/screens/courses/provider/course_provider.dart';
import 'package:homeopathy/models/course_model.dart';
import 'package:homeopathy/services/course_api_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _jsonHeaders = {'content-type': 'application/json; charset=utf-8'};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory hiveDir;

  setUpAll(() async {
    hiveDir = Directory.systemTemp.createTempSync('wca_batch_api_test_');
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

  group('CourseApiService & CourseProvider Publish/Access APIs', () {
    test('togglePublishStatus uses PATCH /api/admin/courses/:courseId/publish and updates course state',
        () async {
      final mockClient = MockClient((request) async {
        expect(request.method, 'PATCH');
        expect(request.url.path, '/api/admin/courses/crs-1/publish');
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['publish'], isTrue);
        expect(body['isDraft'], isFalse);

        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              '_id': 'crs-1',
              'courseTitle': 'Batch Course',
              'price': 4999,
              'status': 'Published',
              'isDraft': false,
            },
          }),
          200,
          headers: _jsonHeaders,
        );
      });

      final api = CourseApiService(client: mockClient);
      const draftCourse = CourseModel(
        id: 'crs-1',
        title: 'Batch Course',
        instructor: '',
        price: 4999,
        students: 0,
        status: 'Draft',
        description: '',
        image: '',
      );

      final updated = await api.togglePublishStatus(draftCourse);
      expect(updated.status, 'Published');
      expect(updated.isPublished, isTrue);
    });

    test('updateModuleAccess sends PATCH /api/admin/courses/:courseId/modules/:moduleId/access and resets unlockAt for unlocked/locked',
        () async {
      final bodies = <Map<String, dynamic>>[];
      final mockClient = MockClient((request) async {
        expect(request.method, 'PATCH');
        expect(
          request.url.path,
          '/api/admin/courses/crs-1/modules/mod-2/access',
        );
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        bodies.add(body);

        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'courseId': 'crs-1',
              'moduleId': 'mod-2',
              'accessState': body['accessState'],
              'unlockAt': body['unlockAt'],
              'isLocked': body['accessState'] == 'locked',
            },
          }),
          200,
          headers: _jsonHeaders,
        );
      });

      final api = CourseApiService(client: mockClient);

      final scheduled = await api.updateModuleAccess(
        courseId: 'crs-1',
        moduleId: 'mod-2',
        accessState: 'scheduled',
        unlockAt: DateTime(2027, 1, 20, 10, 0),
      );
      expect(scheduled.accessState, 'scheduled');
      expect(scheduled.unlockAt, DateTime(2027, 1, 20, 10, 0));
      expect(bodies.last['unlockAt'], '2027-01-20T10:00:00');

      final unlocked = await api.updateModuleAccess(
        courseId: 'crs-1',
        moduleId: 'mod-2',
        accessState: 'unlocked',
        unlockAt: DateTime(2027, 1, 20, 10, 0),
      );
      expect(unlocked.accessState, 'unlocked');
      expect(unlocked.unlockAt, isNull);
      expect(bodies.last['unlockAt'], isNull);
    });
  });

  group('CourseDetailsScreen Access & Lock Widget Tests', () {
    testWidgets(
      'CourseDetailsScreen _showModuleAccessDialog saves via route-scoped CourseProvider without ProviderNotFoundException or overflow',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        var patchCalls = 0;
        var shouldFailFirst = true;

        final mockClient = MockClient((request) async {
          if (request.url.path == '/api/admin/courses/crs-details-1/modules/mod-access-1/access' ||
              request.url.path == '/api/courses/crs-details-1/modules/mod-access-1/access') {
            patchCalls++;
            if (shouldFailFirst) {
              shouldFailFirst = false;
              return http.Response(
                jsonEncode({
                  'success': false,
                  'message':
                      'Unable to save scheduled drip access right now because of a temporary conflict with the batch publish window. Please verify the IST unlock timestamp and try again.',
                }),
                409,
                headers: _jsonHeaders,
              );
            }
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            return http.Response(
              jsonEncode({
                'success': true,
                'message': 'Module schedule updated cleanly.',
                'data': {
                  'courseId': 'crs-details-1',
                  'moduleId': 'mod-access-1',
                  'accessState': body['accessState'],
                  'unlockAt': body['unlockAt'],
                  'isLocked': body['accessState'] == 'locked',
                },
              }),
              200,
              headers: _jsonHeaders,
            );
          }

          if (request.url.path.contains('/modules')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {
                    '_id': 'mod-access-1',
                    'id': 'mod-access-1',
                    'title': 'Organon Foundations & Aphorisms',
                    'moduleOrder': 1,
                    'accessState': 'unlocked',
                    'unlockAt': null,
                    'isLocked': false,
                    'lessons': [],
                  },
                ],
              }),
              200,
              headers: _jsonHeaders,
            );
          }

          return http.Response(
            jsonEncode({'success': true, 'data': []}),
            200,
            headers: _jsonHeaders,
          );
        });

        final provider = CourseProvider(
          apiService: CourseApiService(client: mockClient),
        );
        const course = CourseModel(
          id: 'crs-details-1',
          title: 'KPSC Batch 2027',
          instructor: 'Dr. Nair',
          price: 4999,
          duration: '6 Months',
          students: 12,
          status: 'Published',
          description: 'Test course',
          image: '',
        );

        await http.runWithClient(() async {
          await tester.pumpWidget(
            MaterialApp(
              // Intentionally place ChangeNotifierProvider BELOW MaterialApp so
              // showDialog mounts in the root overlay above this provider!
              home: ChangeNotifierProvider<CourseProvider>.value(
                value: provider,
                child: CourseDetailsScreen(
                  course: course,
                  onBack: () {},
                  onEditLesson: (_, [_]) {},
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final accessBtn = find.byIcon(Icons.lock_clock_outlined).first;
          await tester.ensureVisible(accessBtn);
          await tester.tap(accessBtn);
          await tester.pumpAndSettle();

          expect(find.text('Module Access & Drip Schedule'), findsOneWidget);
          expect(find.text('Save Access'), findsOneWidget);

          // Select Scheduled to show IST date/time box, then tap Save Access (error path)
          await tester.tap(find.text('Scheduled'));
          await tester.pumpAndSettle();

          await tester.tap(find.text('Save Access'));
          await tester.pumpAndSettle();

          expect(patchCalls, 1);
          expect(
            find.textContaining('Unable to save scheduled drip access right now'),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);

          // Retry Save Access (success path)
          await tester.tap(find.text('Save Access'));
          await tester.pumpAndSettle();

          expect(patchCalls, 2);
          expect(find.text('Module Access & Drip Schedule'), findsNothing);
          expect(find.text('Module schedule updated cleanly.'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }, () => mockClient);
      },
    );

    testWidgets(
      'CourseDetailsScreen toggles lesson lock optimistically, rolls back on API failure, and persists across reload',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        var lesson1Locked = false;
        var lessonPatchCalls = 0;
        var failNextPatch = true;

        final mockClient = MockClient((request) async {
          if (request.url.path ==
              '/api/admin/courses/crs-les-1/modules/mod-1/lessons/les-1/access') {
            lessonPatchCalls++;
            if (failNextPatch) {
              failNextPatch = false;
              return http.Response(
                jsonEncode({
                  'success': false,
                  'message': 'Lesson lock update conflict.',
                }),
                409,
                headers: _jsonHeaders,
              );
            }
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            lesson1Locked = body['accessState'] == 'locked' || body['isLocked'] == true;
            return http.Response(
              jsonEncode({
                'success': true,
                'message': lesson1Locked ? 'Lesson locked.' : 'Lesson unlocked.',
                'data': {
                  'courseId': 'crs-les-1',
                  'moduleId': 'mod-1',
                  'lessonId': 'les-1',
                  'accessState': body['accessState'],
                  'isLocked': lesson1Locked,
                  'unlockAt': null,
                },
              }),
              200,
              headers: _jsonHeaders,
            );
          }

          if (request.url.path.contains('/lessons')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {
                    '_id': 'les-1',
                    'lessonTitle': 'Aphorisms 1-20',
                    'lessonType': 'Recorded Video',
                    'status': 'Published',
                    'accessState': lesson1Locked ? 'locked' : 'unlocked',
                    'isLocked': lesson1Locked,
                  },
                  {
                    '_id': 'les-2',
                    'lessonTitle': 'Scheduled Drip Lesson',
                    'lessonType': 'Recorded Video',
                    'status': 'Published',
                    'accessState': 'scheduled',
                    'unlockAt': '2027-01-17T09:00:00',
                    'isLocked': false,
                  },
                ],
              }),
              200,
              headers: _jsonHeaders,
            );
          }

          if (request.url.path.contains('/modules')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {
                    '_id': 'mod-1',
                    'id': 'mod-1',
                    'title': 'Module 1 · Organon',
                    'accessState': 'unlocked',
                    'lessons': [],
                  },
                ],
              }),
              200,
              headers: _jsonHeaders,
            );
          }

          return http.Response(
            jsonEncode({'success': true, 'data': []}),
            200,
            headers: _jsonHeaders,
          );
        });

        final provider = CourseProvider(
          apiService: CourseApiService(client: mockClient),
        );
        const course = CourseModel(
          id: 'crs-les-1',
          title: 'AIAPGET Batch 2',
          instructor: 'Dr. Nair',
          price: 4999,
          duration: '6 Months',
          students: 12,
          status: 'Published',
          description: 'Test course',
          image: '',
        );

        await http.runWithClient(() async {
          await tester.pumpWidget(
            MaterialApp(
              home: ChangeNotifierProvider<CourseProvider>.value(
                value: provider,
                child: CourseDetailsScreen(
                  key: const ValueKey('load_1'),
                  course: course,
                  onBack: () {},
                  onEditLesson: (_, [_]) {},
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Scheduled IST drip pill renders cleanly on les-2
          expect(find.text('Drip · 17 Jan, 09:00 AM IST'), findsOneWidget);
          expect(find.text('Locked'), findsNothing);

          // Tap lock on les-1 -> first call returns 409 -> rolls back to unlocked
          final lockBtns = find.byIcon(Icons.lock_open_rounded);
          await tester.ensureVisible(lockBtns.at(1));
          await tester.tap(lockBtns.at(1));
          await tester.pumpAndSettle();

          expect(lessonPatchCalls, 1);
          expect(lesson1Locked, isFalse);
          expect(find.text('Lesson lock update conflict.'), findsOneWidget);
          expect(find.text('Locked'), findsNothing);
          expect(tester.takeException(), isNull);

          // Tap lock on les-1 again -> 200 OK -> locked!
          final retryLockBtns = find.byIcon(Icons.lock_open_rounded);
          await tester.tap(retryLockBtns.at(1));
          await tester.pumpAndSettle();

          expect(lessonPatchCalls, 2);
          expect(lesson1Locked, isTrue);
          expect(find.text('Locked'), findsOneWidget);
          expect(find.byIcon(Icons.lock_rounded), findsOneWidget);

          // Simulate full browser reload by mounting a fresh CourseDetailsScreen
          await tester.pumpWidget(
            MaterialApp(
              home: ChangeNotifierProvider<CourseProvider>.value(
                value: provider,
                child: CourseDetailsScreen(
                  key: const ValueKey('reload_2'),
                  course: course,
                  onBack: () {},
                  onEditLesson: (_, [_]) {},
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Locked'), findsOneWidget);
          expect(find.byIcon(Icons.lock_rounded), findsOneWidget);
          expect(tester.takeException(), isNull);
        }, () => mockClient);
      },
    );
  });
}
