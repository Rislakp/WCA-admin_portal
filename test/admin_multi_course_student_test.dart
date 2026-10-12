import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/admin/screens/students/model/student_model.dart';
import 'package:homeopathy/models/course_enrollment_count.dart';

void main() {
  group('Admin student multi-course compatibility', () {
    test('reads canonical courseIds for one or multiple courses', () {
      final single = StudentModel.fromJson({
        'id': 'student-1',
        'name': 'Single Course',
        'courseIds': ['CRS-1'],
      });
      final multiple = StudentModel.fromJson({
        'id': 'student-2',
        'name': 'Multiple Courses',
        'courseIds': ['CRS-1', 'CRS-2', 'CRS-3'],
      });

      expect(single.courseIds, ['CRS-1']);
      expect(multiple.courseIds, ['CRS-1', 'CRS-2', 'CRS-3']);
    });

    test('falls back from empty canonical IDs to registeredCourseIds', () {
      final student = StudentModel.fromJson({
        'id': 'student-3',
        'name': 'Registered Course IDs',
        'courseIds': <String>[],
        'registeredCourseIds': ['CRS-4', 'CRS-5'],
      });

      expect(student.courseIds, ['CRS-4', 'CRS-5']);
    });

    test('maps all enrolled_courses IDs when the API omits courseIds', () {
      final student = StudentModel.fromJson({
        'id': 'student-6',
        'name': 'Enrolled Courses',
        'enrolled_course': {'id': 'CRS-000072', 'title': 'Demo'},
        'enrolled_courses': [
          {'id': 'CRS-000072', 'title': 'Demo'},
          {'id': 'CRS-000040', 'title': 'AIAPGET'},
        ],
      });

      expect(student.courseIds, ['CRS-000072', 'CRS-000040']);
      expect(student.course, 'Demo');
    });

    test('preserves legacy single-course fields', () {
      final student = StudentModel.fromJson({
        'id': 'student-4',
        'name': 'Legacy Student',
        'courseId': 'CRS-6',
      });

      expect(student.courseIds, ['CRS-6']);
    });

    test('serializes the canonical and registered course arrays', () {
      final student = StudentModel.fromJson({
        'id': 'student-5',
        'name': 'Round Trip',
        'courseIds': ['CRS-7', 'CRS-8'],
      });

      final json = student.toJson();
      expect(json['courseIds'], ['CRS-7', 'CRS-8']);
      expect(json['registeredCourseIds'], ['CRS-7', 'CRS-8']);
    });

    test('aggregates course IDs across multiple response fields without dropping any', () {
      final student = StudentModel.fromJson({
        'id': 'student-multi',
        'name': 'Multi Field Student',
        'courseIds': ['CRS-000069'],
        'registeredCourseIds': ['CRS-000069', 'CRS-000068'],
        'courses': ['CRS-000069', 'CRS-000068'],
      });

      expect(student.courseIds, containsAll(['CRS-000069', 'CRS-000068']));
      expect(student.courseIds.length, 2);
    });
  });

  test('enrollment count model retains zero-count courses', () {
    final count = CourseEnrollmentCount.fromJson({
      'courseId': 'CRS-0',
      'courseName': 'New Course',
      'enrolledStudentCount': 0,
    });

    expect(count.courseId, 'CRS-0');
    expect(count.courseName, 'New Course');
    expect(count.enrolledStudentCount, 0);
  });
}
