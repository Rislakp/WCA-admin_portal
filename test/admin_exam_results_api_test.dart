import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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

    test('successfully parses full exam results response and pagination metadata', () async {
      final mockClient = MockClient((request) async {
        expect(request.url.path, contains('/admin/exams/$mockExamId/results'));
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
          'pagination': {
            'page': 1,
            'limit': 20,
            'total': 2,
            'totalPages': 1,
          },
        };

        return http.Response(json.encode(responseBody), 200, headers: {
          'content-type': 'application/json',
        });
      });

      final service = ExamService(client: mockClient, authToken: fakeAuthToken);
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
    });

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

    test('gracefully falls back to alternative endpoint when primary returns 404', () async {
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
                }
              ],
              'pagination': {'page': 1, 'limit': 20, 'total': 1, 'totalPages': 1},
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not Found', 404);
      });

      final service = ExamService(client: mockClient, authToken: fakeAuthToken);
      final response = await service.getAdminExamResults(mockExamId);

      expect(callCount, 2);
      expect(response.data.length, 1);
      expect(response.data.first.studentName, 'Fallback Student');
    });

    test('throws friendly message when 404 occurs on all candidate endpoints', () async {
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

      final service = ExamService(client: mockClient, authToken: fakeAuthToken);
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
    });

    test('throws friendly message when exam is not found in database', () async {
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

      final service = ExamService(client: mockClient, authToken: fakeAuthToken);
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
    });

    test('handles 401 Unauthorized with user-friendly session message', () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          json.encode({'success': false, 'message': 'Authentication required.'}),
          401,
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
            contains('Please log in first. Your session may have expired.'),
          ),
        ),
      );
    });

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
            contains('Access forbidden (403). Admin permissions required to view results.'),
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

    testWidgets('renders student results table when data is loaded successfully', (tester) async {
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
                'student': {'name': 'Alice Johnson', 'email': 'alice@example.com'},
                'score': 24,
                'totalMarks': 25,
                'percentage': 96,
                'status': 'Completed',
              }
            ],
            'pagination': {'page': 1, 'limit': 20, 'total': 1, 'totalPages': 1},
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final examService = ExamService(client: mockClient, authToken: 'test-token');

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
    });

    testWidgets('renders empty state when exam has no attempts', (tester) async {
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

      final examService = ExamService(client: mockClient, authToken: 'test-token');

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
      expect(find.text('Student scores will appear here once students submit this test.'), findsOneWidget);
      expect(find.text('Refresh'), findsOneWidget);
    });

    testWidgets('renders clean error state and allows retry on 404', (tester) async {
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
              }
            ],
            'pagination': {'page': 1, 'limit': 20, 'total': 1, 'totalPages': 1},
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final examService = ExamService(client: mockClient, authToken: 'test-token');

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
      expect(find.text('Exam results not found for this test.'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);

      // Tap Retry button
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('Recovered Student'), findsOneWidget);
    });
  });
}
