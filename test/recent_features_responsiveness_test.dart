import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/admin/screens/courses/provider/course_provider.dart';
import 'package:homeopathy/admin/screens/courses/widgets/course_grid.dart';
import 'package:homeopathy/admin/screens/notifications/notification_screen.dart';
import 'package:homeopathy/admin/screens/students/model/student_model.dart';
import 'package:homeopathy/admin/screens/students/provider/student_provider.dart';
import 'package:homeopathy/admin/screens/students/student_body.dart';
import 'package:homeopathy/admin/screens/students/subscription/subscription_ui_models.dart';
import 'package:homeopathy/models/course_model.dart';
import 'package:homeopathy/models/pagination_meta.dart' as api_pag;
import 'package:homeopathy/services/course_api_service.dart';
import 'package:homeopathy/services/student_api_service.dart';
import 'package:provider/provider.dart';

class _MockCourseApiService extends CourseApiService {
  final List<CourseModel> items;
  _MockCourseApiService(this.items);

  @override
  Future<List<CourseModel>> getCourses({
    int? page,
    int? limit,
    String? search,
    String? status,
    String? category,
    bool? all,
  }) async {
    return items;
  }
}

class _TestCourseProvider extends CourseProvider {
  final List<CourseModel> _items;
  _TestCourseProvider(this._items);

  @override
  List<CourseModel> get courses => _items;

  @override
  bool get isLoading => false;

  @override
  int get totalCourses => _items.length;

  @override
  int? getKnownEnrollmentCount(String courseId) => 14;

  @override
  Future<void> fetchCourses({
    bool forceRefresh = false,
    int? page,
    int? limit,
    bool? showAll,
  }) async {}
}

class _MockStudentApiService extends StudentApiService {
  final List<StudentModel> dataset;
  _MockStudentApiService(this.dataset);

  @override
  Future<api_pag.PaginatedResponse<StudentModel>> fetchStudents({
    int page = 1,
    int limit = 20,
    String? search,
    String? course,
    String? courseId,
    String? status,
    bool forceRefresh = false,
  }) async {
    return api_pag.PaginatedResponse<StudentModel>(
      data: dataset,
      pagination: api_pag.PaginationMeta(
        total: dataset.length,
        page: page,
        limit: limit,
        totalPages: 1,
      ),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final sampleCourses = [
    const CourseModel(
      id: 'crs-1',
      title: 'KPSC Homeopathy PYQ Comprehensive Course',
      instructor: 'Dr. Aparna Nair',
      category: 'KPSC',
      price: 4999,
      duration: '~6 Months (Recorded + Live Q&A Sessions)',
      students: 120,
      status: 'Published',
      description: 'PYQ Course',
      image: '',
    ),
    const CourseModel(
      id: 'crs-2',
      title: 'AIAPGET Intensive Mastery Batch 2',
      instructor: 'Dr. Verma',
      category: 'AIAPGET',
      price: 6999,
      duration: '12 Months',
      students: 85,
      status: 'Draft',
      description: 'PG Course',
      image: '',
    ),
  ];

  setUp(() {
    SubscriptionUiStore.instance.resetForTesting();
  });

  group('Courses Catalog Grid responsiveness', () {
    for (final entry in <String, Size>{
      'phone_360x800': const Size(360, 800),
      'tablet_768x1024': const Size(768, 1024),
      'desktop_1280x800': const Size(1280, 800),
    }.entries) {
      testWidgets('CourseGrid + CourseCard render cleanly on ${entry.key}', (
        tester,
      ) async {
        tester.view.physicalSize = entry.value;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final provider = _TestCourseProvider(sampleCourses);

        await tester.pumpWidget(
          MaterialApp(
            home: ChangeNotifierProvider<CourseProvider>.value(
              value: provider,
              child: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: CourseGrid(courses: sampleCourses),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('KPSC Homeopathy PYQ Comprehensive Course'), findsOneWidget);
        expect(tester.getSize(find.widgetWithText(OutlinedButton, 'View').first).height, greaterThanOrEqualTo(44));
        expect(tester.getSize(find.widgetWithText(OutlinedButton, 'Edit').first).height, greaterThanOrEqualTo(44));
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('Students Table Rows & Notification Screen responsiveness', () {
    for (final entry in <String, ({Size size, bool keyboardOpen})>{
      'phone_360x800_keyboard': (size: const Size(360, 800), keyboardOpen: true),
      'tablet_768x1024': (size: const Size(768, 1024), keyboardOpen: false),
      'desktop_1280x800': (size: const Size(1280, 800), keyboardOpen: false),
    }.entries) {
      testWidgets(
        'StudentBody renders derived expiry rows cleanly on ${entry.key}',
        (tester) async {
          tester.view.physicalSize = entry.value.size;
          tester.view.devicePixelRatio = 1.0;
          if (entry.value.keyboardOpen) {
            tester.view.viewInsets = const FakeViewPadding(bottom: 300);
          }
          addTearDown(() {
            tester.view.resetViewInsets();
            tester.view.resetPhysicalSize();
          });

          final students = [
            StudentModel.fromJson({
              'id': 'st-r1',
              'name': 'Derived Row Student',
              'email': 'derived@wca.edu',
              'course': 'KPSC',
              'subscription': {
                'status': 'Active',
                'type': 'Quarterly',
                'start_date': '2026-09-22T00:00:00',
              },
              'account_status': 'Approved',
              'is_approved': true,
            }),
          ];

          final provider = StudentProvider(
            apiService: _MockStudentApiService(students),
            courseApiService: _MockCourseApiService(sampleCourses),
            autoFetch: false,
          );
          await provider.fetchStudents();

          await tester.pumpWidget(
            MaterialApp(
              home: ChangeNotifierProvider<StudentProvider>.value(
                value: provider,
                child: const Scaffold(body: StudentBody()),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Derived Row Student'), findsOneWidget);
          expect(find.text('22 Dec 2026'), findsOneWidget);
          expect(find.byIcon(Icons.info_outline), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }

    for (final entry in <String, ({Size size, bool keyboardOpen})>{
      'phone_360x800_keyboard': (size: const Size(360, 800), keyboardOpen: true),
      'tablet_768x1024': (size: const Size(768, 1024), keyboardOpen: false),
      'desktop_1280x800': (size: const Size(1280, 800), keyboardOpen: false),
    }.entries) {
      testWidgets(
        'NotificationScreen & Send Expiry Reminder dialog render cleanly on ${entry.key}',
        (tester) async {
          tester.view.physicalSize = entry.value.size;
          tester.view.devicePixelRatio = 1.0;
          if (entry.value.keyboardOpen) {
            tester.view.viewInsets = const FakeViewPadding(bottom: 300);
          }
          addTearDown(() {
            tester.view.resetViewInsets();
            tester.view.resetPhysicalSize();
          });

          await tester.pumpWidget(
            const MaterialApp(home: NotificationScreen()),
          );
          await tester.pumpAndSettle();

          expect(find.text('Subscription Notifications'), findsOneWidget);
          expect(find.text('Mark All Read'), findsOneWidget);
          expect(find.text('Send Reminder'), findsWidgets);

          final markAllBtn = find.widgetWithText(TextButton, 'Mark All Read');
          final sendHeaderBtn =
              find.widgetWithText(ElevatedButton, 'Send Reminder');
          expect(tester.getSize(markAllBtn).height, greaterThanOrEqualTo(44));
          expect(tester.getSize(sendHeaderBtn).height, greaterThanOrEqualTo(44));

          // Open Send Expiry Reminder dialog (also checks mobile + open keyboard)
          await tester.tap(sendHeaderBtn);
          await tester.pumpAndSettle();
          expect(find.text('Send Expiry Reminder'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }
  });
}
