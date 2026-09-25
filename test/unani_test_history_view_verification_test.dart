import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:homeopathy/core/constants/api_constants.dart';
import 'package:homeopathy/admin/screens/unani/test_history/models/unani_test_history_model.dart';
import 'package:homeopathy/admin/screens/unani/test_history/models/unani_test_detail_model.dart';
import 'package:homeopathy/admin/screens/unani/test_history/models/unani_rank_model.dart';
import 'package:homeopathy/admin/screens/unani/test_history/widgets/unani_test_dialogs.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('unani_view_test_hive_');
    Hive.init(tempDir.path);
    await Hive.openBox('authBox');
  });

  tearDownAll(() async {
    try {
      await Hive.close();
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    } catch (_) {}
  });

  group('Unani Test History View Flow Verification', () {
    const String sampleExamId = '6ab50772cb36a213f48d878d';

    test('1. Endpoint URLs are strictly isolated Unani endpoints', () {
      expect(
        ApiConstants.unaniExamHistory,
        equals('${ApiConstants.baseUrl}/unani-exams/history'),
      );
      expect(
        ApiConstants.unaniExamHistoryById(sampleExamId),
        equals('${ApiConstants.baseUrl}/unani-exams/history/$sampleExamId'),
      );
      expect(
        ApiConstants.unaniExamRank(sampleExamId),
        equals('${ApiConstants.baseUrl}/unani-exams/$sampleExamId/rank'),
      );

      // Verify no Course endpoints are used
      expect(ApiConstants.unaniExamHistoryById(sampleExamId).contains('/courses/'), isFalse);
      expect(ApiConstants.unaniExamHistoryById(sampleExamId).contains('/exams/history'), isFalse);
    });

    test('2. Response parsing when options are returned as Map<String, dynamic>', () {
      final mockApiResponse = {
        'success': true,
        'data': {
          '_id': sampleExamId,
          'id': sampleExamId,
          'title': 'Unani Grand Mock Test 2026',
          'courseId': 'unani',
          'examType': 'grand_mock_test',
          'totalQuestions': 100,
          'duration': 120,
          'marksPerQuestion': 3,
          'questions': [
            {
              '_id': 'q_unani_01',
              'question': 'What is the primary humor associated with Dam (Blood)?',
              'options': {
                'A': 'Hot and Moist',
                'B': 'Cold and Dry',
                'C': 'Hot and Dry',
                'D': 'Cold and Moist',
              },
              'correctAnswer': 'A',
              'explanation': 'Dam (Blood) is Har Ratab (Hot and Moist).',
              'marks': 3,
            },
            {
              '_id': 'q_unani_02',
              'question': 'Which temperament belongs to Balgham (Phlegm)?',
              'options': {
                'A': 'Hot & Dry',
                'B': 'Cold & Moist',
                'C': 'Hot & Moist',
                'D': 'Cold & Dry',
              },
              'correctAnswer': 'B',
              'explanation': 'Balgham is Barid Ratab (Cold and Moist).',
              'marks': 3,
            }
          ]
        }
      };

      // Must parse without TypeError
      final detail = UnaniTestDetailModel.fromJson(mockApiResponse);

      expect(detail.id, equals(sampleExamId));
      expect(detail.title, equals('Unani Grand Mock Test 2026'));
      expect(detail.courseId, equals('unani'));
      expect(detail.examType, equals('grand_mock_test'));
      expect(detail.totalQuestions, equals(100));
      expect(detail.duration, equals(120));
      expect(detail.marksPerQuestion, equals(3));
      expect(detail.questions.length, equals(2));

      // Question 1 Verification
      final q1 = detail.questions[0];
      expect(q1.id, equals('q_unani_01'));
      expect(q1.questionText, equals('What is the primary humor associated with Dam (Blood)?'));
      expect(q1.options.length, equals(4));
      expect(q1.options[0].key, equals('A'));
      expect(q1.options[0].text, equals('Hot and Moist'));
      expect(q1.options[0].displayText, equals('A. Hot and Moist'));
      expect(q1.options[1].key, equals('B'));
      expect(q1.options[1].text, equals('Cold and Dry'));
      expect(q1.options[1].displayText, equals('B. Cold and Dry'));
      expect(q1.correctAnswer, equals('A'));
      expect(q1.explanation, equals('Dam (Blood) is Har Ratab (Hot and Moist).'));
    });

    test('3. Response parsing when options are returned as List<dynamic>', () {
      final mockApiResponse = {
        'success': true,
        'data': {
          '_id': sampleExamId,
          'title': 'Unani Grand Mock Test 2026',
          'courseId': 'unani',
          'examType': 'grand_mock_test',
          'totalQuestions': 100,
          'duration': 120,
          'marksPerQuestion': 3,
          'questions': [
            {
              '_id': 'q_unani_list_01',
              'question': 'Identify the Mizaj of Safra (Yellow Bile):',
              'options': [
                'Hot and Dry',
                'Cold and Dry',
                'Cold and Moist',
                'Hot and Moist',
              ],
              'correctAnswer': 'Hot and Dry',
              'marks': 3,
            }
          ]
        }
      };

      final detail = UnaniTestDetailModel.fromJson(mockApiResponse);

      expect(detail.questions.length, equals(1));
      final q = detail.questions[0];
      expect(q.questionText, equals('Identify the Mizaj of Safra (Yellow Bile):'));
      expect(q.options.length, equals(4));
      expect(q.options[0].displayText, equals('A. Hot and Dry'));
      expect(q.options[1].displayText, equals('B. Cold and Dry'));
      expect(q.options[2].displayText, equals('C. Cold and Moist'));
      expect(q.options[3].displayText, equals('D. Hot and Moist'));
    });

    test('3b. Question Image Parsing Verification', () {
      final mockImageResponse = {
        'success': true,
        'data': {
          '_id': sampleExamId,
          'title': 'Unani Grand Mock Test 2026',
          'courseId': 'unani',
          'examType': 'grand_mock_test',
          'totalQuestions': 1,
          'duration': 120,
          'questions': [
            {
              '_id': 'q_img_01',
              'question': 'Identify the anatomical structure shown in the diagram:',
              'imageUrl': 'https://res.cloudinary.com/demo/image/upload/unani_organ.jpg',
              'options': {
                'A': 'Qalb (Heart)',
                'B': 'Kabid (Liver)',
                'C': 'Dimagh (Brain)',
                'D': 'Kulyah (Kidney)',
              },
              'correctAnswer': 'B',
            }
          ]
        }
      };

      final detail = UnaniTestDetailModel.fromJson(mockImageResponse);
      expect(detail.questions.length, equals(1));
      final q = detail.questions[0];
      expect(q.imageUrl, equals('https://res.cloudinary.com/demo/image/upload/unani_organ.jpg'));
    });

    test('4. Rank API Response Deserialization and Backend Order Preservation', () {
      final mockRankResponse = {
        'success': true,
        'data': {
          'exam': {
            '_id': sampleExamId,
            'title': 'Unani Grand Mock Test 2026',
            'courseId': 'unani',
            'examType': 'grand_mock_test',
            'totalQuestions': 100,
            'duration': 120,
          },
          'rankings': [
            {
              'rank': 1,
              'studentId': 'STUDENT001',
              'studentName': 'Dr. Zaid Al-Mansoor',
              'score': 285,
              'correct': 95,
              'wrong': 5,
              'unanswered': 0,
              'percentage': 95,
              'timeTakenSeconds': 4200,
              'submittedAt': '2026-09-25T08:30:00.000Z',
            },
            {
              'rank': 2,
              'studentId': 'STUDENT002',
              'studentName': 'Dr. Fatima Zahra',
              'score': 276,
              'correct': 92,
              'wrong': 8,
              'unanswered': 0,
              'percentage': 92,
              'timeTakenSeconds': 4500,
              'submittedAt': '2026-09-25T08:45:00.000Z',
            }
          ]
        }
      };

      final parsedRank = UnaniExamRankResponse.fromJson(mockRankResponse);

      expect(parsedRank.success, isTrue);
      expect(parsedRank.exam?.id, equals(sampleExamId));
      expect(parsedRank.exam?.title, equals('Unani Grand Mock Test 2026'));
      expect(parsedRank.rankings.length, equals(2));

      // 1st Rank
      final rank1 = parsedRank.rankings[0];
      expect(rank1.rank, equals(1));
      expect(rank1.studentName, equals('Dr. Zaid Al-Mansoor'));
      expect(rank1.studentId, equals('STUDENT001'));
      expect(rank1.score, equals(285));
      expect(rank1.correct, equals(95));
      expect(rank1.wrong, equals(5));
      expect(rank1.unanswered, equals(0));
      expect(rank1.percentage, equals(95));
      expect(rank1.formattedPercentage, equals('95%'));
      expect(rank1.formattedTimeTaken, equals('70m'));

      // 2nd Rank
      final rank2 = parsedRank.rankings[1];
      expect(rank2.rank, equals(2));
      expect(rank2.studentName, equals('Dr. Fatima Zahra'));
      expect(rank2.score, equals(276));
    });

    test('5. History API Response Strict Grand Mock Filtering', () {
      final mockHistoryResponse = {
        'success': true,
        'data': {
          'tests': [
            {
              '_id': sampleExamId,
              'title': 'Unani Grand Mock Test 2026',
              'courseId': 'unani',
              'examType': 'grand_mock_test',
              'totalQuestions': 100,
              'duration': 120,
              'marksPerQuestion': 3,
              'attended': 25,
              'createdAt': '2026-09-25T10:00:00.000Z',
            },
            {
              '_id': 'course_exam_999',
              'title': 'Normal Course Exam',
              'courseId': 'bhm_course',
              'examType': 'module_test',
              'totalQuestions': 50,
            }
          ],
          'total': 1,
          'page': 1,
          'limit': 10,
        }
      };

      final parsedHistory = UnaniTestHistoryResponse.fromJson(mockHistoryResponse);

      expect(parsedHistory.success, isTrue);
      expect(parsedHistory.tests.length, equals(1));
      expect(parsedHistory.tests[0].id, equals(sampleExamId));
      expect(parsedHistory.tests[0].title, equals('Unani Grand Mock Test 2026'));
      expect(parsedHistory.tests[0].isGrandMock, isTrue);
    });

    testWidgets('6. View Dialog UI Rendering and Scrollability Test', (tester) async {
      final testItem = UnaniTestHistoryItem(
        id: sampleExamId,
        title: 'Unani Grand Mock Test 2026',
        courseId: 'unani',
        examType: 'grand_mock_test',
        totalQuestions: 100,
        duration: 120,
        marksPerQuestion: 3,
        attended: 25,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  showDialog(
                    context: context,
                    builder: (_) => UnaniViewTestDialog(test: testItem),
                  );
                },
                child: const Text('Open View'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open View'));
      await tester.pump();

      // Dialog opens and shows header
      expect(find.text('Unani Grand Mock Test 2026'), findsOneWidget);
      expect(find.text('ID: $sampleExamId'), findsOneWidget);
      expect(find.text('Close'), findsOneWidget);

      // Settle async loading
      await tester.pump(const Duration(milliseconds: 100));
    });
  });
}
