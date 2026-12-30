import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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
  final List<CourseModel> courses;
  _MockCourseApiService(this.courses);

  @override
  Future<List<CourseModel>> getCourses({
    int? page,
    int? limit,
    String? search,
    String? status,
    String? category,
    bool? all,
  }) async {
    return courses;
  }
}

class _RecordedFetch {
  final int page;
  final int limit;
  final String? search;
  final String? course;
  final String? status;
  const _RecordedFetch({
    required this.page,
    required this.limit,
    this.search,
    this.course,
    this.status,
  });
}

class _MockStudentApiService extends StudentApiService {
  final List<StudentModel> allDataset;
  final List<CourseModel> courseCatalog;
  final List<_RecordedFetch> recordedCalls = [];

  _MockStudentApiService(this.allDataset, [this.courseCatalog = const []]);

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
    recordedCalls.add(
      _RecordedFetch(
        page: page,
        limit: limit,
        search: search,
        course: course ?? courseId,
        status: status,
      ),
    );

    Iterable<StudentModel> matches = allDataset;
    if (search != null && search.trim().isNotEmpty) {
      final q = search.trim().toLowerCase();
      matches = matches.where(
        (s) =>
            s.name.toLowerCase().contains(q) ||
            s.email.toLowerCase().contains(q),
      );
    }

    final cParam = (courseId ?? course)?.trim();
    if (cParam != null && cParam.isNotEmpty) {
      final cLower = cParam.toLowerCase();
      final matchedCourse = courseCatalog
          .where(
            (c) =>
                c.id.toLowerCase() == cLower || c.title.toLowerCase() == cLower,
          )
          .firstOrNull;
      final titleLower = matchedCourse?.title.trim().toLowerCase();

      matches = matches.where((s) {
        bool matchesVal(String v) {
          final lower = v.trim().toLowerCase();
          if (lower == cLower) return true;
          if (titleLower != null && lower == titleLower) return true;
          return false;
        }

        return s.courseIds.any(matchesVal) ||
            s.enrolledCourses.any(
              (ec) => matchesVal(ec.id) || matchesVal(ec.title),
            ) ||
            matchesVal(s.course);
      });
    }

    // Mirror backend StudentController: status filters Student.status ONLY,
    // NOT accountStatus ('Approved'/'Rejected'). Sending status=Approved here
    // would return 0 rows!
    if (status != null && status.trim().isNotEmpty) {
      final stLower = status.trim().toLowerCase();
      matches = matches.where(
        (s) => s.subscriptionDetails.status.toLowerCase() == stLower,
      );
    }

    final list = matches.toList();
    final total = list.length;
    final totalPages = total == 0 ? 1 : (total / limit).ceil();
    final start = ((page - 1) * limit).clamp(0, total);
    final end = (start + limit).clamp(0, total);
    final slice = list.sublist(start, end);

    return api_pag.PaginatedResponse<StudentModel>(
      data: slice,
      pagination: api_pag.PaginationMeta(
        page: page,
        limit: limit,
        total: total,
        totalPages: totalPages,
      ),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final courseCatalog = [
    const CourseModel(
      id: 'CRS-KPSC',
      title: 'KPSC',
      instructor: 'Dr. A',
      price: 4000,
      students: 10,
      status: 'Published',
      description: 'KPSC Prep',
      image: '',
    ),
    const CourseModel(
      id: 'CRS-AIAPGET',
      title: 'AIAPGET',
      instructor: 'Dr. B',
      price: 5000,
      students: 15,
      status: 'Published',
      description: 'AIAPGET Prep',
      image: '',
    ),
  ];

  List<StudentModel> buildRealisticDataset() {
    final now = DateTime.now();
    return [
      // 1. Approved, Active Quarterly, KPSC only
      StudentModel.fromJson({
        'id': 'st-1',
        'name': 'Asha Approved Quarterly',
        'email': 'asha@wca.edu',
        'phone': '9000000001',
        'enrolled_courses': [
          {'id': 'CRS-KPSC', 'title': 'KPSC'},
        ],
        'courseIds': ['CRS-KPSC'],
        'subscription': {
          'status': 'Active',
          'type': 'Quarterly',
          'start_date': now.subtract(const Duration(days: 15)).toIso8601String(),
          'expiry_date': now.add(const Duration(days: 75)).toIso8601String(),
        },
        'account_status': 'Approved',
        'is_approved': true,
      }),
      // 2. Approved, Expiring Soon Yearly (caps/whitespace alias), multi-course (KPSC + AIAPGET)
      StudentModel.fromJson({
        'id': 'st-2',
        'name': 'Bala Approved MultiCourse',
        'email': 'bala@wca.edu',
        'phone': '9000000002',
        'enrolled_courses': [
          {'id': 'CRS-KPSC', 'title': 'KPSC'},
          {'id': 'CRS-AIAPGET', 'title': 'AIAPGET'},
        ],
        'courseIds': ['CRS-KPSC', 'CRS-AIAPGET'],
        'subscription': {
          'status': 'Expiring Soon',
          'type': ' yearly ',
          'start_date': now.subtract(const Duration(days: 360)).toIso8601String(),
          'expiry_date': now.add(const Duration(days: 5)).toIso8601String(),
        },
        'account_status': 'Approved',
        'is_approved': true,
      }),
      // 3. Pending approval BUT Active Half Yearly (proves approval != subscription status)
      StudentModel.fromJson({
        'id': 'st-3',
        'name': 'Chitra Pending ActiveSub',
        'email': 'chitra@wca.edu',
        'phone': '9000000003',
        'enrolled_courses': [
          {'id': 'CRS-AIAPGET', 'title': 'AIAPGET'},
        ],
        'courseIds': ['CRS-AIAPGET'],
        'subscription': {
          'status': 'Active',
          'type': 'half_yearly',
          'start_date': now.subtract(const Duration(days: 10)).toIso8601String(),
          'expiry_date': now.add(const Duration(days: 170)).toIso8601String(),
        },
        'account_status': 'Pending',
        'is_approved': false,
      }),
      // 4. Approved, Expired Half Yearly, KPSC
      StudentModel.fromJson({
        'id': 'st-4',
        'name': 'Deepak Approved Expired',
        'email': 'deepak@wca.edu',
        'phone': '9000000004',
        'enrolled_courses': [
          {'id': 'CRS-KPSC', 'title': 'KPSC'},
        ],
        'courseIds': ['CRS-KPSC'],
        'subscription': {
          'status': 'Expired',
          'type': 'Half Yearly',
          'start_date': now.subtract(const Duration(days: 200)).toIso8601String(),
          'expiry_date': now.subtract(const Duration(days: 20)).toIso8601String(),
        },
        'account_status': 'Approved',
        'is_approved': true,
      }),
      // 5. Rejected, Free / No Subscription, AIAPGET
      StudentModel.fromJson({
        'id': 'st-5',
        'name': 'Esha Rejected NoSub',
        'email': 'esha@wca.edu',
        'phone': '9000000005',
        'enrolled_courses': [
          {'id': 'CRS-AIAPGET', 'title': 'AIAPGET'},
        ],
        'courseIds': ['CRS-AIAPGET'],
        'subscription': {
          'status': 'Inactive',
          'type': 'Free',
        },
        'account_status': 'Rejected',
        'is_approved': false,
      }),
      // 6. Approved, missing subscription object -> No Plan / No Subscription
      StudentModel.fromJson({
        'id': 'st-6',
        'name': 'Farhan Approved NoPlan',
        'email': 'farhan@wca.edu',
        'phone': '9000000006',
        'course': 'KPSC',
        'account_status': 'Approved',
        'is_approved': true,
      }),
    ];
  }

  setUp(() {
    SubscriptionUiStore.instance.resetForTesting();
  });

  group('Model parsing & SubscriptionUiStore separation', () {
    test('does not default missing API subscription to VIP/Yearly or derive status from approval', () {
      final dataset = buildRealisticDataset();
      final pendingWithActive = dataset[2];
      final approvedNoPlan = dataset[5];

      expect(SubscriptionUiStore.studentApprovalStatus(pendingWithActive), 'Pending');
      final subPending = SubscriptionUiStore.instance.resolveForStudent(pendingWithActive);
      expect(subPending.plan, 'Half Yearly');
      expect(subPending.subscriptionStatus, 'Active');

      expect(SubscriptionUiStore.studentApprovalStatus(approvedNoPlan), 'Approved');
      final subNoPlan = SubscriptionUiStore.instance.resolveForStudent(approvedNoPlan);
      expect(subNoPlan.plan, 'No Plan');
      expect(subNoPlan.subscriptionStatus, 'No Subscription');
    });

    test('normalizes whitespace, underscores, and aliases for Subscription Plan', () {
      expect(SubscriptionPlanSpec.normalizePlanForFilter('  quarterly '), 'Quarterly');
      expect(SubscriptionPlanSpec.normalizePlanForFilter('half_yearly'), 'Half Yearly');
      expect(SubscriptionPlanSpec.normalizePlanForFilter('HALF-YEARLY'), 'Half Yearly');
      expect(SubscriptionPlanSpec.normalizePlanForFilter('Annual'), 'Yearly');
      expect(SubscriptionPlanSpec.normalizePlanForFilter('Free'), 'No Plan');
      expect(SubscriptionPlanSpec.normalizePlanForFilter('None'), 'No Plan');
      expect(SubscriptionPlanSpec.normalizePlanForFilter(''), 'No Plan');
    });
  });

  group('StudentProvider filtering across all filters & combinations', () {
    late _MockStudentApiService api;
    late StudentProvider provider;

    setUp(() async {
      api = _MockStudentApiService(buildRealisticDataset(), courseCatalog);
      provider = StudentProvider(
        apiService: api,
        courseApiService: _MockCourseApiService(courseCatalog),
        autoFetch: false,
      );
      await provider.loadCourseOptions();
      await provider.fetchStudents();
    });

    test('1. All Courses excludes Pending students and returns all 5 Approved/Rejected students', () {
      expect(provider.filteredDisplayStudents.length, 5);
      expect(provider.effectiveTotalStudents, 5);
      expect(
        provider.filteredDisplayStudents.map((s) => s.id).toSet(),
        {'st-1', 'st-2', 'st-4', 'st-5', 'st-6'},
      );
    });

    test('2. Course filter returns single-course and multi-course enrolled non-pending students accurately', () async {
      provider.filterCourse('CRS-KPSC');
      await Future<void>.delayed(Duration.zero);
      expect(
        provider.filteredDisplayStudents.map((s) => s.id).toSet(),
        {'st-1', 'st-2', 'st-4', 'st-6'},
      );

      provider.filterCourse('CRS-AIAPGET');
      await Future<void>.delayed(Duration.zero);
      expect(
        provider.filteredDisplayStudents.map((s) => s.id).toSet(),
        {'st-2', 'st-5'},
      );

      provider.filterCourse('All Courses');
      await Future<void>.delayed(Duration.zero);
      expect(provider.filteredDisplayStudents.length, 5);
    });

    test('3. Student Approval Status filters Approved/Rejected without leaking Pending rows or sending status=Approved to backend', () async {
      api.recordedCalls.clear();
      provider.filterStatus('Approved');
      await Future<void>.delayed(Duration.zero);

      expect(
        provider.filteredDisplayStudents.map((s) => s.id).toSet(),
        {'st-1', 'st-2', 'st-4', 'st-6'},
      );
      expect(provider.effectiveTotalStudents, 4);
      expect(api.recordedCalls.every((c) => c.status == null), isTrue);

      provider.filterStatus('Pending');
      await Future<void>.delayed(Duration.zero);
      expect(provider.filteredDisplayStudents, isEmpty);

      provider.filterStatus('Rejected');
      await Future<void>.delayed(Duration.zero);
      expect(provider.filteredDisplayStudents.map((s) => s.id).toList(), ['st-5']);
    });

    test('4. Subscription Status filters Active, Expiring Soon, Expired, and No Subscription accurately without Pending leakage', () async {
      provider.filterSubscriptionStatus('Active');
      await Future<void>.delayed(Duration.zero);
      expect(
        provider.filteredDisplayStudents.map((s) => s.id).toSet(),
        {'st-1'},
      );

      provider.filterSubscriptionStatus('Expiring Soon');
      await Future<void>.delayed(Duration.zero);
      expect(provider.filteredDisplayStudents.map((s) => s.id).toList(), ['st-2']);

      provider.filterSubscriptionStatus('Expired');
      await Future<void>.delayed(Duration.zero);
      expect(provider.filteredDisplayStudents.map((s) => s.id).toList(), ['st-4']);

      provider.filterSubscriptionStatus('No Subscription');
      await Future<void>.delayed(Duration.zero);
      expect(
        provider.filteredDisplayStudents.map((s) => s.id).toSet(),
        {'st-5', 'st-6'},
      );
    });

    test('5. Subscription Plan filters Quarterly, Half Yearly, Yearly, and No Plan accurately without Pending leakage', () async {
      provider.filterSubscriptionPlan('Quarterly');
      await Future<void>.delayed(Duration.zero);
      expect(provider.filteredDisplayStudents.map((s) => s.id).toList(), ['st-1']);

      provider.filterSubscriptionPlan('Half Yearly');
      await Future<void>.delayed(Duration.zero);
      expect(
        provider.filteredDisplayStudents.map((s) => s.id).toSet(),
        {'st-4'},
      );

      provider.filterSubscriptionPlan('Yearly');
      await Future<void>.delayed(Duration.zero);
      expect(provider.filteredDisplayStudents.map((s) => s.id).toList(), ['st-2']);

      provider.filterSubscriptionPlan('No Plan');
      await Future<void>.delayed(Duration.zero);
      expect(
        provider.filteredDisplayStudents.map((s) => s.id).toSet(),
        {'st-5', 'st-6'},
      );
    });

    test('6. Combined filters AND all conditions cleanly and resetFilters restores all non-pending students', () async {
      provider.filterCourse('CRS-KPSC');
      await Future<void>.delayed(Duration.zero);
      provider.filterStatus('Approved');
      provider.filterSubscriptionPlan('Half Yearly');
      provider.filterSubscriptionStatus('Expired');
      await Future<void>.delayed(Duration.zero);

      expect(provider.filteredDisplayStudents.map((s) => s.id).toList(), ['st-4']);
      expect(provider.effectiveTotalStudents, 1);

      provider.resetFilters();
      await Future<void>.delayed(Duration.zero);
      expect(provider.filteredDisplayStudents.length, 5);
      expect(provider.effectiveTotalStudents, 5);
    });

    test('7. Multi-page dataset fetches all pages so Pending rows are excluded and page-2 Approved rows appear immediately', () async {
      // 25 students: 24 Pending/Free first, 1 Approved/Quarterly last (on page 2 at limit=20)
      final largeDataset = List.generate(24, (i) {
        return StudentModel.fromJson({
          'id': 'p-$i',
          'name': 'Pending Student $i',
          'email': 'pending$i@wca.edu',
          'subscription': {'status': 'Pending', 'type': 'Free'},
          'account_status': 'Pending',
          'is_approved': false,
        });
      })
        ..add(
          StudentModel.fromJson({
            'id': 'approved-page2',
            'name': 'Approved On Page 2',
            'email': 'page2@wca.edu',
            'subscription': {'status': 'Active', 'type': 'Quarterly'},
            'account_status': 'Approved',
            'is_approved': true,
          }),
        );

      final pagedApi = _MockStudentApiService(largeDataset, courseCatalog);
      final pagedProvider = StudentProvider(
        apiService: pagedApi,
        courseApiService: _MockCourseApiService(courseCatalog),
        autoFetch: false,
      );
      await pagedProvider.fetchStudents();
      expect(pagedProvider.filteredDisplayStudents.length, 1);
      expect(pagedProvider.filteredDisplayStudents.first.id, 'approved-page2');
      expect(pagedProvider.effectiveTotalStudents, 1);
      expect(pagedProvider.effectiveTotalPages, 1);
    });
  });

  group('Students Page UI filter dropdowns & pagination integration', () {
    testWidgets('SearchFilterBar + StudentBody exclude Pending rows, support Approved/Rejected filters, and update pagination counts cleanly', (tester) async {
      tester.view.physicalSize = const Size(2200, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final api = _MockStudentApiService(buildRealisticDataset(), courseCatalog);
      final provider = StudentProvider(
        apiService: api,
        courseApiService: _MockCourseApiService(courseCatalog),
        autoFetch: false,
      );
      await provider.loadCourseOptions();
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

      expect(find.text('Showing 1 to 5 of 5 entries'), findsOneWidget);
      expect(find.text('Asha Approved Quarterly'), findsOneWidget);
      expect(find.text('Chitra Pending ActiveSub'), findsNothing);

      // Select Approval Status = Approved via UI dropdown (Pending option omitted)
      await tester.tap(find.byKey(const ValueKey('approval_All Status')));
      await tester.pumpAndSettle();
      expect(find.text('Pending'), findsNothing);
      await tester.tap(find.text('Approved').last);
      await tester.pumpAndSettle();

      expect(find.text('Showing 1 to 4 of 4 entries'), findsOneWidget);
      expect(find.text('Asha Approved Quarterly'), findsOneWidget);
      expect(find.text('Chitra Pending ActiveSub'), findsNothing);
      expect(find.text('Esha Rejected NoSub'), findsNothing);

      // Also select Subscription Plan = No Plan via UI dropdown
      await tester.tap(find.byKey(const ValueKey('sub_plan_All Plans')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('No Plan').last);
      await tester.pumpAndSettle();

      expect(find.text('Showing 1 to 1 of 1 entries'), findsOneWidget);
      expect(find.text('Farhan Approved NoPlan'), findsOneWidget);
      expect(find.text('Asha Approved Quarterly'), findsNothing);

      expect(tester.takeException(), isNull);
    });
  });
}
