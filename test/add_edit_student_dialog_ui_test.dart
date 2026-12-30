import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/admin/screens/students/model/student_model.dart';
import 'package:homeopathy/admin/screens/students/provider/student_provider.dart';
import 'package:homeopathy/admin/screens/students/widgets/add_edit_student_dialog.dart';
import 'package:homeopathy/models/course_model.dart';
import 'package:provider/provider.dart';

class FakeStudentProvider extends StudentProvider {
  final List<CourseModel> _fakeCourses;
  FakeStudentProvider([this._fakeCourses = const []]);

  @override
  List<CourseModel> get courseOptions => _fakeCourses;

  @override
  Future<void> loadCourseOptions({bool forceRefresh = false}) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final dummyCourses = [
    CourseModel(
      id: 'crs-1',
      title: 'BHMS Foundation',
      instructor: 'Dr. Test',
      price: 1500,
      duration: '6 Months',
      students: 10,
      status: 'Published',
      description: 'Foundation course',
      image: 'menu_book',
    ),
    CourseModel(
      id: 'crs-2',
      title: 'Materia Medica',
      instructor: 'Dr. Test 2',
      price: 2500,
      duration: '1 Year',
      students: 5,
      status: 'Published',
      description: 'Materia Medica course',
      image: 'menu_book',
    ),
  ];

  final existingStudent = StudentModel(
    id: 'std-101',
    name: 'Jane Doe',
    email: 'jane@example.com',
    phone: '9876543210',
    dateOfBirth: '15/08/1998',
    qualification: 'BHMS Intern',
    courseIds: ['crs-1'],
    subscription: 'Monthly',
    status: 'Active',
  );

  Widget createTestWidget({
    StudentModel? student,
    required StudentProvider provider,
  }) {
    return MaterialApp(
      home: ChangeNotifierProvider<StudentProvider>.value(
        value: provider,
        child: Scaffold(
          body: AddEditStudentDialog(
            student: student,
            studentProvider: provider,
          ),
        ),
      ),
    );
  }

  group('AddEditStudentDialog - College Name Field UI Tests', () {
    testWidgets('Add Student Dialog displays College Name field between Temporary Password and Courses', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final provider = FakeStudentProvider(dummyCourses);
      await tester.pumpWidget(createTestWidget(student: null, provider: provider));
      await tester.pumpAndSettle();

      // Title verification
      expect(find.text('Add New Student'), findsOneWidget);

      // Verify College Name label and placeholder
      expect(find.text('College Name'), findsOneWidget);
      expect(find.text('Enter college name'), findsOneWidget);
      expect(find.byIcon(Icons.account_balance_outlined), findsOneWidget);

      // Verify Temporary Password exists in Add mode
      expect(find.text('Temporary Password'), findsOneWidget);

      // Verify Courses section exists
      expect(find.text('Courses'), findsOneWidget);

      // Verify exact vertical placement order:
      // Temporary Password -> College Name -> Courses
      final passwordY = tester.getTopLeft(find.text('Temporary Password')).dy;
      final collegeY = tester.getTopLeft(find.text('College Name')).dy;
      final coursesY = tester.getTopLeft(find.text('Courses')).dy;

      expect(
        collegeY,
        greaterThan(passwordY),
        reason: 'College Name must be placed below Temporary Password',
      );
      expect(
        coursesY,
        greaterThan(collegeY),
        reason: 'Courses must be placed below College Name',
      );
    });

    testWidgets('Edit Student Dialog displays College Name field directly above Courses without Temporary Password', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final provider = FakeStudentProvider(dummyCourses);
      await tester.pumpWidget(createTestWidget(student: existingStudent, provider: provider));
      await tester.pumpAndSettle();

      // Title verification
      expect(find.text('Edit Student Details'), findsOneWidget);

      // Verify College Name label and placeholder
      expect(find.text('College Name'), findsOneWidget);
      expect(find.text('Enter college name'), findsOneWidget);
      expect(find.byIcon(Icons.account_balance_outlined), findsOneWidget);

      // Verify Temporary Password is NOT displayed in Edit mode
      expect(find.text('Temporary Password'), findsNothing);

      // Verify Courses section exists
      expect(find.text('Courses'), findsOneWidget);

      // Verify College Name is above Courses
      final collegeY = tester.getTopLeft(find.text('College Name')).dy;
      final coursesY = tester.getTopLeft(find.text('Courses')).dy;

      expect(
        coursesY,
        greaterThan(collegeY),
        reason: 'Courses must be placed below College Name in Edit mode',
      );
    });

    testWidgets('Allows typing in College Name and preserves form interaction', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final provider = FakeStudentProvider(dummyCourses);
      await tester.pumpWidget(createTestWidget(student: null, provider: provider));
      await tester.pumpAndSettle();

      final collegeInput = find.widgetWithText(TextFormField, 'Enter college name');
      expect(collegeInput, findsOneWidget);

      await tester.enterText(collegeInput, 'National Institute of Homeopathy');
      await tester.pump();

      expect(find.text('National Institute of Homeopathy'), findsOneWidget);

      // Cancel button functions properly
      final cancelButton = find.text('Cancel');
      expect(cancelButton, findsOneWidget);
    });

    testWidgets('Renders responsively on Desktop, Tablet, and Mobile widths', (
      WidgetTester tester,
    ) async {
      final provider = FakeStudentProvider(dummyCourses);

      final screenSizes = [
        const Size(1280, 800), // Desktop
        const Size(768, 1024), // Tablet
        const Size(375, 667),  // Mobile
      ];

      for (final size in screenSizes) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(createTestWidget(student: null, provider: provider));
        await tester.pumpAndSettle();

        expect(find.text('College Name'), findsOneWidget);
        expect(find.text('Enter college name'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      tester.view.resetPhysicalSize();
    });
  });

  group('AddEditStudentDialog - No Course-Scoped Batch Dropdown', () {
    testWidgets(
      'omits Batch dropdown while keeping Courses chips, Student Approval Status, and Subscription Details',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final provider = FakeStudentProvider(dummyCourses);
        await tester.pumpWidget(
          createTestWidget(student: existingStudent, provider: provider),
        );
        await tester.pumpAndSettle();

        expect(find.text('Batch'), findsNothing);
        expect(
          find.byWidgetPredicate(
            (w) =>
                w.key is ValueKey<String> &&
                (w.key as ValueKey<String>).value
                    .startsWith('student_batch_dropdown_'),
          ),
          findsNothing,
        );
        expect(find.text('Courses'), findsOneWidget);
        expect(find.widgetWithText(FilterChip, 'BHMS Foundation'), findsOneWidget);
        expect(find.text('Student Approval Status'), findsOneWidget);
        expect(find.text('Subscription Details'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
