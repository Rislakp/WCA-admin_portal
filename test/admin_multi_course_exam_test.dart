import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/models/exam_detail_model.dart';
import 'package:homeopathy/models/exam_summary_model.dart';
import 'package:homeopathy/admin/screens/grandmocktest/provider/test_provider.dart';
import 'package:homeopathy/admin/screens/test_history/test_history_screen.dart';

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
      expect(detail.courseNames, ['multiple course 2', 'multiple course 1']);
      expect(detail.displayCourseName, 'multiple course 2, multiple course 1');
      expect(detail.isCourseTest, isTrue);
    });

    test('ExamDetailModel.toJson outputs courseIds, courses, and registeredCourseIds arrays', () {
      const detail = ExamDetailModel(
        id: 'EXAM-003',
        title: 'Multi-Course Test 3',
        testType: 'course_test',
        courseId: 'CRS-000075',
        courseIds: ['CRS-000075', 'CRS-000074', 'CRS-000073'],
        courseNames: ['multiple course 2', 'multiple course 1', 'multiple course 3'],
        marksPerQuestion: 1.0,
        durationMinutes: 30,
        totalQuestions: 0,
        questions: [],
      );

      final json = detail.toJson();

      expect(json['courseIds'], ['CRS-000075', 'CRS-000074', 'CRS-000073']);
      expect(json['courses'], ['CRS-000075', 'CRS-000074', 'CRS-000073']);
      expect(json['registeredCourseIds'], ['CRS-000075', 'CRS-000074', 'CRS-000073']);
      expect(json['courseNames'], ['multiple course 2', 'multiple course 1', 'multiple course 3']);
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

  group('Regression Tests for Multi-Course Test History Display', () {
    const courseMap = {
      'CRS-000075': 'multiple course 2',
      'CRS-000074': 'multiple course 1',
      'CRS-000073': 'multiple course 3',
    };

    // 1. A test associated with one course displays one course name
    test('1. A test associated with one course displays one course name', () {
      const singleExam = ExamSummaryModel(
        id: 'EXAM-SINGLE',
        title: 'Single Course Test',
        testType: 'course_test',
        courseIds: ['CRS-000075'],
        marksPerQuestion: 1.0,
        durationMinutes: 30,
        totalQuestions: 10,
      );

      final resolved = singleExam.resolveCourseNames(courseMap);

      expect(resolved.courseNames, ['multiple course 2']);
      expect(resolved.displayCourseName, 'multiple course 2');
      expect(resolved.courseName, 'multiple course 2');
    });

    // 2. A test associated with two courses displays both course names
    test('2. A test associated with two courses displays both course names', () {
      const multiExam = ExamSummaryModel(
        id: 'EXAM-MULTI-2',
        title: 'Two Course Test',
        testType: 'course_test',
        courseIds: ['CRS-000075', 'CRS-000074'],
        marksPerQuestion: 1.0,
        durationMinutes: 45,
        totalQuestions: 15,
      );

      final resolved = multiExam.resolveCourseNames(courseMap);

      expect(resolved.courseNames, ['multiple course 2', 'multiple course 1']);
      expect(resolved.displayCourseName, 'multiple course 2, multiple course 1');
      expect(resolved.courseName, 'multiple course 2, multiple course 1');
    });

    // 3. Multiple course IDs are correctly parsed from the API response
    test('3. Multiple course IDs are correctly parsed from the API response', () {
      final apiResponseJson = {
        '_id': 'EXAM-API-01',
        'title': 'API Multi-Course Test',
        'testType': 'course_test',
        'courseIds': ['CRS-000075', 'CRS-000074'],
        'courses': [
          {'_id': 'CRS-000075', 'courseTitle': 'multiple course 2'},
          {'_id': 'CRS-000074', 'courseTitle': 'multiple course 1'},
        ],
        'marksPerQuestion': 2.0,
        'durationMinutes': 60,
        'totalQuestions': 20,
      };

      final parsed = ExamSummaryModel.fromJson(apiResponseJson);

      expect(parsed.courseIds, ['CRS-000075', 'CRS-000074']);
      expect(parsed.courseNames, ['multiple course 2', 'multiple course 1']);
      expect(parsed.displayCourseName, 'multiple course 2, multiple course 1');
      expect(parsed.courseName, 'multiple course 2, multiple course 1');
    });

    test('3b. Multiple course IDs from raw courseNames array in API response', () {
      final apiResponseJson = {
        '_id': 'EXAM-API-02',
        'title': 'API Multi-Course With Names',
        'testType': 'course_test',
        'courseIds': ['CRS-000075', 'CRS-000074'],
        'courseNames': ['multiple course 2', 'multiple course 1'],
        'marksPerQuestion': 1.0,
        'durationMinutes': 30,
        'totalQuestions': 10,
      };

      final parsed = ExamSummaryModel.fromJson(apiResponseJson);

      expect(parsed.courseIds, ['CRS-000075', 'CRS-000074']);
      expect(parsed.courseNames, ['multiple course 2', 'multiple course 1']);
      expect(parsed.displayCourseName, 'multiple course 2, multiple course 1');
    });

    // 4. Legacy tests containing only a single course ID still work
    test('4. Legacy tests containing only a single course ID still work', () {
      final legacyJson = {
        '_id': 'EXAM-LEGACY',
        'title': 'Legacy Single Course Test',
        'testType': 'course_test',
        'courseId': 'CRS-000075',
        'marksPerQuestion': 1.0,
        'durationMinutes': 30,
        'totalQuestions': 5,
      };

      final legacyExam = ExamSummaryModel.fromJson(legacyJson);

      expect(legacyExam.isCourseTest, isTrue);
      expect(legacyExam.courseId, 'CRS-000075');
      expect(legacyExam.courseIds, ['CRS-000075']);

      final resolved = legacyExam.resolveCourseNames(courseMap);

      expect(resolved.courseNames, ['multiple course 2']);
      expect(resolved.displayCourseName, 'multiple course 2');
    });

    // 5. Missing or invalid course associations do not crash Test History
    test('5. Missing or invalid course associations do not crash Test History', () {
      // Empty course associations
      const emptyExam = ExamSummaryModel(
        id: 'EXAM-EMPTY',
        title: 'Empty Associations Test',
        testType: 'grand_mock',
        marksPerQuestion: 1.0,
        durationMinutes: 30,
        totalQuestions: 10,
      );

      final resolvedEmpty = emptyExam.resolveCourseNames(courseMap);
      expect(resolvedEmpty.displayCourseName, isNull);
      expect(resolvedEmpty.courseNames, isEmpty);

      // Unmapped / unknown course ID
      const unmappedExam = ExamSummaryModel(
        id: 'EXAM-UNMAPPED',
        title: 'Unmapped Test',
        testType: 'course_test',
        courseIds: ['UNKNOWN-999'],
        courseName: 'Fallback Course Name',
        marksPerQuestion: 1.0,
        durationMinutes: 30,
        totalQuestions: 10,
      );

      final resolvedUnmapped = unmappedExam.resolveCourseNames(courseMap);
      expect(resolvedUnmapped.displayCourseName, 'Fallback Course Name');

      // Duplicate course IDs are safely deduplicated in courseNames
      const duplicateExam = ExamSummaryModel(
        id: 'EXAM-DUPS',
        title: 'Duplicate Courses Test',
        testType: 'course_test',
        courseIds: ['CRS-000075', 'CRS-000075', 'crs-000075'],
        marksPerQuestion: 1.0,
        durationMinutes: 30,
        totalQuestions: 10,
      );

      final resolvedDuplicates = duplicateExam.resolveCourseNames(courseMap);
      expect(resolvedDuplicates.courseNames, ['multiple course 2']);
      expect(resolvedDuplicates.displayCourseName, 'multiple course 2');

      // Invalid empty map passed to resolver
      final resolvedNoMap = duplicateExam.resolveCourseNames({});
      expect(resolvedNoMap.id, 'EXAM-DUPS');
    });

    // 6. Editing and saving a multi-course test does not silently remove an associated course
    test('6. Editing and saving a multi-course test does not silently remove an associated course', () {
      final provider = GrandMockProvider();

      const detail = ExamDetailModel(
        id: 'EXAM-EDIT-001',
        title: 'Original Multi Test',
        testType: 'course_test',
        courseId: 'CRS-000075',
        courseIds: ['CRS-000075', 'CRS-000074', 'CRS-000073'],
        marksPerQuestion: 1.0,
        durationMinutes: 60,
        totalQuestions: 0,
        questions: [],
      );

      provider.loadExamForEdit(detail);

      expect(provider.selectedCourseIds, ['CRS-000075', 'CRS-000074', 'CRS-000073']);

      // Mutate other properties as an admin would
      provider.setTitle('Updated Multi Test Title');
      provider.setMarks(2.5);

      // Verify that all selected course IDs remain intact
      expect(provider.selectedCourseIds, ['CRS-000075', 'CRS-000074', 'CRS-000073']);
      expect(provider.selectedCourseId, 'CRS-000075');

      // Verify detail model export retains all courses
      final exportedJson = detail.toJson();
      expect(exportedJson['courseIds'], ['CRS-000075', 'CRS-000074', 'CRS-000073']);
      expect(exportedJson['courses'], ['CRS-000075', 'CRS-000074', 'CRS-000073']);
      expect(exportedJson['registeredCourseIds'], ['CRS-000075', 'CRS-000074', 'CRS-000073']);
    });
  });

  group('Widget Tests: AcademicTestCard Course Display', () {
    testWidgets('AcademicTestCard displays one course name for single-course test', (tester) async {
      const singleExam = ExamSummaryModel(
        id: 'EXAM-WIDGET-1',
        title: 'Single Course Test',
        testType: 'course_test',
        courseIds: ['CRS-000075'],
        courseName: 'multiple course 2',
        courseNames: ['multiple course 2'],
        marksPerQuestion: 1.0,
        durationMinutes: 30,
        totalQuestions: 10,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AcademicTestCard(
              exam: singleExam,
              onView: () {},
              onResults: () {},
              onEdit: () {},
              isOpeningEdit: false,
              onDelete: () {},
            ),
          ),
        ),
      );

      expect(find.text('multiple course 2'), findsOneWidget);
    });

    testWidgets('AcademicTestCard displays both course names for two-course test', (tester) async {
      const multiExam = ExamSummaryModel(
        id: 'EXAM-WIDGET-2',
        title: 'Two Course Test',
        testType: 'course_test',
        courseIds: ['CRS-000075', 'CRS-000074'],
        courseName: 'multiple course 2, multiple course 1',
        courseNames: ['multiple course 2', 'multiple course 1'],
        marksPerQuestion: 1.0,
        durationMinutes: 45,
        totalQuestions: 15,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AcademicTestCard(
              exam: multiExam,
              onView: () {},
              onResults: () {},
              onEdit: () {},
              isOpeningEdit: false,
              onDelete: () {},
            ),
          ),
        ),
      );

      expect(find.text('multiple course 2, multiple course 1'), findsOneWidget);
    });

    testWidgets('AcademicTestCard renders safely without course badge when no course is associated', (tester) async {
      const grandMockExam = ExamSummaryModel(
        id: 'EXAM-WIDGET-3',
        title: 'Grand Mock Test Without Course',
        testType: 'grand_mock',
        marksPerQuestion: 1.0,
        durationMinutes: 60,
        totalQuestions: 20,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AcademicTestCard(
              exam: grandMockExam,
              onView: () {},
              onResults: () {},
              onEdit: () {},
              isOpeningEdit: false,
              onDelete: () {},
            ),
          ),
        ),
      );

      expect(find.text('Grand Mock Test'), findsOneWidget);
      expect(find.byIcon(Icons.folder_outlined), findsNothing);
    });
  });
}
