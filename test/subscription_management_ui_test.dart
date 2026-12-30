import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/admin/screens/dashboard/widgets/subscription_overview_section.dart';
import 'package:homeopathy/admin/screens/notifications/notification_screen.dart';
import 'package:homeopathy/admin/screens/students/model/student_model.dart';
import 'package:homeopathy/admin/screens/students/provider/student_provider.dart';
import 'package:homeopathy/admin/screens/students/subscription/subscription_ui_models.dart';
import 'package:homeopathy/admin/screens/students/widgets/add_edit_student_dialog.dart';
import 'package:homeopathy/admin/screens/students/widgets/renew_subscription_dialog.dart';
import 'package:homeopathy/admin/screens/students/widgets/search_filter_bar.dart';
import 'package:homeopathy/admin/screens/students/widgets/student_table.dart';
import 'package:homeopathy/admin/screens/students/widgets/view_student_scores_dialog.dart';
import 'package:homeopathy/models/course_model.dart';
import 'package:provider/provider.dart';

class _TestStudentProvider extends StudentProvider {
  @override
  Future<void> fetchStudents({
    bool showLoading = true,
    int? page,
    bool force = false,
  }) async {}

  @override
  Future<void> loadCourseOptions({bool forceRefresh = false}) async {}

  @override
  List<CourseModel> get courseOptions => [
    CourseModel(
      id: 'crs-aiapget',
      title: 'AIAPGET',
      instructor: 'Faculty',
      price: 4999,
      duration: '6 Months',
      students: 10,
      status: 'Published',
      description: 'AIAPGET Prep',
      image: '',
    ),
  ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SubscriptionUiStore.instance.resetForTesting();
  });

  group('SubscriptionDateHelper & Renewal Scenarios', () {
    test('calculates Quarterly (3m), Half Yearly (6m), and Yearly (12m) expiry dates', () {
      final start = DateTime(2026, 12, 24);
      expect(
        SubscriptionDateHelper.calculateExpiryDate(start, 'Quarterly'),
        DateTime(2027, 3, 24),
      );
      expect(
        SubscriptionDateHelper.calculateExpiryDate(start, 'Half Yearly'),
        DateTime(2027, 6, 24),
      );
      expect(
        SubscriptionDateHelper.calculateExpiryDate(start, 'Yearly'),
        DateTime(2027, 12, 24),
      );
      expect(
        SubscriptionDateHelper.calculateExpiryDate(start, 'None'),
        isNull,
      );
    });

    test('Scenario 1 (Renewal Before Expiry): starts day after current expiry', () {
      final result = SubscriptionDateHelper.calculateRenewalDates(
        currentExpiry: DateTime(2027, 12, 24),
        renewalDate: DateTime(2027, 12, 20),
        newPlanName: 'Yearly',
      );

      expect(result.isBeforeExpiry, isTrue);
      expect(result.startDate, DateTime(2027, 12, 25));
      expect(result.expiryDate, DateTime(2028, 12, 25));
    });

    test('Scenario 2 (Renewal After Expiry): starts immediately on renewal date', () {
      final result = SubscriptionDateHelper.calculateRenewalDates(
        currentExpiry: DateTime(2026, 12, 24),
        renewalDate: DateTime(2026, 12, 28),
        newPlanName: 'Yearly',
      );

      expect(result.isBeforeExpiry, isFalse);
      expect(result.startDate, DateTime(2026, 12, 28));
      expect(result.expiryDate, DateTime(2027, 12, 28));
    });
  });

  group('Students Table & 3-Dropdown Filters UI', () {
    testWidgets(
      'displays enhanced subscription columns and keeps Subscription Status separate from Student Approval Status',
      (tester) async {
        tester.view.physicalSize = const Size(2200, 1080);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final provider = _TestStudentProvider()
          ..setSampleSubscriptionPreview(true);

        await tester.pumpWidget(
          MaterialApp(
            home: ChangeNotifierProvider<StudentProvider>.value(
              value: provider,
              child: Scaffold(
                body: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      SearchFilterBar(
                        onExportPressed: () {},
                        onAddStudentPressed: () {},
                      ),
                      const SizedBox(height: 16),
                      Expanded(
                        child: Consumer<StudentProvider>(
                          builder: (_, p, _) => StudentTable(
                            students: p.filteredDisplayStudents,
                            onEdit: (_) {},
                            onDelete: (_) {},
                            onClearFilters: p.resetFilters,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Columns
        expect(find.text('Subscription Plan'), findsWidgets);
        expect(find.text('Starting Date'), findsOneWidget);
        expect(find.text('Expiry Date'), findsOneWidget);
        expect(find.text('Subscription Status'), findsWidgets);
        expect(find.text('Student Approval Status'), findsWidgets);

        // Sample records
        expect(find.text('Ananya Krishna'), findsOneWidget);
        expect(find.text('Rahul P'), findsOneWidget);
        expect(find.text('Arjun M'), findsOneWidget);
        expect(find.text('Neha S'), findsOneWidget);
        expect(find.text('Active'), findsWidgets);
        expect(find.text('Expiring Soon'), findsWidgets);
        expect(find.text('Expired'), findsWidgets);
        expect(find.text('No Subscription'), findsWidgets);
        expect(find.text('Approved'), findsWidgets);
        expect(find.text('Pending'), findsWidgets);

        // Filter by Subscription Status = Expired -> Arjun M only
        provider.filterSubscriptionStatus('Expired');
        await tester.pumpAndSettle();
        expect(find.text('Arjun M'), findsOneWidget);
        expect(find.text('Ananya Krishna'), findsNothing);

        // Reset + Filter by Student Approval Status = Pending -> Neha S only
        provider.resetFilters();
        provider.filterStatus('Pending');
        await tester.pumpAndSettle();
        expect(find.text('Neha S'), findsOneWidget);
        expect(find.text('Rahul P'), findsNothing);

        // Reset + Filter by Subscription Plan = Quarterly -> Ananya Krishna only
        provider.resetFilters();
        provider.filterSubscriptionPlan('Quarterly');
        await tester.pumpAndSettle();
        expect(find.text('Ananya Krishna'), findsOneWidget);
        expect(find.text('Arjun M'), findsNothing);

        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Add Student Subscription Details UI', () {
    testWidgets(
      'displays Subscription Details section and auto-calculates expiry date by selected plan',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 960);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final provider = _TestStudentProvider();

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: AddEditStudentDialog(studentProvider: provider),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('add_student_subscription_section')),
          findsOneWidget,
        );
        expect(find.text('Subscription Details'), findsOneWidget);
        expect(find.text('Quarterly (3 Months)'), findsOneWidget);
        // Default 24 Dec 2026 -> 24 Mar 2027
        expect(find.text('24 Dec 2026'), findsOneWidget);
        expect(find.text('24 Mar 2027'), findsOneWidget);

        // Change plan to Yearly -> 24 Dec 2027
        await tester.ensureVisible(find.text('Quarterly (3 Months)'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Quarterly (3 Months)'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Yearly (12 Months)').last);
        await tester.pumpAndSettle();
        expect(find.text('24 Dec 2027'), findsOneWidget);

        // Change plan to None -> No Subscription & '-'
        await tester.ensureVisible(find.text('Yearly (12 Months)'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Yearly (12 Months)'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('None').last);
        await tester.pumpAndSettle();
        expect(find.text('No Subscription'), findsOneWidget);

        expect(tester.takeException(), isNull);
      },
    );
  });

  group('View Details Modal, Renew Modal & Renewal History', () {
    testWidgets(
      'renders Active subscription details, 3-row renewal history, and renews via RenewSubscriptionDialog',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 960);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final salma = StudentModel(
          id: 'salma-1',
          name: 'Dr. Salma Nazir T P',
          email: 'salma@whitecoat.edu',
          phone: '9876543210',
          qualification: 'BHMS',
          collegeName: 'GHMC Kozhikode',
          course: 'AIAPGET',
          subscription: 'Yearly',
          isApproved: true,
          accountStatus: 'Approved',
          status: 'Approved',
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ViewStudentScoresDialog(
                student: salma,
                loadDetailsOnInit: false,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('view_details_subscription_card')),
          findsOneWidget,
        );
        expect(find.text('12 Months'), findsOneWidget);
        expect(find.text('24 December 2026'), findsOneWidget);
        expect(find.text('24 December 2027'), findsOneWidget);
        expect(find.text('365 Days'), findsOneWidget);
        expect(find.text('Renew Subscription'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('view_details_renewal_history')),
          findsOneWidget,
        );
        expect(find.text('24 Mar 2026'), findsNWidgets(2));
        expect(find.text('26 Dec 2026'), findsOneWidget);
        expect(find.text('Paid'), findsNWidgets(3));

        // Open Renew Subscription modal
        await tester.tap(find.text('Renew Subscription'));
        await tester.pumpAndSettle();

        expect(find.text('A. Student Information'), findsOneWidget);
        expect(find.text('B. Current Subscription'), findsOneWidget);
        expect(find.text('C. Select New Plan'), findsOneWidget);
        expect(find.text('D. Renewal Dates'), findsOneWidget);
        expect(find.text('E. Payment Information'), findsOneWidget);

        // Pre-expiry renewal date default: 25 Dec 2027 -> 25 Dec 2028
        expect(find.text('25 December 2027'), findsOneWidget);
        expect(find.text('25 December 2028'), findsOneWidget);

        // Confirm renewal updates local history (3 -> 4 rows)
        await tester.tap(find.text('Confirm Renewal'));
        await tester.pump(const Duration(milliseconds: 700));
        await tester.pumpAndSettle();

        expect(find.text('Paid'), findsNWidgets(4));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'renders Expiring Soon, Expired, and No Subscription states accurately',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final student = StudentModel(
          id: 'st-states',
          name: 'State Student',
          email: 'state@whitecoat.edu',
          phone: '9000000000',
          course: 'KPSC',
          isApproved: true,
          accountStatus: 'Approved',
        );

        // 1. Expiring Soon (7 Days)
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ViewStudentScoresDialog(
                student: student,
                loadDetailsOnInit: false,
                subscriptionOverride: StudentSubscriptionUiData(
                  plan: 'Quarterly',
                  startDate: DateTime(2026, 9, 24),
                  expiryDate: DateTime(2026, 12, 31),
                  subscriptionStatus: 'Expiring Soon',
                  remainingDays: 7,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('7 Days'), findsOneWidget);
        expect(find.text('Renew Subscription'), findsOneWidget);

        // 2. Expired (0 Days)
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ViewStudentScoresDialog(
                student: student,
                loadDetailsOnInit: false,
                subscriptionOverride: StudentSubscriptionUiData(
                  plan: 'Half Yearly',
                  startDate: DateTime(2026, 6, 24),
                  expiryDate: DateTime(2026, 12, 24),
                  subscriptionStatus: 'Expired',
                  remainingDays: 0,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('0 Days'), findsOneWidget);
        expect(find.text('Renew Subscription'), findsOneWidget);

        // 3. No Subscription (clean empty state + no Renew button + empty history)
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ViewStudentScoresDialog(
                student: student,
                loadDetailsOnInit: false,
                subscriptionOverride: const StudentSubscriptionUiData(
                  plan: 'None',
                  startDate: null,
                  expiryDate: null,
                  subscriptionStatus: 'No Subscription',
                  remainingDays: 0,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('No Subscription'), findsWidgets);
        expect(find.text('No renewal history recorded yet.'), findsOneWidget);
        expect(find.text('Renew Subscription'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'RenewSubscriptionDialog demonstrates post-expiry Scenario 2 and Pending/Failed payment options',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 960);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final arjun = SubscriptionUiStore.sampleStudents[2];
        final expiredUi = SubscriptionUiStore.instance.resolveForStudent(arjun);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: RenewSubscriptionDialog(
                student: arjun,
                currentSubscription: expiredUi,
                initialRenewalDate: DateTime(2026, 12, 28),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Select Yearly plan -> 28 December 2026 (Renewal + New Start) -> 28 December 2027
        await tester.tap(find.text('Yearly'));
        await tester.pumpAndSettle();
        expect(find.text('28 December 2026'), findsNWidgets(2));
        expect(find.text('28 December 2027'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Admin Dashboard Subscription Overview & Notifications UI', () {
    testWidgets(
      'SubscriptionOverviewSection renders 4 stat cards, plan chart, and Expiring Soon list',
      (tester) async {
        tester.view.physicalSize = const Size(1400, 1100);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: SubscriptionOverviewSection(),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Subscription Overview'), findsOneWidget);
        expect(find.text('Active Subscriptions'), findsOneWidget);
        expect(find.text('245'), findsOneWidget);
        expect(find.text('Expiring Soon'), findsWidgets);
        expect(find.text('18'), findsOneWidget);
        expect(find.text('Expired Subscriptions'), findsOneWidget);
        expect(find.text('32'), findsOneWidget);
        expect(find.text('Pending Renewals'), findsOneWidget);
        expect(find.text('12'), findsOneWidget);

        expect(find.text('Subscription Distribution'), findsOneWidget);
        expect(find.text('Quarterly'), findsWidgets);
        expect(find.text('Half Yearly'), findsWidgets);
        expect(find.text('Yearly'), findsWidgets);

        expect(find.text('Expiring Soon Students'), findsOneWidget);
        expect(find.text('Rahul P'), findsOneWidget);
        expect(find.text('View Details'), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'NotificationScreen displays reminder/expiry/renewal alerts and handles Send Reminder',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(
          const MaterialApp(home: NotificationScreen()),
        );
        await tester.pumpAndSettle();

        expect(find.text('Subscription Notifications'), findsOneWidget);
        expect(
          find.text('Upcoming Expiry Reminder — 7 Days Remaining'),
          findsOneWidget,
        );
        expect(
          find.text('Upcoming Expiry Reminder — 3 Days Remaining'),
          findsOneWidget,
        );
        expect(
          find.text('Urgent Expiry Reminder — 1 Day Remaining'),
          findsOneWidget,
        );
        expect(find.text('Subscription Expired'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Subscription Renewed Successfully'),
          200,
        );
        expect(find.text('Subscription Renewed Successfully'), findsOneWidget);

        // Scroll back to top so reminder cards are visible and tap Send Reminder
        await tester.drag(find.byType(ListView), const Offset(0, 600));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Send Reminder').at(1));
        await tester.pumpAndSettle();

        expect(find.text('Reminder Sent'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
