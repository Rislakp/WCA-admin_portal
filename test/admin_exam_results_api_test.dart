import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/admin/models/academic_exam_result_model.dart';
import 'package:homeopathy/admin/screens/test_history/academic_exam_results_screen.dart';
import 'package:homeopathy/core/constants/api_constants.dart';
import 'package:homeopathy/models/exam_summary_model.dart';
import 'package:homeopathy/services/exam_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  tearDown(ApiConstants.resetBaseUrl);

  group('ApiConstants adminExamResults endpoint resolution', () {
    test('routes via /api mount when baseUrl has no /api suffix', () {
      ApiConstants.setBaseUrl('https://api.whitecoat.academy');

      expect(
        ApiConstants.adminExamResults('6701'),
        'https://api.whitecoat.academy/api/v1/admin/exams/6701/results',
      );
      expect(
        ApiConstants.adminExamResultsAlt('6701'),
        'https://api.whitecoat.academy/api/admin/exams/6701/results',
      );
    });

    test('does not duplicate /api when baseUrl already has /api suffix', () {
      ApiConstants.setBaseUrl('https://api.whitecoat.academy/api');

      expect(
        ApiConstants.adminExamResults('6701'),
        'https://api.whitecoat.academy/api/v1/admin/exams/6701/results',
      );
      expect(
        ApiConstants.adminExamResultsAlt('6701'),
        'https://api.whitecoat.academy/api/admin/exams/6701/results',
      );
    });

    test('trims leading and trailing whitespace from examId', () {
      ApiConstants.setBaseUrl('https://api.whitecoat.academy/api');

      expect(
        ApiConstants.adminExamResults('  6701_test  '),
        'https://api.whitecoat.academy/api/v1/admin/exams/6701_test/results',
      );
      expect(
        ApiConstants.adminExamResultsAlt('  6701_test  '),
        'https://api.whitecoat.academy/api/admin/exams/6701_test/results',
      );
    });
  });

  group('ExamService.getAdminExamResults API integration & parsing', () {
    const mockExamId = '670123456789abcdef012345';
    const fakeAuthToken = 'mock-jwt-admin-token';

    test('getGrandMockExams loads every backend-paginated exam page', () async {
      ApiConstants.setBaseUrl('https://api.whitecoat.academy');
      final requestedPages = <String?>[];
      final mockClient = MockClient((request) async {
        requestedPages.add(request.url.queryParameters['page']);
        expect(request.url.queryParameters['limit'], '100');
        expect(request.headers['Authorization'], 'Bearer $fakeAuthToken');
        final page = request.url.queryParameters['page'];
        return http.Response(
          json.encode({
            'success': true,
            'data': [
              {
                '_id': 'exam-$page',
                'title': 'Exam $page',
                'testType': 'course_test',
                'marksPerQuestion': 1,
                'durationMinutes': 30,
                'totalQuestions': 10,
              },
            ],
            'pagination': {
              'page': int.parse(page!),
              'limit': 100,
              'total': 101,
              'totalPages': 2,
              'hasNextPage': page == '1',
            },
          }),
          200,
        );
      });

      final exams = await ExamService(
        client: mockClient,
        authToken: fakeAuthToken,
      ).getGrandMockExams(forceRefresh: true);

      expect(requestedPages, ['1', '2']);
      expect(exams.map((exam) => exam.id), ['exam-1', 'exam-2']);
    });

    test(
      'successfully parses full exam results response and pagination metadata',
      () async {
        final mockClient = MockClient((request) async {
          expect(
            request.url.path,
            contains('/admin/exams/$mockExamId/results'),
          );
          expect(request.url.queryParameters['page'], '1');
          expect(request.url.queryParameters['limit'], '20');
          expect(request.headers['Authorization'], 'Bearer $fakeAuthToken');

          final responseBody = {
            'success': true,
            'exam': {
              'id': mockExamId,
              'title': 'Mock Grand Exam',
              'testType': 'grand_mock',
              'status': 'Published',
            },
            'data': [
              {
                'id': 'res-001',
                'resultId': 'res-001',
                'studentId': 'std-001',
                'student': {
                  'id': 'std-001',
                  'name': 'Student One',
                  'email': 'student1@example.com',
                },
                'examId': mockExamId,
                'examTitle': 'Mock Grand Exam',
                'score': 85.0,
                'totalMarks': 100.0,
                'percentage': 85.0,
                'totalAttempted': 20,
                'totalCorrect': 17,
                'totalWrong': 3,
                'unansweredQuestions': 0,
                'status': 'Completed',
                'submittedAt': '2026-10-12T10:00:00.000Z',
              },
              {
                'id': 'res-002',
                'resultId': 'res-002',
                'studentId': 'std-002',
                'student': {
                  'id': 'std-002',
                  'name': 'Student Two',
                  'email': 'student2@example.com',
                },
                'examId': mockExamId,
                'examTitle': 'Mock Grand Exam',
                'score': 90.0,
                'totalMarks': 100.0,
                'percentage': 90.0,
                'totalAttempted': 20,
                'totalCorrect': 18,
                'totalWrong': 2,
                'unansweredQuestions': 0,
                'status': 'Completed',
                'submittedAt': '2026-10-12T10:30:00.000Z',
              },
            ],
            'count': 2,
            'pagination': {'page': 1, 'limit': 20, 'total': 2, 'totalPages': 1},
          };

          return http.Response(
            json.encode(responseBody),
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        final service = ExamService(
          client: mockClient,
          authToken: fakeAuthToken,
        );
        final response = await service.getAdminExamResults(mockExamId);

        expect(response.data.length, 2);
        expect(response.pagination.total, 2);
        expect(response.pagination.page, 1);
        expect(response.pagination.totalPages, 1);

        final first = response.data[0];
        expect(first.resultId, 'res-001');
        expect(first.examId, mockExamId);
        expect(first.studentName, 'Student One');
        expect(first.studentEmail, 'student1@example.com');
        expect(first.score, 85.0);
        expect(first.totalMarks, 100.0);
        expect(first.percentage, 85.0);
        expect(first.correct, 17);
        expect(first.wrong, 3);
        expect(first.unanswered, 0);
        expect(first.attemptStatus, 'Completed');
      },
    );

    test('handles empty results list safely without errors', () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          json.encode({
            'success': true,
            'exam': {'id': mockExamId},
            'data': [],
            'count': 0,
            'pagination': {'page': 1, 'limit': 20, 'total': 0, 'totalPages': 1},
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final service = ExamService(client: mockClient, authToken: fakeAuthToken);
      final response = await service.getAdminExamResults(mockExamId);

      expect(response.data, isEmpty);
      expect(response.pagination.total, 0);
    });

    test('passes pagination and search query parameters in request', () async {
      final mockClient = MockClient((request) async {
        expect(request.url.queryParameters['page'], '3');
        expect(request.url.queryParameters['limit'], '50');
        expect(request.url.queryParameters['search'], 'Dr. Smith');
        return http.Response(
          json.encode({
            'success': true,
            'data': [],
            'pagination': {'page': 3, 'limit': 50, 'total': 0, 'totalPages': 1},
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final service = ExamService(client: mockClient, authToken: fakeAuthToken);
      final response = await service.getAdminExamResults(
        mockExamId,
        page: 3,
        limit: 50,
        search: 'Dr. Smith',
      );

      expect(response.pagination.page, 3);
      expect(response.pagination.limit, 50);
    });

    test(
      'gracefully falls back to alternative endpoint when primary returns 404',
      () async {
        var callCount = 0;
        final mockClient = MockClient((request) async {
          callCount++;
          if (request.url.path.contains('/v1/admin/exams')) {
            // Primary candidate returns 404 Route not found
            return http.Response(
              json.encode({
                'success': false,
                'message': 'Route not found: GET ${request.url.path}',
              }),
              404,
              headers: {'content-type': 'application/json'},
            );
          } else if (request.url.path.contains('/api/admin/exams')) {
            // Fallback candidate returns 200 OK
            return http.Response(
              json.encode({
                'success': true,
                'data': [
                  {
                    'id': 'res-fallback',
                    'student': {'name': 'Fallback Student'},
                    'score': 100,
                  },
                ],
                'pagination': {
                  'page': 1,
                  'limit': 20,
                  'total': 1,
                  'totalPages': 1,
                },
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('Not Found', 404);
        });

        final service = ExamService(
          client: mockClient,
          authToken: fakeAuthToken,
        );
        final response = await service.getAdminExamResults(mockExamId);

        expect(callCount, 2);
        expect(response.data.length, 1);
        expect(response.data.first.studentName, 'Fallback Student');
      },
    );

    test(
      'throws friendly message when 404 occurs on all candidate endpoints',
      () async {
        final mockClient = MockClient((request) async {
          return http.Response(
            json.encode({
              'success': false,
              'message': 'Route not found: GET ${request.url.path}',
            }),
            404,
            headers: {'content-type': 'application/json'},
          );
        });

        final service = ExamService(
          client: mockClient,
          authToken: fakeAuthToken,
        );
        expect(
          () => service.getAdminExamResults(mockExamId),
          throwsA(
            isA<Exception>().having(
              (e) => e.toString(),
              'message',
              contains('Exam results not found for this test.'),
            ),
          ),
        );
      },
    );

    test(
      'throws friendly message when exam is not found in database',
      () async {
        final mockClient = MockClient((request) async {
          return http.Response(
            json.encode({
              'success': false,
              'message': 'Academic exam not found.',
            }),
            404,
            headers: {'content-type': 'application/json'},
          );
        });

        final service = ExamService(
          client: mockClient,
          authToken: fakeAuthToken,
        );
        expect(
          () => service.getAdminExamResults(mockExamId),
          throwsA(
            isA<Exception>().having(
              (e) => e.toString(),
              'message',
              contains('Academic exam not found.'),
            ),
          ),
        );
      },
    );

    test(
      'handles 401 Unauthorized with user-friendly session message',
      () async {
        final mockClient = MockClient((request) async {
          return http.Response(
            json.encode({
              'success': false,
              'message': 'Authentication required.',
            }),
            401,
            headers: {'content-type': 'application/json'},
          );
        });

        final service = ExamService(
          client: mockClient,
          authToken: fakeAuthToken,
        );
        expect(
          () => service.getAdminExamResults(mockExamId),
          throwsA(
            isA<Exception>().having(
              (e) => e.toString(),
              'message',
              contains('Please log in first. Your session may have expired.'),
            ),
          ),
        );
      },
    );

    test('handles 403 Forbidden with admin permission message', () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          json.encode({'success': false, 'message': 'Access forbidden.'}),
          403,
          headers: {'content-type': 'application/json'},
        );
      });

      final service = ExamService(client: mockClient, authToken: fakeAuthToken);
      expect(
        () => service.getAdminExamResults(mockExamId),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains(
              'Access forbidden (403). Admin permissions required to view results.',
            ),
          ),
        ),
      );
    });

    test('handles 500 Internal Server Error cleanly', () async {
      final mockClient = MockClient((request) async {
        return http.Response('Server Error', 500);
      });

      final service = ExamService(client: mockClient, authToken: fakeAuthToken);
      expect(
        () => service.getAdminExamResults(mockExamId),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('Server error (500). Please try again later.'),
          ),
        ),
      );
    });

    test('throws ArgumentError if examId is empty or whitespace', () async {
      final service = ExamService(authToken: fakeAuthToken);
      expect(
        () => service.getAdminExamResults('   '),
        throwsA(isA<ArgumentError>()),
      );
    });

    test(
      'parses studentsAttended, totalAttempts, totalQuestions, durationMinutes, and dynamic examTitle',
      () async {
        final mockClient = MockClient((request) async {
          return http.Response(
            json.encode({
              'success': true,
              'studentsAttended': 15,
              'totalAttempts': 28,
              'totalQuestions': 50,
              'durationMinutes': 90,
              'total': 28,
              'exam': {
                'id': mockExamId,
                'title': 'Anatomy Mock Final',
                'testType': 'grand_mock',
                'status': 'Published',
              },
              'data': [
                {
                  'id': 'res-101',
                  'resultId': 'res-101',
                  'studentId': 'std-001',
                  'studentName': 'Bob Marley',
                  'studentEmail': 'bob@example.com',
                  'score': 45,
                  'totalMarks': 50,
                  'percentage': 90,
                  'correct': 45,
                  'wrong': 5,
                  'unanswered': 0,
                  'attemptNumber': 2,
                  'submittedAt': '2026-10-15T08:30:00.000Z',
                },
              ],
              'pagination': {
                'page': 1,
                'limit': 20,
                'total': 28,
                'totalPages': 2,
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        final service = ExamService(
          client: mockClient,
          authToken: fakeAuthToken,
        );
        final response = await service.getAdminExamResults(mockExamId);

        expect(response, isA<AdminExamResultsResponse>());
        expect(response.studentsAttended, 15);
        expect(response.totalAttempts, 28);
        expect(response.totalQuestions, 50);
        expect(response.durationMinutes, 90);
        expect(response.total, 28);
        expect(response.examTitle, 'Anatomy Mock Final');
        expect(response.examTestType, 'grand_mock');
        expect(response.examStatus, 'Published');

        final row = response.data.first;
        expect(row.attemptNumber, 2);
        expect(row.studentId, 'std-001');
        expect(row.formattedSubmittedDate, isNotNull);
        expect(
          row.availableDetails.any((d) => d.label == 'Attempt Number'),
          isTrue,
        );
      },
    );

    test(
      'AcademicExamResultModel safe date formatting and fallback handling',
      () {
        final validModel = AcademicExamResultModel(
          data: {'submittedAt': '2026-10-15T08:30:00.000Z'},
        );
        expect(validModel.formattedSubmittedDate, isNotNull);
        expect(validModel.formattedSubmittedDate, contains('2026'));

        final invalidDateModel = AcademicExamResultModel(
          data: {'submittedAt': 'not-a-valid-date'},
        );
        expect(invalidDateModel.formattedSubmittedDate, 'not-a-valid-date');

        final nullDateModel = AcademicExamResultModel(data: {});
        expect(nullDateModel.formattedSubmittedDate, isNull);
      },
    );
  });

  group('AcademicExamResultsDialog Widget Tests', () {
    final testExam = ExamSummaryModel(
      id: 'exam-widget-001',
      title: 'Pediatrics Course Test',
      testType: 'course_test',
      status: 'Published',
      courseName: 'multiple course 2, multiple course 1',
      courseNames: const ['multiple course 2', 'multiple course 1'],
      totalQuestions: 25,
      durationMinutes: 30,
      marksPerQuestion: 1.0,
    );

    testWidgets(
      'renders student results table when data is loaded successfully',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final mockClient = MockClient((request) async {
          return http.Response(
            json.encode({
              'success': true,
              'data': [
                {
                  'id': 'res-w1',
                  'examId': 'exam-widget-001',
                  'student': {
                    'name': 'Alice Johnson',
                    'email': 'alice@example.com',
                  },
                  'score': 24,
                  'totalMarks': 25,
                  'percentage': 96,
                  'status': 'Completed',
                },
              ],
              'pagination': {
                'page': 1,
                'limit': 20,
                'total': 1,
                'totalPages': 1,
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        final examService = ExamService(
          client: mockClient,
          authToken: 'test-token',
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: AcademicExamResultsDialog(
                exam: testExam,
                examService: examService,
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(find.text('Pediatrics Course Test'), findsOneWidget);
        expect(find.text('Alice Johnson'), findsOneWidget);
        expect(find.text('alice@example.com'), findsOneWidget);
        expect(find.text('24 / 25'), findsOneWidget);
      },
    );

    testWidgets('renders empty state when exam has no attempts', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final mockClient = MockClient((request) async {
        return http.Response(
          json.encode({
            'success': true,
            'data': [],
            'pagination': {'page': 1, 'limit': 20, 'total': 0, 'totalPages': 1},
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final examService = ExamService(
        client: mockClient,
        authToken: 'test-token',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AcademicExamResultsDialog(
              exam: testExam,
              examService: examService,
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('No student attempts recorded yet'), findsOneWidget);
      expect(
        find.text(
          'Student scores will appear here once students submit this test.',
        ),
        findsOneWidget,
      );
      expect(find.text('Refresh'), findsOneWidget);
    });

    testWidgets('renders clean error state and allows retry on 404', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var attempt = 0;
      final mockClient = MockClient((request) async {
        attempt++;
        if (attempt <= 2) {
          // Both initial candidates 404
          return http.Response(
            json.encode({'success': false, 'message': 'Route not found'}),
            404,
            headers: {'content-type': 'application/json'},
          );
        }
        // Success on retry
        return http.Response(
          json.encode({
            'success': true,
            'data': [
              {
                'id': 'res-recovered',
                'examId': 'exam-widget-001',
                'student': {'name': 'Recovered Student'},
                'score': 20,
              },
            ],
            'pagination': {'page': 1, 'limit': 20, 'total': 1, 'totalPages': 1},
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final examService = ExamService(
        client: mockClient,
        authToken: 'test-token',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AcademicExamResultsDialog(
              exam: testExam,
              examService: examService,
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Should show friendly message and not crash
      expect(
        find.text('Exam results not found for this test.'),
        findsOneWidget,
      );
      expect(find.text('Retry'), findsOneWidget);

      // Tap Retry button
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('Recovered Student'), findsOneWidget);
    });

    testWidgets(
      'summary cards display API-provided studentsAttended, totalQuestions, and durationMinutes',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final mockClient = MockClient((request) async {
          return http.Response(
            json.encode({
              'success': true,
              'studentsAttended': 42,
              'totalAttempts': 80,
              'totalQuestions': 100,
              'durationMinutes': 120,
              'exam': {'id': testExam.id, 'title': 'API Dynamic Exam Title'},
              'data': [
                {
                  'id': 'res-summary-1',
                  'resultId': 'res-summary-1',
                  'studentId': 'std-1',
                  'studentName': 'Card Tester',
                  'studentEmail': 'tester@example.com',
                  'score': 88,
                  'totalMarks': 100,
                  'percentage': 88,
                  'correct': 88,
                  'wrong': 12,
                  'unanswered': 0,
                  'attemptNumber': 1,
                  'status': 'Completed',
                },
              ],
              'pagination': {
                'page': 1,
                'limit': 20,
                'total': 80,
                'totalPages': 4,
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        final examService = ExamService(
          client: mockClient,
          authToken: 'test-token',
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: AcademicExamResultsDialog(
                exam: testExam,
                examService: examService,
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();

        // Header uses API dynamic exam title
        expect(find.text('API Dynamic Exam Title'), findsOneWidget);

        // Summary cards show API-provided distinct students, total questions, and duration
        expect(find.text('42'), findsOneWidget);
        expect(find.text('100'), findsOneWidget);
        expect(find.text('120 mins'), findsOneWidget);
      },
    );

    testWidgets(
      'summary cards distinguish distinct students from total attempts when multiple attempts exist',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        // Two attempts submitted by the same student: std-001
        final mockClient = MockClient((request) async {
          return http.Response(
            json.encode({
              'success': true,
              'data': [
                {
                  'id': 'res-att-1',
                  'resultId': 'res-att-1',
                  'studentId': 'std-001',
                  'studentName': 'Repeat Student',
                  'studentEmail': 'repeat@example.com',
                  'score': 60,
                  'totalMarks': 100,
                  'attemptNumber': 1,
                },
                {
                  'id': 'res-att-2',
                  'resultId': 'res-att-2',
                  'studentId': 'std-001',
                  'studentName': 'Repeat Student',
                  'studentEmail': 'repeat@example.com',
                  'score': 85,
                  'totalMarks': 100,
                  'attemptNumber': 2,
                },
              ],
              'total': 2,
              'pagination': {
                'page': 1,
                'limit': 20,
                'total': 2,
                'totalPages': 1,
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        final examService = ExamService(
          client: mockClient,
          authToken: 'test-token',
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: AcademicExamResultsDialog(
                exam: testExam,
                examService: examService,
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();

        // Distinct students should be 1 (even though total attempts = 2)
        expect(find.text('1'), findsWidgets);
      },
    );

    testWidgets(
      'tapping Details button opens details dialog with accurate student result data',
      (tester) async {
        tester.view.physicalSize = const Size(2000, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final mockClient = MockClient((request) async {
          return http.Response(
            json.encode({
              'success': true,
              'data': [
                {
                  'id': 'res-detail-1',
                  'resultId': 'res-detail-1',
                  'studentId': 'std-det-1',
                  'studentName': 'Detailed Student',
                  'studentEmail': 'detailed@example.com',
                  'score': 92,
                  'totalMarks': 100,
                  'percentage': 92,
                  'correct': 23,
                  'wrong': 2,
                  'unanswered': 0,
                  'attemptNumber': 3,
                  'submittedAt': '2026-10-20T14:00:00.000Z',
                  'status': 'Completed',
                },
              ],
              'pagination': {
                'page': 1,
                'limit': 20,
                'total': 1,
                'totalPages': 1,
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        final examService = ExamService(
          client: mockClient,
          authToken: 'test-token',
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: AcademicExamResultsDialog(
                exam: testExam,
                examService: examService,
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();

        // Find the Details button in the table and tap it
        final detailsBtn = find.widgetWithText(TextButton, 'Details');
        expect(detailsBtn, findsOneWidget);
        await tester.tap(detailsBtn);
        await tester.pumpAndSettle();

        // Details dialog should be open with student information
        expect(find.text('Attempt History'), findsOneWidget);
        expect(find.text('Attempt 3'), findsOneWidget);
        expect(find.text('detailed@example.com'), findsWidgets);
        expect(find.text('92 / 100'), findsWidgets);
        expect(find.text('Record Details'), findsOneWidget);
        expect(find.text('Close'), findsOneWidget);

        // Close details dialog
        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();
        expect(find.text('Attempt History'), findsNothing);
      },
    );

    testWidgets(
      'student with 3 attempts appears once in table with latest score and clicking Details shows all 3 attempts',
      (tester) async {
        tester.view.physicalSize = const Size(2000, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final mockClient = MockClient((request) async {
          return http.Response(
            json.encode({
              'success': true,
              'data': [
                {
                  'id': 'att-1',
                  'resultId': 'att-1',
                  'student': {
                    'name': 'Test Student',
                    'email': 'test@gmail.com',
                  },
                  'score': 1,
                  'totalMarks': 15,
                  'percentage': 6.7,
                  'correct': 1,
                  'wrong': 14,
                  'unanswered': 0,
                  'attemptNumber': 1,
                  'submittedAt': '2026-10-18T10:00:00.000Z',
                },
                {
                  'id': 'att-2',
                  'resultId': 'att-2',
                  'student': {
                    'name': 'Test Student',
                    'email': 'test@gmail.com',
                  },
                  'score': 1,
                  'totalMarks': 15,
                  'percentage': 6.7,
                  'correct': 1,
                  'wrong': 14,
                  'unanswered': 0,
                  'attemptNumber': 2,
                  'submittedAt': '2026-10-19T10:00:00.000Z',
                },
                {
                  'id': 'att-3',
                  'resultId': 'att-3',
                  'student': {
                    'name': 'Test Student',
                    'email': 'test@gmail.com',
                  },
                  'score': 7,
                  'totalMarks': 15,
                  'percentage': 46.7,
                  'correct': 7,
                  'wrong': 8,
                  'unanswered': 0,
                  'attemptNumber': 3,
                  'submittedAt': '2026-10-20T10:00:00.000Z',
                },
              ],
              'pagination': {
                'page': 1,
                'limit': 20,
                'total': 3,
                'totalPages': 1,
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        final examService = ExamService(
          client: mockClient,
          authToken: 'test-token',
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: AcademicExamResultsDialog(
                exam: testExam,
                examService: examService,
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();

        // Main table: Student must appear exactly once
        expect(find.text('test@gmail.com'), findsOneWidget);
        expect(find.text('Test Student'), findsOneWidget);
        // Summary score should be latest attempt\'s score: 7 / 15
        expect(find.text('7 / 15'), findsOneWidget);
        // Attempts column should show 3
        expect(find.text('3'), findsWidgets);
        // Old scores 1 / 15 should NOT be in the main table
        expect(find.text('1 / 15'), findsNothing);

        // Tap Details button
        final detailsBtn = find.widgetWithText(TextButton, 'Details');
        expect(detailsBtn, findsOneWidget);
        await tester.tap(detailsBtn);
        await tester.pumpAndSettle();

        // Details dialog: All 3 attempts should be shown in chronological order
        expect(find.text('Attempt History'), findsOneWidget);
        expect(find.text('3 Attempts'), findsOneWidget);
        expect(find.text('Attempt 1'), findsOneWidget);
        expect(find.text('Attempt 2'), findsOneWidget);
        expect(find.text('Attempt 3'), findsOneWidget);
        expect(find.text('Latest'), findsOneWidget);

        // In details, both the earlier 1 / 15 and the latest 7 / 15 appear
        expect(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('1 / 15'),
          ),
          findsNWidgets(2),
        );
        expect(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('7 / 15'),
          ),
          findsOneWidget,
        );
        expect(find.text('Record Details'), findsOneWidget);

        // Close dialog
        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();
        expect(find.text('Attempt History'), findsNothing);
      },
    );

    testWidgets(
      'student with 4 attempts displays Attempt 1, Attempt 2, Attempt 3, Attempt 4 sequentially in modal',
      (tester) async {
        tester.view.physicalSize = const Size(2000, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final mockClient = MockClient((request) async {
          return http.Response(
            jsonEncode({
              'success': true,
              'results': [
                {
                  'id': 'att-1',
                  'resultId': 'att-1',
                  'student': {
                    'name': 'Four Attempts Student',
                    'email': 'four@example.com',
                  },
                  'score': 10,
                  'totalMarks': 100,
                  'percentage': 10.0,
                  'submittedAt': '2026-10-10T10:00:00.000Z',
                },
                {
                  'id': 'att-2',
                  'resultId': 'att-2',
                  'student': {
                    'name': 'Four Attempts Student',
                    'email': 'four@example.com',
                  },
                  'score': 30,
                  'totalMarks': 100,
                  'percentage': 30.0,
                  'submittedAt': '2026-10-11T10:00:00.000Z',
                },
                {
                  'id': 'att-3',
                  'resultId': 'att-3',
                  'student': {
                    'name': 'Four Attempts Student',
                    'email': 'four@example.com',
                  },
                  'score': 60,
                  'totalMarks': 100,
                  'percentage': 60.0,
                  'submittedAt': '2026-10-12T10:00:00.000Z',
                },
                {
                  'id': 'att-4',
                  'resultId': 'att-4',
                  'student': {
                    'name': 'Four Attempts Student',
                    'email': 'four@example.com',
                  },
                  'score': 90,
                  'totalMarks': 100,
                  'percentage': 90.0,
                  'submittedAt': '2026-10-13T10:00:00.000Z',
                },
              ],
              'pagination': {
                'page': 1,
                'limit': 20,
                'total': 4,
                'totalPages': 1,
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        final examService = ExamService(
          client: mockClient,
          authToken: 'test-token',
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: AcademicExamResultsDialog(
                exam: testExam,
                examService: examService,
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();

        final detailsBtn = find.widgetWithText(TextButton, 'Details');
        expect(detailsBtn, findsOneWidget);
        await tester.tap(detailsBtn);
        await tester.pumpAndSettle();

        expect(find.text('Attempt History'), findsOneWidget);
        expect(find.text('4 Attempts'), findsOneWidget);
        expect(find.text('Attempt 1'), findsOneWidget);
        expect(find.text('Attempt 2'), findsOneWidget);
        expect(find.text('Attempt 3'), findsOneWidget);
        expect(find.text('Attempt 4'), findsOneWidget);
        expect(find.text('Latest'), findsOneWidget);

        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();
        expect(find.text('Attempt History'), findsNothing);
      },
    );

    testWidgets('different students remain separate rows in main table', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(2000, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final mockClient = MockClient((request) async {
        return http.Response(
          json.encode({
            'success': true,
            'data': [
              {
                'id': 'res-alice-1',
                'student': {'name': 'Alice User', 'email': 'alice@example.com'},
                'score': 10,
                'totalMarks': 15,
                'attemptNumber': 1,
              },
              {
                'id': 'res-alice-2',
                'student': {'name': 'Alice User', 'email': 'alice@example.com'},
                'score': 12,
                'totalMarks': 15,
                'attemptNumber': 2,
              },
              {
                'id': 'res-bob-1',
                'student': {'name': 'Bob User', 'email': 'bob@example.com'},
                'score': 9,
                'totalMarks': 15,
                'attemptNumber': 1,
              },
            ],
            'pagination': {'page': 1, 'limit': 20, 'total': 3, 'totalPages': 1},
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final examService = ExamService(
        client: mockClient,
        authToken: 'test-token',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AcademicExamResultsDialog(
              exam: testExam,
              examService: examService,
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Alice should appear once with latest score 12 / 15
      expect(find.text('alice@example.com'), findsOneWidget);
      expect(find.text('Alice User'), findsOneWidget);
      expect(find.text('12 / 15'), findsOneWidget);

      // Bob should appear once with score 9 / 15
      expect(find.text('bob@example.com'), findsOneWidget);
      expect(find.text('Bob User'), findsOneWidget);
      expect(find.text('9 / 15'), findsOneWidget);

      // Total distinct student rows = 2
      final detailsButtons = find.widgetWithText(TextButton, 'Details');
      expect(detailsButtons, findsNWidgets(2));
    });

    testWidgets('mobile cards view renders 1 card per unique student', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(500, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final mockClient = MockClient((request) async {
        return http.Response(
          json.encode({
            'success': true,
            'data': [
              {
                'id': 'mob-1',
                'student': {
                  'name': 'Mobile Student',
                  'email': 'mob@example.com',
                },
                'score': 5,
                'totalMarks': 10,
                'attemptNumber': 1,
              },
              {
                'id': 'mob-2',
                'student': {
                  'name': 'Mobile Student',
                  'email': 'mob@example.com',
                },
                'score': 8,
                'totalMarks': 10,
                'attemptNumber': 2,
              },
            ],
            'pagination': {'page': 1, 'limit': 20, 'total': 2, 'totalPages': 1},
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final examService = ExamService(
        client: mockClient,
        authToken: 'test-token',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AcademicExamResultsDialog(
              exam: testExam,
              examService: examService,
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Exactly 1 Card for mob@example.com
      expect(find.byType(Card), findsOneWidget);
      expect(find.text('Mobile Student'), findsOneWidget);
      expect(find.text('mob@example.com'), findsOneWidget);
      expect(find.text('8 / 10'), findsOneWidget);
      expect(find.text('2 Attempts'), findsOneWidget);
    });

    testWidgets(
      'details dialog displays both Latest Score and Best Score with accurate computation',
      (tester) async {
        tester.view.physicalSize = const Size(2000, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final mockClient = MockClient((request) async {
          return http.Response(
            jsonEncode({
              'success': true,
              'results': [
                {
                  'id': 'att-1',
                  'resultId': 'res-1',
                  'student': {
                    'name': 'Best Score Student',
                    'email': 'best@example.com',
                  },
                  'score': 85,
                  'totalMarks': 100,
                  'percentage': 85.0,
                  'submittedAt': '2026-10-10T10:00:00.000Z',
                },
                {
                  'id': 'att-2',
                  'resultId': 'res-2',
                  'student': {
                    'name': 'Best Score Student',
                    'email': 'best@example.com',
                  },
                  'score': 55,
                  'totalMarks': 100,
                  'percentage': 55.0,
                  'submittedAt': '2026-10-12T10:00:00.000Z',
                },
              ],
              'pagination': {
                'page': 1,
                'limit': 20,
                'total': 2,
                'totalPages': 1,
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        final examService = ExamService(
          client: mockClient,
          authToken: 'test-token',
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: AcademicExamResultsDialog(
                exam: testExam,
                examService: examService,
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();

        final detailsBtn = find.widgetWithText(TextButton, 'Details');
        expect(detailsBtn, findsOneWidget);
        await tester.tap(detailsBtn);
        await tester.pumpAndSettle();

        // Verify Record Details has both Latest Score and Best Score
        expect(find.text('Record Details'), findsOneWidget);
        expect(find.text('Latest Score'), findsOneWidget);
        expect(find.text('Best Score'), findsOneWidget);

        // Latest score is 55, Best score is 85
        expect(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('55'),
          ),
          findsWidgets,
        );
        expect(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('85'),
          ),
          findsWidgets,
        );

        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();
      },
    );
  });

  group('StudentExamGroup unit tests', () {
    test(
      'StudentExamGroup.groupResults correctly groups multiple attempts and sorts chronologically',
      () {
        final raw = [
          AcademicExamResultModel(
            data: {
              'resultId': 'res-1',
              'student': {'name': 'Student X', 'email': 'studentx@example.com'},
              'score': 1,
              'totalMarks': 15,
              'attemptNumber': 1,
              'submittedAt': '2026-10-18T10:00:00.000Z',
            },
          ),
          AcademicExamResultModel(
            data: {
              'resultId': 'res-3',
              'student': {'name': 'Student X', 'email': 'studentx@example.com'},
              'score': 7,
              'totalMarks': 15,
              'attemptNumber': 3,
              'submittedAt': '2026-10-20T10:00:00.000Z',
            },
          ),
          AcademicExamResultModel(
            data: {
              'resultId': 'res-2',
              'student': {'name': 'Student X', 'email': 'studentx@example.com'},
              'score': 1,
              'totalMarks': 15,
              'attemptNumber': 2,
              'submittedAt': '2026-10-19T10:00:00.000Z',
            },
          ),
        ];

        final groups = StudentExamGroup.groupResults(raw);
        expect(groups.length, 1);
        final group = groups.first;
        expect(group.studentName, 'Student X');
        expect(group.studentEmail, 'studentx@example.com');
        expect(group.attemptCount, 3);
        expect(group.firstAttempt.score, 1);
        expect(group.latestAttempt.score, 7);
        expect(group.attempts[0].parsedAttemptNumber, 1);
        expect(group.attempts[1].parsedAttemptNumber, 2);
        expect(group.attempts[2].parsedAttemptNumber, 3);
        expect(group.bestScore, 7);
      },
    );

    test(
      'StudentExamGroup.bestScore calculates highest score across mixed/decimal/string scores',
      () {
        final group = StudentExamGroup(
          studentKey: 'student-best',
          attempts: [
            AcademicExamResultModel(data: {'score': 20}),
            AcademicExamResultModel(data: {'score': 95.5}),
            AcademicExamResultModel(data: {'score': '60'}),
            AcademicExamResultModel(data: {'score': 40}),
          ],
        );
        expect(group.latestAttempt.score, 40);
        expect(group.bestScore, 95.5);
      },
    );
  });
}
