import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/admin/screens/students/model/student_model.dart';
import 'package:homeopathy/admin/screens/students/provider/student_provider.dart';
import 'package:homeopathy/admin/screens/students/widgets/student_table.dart';
import 'package:homeopathy/models/course_model.dart';
import 'package:provider/provider.dart';

class MockStudentProvider extends StudentProvider {
  final List<CourseModel> _dummyCourses;
  MockStudentProvider([this._dummyCourses = const []]);

  @override
  List<CourseModel> get courseOptions => _dummyCourses;

  @override
  Future<void> loadCourseOptions({bool forceRefresh = false}) async {}

  @override
  String displayCoursesFor(StudentModel student, {String emptyValue = '—'}) {
    return student.course.isNotEmpty ? student.course : emptyValue;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final studentWithCollege = StudentModel(
    id: 'std_001',
    name: 'Dr. Jane Watson',
    email: 'jane@example.com',
    phone: '9876543210',
    qualification: 'BHMS',
    collegeName: 'National Homeopathic Medical College',
    course: 'KPSC Coaching',
    subscription: 'Monthly',
    status: 'Active',
  );

  final studentWithoutCollege = StudentModel(
    id: 'std_002',
    name: 'Dr. John Watson',
    email: 'john@example.com',
    phone: '9123456780',
    qualification: 'MD (Homeopathy)',
    collegeName: null,
    course: 'AIAPGET Advanced',
    subscription: 'Quarterly',
    status: 'Pending',
  );

  final studentWithEmptyCollege = StudentModel(
    id: 'std_003',
    name: 'Dr. Alice Holmes',
    email: 'alice@example.com',
    phone: '9988776655',
    qualification: 'BHMS',
    collegeName: '   ',
    course: 'Research Package',
    subscription: 'Yearly',
    status: 'Active',
  );

  Widget createWidget(List<StudentModel> students) {
    final provider = MockStudentProvider();
    return MaterialApp(
      home: ChangeNotifierProvider<StudentProvider>.value(
        value: provider,
        child: Scaffold(
          body: SizedBox(
            width: 1920,
            height: 1080,
            child: StudentTable(
              students: students,
              onEdit: (_) {},
              onDelete: (_) {},
              onClearFilters: () {},
            ),
          ),
        ),
      ),
    );
  }

  group('Student Table - College Name Column Audit & Verification Tests', () {
    testWidgets('Displays College Name column header in Students table', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(createWidget([studentWithCollege]));
      await tester.pumpAndSettle();

      expect(find.text('College Name'), findsOneWidget);
      expect(find.text('Qualification'), findsOneWidget);
      expect(find.text('Courses'), findsOneWidget);
    });

    testWidgets('Renders populated College Name for student record', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(createWidget([studentWithCollege]));
      await tester.pumpAndSettle();

      expect(find.text('National Homeopathic Medical College'), findsOneWidget);
      expect(find.text('Dr. Jane Watson'), findsOneWidget);
    });

    testWidgets('Renders fallback "—" when College Name is missing (older record)', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(createWidget([studentWithoutCollege]));
      await tester.pumpAndSettle();

      expect(find.text('Dr. John Watson'), findsOneWidget);
      // Fallback dash for missing college name is present
      expect(find.text('—'), findsWidgets);
    });

    testWidgets('Renders fallback "—" when College Name is empty string', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(createWidget([studentWithEmptyCollege]));
      await tester.pumpAndSettle();

      expect(find.text('Dr. Alice Holmes'), findsOneWidget);
      expect(find.text('—'), findsWidgets);
    });

    test('StudentModel.fromJson correctly parses diverse backend College Name keys', () {
      // 1. Standard camelCase collegeName
      final m1 = StudentModel.fromJson({
        'id': '1',
        'name': 'A',
        'collegeName': 'Government Medical College',
      });
      expect(m1.collegeName, 'Government Medical College');
      expect(m1.college, 'Government Medical College');

      // 2. snake_case college_name
      final m2 = StudentModel.fromJson({
        'id': '2',
        'name': 'B',
        'college_name': 'Fr. Muller Homeopathic College',
      });
      expect(m2.collegeName, 'Fr. Muller Homeopathic College');
      expect(m2.college, 'Fr. Muller Homeopathic College');

      // 3. Short alias college
      final m3 = StudentModel.fromJson({
        'id': '3',
        'name': 'C',
        'college': 'Nehru Homeopathic Medical College',
      });
      expect(m3.collegeName, 'Nehru Homeopathic Medical College');
      expect(m3.college, 'Nehru Homeopathic Medical College');

      // 4. institution / institutionName alias
      final m4 = StudentModel.fromJson({
        'id': '4',
        'name': 'D',
        'institution': 'Calcutta Homeopathic Medical College',
      });
      expect(m4.collegeName, 'Calcutta Homeopathic Medical College');

      // 5. Missing / null
      final m5 = StudentModel.fromJson({
        'id': '5',
        'name': 'E',
      });
      expect(m5.collegeName, isNull);
      expect(m5.college, '');

      // 6. 'null' string
      final m6 = StudentModel.fromJson({
        'id': '6',
        'name': 'F',
        'collegeName': 'null',
      });
      expect(m6.collegeName, isNull);
    });
  });
}

