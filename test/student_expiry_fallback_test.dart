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

class _StubCourseApiService extends CourseApiService {
  @override
  Future<List<CourseModel>> getCourses({
    int? page,
    int? limit,
    String? search,
    String? status,
    String? category,
    bool? all,
  }) async {
    return const [];
  }
}

class _StubStudentApiService extends StudentApiService {
  final List<StudentModel> dataset;
  _StubStudentApiService(this.dataset);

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
  setUp(() {
    SubscriptionUiStore.instance.resetForTesting();
  });

  group('Fallback expiry-date calculation in SubscriptionUiStore', () {
    test('maps Monthly, Quarterly, Half Yearly, and Yearly from start/joined date when expiryDate is missing', () {
      final monthly = StudentModel.fromJson({
        'id': 'exp-1',
        'name': 'Monthly Student',
        'email': 'm@wca.edu',
        'subscription': {
          'status': 'Active',
          'type': 'Monthly',
          'start_date': '2026-11-22T00:00:00',
        },
        'account_status': 'Approved',
      });
      final quarterly = StudentModel.fromJson({
        'id': 'exp-2',
        'name': 'Quarterly Student',
        'email': 'q@wca.edu',
        'subscription': {
          'status': 'Active',
          'type': 'Quarterly',
          'joined_date': '2026-09-22T00:00:00',
        },
        'account_status': 'Approved',
      });
      final halfYearly = StudentModel.fromJson({
        'id': 'exp-3',
        'name': 'Half Yearly Student',
        'email': 'h@wca.edu',
        'subscription': {
          'status': 'Active',
          'type': 'Half Yearly',
          'start_date': '2026-06-22T00:00:00',
        },
        'account_status': 'Approved',
      });
      final yearly = StudentModel.fromJson({
        'id': 'exp-4',
        'name': 'Yearly Student',
        'email': 'y@wca.edu',
        'subscription': {
          'status': 'Active',
          'type': 'Yearly',
          'start_date': '2025-12-22T00:00:00',
        },
        'account_status': 'Approved',
      });

      for (final s in [monthly, quarterly, halfYearly, yearly]) {
        final subUi = SubscriptionUiStore.instance.resolveForStudent(s);
        expect(subUi.expiryDate, DateTime(2026, 12, 22), reason: 'Failed for ${s.name}');
        expect(SubscriptionDateHelper.formatShort(subUi.expiryDate), '22 Dec 2026');
        expect(subUi.isExpiryDerived, isTrue);
        expect(subUi.expiryDerivedTooltip, contains('Estimated from start date'));
      }
    });

    test('falls back to createdAt when startDate and joinedDate are absent', () {
      final student = StudentModel.fromJson({
        'id': 'exp-created',
        'name': 'CreatedAt Fallback',
        'email': 'created@wca.edu',
        'created_at': '2025-12-22T10:15:00',
        'subscription': {
          'status': 'Active',
          'type': 'Yearly',
        },
        'account_status': 'Approved',
      });

      final subUi = SubscriptionUiStore.instance.resolveForStudent(student);
      expect(subUi.expiryDate, DateTime(2026, 12, 22));
      expect(SubscriptionDateHelper.formatShort(subUi.expiryDate), '22 Dec 2026');
      expect(subUi.isExpiryDerived, isTrue);
      expect(subUi.expiryDerivedTooltip, contains('Estimated from created date'));
    });

    test('supports custom durationDays when provided on subscription or student payload', () {
      final student = StudentModel.fromJson({
        'id': 'exp-days',
        'name': 'Custom Days Student',
        'email': 'days@wca.edu',
        'subscription': {
          'status': 'Active',
          'type': 'Quarterly',
          'start_date': '2026-11-07T00:00:00',
          'duration_days': 45,
        },
        'account_status': 'Approved',
      });

      final subUi = SubscriptionUiStore.instance.resolveForStudent(student);
      expect(student.subscriptionDetails.durationDays, 45);
      expect(subUi.expiryDate, DateTime(2026, 12, 22));
      expect(subUi.isExpiryDerived, isTrue);
      expect(subUi.expiryDerivedTooltip, contains('45 days'));
    });

    test('prefers explicit API expiryDate over fallback and does not mark it derived', () {
      final student = StudentModel.fromJson({
        'id': 'exp-api',
        'name': 'Explicit Expiry Student',
        'email': 'api@wca.edu',
        'subscription': {
          'status': 'Active',
          'type': 'Quarterly',
          'start_date': '2026-09-22T00:00:00',
          'expiry_date': '2027-01-15T00:00:00',
        },
        'account_status': 'Approved',
      });

      final subUi = SubscriptionUiStore.instance.resolveForStudent(student);
      expect(SubscriptionDateHelper.formatShort(subUi.expiryDate), '15 Jan 2027');
      expect(subUi.isExpiryDerived, isFalse);
      expect(subUi.expiryDerivedTooltip, isNull);
    });

    test('keeps No Plan and No Subscription rows returning null expiryDate', () {
      final noPlan = StudentModel.fromJson({
        'id': 'exp-noplan',
        'name': 'No Plan Student',
        'email': 'noplan@wca.edu',
        'created_at': '2026-01-10T00:00:00',
        'subscription': {
          'status': 'No Subscription',
          'type': 'None',
          'duration_days': 30,
        },
        'account_status': 'Pending',
      });
      final noSubWithPlan = StudentModel.fromJson({
        'id': 'exp-nosub',
        'name': 'No Sub Student',
        'email': 'nosub@wca.edu',
        'created_at': '2026-01-10T00:00:00',
        'subscription': {
          'status': 'No Subscription',
          'type': 'Quarterly',
        },
        'account_status': 'Pending',
      });

      for (final s in [noPlan, noSubWithPlan]) {
        final subUi = SubscriptionUiStore.instance.resolveForStudent(s);
        expect(subUi.expiryDate, isNull);
        expect(SubscriptionDateHelper.formatShort(subUi.expiryDate), '-');
        expect(subUi.isExpiryDerived, isFalse);
      }
    });
  });

  group('Students table widget renders fallback expiry and tooltip indicator', () {
    testWidgets('shows formatted derived expiry date with tooltip indicator, while keeping No Plan as "-"', (tester) async {
      tester.view.physicalSize = const Size(2200, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final dataset = [
        StudentModel.fromJson({
          'id': 'row-derived',
          'name': 'Derived Expiry Row',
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
        StudentModel.fromJson({
          'id': 'row-explicit',
          'name': 'Explicit Expiry Row',
          'email': 'explicit@wca.edu',
          'course': 'KPSC',
          'subscription': {
            'status': 'Active',
            'type': 'Yearly',
            'start_date': '2026-01-15T00:00:00',
            'expiry_date': '2027-01-15T00:00:00',
          },
          'account_status': 'Approved',
          'is_approved': true,
        }),
        StudentModel.fromJson({
          'id': 'row-noplan',
          'name': 'No Plan Row',
          'email': 'none@wca.edu',
          'course': 'KPSC',
          'created_at': '2026-05-01T00:00:00',
          'subscription': {
            'status': 'No Subscription',
            'type': 'None',
          },
          'account_status': 'Pending',
          'is_approved': false,
        }),
      ];

      final provider = StudentProvider(
        apiService: _StubStudentApiService(dataset),
        courseApiService: _StubCourseApiService(),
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

      // Derived expiry date formatted as d MMM y with tooltip indicator
      expect(find.text('22 Dec 2026'), findsOneWidget);
      expect(
        find.byTooltip('Estimated from start date (22 Sep 2026) + 3 months (Quarterly)'),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.info_outline), findsOneWidget);

      // Explicit API expiry date shown normally
      expect(find.text('15 Jan 2027'), findsOneWidget);

      // No Plan row continues showing '-'
      expect(find.text('-'), findsWidgets);

      expect(tester.takeException(), isNull);
    });
  });
}
