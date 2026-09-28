import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:homeopathy/core/constants/api_constants.dart';
import 'package:homeopathy/admin/service/unani_exam_service.dart';
import 'package:homeopathy/admin/screens/unani/exams/provider/unani_exam_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('unani_test_hive_');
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

  group('Unani Exam API & Provider Isolation Tests', () {
    test('1. Endpoints & Constants Verification', () {
      expect(
        ApiConstants.unaniExams,
        equals('${ApiConstants.baseUrl}/unani-exams'),
      );
      expect(
        ApiConstants.unaniExamById('123'),
        equals('${ApiConstants.baseUrl}/unani-exams/123'),
      );
      expect(
        ApiConstants.unaniExamQuestions('123'),
        equals('${ApiConstants.baseUrl}/unani-exams/123/questions'),
      );
      expect(
        ApiConstants.unaniExamBulkQuestions('123'),
        equals('${ApiConstants.baseUrl}/unani-exams/123/questions/bulk'),
      );
      expect(
        ApiConstants.unaniExamQuestionById('123', 'q1'),
        equals('${ApiConstants.baseUrl}/unani-exams/123/questions/q1'),
      );
      expect(
        ApiConstants.unaniExamStart('123'),
        equals('${ApiConstants.baseUrl}/unani-exams/123/start'),
      );
    });

    test('2. Question Model Serialization & API Format Verification', () {
      final question = UnaniMCQQuestion(
        id: 'q101',
        question: 'What is the temperament of Naar in Unani?',
        options: ['Hot & Dry', 'Cold & Wet', 'Hot & Wet', 'Cold & Dry'],
        correctAnswer: 0,
        marks: 4.0,
        explanation: 'Naar is Har Yabis (Hot & Dry).',
      );

      final apiJson = question.toApiJson();

      expect(apiJson['id'], equals('q101'));
      expect(
        apiJson['questionText'],
        equals('What is the temperament of Naar in Unani?'),
      );
      expect(
        apiJson['options'],
        equals({
          'A': 'Hot & Dry',
          'B': 'Cold & Wet',
          'C': 'Hot & Wet',
          'D': 'Cold & Dry',
        }),
      );
      expect(apiJson['correctOption'], equals('A'));
      expect(apiJson['explanation'], equals('Naar is Har Yabis (Hot & Dry).'));
    });

    test('3. Question Model Deserialization Verification', () {
      final jsonMap = {
        'id': 'q202',
        'questionText': 'Where is yellow bile stored?',
        'options': {
          'A': 'Liver',
          'B': 'Gallbladder',
          'C': 'Spleen',
          'D': 'Kidney',
        },
        'correctOption': 'B',
        'marks': 4.0,
        'explanation': 'Stored in Murarah (Gallbladder).',
      };

      final parsed = UnaniMCQQuestion.fromJson(jsonMap);

      expect(parsed.id, equals('q202'));
      expect(parsed.question, equals('Where is yellow bile stored?'));
      expect(parsed.options.length, equals(4));
      expect(parsed.options[1], equals('Gallbladder'));
      expect(parsed.correctAnswer, equals(1)); // 'B' -> index 1
      expect(parsed.marks, equals(4.0));
      expect(parsed.explanation, equals('Stored in Murarah (Gallbladder).'));
    });

    test('4. Unani Exam Model Strict Identifier Verification', () {
      final exam = UnaniExamModel(
        id: 'exam_unani_01',
        title: 'Unani Grand Mock Test 2026',
        courseId: 'unani',
        examType: 'grand_mock_test',
        marksPerQuestion: 4.0,
        negativeMark: 1.0,
        durationMinutes: 120,
        totalQuestions: 1,
        status: 'Published',
        questions: [
          UnaniMCQQuestion(
            question: 'Sample question',
            options: ['A', 'B', 'C', 'D'],
            correctAnswer: 0,
            marks: 4.0,
          ),
        ],
      );

      final json = exam.toJson();

      expect(
        json['courseId'],
        equals('unani'),
        reason: 'courseId must strictly be "unani"',
      );
      expect(
        json['examType'],
        equals('grand_mock_test'),
        reason: 'examType must strictly be "grand_mock_test"',
      );
      expect(json['title'], equals('Unani Grand Mock Test 2026'));
      expect(json['marksPerQuestion'], equals(4.0));
      expect(json['negativeMark'], equals(1.0));
      expect(json['durationMinutes'], equals(120));
      expect(json['questions'], isA<List>());
    });

    test('5. UnaniExamProvider Flow & State Verification', () async {
      final provider = UnaniExamProvider();

      expect(provider.currentStep, equals(0));
      expect(provider.testType, equals('grand_mock'));
      expect(provider.testTypeDisplayName, equals('Unani Grand Mock Test'));

      provider.setTitle('Unani AIAPGET Grand Mock 2026');
      provider.setMarks(4.0);
      provider.setNegativeMarks(1.0);
      provider.setDuration(180);

      expect(provider.title, equals('Unani AIAPGET Grand Mock 2026'));
      expect(provider.marksPerQuestion, equals(4.0));
      expect(provider.negativeMarks, equals(1.0));
      expect(provider.durationMinutes, equals(180));

      provider.nextStep();
      expect(provider.currentStep, equals(1));

      provider.nextStep();
      expect(provider.currentStep, equals(2));

      provider.previousStep();
      expect(provider.currentStep, equals(1));

      provider.setStep(0);
      expect(provider.currentStep, equals(0));
    });

    test('6. UnaniExamService Error Handling Verification', () async {
      final service = UnaniExamService();

      try {
        await service.getUnaniExams();
      } catch (e) {
        expect(e, isA<UnaniExamServiceException>());
      }
    });
  });
}
