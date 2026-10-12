import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/models/exam_detail_model.dart';
import 'package:homeopathy/models/exam_summary_model.dart';
import 'package:homeopathy/admin/screens/grandmocktest/provider/test_provider.dart';

void main() {
  group('Admin Course Test Multi-Course Assignment', () {
    test('ExamDetailModel parses multiple course IDs from courseIds array', () {
      final json = {
        '_id': 'EXAM-001',
        'title': 'Multi-Course Test 1',
        'testType': 'course_test',
        'courseIds': ['CRS-000075', 'CRS-000074', 'CRS-000073'],
        'marksPerQuestion': 1.0,
        'durationMinutes': 60,
        'totalQuestions': 10,
        'questions': [],
      };

      final detail = ExamDetailModel.fromJson(json);

      expect(detail.courseIds, ['CRS-000075', 'CRS-000074', 'CRS-000073']);
      expect(detail.courseId, 'CRS-000075');
      expect(detail.isCourseTest, isTrue);
    });

    test('ExamDetailModel aggregates courses from courses, courseIds, and legacy fields', () {
      final json = {
        '_id': 'EXAM-002',
        'title': 'Multi-Course Test 2',
        'testType': 'course_test',
        'courses': [
          {'_id': 'CRS-000075', 'title': 'multiple course 2'},
          {'_id': 'CRS-000074', 'title': 'multiple course 1'},
        ],
        'registeredCourseIds': ['CRS-000073'],
        'course': 'CRS-000075',
        'marksPerQuestion': 2.0,
        'durationMinutes': 45,
        'totalQuestions': 5,
        'questions': [],
      };

      final detail = ExamDetailModel.fromJson(json);

      expect(detail.courseIds, containsAll(['CRS-000075', 'CRS-000074', 'CRS-000073']));
      expect(detail.isCourseTest, isTrue);
    });

    test('ExamDetailModel.toJson outputs courseIds, courses, and registeredCourseIds arrays', () {
      const detail = ExamDetailModel(
        id: 'EXAM-003',
        title: 'Multi-Course Test 3',
        testType: 'course_test',
        courseId: 'CRS-000075',
        courseIds: ['CRS-000075', 'CRS-000074', 'CRS-000073'],
        marksPerQuestion: 1.0,
        durationMinutes: 30,
        totalQuestions: 0,
        questions: [],
      );

      final json = detail.toJson();

      expect(json['courseIds'], ['CRS-000075', 'CRS-000074', 'CRS-000073']);
      expect(json['courses'], ['CRS-000075', 'CRS-000074', 'CRS-000073']);
      expect(json['registeredCourseIds'], ['CRS-000075', 'CRS-000074', 'CRS-000073']);
      expect(json['courseId'], 'CRS-000075');
    });

    test('ExamSummaryModel parses multiple course IDs and identifies isCourseTest', () {
      final json = {
        '_id': 'EXAM-004',
        'title': 'Multi-Course Summary Test',
        'testType': 'course_test',
        'courseIds': ['CRS-000075', 'CRS-000074', 'CRS-000073'],
        'marksPerQuestion': 1.0,
        'durationMinutes': 60,
        'totalQuestions': 20,
      };

      final summary = ExamSummaryModel.fromJson(json);

      expect(summary.isCourseTest, isTrue);
      expect(summary.courseIds, ['CRS-000075', 'CRS-000074', 'CRS-000073']);
      expect(summary.courseId, 'CRS-000075');
    });

    test('GrandMockProvider.loadExamForEdit restores all selected course IDs for multi-course test', () {
      final provider = GrandMockProvider();

      const detail = ExamDetailModel(
        id: 'EXAM-005',
        title: 'Multi-Course Edit Test',
        testType: 'course_test',
        courseId: 'CRS-000075',
        courseIds: ['CRS-000075', 'CRS-000074', 'CRS-000073'],
        marksPerQuestion: 1.5,
        durationMinutes: 90,
        totalQuestions: 0,
        questions: [],
      );

      provider.loadExamForEdit(detail);

      expect(provider.editingExamId, 'EXAM-005');
      expect(provider.title, 'Multi-Course Edit Test');
      expect(provider.testType, 'course_test');
      expect(provider.selectedCourseIds, ['CRS-000075', 'CRS-000074', 'CRS-000073']);
      expect(provider.selectedCourseId, 'CRS-000075');
    });
  });
}
