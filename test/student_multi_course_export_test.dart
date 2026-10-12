import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/admin/screens/students/model/student_model.dart';
import 'package:homeopathy/admin/screens/students/provider/student_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Student Multi-Course Export Regression Tests', () {
    // ------------------------------------------------------------------------
    // 1. Single Course Student
    // ------------------------------------------------------------------------
    test('1. Student with one course exports single course correctly', () {
      final json = {
        'id': 'st_single_001',
        'name': 'Dr. Alice Smith',
        'email': 'alice@example.com',
        'phone': '9876543210',
        'enrolled_course': {'id': 'CRS_KPSC', 'title': 'KPSC'},
        'enrolled_courses': [
          {'id': 'CRS_KPSC', 'title': 'KPSC'},
        ],
        'courseIds': ['CRS_KPSC'],
        'subscription': {'type': 'Monthly', 'status': 'Active'},
        'status': 'Active',
        'account_status': 'Approved',
        'is_approved': true,
        'created_at': '2026-01-15T10:00:00.000Z',
      };

      final student = StudentModel.fromJson(json);
      expect(student.id, 'st_single_001');
      expect(student.name, 'Dr. Alice Smith');
      expect(student.course, 'KPSC');
      expect(student.courseIds, ['CRS_KPSC']);
      expect(student.enrolledCourses.length, 1);
      expect(student.enrolledCourses.first.title, 'KPSC');

      final provider = StudentProvider();
      final displayCourse = provider.displayCoursesFor(student, emptyValue: 'None');
      expect(displayCourse, 'KPSC');

      final csv = provider.generateCsvContent([student]);
      final lines = csv.trim().split('\n');
      expect(lines.length, 2);
      expect(
        lines[0].trim(),
        'ID,Full Name,Email,Phone,Course,Subscription Plan,Status,Joined Date',
      );
      expect(lines[1].trim(), 'st_single_001,Dr. Alice Smith,alice@example.com,9876543210,KPSC,Monthly,Approved,2026-01-15');
    });

    // ------------------------------------------------------------------------
    // 2. Three or More Courses Student
    // ------------------------------------------------------------------------
    test('2. Student with three or more courses includes all courses comma-separated in export', () {
      final json = {
        'id': 'st_multi_002',
        'name': 'Dr. Bob Johnson',
        'email': 'bob@example.com',
        'phone': '9123456780',
        'enrolled_course': {'id': 'c1', 'title': 'KPSC'},
        'enrolled_courses': [
          {'id': 'c1', 'title': 'KPSC'},
          {'id': 'c2', 'title': 'EXAM PACKAGE'},
          {'id': 'c3', 'title': 'AIAPGET'},
          {'id': 'c4', 'title': 'UNANI ADVANCED'},
        ],
        'courseIds': ['c1', 'c2', 'c3', 'c4'],
        'subscription': {'type': 'Yearly', 'status': 'Active'},
        'status': 'Active',
        'account_status': 'Approved',
        'is_approved': true,
        'created_at': '2026-02-01T08:30:00.000Z',
      };

      final student = StudentModel.fromJson(json);
      expect(student.enrolledCourses.length, 4);
      expect(student.courseIds.length, 4);
      expect(student.course, 'KPSC'); // primary backward compatible course

      final provider = StudentProvider();
      final displayCourses = provider.displayCoursesFor(student, emptyValue: 'None');
      expect(displayCourses, 'KPSC, EXAM PACKAGE, AIAPGET, UNANI ADVANCED');

      final csv = provider.generateCsvContent([student]);
      final lines = csv.trim().split('\n');
      expect(lines.length, 2);
      // CSV cell with commas must be wrapped in quotes
      expect(lines[1].trim(), 'st_multi_002,Dr. Bob Johnson,bob@example.com,9123456780,"KPSC, EXAM PACKAGE, AIAPGET, UNANI ADVANCED",Yearly,Approved,2026-02-01');
    });

    // ------------------------------------------------------------------------
    // 3. No Courses Student
    // ------------------------------------------------------------------------
    test('3. Student with no courses handles empty gracefully with None value', () {
      final json = {
        'id': 'st_none_003',
        'name': 'Dr. Charlie Brown',
        'email': 'charlie@example.com',
        'phone': '9000000000',
        'enrolled_course': null,
        'enrolled_courses': [],
        'courseIds': [],
        'subscription': {'type': 'Free', 'status': 'Pending'},
        'status': 'Pending',
        'account_status': 'Pending',
        'is_approved': false,
        'created_at': '2026-03-10T12:00:00.000Z',
      };

      final student = StudentModel.fromJson(json);
      expect(student.enrolledCourses, isEmpty);
      expect(student.courseIds, isEmpty);

      final provider = StudentProvider();
      expect(provider.displayCoursesFor(student, emptyValue: 'None'), 'None');
      expect(provider.displayCoursesFor(student, emptyValue: '—'), '—');

      final csv = provider.generateCsvContent([student]);
      final lines = csv.trim().split('\n');
      expect(lines.length, 2);
      expect(lines[1].trim(), 'st_none_003,Dr. Charlie Brown,charlie@example.com,9000000000,None,Free,Pending,2026-03-10');
    });

    // ------------------------------------------------------------------------
    // 4. API Schema Variations (course objects vs strings vs IDs)
    // ------------------------------------------------------------------------
    test('4. Parses and exports courses across diverse backend API schema representations', () {
      // Backend schema variation A: enrolledCourses with courseTitle / courseName keys
      final jsonA = {
        'id': 'st_var_a',
        'name': 'Schema A Student',
        'email': 'a@test.com',
        'phone': '1111111111',
        'enrolledCourses': [
          {'_id': '507f1f77bcf86cd799439011', 'courseTitle': 'Homeopathy Basics'},
          {'_id': '507f1f77bcf86cd799439012', 'courseTitle': 'Clinical Practice'},
        ],
        'subscription': 'Quarterly',
        'status': 'Active',
        'created_at': '2026-04-01T00:00:00.000Z',
      };
      final studentA = StudentModel.fromJson(jsonA);
      final provider = StudentProvider();
      expect(
        provider.displayCoursesFor(studentA, emptyValue: 'None'),
        'Homeopathy Basics, Clinical Practice',
      );

      // Backend schema variation B: comma-delimited course string in export response
      final jsonB = {
        'id': 'st_var_b',
        'name': 'Schema B Student',
        'email': 'b@test.com',
        'phone': '2222222222',
        'course': 'KPSC, EXAM PACKAGE, AIAPGET',
        'courseIds': ['KPSC', 'EXAM PACKAGE', 'AIAPGET'],
        'subscription': 'VIP',
        'status': 'Active',
        'created_at': '2026-04-02T00:00:00.000Z',
      };
      final studentB = StudentModel.fromJson(jsonB);
      expect(
        provider.displayCoursesFor(studentB, emptyValue: 'None'),
        'KPSC, EXAM PACKAGE, AIAPGET',
      );
    });

    // ------------------------------------------------------------------------
    // 5. Repeated Course Assignments Deduplication
    // ------------------------------------------------------------------------
    test('5. Deduplicates repeated course assignments cleanly', () {
      final json = {
        'id': 'st_dup_005',
        'name': 'Duplicate Courses Student',
        'email': 'dup@example.com',
        'phone': '3333333333',
        'enrolled_course': {'id': 'CRS_1', 'title': 'KPSC'},
        'enrolled_courses': [
          {'id': 'CRS_1', 'title': 'KPSC'},
          {'id': 'CRS_1', 'title': 'KPSC'},
          {'id': 'CRS_2', 'title': 'AIAPGET'},
          {'id': 'CRS_2', 'title': 'aiapget'}, // case difference
        ],
        'courseIds': ['CRS_1', 'CRS_1', 'CRS_2', 'CRS_2'],
        'subscription': {'type': 'Monthly', 'status': 'Active'},
        'status': 'Active',
        'created_at': '2026-05-01T00:00:00.000Z',
      };

      final student = StudentModel.fromJson(json);
      final provider = StudentProvider();
      final resolved = provider.displayCoursesFor(student, emptyValue: 'None');
      expect(resolved, 'KPSC, AIAPGET');

      final csv = provider.generateCsvContent([student]);
      final lines = csv.trim().split('\n');
      expect(lines[1].trim(), 'st_dup_005,Duplicate Courses Student,dup@example.com,3333333333,"KPSC, AIAPGET",Monthly,Active,2026-05-01');
    });

    // ------------------------------------------------------------------------
    // 6. CSV Escaping and Cell Content Correctness
    // ------------------------------------------------------------------------
    test('6. Correctly escapes quotes, commas, and special characters in CSV rows', () {
      final student = StudentModel(
        id: 'st_esc_006',
        name: 'Dr. John "Jack" O\'Connor',
        email: 'jack@test.com',
        phone: '+91 98765-43210',
        enrolledCourses: const [
          EnrolledCourse(id: 'c1', title: 'KPSC'),
          EnrolledCourse(id: 'c2', title: 'Package, Level 1 & 2'),
        ],
        subscription: 'VIP, Premium',
        status: 'Active',
        createdAt: DateTime(2026, 6, 15),
      );

      final provider = StudentProvider();
      final csv = provider.generateCsvContent([student]);
      final lines = csv.trim().split('\n');

      expect(lines[0].trim(), 'ID,Full Name,Email,Phone,Course,Subscription Plan,Status,Joined Date');
      // Full Name has quotes -> escaped as ""
      // Course has comma -> wrapped in quotes
      // Subscription Plan has comma -> wrapped in quotes
      expect(
        lines[1].trim(),
        'st_esc_006,"Dr. John ""Jack"" O\'Connor",jack@test.com,+91 98765-43210,"KPSC, Package, Level 1 & 2","VIP, Premium",Active,2026-06-15',
      );
    });

    // ------------------------------------------------------------------------
    // 7. Existing Student Fields Remain Intact
    // ------------------------------------------------------------------------
    test('7. Preserves all other student model and export fields without mutation or omission', () {
      final json = {
        'id': 'st_full_007',
        'student_id': 'STD-2026-007',
        'name': 'Dr. Fatima Zahra',
        'email': 'fatima@test.com',
        'contact_number': '9876501234',
        'date_of_birth': '1995-08-20',
        'qualification': 'BHMS, MD',
        'profile_image': 'https://example.com/fatima.jpg',
        'enrolled_course': {'id': 'CRS-1', 'title': 'AIAPGET'},
        'enrolled_courses': [
          {'id': 'CRS-1', 'title': 'AIAPGET'},
          {'id': 'CRS-2', 'title': 'UPSC'},
        ],
        'courseIds': ['CRS-1', 'CRS-2'],
        'subscription': {
          'type': 'Half Yearly',
          'status': 'Active',
          'joined_date': '2026-01-10T00:00:00.000Z',
        },
        'stats': {
          'total_exams_attended': 15,
          'average_score': 88.5,
          'passed_exams': 14,
        },
        'is_approved': true,
        'account_status': 'Approved',
        'created_at': '2026-01-10T00:00:00.000Z',
      };

      final student = StudentModel.fromJson(json);
      expect(student.id, 'st_full_007');
      expect(student.studentId, 'STD-2026-007');
      expect(student.name, 'Dr. Fatima Zahra');
      expect(student.email, 'fatima@test.com');
      expect(student.phone, '9876501234');
      expect(student.dateOfBirth, '1995-08-20');
      expect(student.qualification, 'BHMS, MD');
      expect(student.profileImage, 'https://example.com/fatima.jpg');
      expect(student.isApproved, true);
      expect(student.accountStatus, 'Approved');
      expect(student.subscription, 'Half Yearly');
      expect(student.status, 'Approved');
      expect(student.stats.totalExamsAttended, 15);
      expect(student.stats.averageScore, 88.5);
      expect(student.stats.passedExams, 14);

      final provider = StudentProvider();
      final csv = provider.generateCsvContent([student]);
      final lines = csv.trim().split('\n');
      expect(
        lines[1].trim(),
        'st_full_007,Dr. Fatima Zahra,fatima@test.com,9876501234,"AIAPGET, UPSC",Half Yearly,Approved,2026-01-10',
      );
    });

    // ------------------------------------------------------------------------
    // 8. Multiple Students Export & Filter / Deduplication verification
    // ------------------------------------------------------------------------
    test('8. Multi-row student export with mixed course profiles maintains exact alignment', () {
      final s1 = StudentModel(
        id: '1',
        name: 'Single Course Student',
        email: 's1@test.com',
        phone: '111',
        enrolledCourses: const [EnrolledCourse(id: 'c1', title: 'KPSC')],
        subscription: 'Monthly',
        status: 'Active',
        createdAt: DateTime(2026, 1, 1),
      );
      final s2 = StudentModel(
        id: '2',
        name: 'Triple Course Student',
        email: 's2@test.com',
        phone: '222',
        enrolledCourses: const [
          EnrolledCourse(id: 'c1', title: 'KPSC'),
          EnrolledCourse(id: 'c2', title: 'EXAM PACKAGE'),
          EnrolledCourse(id: 'c3', title: 'AIAPGET'),
        ],
        subscription: 'Yearly',
        status: 'Active',
        createdAt: DateTime(2026, 2, 2),
      );
      final s3 = StudentModel(
        id: '3',
        name: 'Zero Course Student',
        email: 's3@test.com',
        phone: '333',
        enrolledCourses: const [],
        courseIds: const [],
        subscription: 'Free',
        status: 'Pending',
        createdAt: DateTime(2026, 3, 3),
      );

      final provider = StudentProvider();
      final csv = provider.generateCsvContent([s1, s2, s3]);
      final lines = csv.trim().split('\n');

      expect(lines.length, 4);
      expect(lines[0].trim(), 'ID,Full Name,Email,Phone,Course,Subscription Plan,Status,Joined Date');
      expect(lines[1].trim(), '1,Single Course Student,s1@test.com,111,KPSC,Monthly,Active,2026-01-01');
      expect(lines[2].trim(), '2,Triple Course Student,s2@test.com,222,"KPSC, EXAM PACKAGE, AIAPGET",Yearly,Active,2026-02-02');
      expect(lines[3].trim(), '3,Zero Course Student,s3@test.com,333,None,Free,Pending,2026-03-03');
    });
  });
}
