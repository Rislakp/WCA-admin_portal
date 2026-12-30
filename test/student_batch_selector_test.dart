import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/admin/screens/students/model/student_batch_helper.dart';
import 'package:homeopathy/admin/screens/students/model/student_model.dart';
import 'package:homeopathy/admin/screens/students/provider/student_provider.dart';
import 'package:homeopathy/admin/screens/students/student_body.dart';
import 'package:homeopathy/admin/screens/students/subscription/subscription_ui_models.dart';
import 'package:homeopathy/admin/screens/students/widgets/search_filter_bar.dart';
import 'package:homeopathy/models/course_model.dart';
import 'package:homeopathy/models/pagination_meta.dart' as api_pag;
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

class _StubStudentApiService extends StudentApiService {
  final List<StudentModel> dataset;
  final List<CourseModel> courseCatalog;

  _StubStudentApiService(this.dataset, this.courseCatalog);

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
    Iterable<StudentModel> matches = dataset;
    if (search != null && search.trim().isNotEmpty) {
      final q = search.trim().toLowerCase();
      matches = matches.where(
        (s) =>
            s.name.toLowerCase().contains(q) ||
            s.email.toLowerCase().contains(q) ||
            s.phone.toLowerCase().contains(q),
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
    CourseModel(
      id: 'crs-kpsc-b1',
      title: 'KPSC — Batch 1',
      instructor: 'Dr. Nair',
      price: 4500,
      students: 12,
      status: 'Published',
      description: 'KPSC Batch 1',
      image: '',
      sourceCourseId: 'crs-kpsc',
      batchTag: 'Batch 1 — July 2027',
      createdAt: DateTime(2027, 7, 1),
    ),
    CourseModel(
      id: 'crs-kpsc-b2',
      title: 'KPSC — Batch 2',
      instructor: 'Dr. Nair',
      price: 4999,
      students: 8,
      status: 'Published',
      description: 'KPSC Batch 2',
      image: '',
      sourceCourseId: 'crs-kpsc',
      batchTag: 'Batch 2 · Jan 2028',
      createdAt: DateTime(2028, 1, 1),
    ),
    CourseModel(
      id: 'crs-empty-b3',
      title: 'AIAPGET — Batch 3',
      instructor: 'Dr. Rao',
      price: 5200,
      students: 0,
      status: 'Published',
      description: 'AIAPGET Batch 3',
      image: '',
      sourceCourseId: 'crs-aiapget',
      batchTag: 'Batch 3 — July 2028',
      createdAt: DateTime(2028, 7, 1),
    ),
    const CourseModel(
      id: 'crs-standalone',
      title: 'Standalone Homeopathy',
      instructor: 'Dr. Menon',
      price: 3000,
      students: 5,
      status: 'Published',
      description: 'No batch metadata',
      image: '',
    ),
  ];

  List<StudentModel> buildStudents() {
    final now = DateTime.now();
    return [
      // Batch 1 via catalog course lookup, Approved, Active Quarterly
      StudentModel.fromJson({
        'id': 'st-b1-approved',
        'name': 'Ananya Batch One',
        'email': 'ananya.b1@wca.edu',
        'phone': '9000000011',
        'enrolled_courses': [
          {'id': 'crs-kpsc-b1', 'title': 'KPSC — Batch 1'},
        ],
        'courseIds': ['crs-kpsc-b1'],
        'account_status': 'Approved',
        'is_approved': true,
        'subscription': {
          'status': 'Active',
          'type': 'Quarterly',
          'start_date': now.subtract(const Duration(days: 10)).toIso8601String(),
          'expiry_date': now.add(const Duration(days: 80)).toIso8601String(),
        },
      }),
      // Batch 1 via direct student batch field, Pending, Half Yearly
      StudentModel.fromJson({
        'id': 'st-b1-pending',
        'name': 'Bala Batch One Pending',
        'email': 'bala.b1@wca.edu',
        'phone': '9000000012',
        'batch': 'Batch 1 — July 2027',
        'enrolled_courses': [
          {'id': 'crs-standalone', 'title': 'Standalone Homeopathy'},
        ],
        'courseIds': ['crs-standalone'],
        'account_status': 'Pending',
        'is_approved': false,
        'subscription': {
          'status': 'Active',
          'type': 'Half Yearly',
          'start_date': now.subtract(const Duration(days: 10)).toIso8601String(),
          'expiry_date': now.add(const Duration(days: 170)).toIso8601String(),
        },
      }),
      // Batch 2 (normalized from "Batch 2 · Jan 2028"), Approved, Yearly
      StudentModel.fromJson({
        'id': 'st-b2-approved',
        'name': 'Chitra Batch Two',
        'email': 'chitra.b2@wca.edu',
        'phone': '9000000013',
        'enrolled_courses': [
          {
            'id': 'crs-kpsc-b2',
            'title': 'KPSC — Batch 2',
            'batchTag': 'Batch 2 · Jan 2028',
          },
        ],
        'courseIds': ['crs-kpsc-b2'],
        'account_status': 'Approved',
        'is_approved': true,
        'subscription': {
          'status': 'Expiring Soon',
          'type': 'Yearly',
          'start_date': now.subtract(const Duration(days: 360)).toIso8601String(),
          'expiry_date': now.add(const Duration(days: 5)).toIso8601String(),
        },
      }),
      // No batch metadata at all, Approved, Active Quarterly
      StudentModel.fromJson({
        'id': 'st-nobatch',
        'name': 'Deepak Unbatched Student',
        'email': 'deepak.nobatch@wca.edu',
        'phone': '9000000014',
        'enrolled_courses': [
          {'id': 'crs-standalone', 'title': 'Standalone Homeopathy'},
        ],
        'courseIds': ['crs-standalone'],
        'account_status': 'Approved',
        'is_approved': true,
        'subscription': {
          'status': 'Active',
          'type': 'Quarterly',
          'start_date': now.subtract(const Duration(days: 15)).toIso8601String(),
          'expiry_date': now.add(const Duration(days: 75)).toIso8601String(),
        },
      }),
    ];
  }

  setUp(() {
    SubscriptionUiStore.instance.resetForTesting();
  });

  group('StudentBatchHelper extraction & formatting', () {
    test('formats batch labels consistently and ignores standalone courses without batch metadata', () {
      expect(
        StudentBatchHelper.formatBatchLabel(rawTag: 'Batch 1 — July 2027'),
        'Batch 1 — July 2027',
      );
      expect(
        StudentBatchHelper.formatBatchLabel(rawTag: 'Batch 2 · Jan 2028'),
        'Batch 2 — January 2028',
      );
      expect(
        StudentBatchHelper.formatBatchLabel(
          courseTitle: 'KPSC — Batch 1',
          fallbackDate: DateTime(2027, 7, 15),
        ),
        'Batch 1 — July 2027',
      );
      expect(
        StudentBatchHelper.batchLabelForCourse(courseCatalog[3]),
        isNull,
      );

      final students = buildStudents();
      expect(
        StudentBatchHelper.batchLabelsForStudent(
          students[0],
          courseCatalog: courseCatalog,
        ),
        ['Batch 1 — July 2027'],
      );
      expect(
        StudentBatchHelper.batchLabelsForStudent(
          students[2],
          courseCatalog: courseCatalog,
        ),
        ['Batch 2 — January 2028'],
      );
      expect(
        StudentBatchHelper.batchLabelsForStudent(
          students[3],
          courseCatalog: courseCatalog,
        ),
        isEmpty,
      );
    });
  });

  group('Students Screen without BatchSelectorStrip', () {
    for (final viewport in <String, Size>{
      'phone_360x800': const Size(360, 800),
      'tablet_768x1024': const Size(768, 1024),
      'desktop_1440x900': const Size(1440, 900),
    }.entries) {
      testWidgets(
        'renders SearchFilterBar directly without Batches strip or overflow on ${viewport.key}',
        (tester) async {
          tester.view.physicalSize = viewport.value;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() => tester.view.resetPhysicalSize());

          final provider = StudentProvider(
            apiService: _StubStudentApiService(buildStudents(), courseCatalog),
            courseApiService: _StubCourseApiService(courseCatalog),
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

          expect(find.byType(SearchFilterBar), findsOneWidget);
          expect(
            find.byKey(const ValueKey('students_batch_selector_strip')),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey('batch_selector_chip_All Batches')),
            findsNothing,
          );
          expect(find.text('All Batches'), findsNothing);
          expect(find.text('Ananya Batch One'), findsOneWidget);
          expect(find.text('Bala Batch One Pending'), findsNothing);
          expect(find.text('Chitra Batch Two'), findsOneWidget);
          expect(find.text('Deepak Unbatched Student'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }
  });
}
