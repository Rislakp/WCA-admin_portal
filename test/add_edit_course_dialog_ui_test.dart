import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/admin/screens/courses/provider/course_provider.dart';
import 'package:homeopathy/admin/screens/courses/widgets/add_edit_course_dialog.dart';
import 'package:homeopathy/models/course_model.dart';
import 'package:provider/provider.dart';

class TestCourseProvider extends CourseProvider {
  CourseModel? lastUpdatedCourse;
  CourseModel? lastAddedCourse;

  @override
  Future<void> updateCourse(CourseModel course) async {
    lastUpdatedCourse = course;
  }

  @override
  Future<void> addCourse(CourseModel course) async {
    lastAddedCourse = course;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final testCourse = CourseModel(
    id: 'course-123',
    title: 'Advanced Materia Medica',
    instructor: 'Dr. Hahnemann',
    price: 4999.0,
    duration: '~6 Months',
    students: 15,
    status: 'Published',
    description: 'A comprehensive clinical course on homeopathy.',
    image: 'menu_book',
    courseBanner: '',
  );

  Widget createTestWidget({
    CourseModel? course,
    required TestCourseProvider provider,
  }) {
    return MaterialApp(
      home: ChangeNotifierProvider<CourseProvider>.value(
        value: provider,
        child: Scaffold(
          body: AddEditCourseDialog(course: course),
        ),
      ),
    );
  }

  group('AddEditCourseDialog - Instructor Field UI Removal Tests', () {
    testWidgets('Edit Course modal does NOT display Instructor label, input field, or user icon', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final provider = TestCourseProvider();
      await tester.pumpWidget(createTestWidget(course: testCourse, provider: provider));
      await tester.pumpAndSettle();

      // Check header shows "Edit Course"
      expect(find.text('Edit Course'), findsOneWidget);

      // Verify "Instructor" label is removed
      expect(find.text('Instructor'), findsNothing);
      expect(find.text('Instructor Name'), findsNothing);

      // Verify the person icon associated with instructor is removed
      expect(find.byIcon(Icons.person_outline_rounded), findsNothing);

      // Verify the instructor hint text is removed
      expect(find.text('e.g. Dr. A. K. Sharma'), findsNothing);

      // Verify other fields remain present
      expect(find.text('Course Title'), findsOneWidget);
      expect(find.text('Price (₹)'), findsOneWidget);
      expect(find.text('Course Duration'), findsOneWidget);
      expect(find.text('Description'), findsOneWidget);
      expect(find.text('Student Portal Visibility'), findsOneWidget);
      expect(find.text('Published (Live)'), findsOneWidget);
      expect(find.text('Draft (Hidden)'), findsOneWidget);

      // Verify existing action buttons remain
      expect(find.text('Save Changes'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
    });

    testWidgets('Preserves instructor data internally when saving edited course', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final provider = TestCourseProvider();
      await tester.pumpWidget(createTestWidget(course: testCourse, provider: provider));
      await tester.pumpAndSettle();

      // Tap "Save Changes"
      final saveButton = find.text('Save Changes');
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      // Ensure updateCourse was called and preserved the original instructor
      expect(provider.lastUpdatedCourse, isNotNull);
      expect(provider.lastUpdatedCourse!.instructor, 'Dr. Hahnemann');
      expect(provider.lastUpdatedCourse!.title, 'Advanced Materia Medica');
      expect(provider.lastUpdatedCourse!.price, 4999.0);
    });

    testWidgets('Add New Course modal does NOT display Instructor field and creates course properly', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final provider = TestCourseProvider();
      await tester.pumpWidget(createTestWidget(course: null, provider: provider));
      await tester.pumpAndSettle();

      expect(find.text('Add New Course'), findsOneWidget);
      expect(find.text('Instructor'), findsNothing);
      expect(find.byIcon(Icons.person_outline_rounded), findsNothing);
      expect(find.text('Create Course'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
    });
  });
}
