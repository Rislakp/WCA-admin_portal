import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:homeopathy/admin/models/admin_menu_item.dart';
import 'package:homeopathy/admin/providers/admin_notification_provider.dart';
import 'package:homeopathy/admin/providers/drawer_provider.dart';
import 'package:homeopathy/admin/screens/queries/model/pending_query_models.dart';
import 'package:homeopathy/admin/screens/queries/provider/queries_provider.dart';
import 'package:homeopathy/admin/screens/queries/queries_screen.dart';
import 'package:homeopathy/admin/screens/students/model/student_model.dart';
import 'package:homeopathy/admin/screens/students/provider/student_provider.dart';
import 'package:homeopathy/admin/screens/students/subscription/subscription_ui_models.dart';
import 'package:homeopathy/admin/widgets/drawer/drawer_item.dart';
import 'package:homeopathy/admin/widgets/drawer/drawer_section.dart';
import 'package:homeopathy/models/course_model.dart';
import 'package:homeopathy/models/pagination_meta.dart' as api_pag;
import 'package:homeopathy/services/admin_notification_service.dart';
import 'package:homeopathy/services/course_api_service.dart';
import 'package:homeopathy/services/student_api_service.dart';
import 'package:provider/provider.dart';

class _StubCourseApiService extends CourseApiService {
  final List<CourseModel> items;
  _StubCourseApiService(this.items);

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

class _RecordedQueryRequest {
  final String? search;
  final int page;
  final int limit;
  const _RecordedQueryRequest({
    this.search,
    required this.page,
    required this.limit,
  });
}

class _StubQueryStudentApiService extends StudentApiService {
  List<Map<String, dynamic>> rawItems;
  final List<StudentModel> allDirectoryRecords = [];
  int totalPendingCount;
  int getCalls = 0;
  int updateCalls = 0;
  int approveCalls = 0;
  String? lastApprovedAccountStatus;
  StudentModel? lastUpdatedStudent;
  final List<_RecordedQueryRequest> queryRequests = [];
  Exception? errorToThrow;

  _StubQueryStudentApiService({
    required this.rawItems,
    required this.totalPendingCount,
  }) {
    for (final row in rawItems) {
      allDirectoryRecords.add(
        StudentModel.fromJson({
          ...row,
          'account_status': row['status'] ?? 'Pending',
          'is_approved': false,
        }),
      );
    }
  }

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
      data: List<StudentModel>.from(allDirectoryRecords),
      pagination: api_pag.PaginationMeta(
        page: page,
        limit: limit,
        total: allDirectoryRecords.length,
        totalPages: 1,
      ),
    );
  }

  @override
  Future<PendingQueriesResponse> fetchPendingQueryStudents({
    String? search,
    int page = 1,
    int limit = 20,
  }) async {
    getCalls++;
    queryRequests.add(
      _RecordedQueryRequest(search: search, page: page, limit: limit),
    );
    if (errorToThrow != null) {
      throw errorToThrow!;
    }

    Iterable<Map<String, dynamic>> matches = rawItems;
    final cleanSearch = search?.trim().toLowerCase() ?? '';
    if (cleanSearch.isNotEmpty) {
      matches = matches.where((item) {
        final name = (item['name'] ?? '').toString().toLowerCase();
        final email = (item['email'] ?? '').toString().toLowerCase();
        final phone = (item['phone'] ?? '').toString().toLowerCase();
        final college = (item['collegeName'] ?? '').toString().toLowerCase();
        return name.contains(cleanSearch) ||
            email.contains(cleanSearch) ||
            phone.contains(cleanSearch) ||
            college.contains(cleanSearch);
      });
    }

    final matchedList = matches.toList();
    final filteredTotal = matchedList.length;
    final totalPages = filteredTotal == 0 ? 1 : (filteredTotal / limit).ceil();
    final start = ((page - 1) * limit).clamp(0, filteredTotal);
    final end = (start + limit).clamp(0, filteredTotal);
    final pageSlice = matchedList.sublist(start, end);

    return PendingQueriesResponse.fromJson({
      'pendingCount': totalPendingCount,
      'filteredTotal': filteredTotal,
      'page': page,
      'limit': limit,
      'totalPages': totalPages,
      'items': pageSlice,
    });
  }

  @override
  Future<StudentModel?> getStudentById(String studentId) async {
    final idx = rawItems.indexWhere((e) => e['id'] == studentId);
    if (idx == -1) return null;
    final row = rawItems[idx];
    return StudentModel.fromJson({
      ...row,
      'dateOfBirth': row['dateOfBirth'] ?? '01/05/1998',
      'qualification': row['qualification'] ?? 'BHMS',
    });
  }

  @override
  Future<StudentModel> updateStudent(StudentModel student) async {
    updateCalls++;
    lastUpdatedStudent = student;
    final idx = rawItems.indexWhere((e) => e['id'] == student.id);
    if (idx != -1) {
      rawItems[idx] = {
        ...rawItems[idx],
        'name': student.name,
        'email': student.email,
        'phone': student.phone,
        'collegeName': student.college,
        'planName': student.subscription,
      };
    }
    return student;
  }

  @override
  Future<StudentModel> approveStudent(
    String studentId, {
    String? accountStatus,
  }) async {
    approveCalls++;
    lastApprovedAccountStatus = accountStatus;
    final beforeLen = rawItems.length;
    rawItems.removeWhere((e) => e['id'] == studentId);
    if (rawItems.length < beforeLen && totalPendingCount > 0) {
      totalPendingCount--;
    }
    final dirIdx = allDirectoryRecords.indexWhere((s) => s.id == studentId);
    if (dirIdx != -1) {
      allDirectoryRecords[dirIdx] = allDirectoryRecords[dirIdx].copyWith(
        isApproved: true,
        accountStatus: 'Approved',
        status: 'Approved',
      );
    }
    return StudentModel(
      id: studentId,
      name: '',
      email: '',
      phone: '',
      isApproved: true,
      accountStatus: 'Approved',
      status: 'Approved',
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final courseCatalog = [
    const CourseModel(
      id: 'crs-kpsc',
      title: 'KPSC',
      instructor: 'Dr. Nair',
      price: 4999,
      duration: '6 Months',
      students: 10,
      status: 'Published',
      description: 'KPSC',
      image: '',
    ),
    CourseModel(
      id: 'crs-kpsc-b2',
      title: 'KPSC — Batch 2',
      instructor: 'Dr. Nair',
      price: 5499,
      duration: '6 Months',
      students: 12,
      status: 'Published',
      description: 'KPSC Batch 2',
      image: '',
      sourceCourseId: 'crs-kpsc',
      batchTag: 'Batch 2',
      createdAt: DateTime(2027, 1, 1),
    ),
  ];

  List<Map<String, dynamic>> buildRawItems({int count = 2}) => [
        {
          'id': 'st-pending-1',
          'name': 'Neha Pending',
          'email': 'neha@wca.edu',
          'phone': '9000000002',
          'collegeName': 'WCA Homeo College',
          'courses': [
            {'id': 'crs-kpsc-b2', 'title': 'KPSC — Batch 2'},
          ],
          'courseNames': ['KPSC — Batch 2'],
          'planName': 'Quarterly',
          'status': 'Pending',
          'joinedAt': '2026-12-22T08:30:00.000Z',
        },
        {
          'id': 'st-pending-2',
          'name': 'Kiran Sharma',
          'email': 'kiran@wca.edu',
          'phone': '9000000003',
          'collegeName': 'National Homeo Institute',
          'courses': [
            {'id': 'crs-kpsc', 'title': 'KPSC'},
          ],
          'courseNames': ['KPSC'],
          'planName': 'Yearly',
          'status': 'Pending',
          'joinedAt': '2026-12-24T10:15:00.000Z',
        },
        for (int i = 3; i <= count; i++)
          {
            'id': 'st-pending-$i',
            'name': 'Student Query $i',
            'email': 'student$i@wca.edu',
            'phone': '90000000${i.toString().padLeft(2, '0')}',
            'collegeName': 'Medical College $i',
            'courses': [
              {'id': 'crs-kpsc', 'title': 'KPSC'},
            ],
            'courseNames': ['KPSC'],
            'planName': 'Half Yearly',
            'status': 'Pending',
            'joinedAt': '2026-12-25T10:00:00.000Z',
          },
      ];

  setUp(() {
    SubscriptionUiStore.instance.resetForTesting();
  });

  group('Sidebar Queries Navigation Item', () {
    testWidgets(
      'appears directly under ACADEMICS above Students and supports filter-menu + collapsed sidebar',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final academicItems = AdminMenuItem.values
            .where((item) => item.section == AdminMenuSection.academics)
            .toList();
        expect(academicItems.first, AdminMenuItem.queries);
        expect(
          academicItems.indexOf(AdminMenuItem.queries),
          lessThan(academicItems.indexOf(AdminMenuItem.students)),
        );

        final drawerProvider = DrawerProvider();
        drawerProvider.toggleSection(AdminMenuSection.academics);

        await tester.pumpWidget(
          ChangeNotifierProvider<DrawerProvider>.value(
            value: drawerProvider,
            child: MaterialApp(
              home: Scaffold(
                body: Consumer<DrawerProvider>(
                  builder: (context, provider, _) {
                    final query = provider.drawerSearchQuery.trim().toLowerCase();
                    final visibleItems = AdminMenuItem.values.where((item) {
                      if (item.section != AdminMenuSection.academics) {
                        return false;
                      }
                      if (query.isEmpty) return true;
                      return item.label.toLowerCase().contains(query);
                    }).toList();
                    return SizedBox(
                      width: provider.isCollapsed ? 76 : 260,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            decoration: const InputDecoration(
                              hintText: 'Filter menu...',
                            ),
                            onChanged: provider.setDrawerSearchQuery,
                          ),
                          DrawerSectionHeader(
                            section: AdminMenuSection.academics,
                            isExpanded: provider.isSectionExpanded(
                              AdminMenuSection.academics,
                            ),
                            isCollapsed: provider.isCollapsed,
                            onTap: () => provider.toggleSection(
                              AdminMenuSection.academics,
                            ),
                          ),
                          for (final item in visibleItems)
                            DrawerItemTile(
                              item: item,
                              isSelected: provider.selectedMenu == item,
                              isCollapsed: provider.isCollapsed,
                              onTap: () => provider.selectMenu(item),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('ACADEMICS'), findsOneWidget);
        expect(find.text('Queries'), findsOneWidget);
        expect(find.text(' Students'), findsOneWidget);

        final queriesTop = tester.getTopLeft(find.text('Queries')).dy;
        final studentsTop = tester.getTopLeft(find.text(' Students')).dy;
        expect(queriesTop, lessThan(studentsTop));

        await tester.tap(find.text('Queries'));
        await tester.pumpAndSettle();
        expect(drawerProvider.selectedMenu, AdminMenuItem.queries);

        await tester.enterText(
          find.widgetWithText(TextField, 'Filter menu...'),
          'queries',
        );
        await tester.pumpAndSettle();
        expect(find.text('Queries'), findsOneWidget);
        expect(find.text('Courses'), findsNothing);
        expect(find.text(' Students'), findsNothing);

        await tester.enterText(
          find.widgetWithText(TextField, 'Filter menu...'),
          '',
        );
        await tester.pumpAndSettle();

        drawerProvider.toggleCollapse();
        await tester.pumpAndSettle();

        expect(find.byTooltip('Queries'), findsOneWidget);
        expect(find.byIcon(Icons.pending_actions_rounded), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('PendingQueriesResponse Parsing & StudentApiService Endpoints', () {
    test('parses pendingCount, filteredTotal, pagination, and items accurately', () {
      final parsed = PendingQueriesResponse.fromJson({
        'pendingCount': 107,
        'filteredTotal': 2,
        'page': 1,
        'limit': 20,
        'totalPages': 6,
        'items': buildRawItems(count: 2),
      });

      expect(parsed.pendingCount, 107);
      expect(parsed.filteredTotal, 2);
      expect(parsed.page, 1);
      expect(parsed.limit, 20);
      expect(parsed.totalPages, 6);
      expect(parsed.items.length, 2);

      final first = parsed.items.first;
      expect(first.id, 'st-pending-1');
      expect(first.name, 'Neha Pending');
      expect(first.email, 'neha@wca.edu');
      expect(first.phone, '9000000002');
      expect(first.collegeName, 'WCA Homeo College');
      expect(first.courseNames, ['KPSC — Batch 2']);
      expect(first.formattedCourseNames, 'KPSC — Batch 2');
      expect(first.planName, 'Quarterly');
      expect(first.status, 'Pending');
      expect(first.joinedAt, DateTime.parse('2026-12-22T08:30:00.000Z'));
    });

    test('fetchPendingQueryStudents sends query params and approveStudent sends PATCH with accountStatus', () async {
      late Uri capturedQueryUri;
      late http.Request capturedApproveReq;

      final client = MockClient((req) async {
        if (req.url.path == '/api/admin/queries/students') {
          capturedQueryUri = req.url;
          return http.Response(
            jsonEncode({
              'pendingCount': 107,
              'filteredTotal': 1,
              'page': 2,
              'limit': 15,
              'totalPages': 8,
              'items': [buildRawItems().first],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (req.url.path == '/api/admin/students/st-pending-1/approve' &&
            req.method == 'PATCH') {
          capturedApproveReq = req;
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'id': 'st-pending-1',
                'isApproved': true,
                'accountStatus': 'Approved',
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not Found', 404);
      });

      final api = StudentApiService(client: client);
      final res = await api.fetchPendingQueryStudents(
        search: 'neha',
        page: 2,
        limit: 15,
      );

      expect(capturedQueryUri.path, '/api/admin/queries/students');
      expect(capturedQueryUri.queryParameters['page'], '2');
      expect(capturedQueryUri.queryParameters['limit'], '15');
      expect(capturedQueryUri.queryParameters['search'], 'neha');
      expect(res.pendingCount, 107);
      expect(res.filteredTotal, 1);
      expect(res.totalPages, 8);

      final approved = await api.approveStudent(
        'st-pending-1',
        accountStatus: 'Approved',
      );
      expect(capturedApproveReq.method, 'PATCH');
      expect(
        jsonDecode(capturedApproveReq.body),
        {'accountStatus': 'Approved'},
      );
      expect(approved.isApproved, isTrue);
      expect(approved.accountStatus, 'Approved');
    });

    test('handles 401 and 403 cleanly on fetchPendingQueryStudents', () async {
      final api401 = StudentApiService(
        client: MockClient(
          (_) async => http.Response('{"message":"Unauthorized"}', 401),
        ),
      );
      await expectLater(
        api401.fetchPendingQueryStudents(),
        throwsA(isA<UnauthorizedException>()),
      );

      final api403 = StudentApiService(
        client: MockClient(
          (_) async => http.Response('{"message":"Forbidden role"}', 403),
        ),
      );
      await expectLater(
        api403.fetchPendingQueryStudents(),
        throwsA(isA<ForbiddenException>()),
      );
    });
  });

  group('QueriesScreen Paginated API, Search, Pagination & Post-Edit Sync', () {
    for (final entry in <String, Size>{
      'phone_390x844': const Size(390, 844),
      'tablet_768x1024': const Size(768, 1024),
      'desktop_1280x900': const Size(1280, 900),
    }.entries) {
      testWidgets(
        'renders pendingCount badge, item fields, and pagination without overflow on ${entry.key}',
        (tester) async {
          tester.view.physicalSize = entry.value;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() => tester.view.resetPhysicalSize());

          final api = _StubQueryStudentApiService(
            rawItems: buildRawItems(count: 2),
            totalPendingCount: 107,
          );
          final queriesProvider = QueriesProvider(
            apiService: api,
            searchDebounceDuration: Duration.zero,
          );
          final studentProvider = StudentProvider(
            apiService: api,
            courseApiService: _StubCourseApiService(courseCatalog),
            autoFetch: false,
          );

          await tester.pumpWidget(
            MaterialApp(
              home: QueriesScreen(
                queriesProvider: queriesProvider,
                studentProvider: studentProvider,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Pending Student Queries'), findsOneWidget);
          expect(find.text('107 Pending'), findsOneWidget);
          expect(find.text('Neha Pending'), findsOneWidget);
          expect(find.text('WCA Homeo College'), findsOneWidget);
          expect(find.textContaining('Quarterly'), findsOneWidget);
          expect(find.textContaining('KPSC — Batch 2'), findsOneWidget);
          expect(find.text('Page 1 of 1'), findsOneWidget);

          final editBtn = find.byKey(
            const ValueKey('query_edit_btn_st-pending-1'),
          );
          expect(editBtn, findsOneWidget);
          expect(tester.getSize(editBtn).height, greaterThanOrEqualTo(44));
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'debounces search (resets page=1, shows filteredTotal), wires Refresh, and switches pages',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final api = _StubQueryStudentApiService(
          rawItems: buildRawItems(count: 25),
          totalPendingCount: 107,
        );
        final queriesProvider = QueriesProvider(
          apiService: api,
          searchDebounceDuration: const Duration(milliseconds: 50),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: QueriesScreen(queriesProvider: queriesProvider),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('107 Pending'), findsOneWidget);
        expect(find.text('Page 1 of 2'), findsOneWidget);
        expect(find.text('Neha Pending'), findsOneWidget);

        // Next page -> sends page=2
        await tester.tap(find.byIcon(Icons.chevron_right_rounded));
        await tester.pumpAndSettle();
        expect(api.queryRequests.last.page, 2);
        expect(find.text('Page 2 of 2'), findsOneWidget);
        expect(find.text('Student Query 21'), findsOneWidget);

        // Search -> debounced, resets page=1, displays filteredTotal
        await tester.enterText(find.byType(TextField), 'kiran');
        await tester.pump(const Duration(milliseconds: 60));
        await tester.pumpAndSettle();

        expect(api.queryRequests.last.page, 1);
        expect(api.queryRequests.last.search, 'kiran');
        expect(find.text('107 Pending'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('queries_filtered_total_label')),
          findsOneWidget,
        );
        expect(find.textContaining('1 matching result'), findsOneWidget);
        expect(find.text('Kiran Sharma'), findsOneWidget);

        // Refresh button reloads current query
        final callsBeforeRefresh = api.getCalls;
        await tester.tap(find.text('Refresh'));
        await tester.pumpAndSettle();
        expect(api.getCalls, greaterThan(callsBeforeRefresh));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Edit flow saves, calls approve PATCH when Approved, refreshes list + pendingCount + notification bell',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final api = _StubQueryStudentApiService(
          rawItems: buildRawItems(count: 2),
          totalPendingCount: 107,
        );
        final queriesProvider = QueriesProvider(
          apiService: api,
          searchDebounceDuration: Duration.zero,
        );
        final studentProvider = StudentProvider(
          apiService: api,
          courseApiService: _StubCourseApiService(courseCatalog),
          autoFetch: false,
        );
        await studentProvider.fetchStudents();
        // Before approval, Pending students are excluded from Students table
        expect(studentProvider.filteredDisplayStudents, isEmpty);

        int notifFetchCount = 0;
        final notifService = AdminNotificationService(
          tokenProvider: () async => 'test-admin-token',
          client: MockClient((req) async {
            notifFetchCount++;
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {'unreadCount': 4, 'notifications': []},
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }),
        );
        final notifProvider = AdminNotificationProvider(service: notifService);

        await tester.pumpWidget(
          ChangeNotifierProvider<AdminNotificationProvider>.value(
            value: notifProvider,
            child: MaterialApp(
              home: QueriesScreen(
                queriesProvider: queriesProvider,
                studentProvider: studentProvider,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('107 Pending'), findsOneWidget);
        expect(find.text('Neha Pending'), findsOneWidget);

        // Open Edit modal on Neha Pending
        await tester.tap(
          find.byKey(const ValueKey('query_edit_btn_st-pending-1')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Edit Student Details'), findsOneWidget);

        // Batch deduplication in AddEditStudentDialog remains intact:
        // KPSC (base) + KPSC — Batch 2 (latest) -> only KPSC — Batch 2 chip shown,
        // and the course-scoped Batch dropdown is omitted.
        expect(find.widgetWithText(FilterChip, 'KPSC — Batch 2'), findsOneWidget);
        expect(find.widgetWithText(FilterChip, 'KPSC'), findsNothing);
        expect(find.text('Batch'), findsNothing);

        // Change Student Approval Status in AddEditStudentDialog ('Active' approves student)
        final statusDropdown = find.widgetWithText(
          DropdownButtonFormField<String>,
          'Pending',
        );
        await tester.ensureVisible(statusDropdown);
        await tester.pumpAndSettle();
        await tester.tap(statusDropdown);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Active').hitTestable().last);
        await tester.pumpAndSettle();

        expect(find.text('Edit Student Details'), findsOneWidget);

        final saveBtn = find.widgetWithText(ElevatedButton, 'Update Student');
        await tester.ensureVisible(saveBtn);
        await tester.pumpAndSettle();
        await tester.tap(saveBtn);
        await tester.pumpAndSettle();

        expect(find.text('Edit Student Details'), findsNothing);
        expect(find.textContaining('Failed to update'), findsNothing);
        expect(find.byType(SnackBar), findsOneWidget);

        expect(api.updateCalls, 1);
        expect(api.lastUpdatedStudent?.courseIds, ['crs-kpsc-b2']);
        expect(api.approveCalls, 1);
        expect(api.lastApprovedAccountStatus, 'Approved');
        expect(find.text('106 Pending'), findsOneWidget);
        expect(find.text('Neha Pending'), findsNothing);
        expect(find.text('Kiran Sharma'), findsOneWidget);
        expect(notifFetchCount, greaterThanOrEqualTo(1));

        // After approval & refresh, Neha now appears in Students while Kiran (Pending) remains excluded
        await studentProvider.refresh();
        expect(
          studentProvider.filteredDisplayStudents.map((s) => s.id).toList(),
          ['st-pending-1'],
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'displays 403 Forbidden and empty no-match states cleanly without crashing',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final api = _StubQueryStudentApiService(
          rawItems: buildRawItems(count: 1),
          totalPendingCount: 5,
        )..errorToThrow = const ForbiddenException();

        final queriesProvider = QueriesProvider(
          apiService: api,
          searchDebounceDuration: Duration.zero,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: QueriesScreen(queriesProvider: queriesProvider),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Access Denied'), findsOneWidget);
        expect(
          find.text('Access denied. Admin privileges required.'),
          findsOneWidget,
        );
        expect(find.text('Retry'), findsOneWidget);

        // Clear error and Retry -> loads items, then search non-existent -> empty state
        api.errorToThrow = null;
        await tester.tap(find.text('Retry'));
        await tester.pumpAndSettle();
        expect(find.text('5 Pending'), findsOneWidget);
        expect(find.text('Neha Pending'), findsOneWidget);

        await tester.enterText(find.byType(TextField), 'no-match-xyz');
        await tester.pumpAndSettle();
        expect(find.text('No Pending Queries'), findsOneWidget);
        expect(find.text('Clear Search'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
