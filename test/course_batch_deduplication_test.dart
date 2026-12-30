import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/admin/screens/students/model/student_model.dart';
import 'package:homeopathy/admin/screens/students/provider/student_provider.dart';
import 'package:homeopathy/admin/screens/students/widgets/add_edit_student_dialog.dart';
import 'package:homeopathy/models/course_model.dart';
import 'package:homeopathy/utils/course_batch_deduplicator.dart';

class _FakeStudentProvider extends StudentProvider {
  final List<CourseModel> _items;
  _FakeStudentProvider(this._items) : super(autoFetch: false);

  @override
  List<CourseModel> get courseOptions => _items;

  @override
  Future<void> loadCourseOptions({bool forceRefresh = false}) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CourseBatchDeduplicator (Admin Portal)', () {
    test('deduplicates legacy title-based batches and lineage-based batches to latest published batch', () {
      final courses = [
        CourseModel.fromJson({
          '_id': 'mongo-test-1',
          'courseId': 'crs-test',
          'courseTitle': 'test',
          'status': 'Published',
          'createdAt': '2026-01-10T00:00:00.000Z',
        }),
        CourseModel.fromJson({
          '_id': 'mongo-test-2',
          'courseId': 'crs-test-b2',
          'courseTitle': 'test — Batch 2',
          'sourceCourseId': 'mongo-test-1',
          'batchTag': 'Batch 2',
          'status': 'Published',
          'createdAt': '2026-05-01T00:00:00.000Z',
        }),
        CourseModel.fromJson({
          '_id': 'mongo-kpsc-1',
          'courseId': 'crs-kpsc',
          'courseTitle': 'KPSC',
          'status': 'Published',
          'createdAt': '2026-02-01T00:00:00.000Z',
        }),
        CourseModel.fromJson({
          '_id': 'mongo-kpsc-2',
          'courseId': 'crs-kpsc-b2',
          'courseTitle': 'KPSC BATCH 2',
          'status': 'Published',
          'createdAt': '2026-06-01T00:00:00.000Z',
        }),
        CourseModel.fromJson({
          '_id': 'mongo-aiapget',
          'courseId': 'crs-aiapget',
          'courseTitle': 'AIAPGET',
          'status': 'Published',
          'createdAt': '2026-03-01T00:00:00.000Z',
        }),
        CourseModel.fromJson({
          '_id': 'mongo-aiapget-draft',
          'courseId': 'crs-aiapget-b2',
          'courseTitle': 'AIAPGET — Batch 2',
          'sourceCourseId': 'mongo-aiapget',
          'isDraft': true,
          'status': 'Draft',
          'createdAt': '2026-07-01T00:00:00.000Z',
        }),
      ];

      final result = CourseBatchDeduplicator.deduplicateLatestPublished(courses);
      expect(
        result.map((c) => c.title).toList(),
        ['AIAPGET', 'KPSC BATCH 2', 'test — Batch 2'],
      );
    });

    test('groups renamed clones via clonedFromCourseId and breaks ties with createdAt / _id', () {
      final courses = [
        CourseModel.fromJson({
          '_id': '660000000000000000000001',
          'courseId': 'crs-mm-1',
          'courseTitle': 'Materia Medica',
          'status': 'Published',
          'createdAt': '2026-01-01T00:00:00.000Z',
        }),
        CourseModel.fromJson({
          '_id': '660000000000000000000002',
          'courseId': 'crs-mm-crash',
          'courseTitle': 'MM Intensive 2027',
          'clonedFromCourseId': '660000000000000000000001',
          'batchTag': 'Batch 2',
          'status': 'Published',
          'createdAt': '2026-04-01T00:00:00.000Z',
        }),
        CourseModel.fromJson({
          '_id': '660000000000000000000003',
          'courseId': 'crs-mm-crash-3',
          'courseTitle': 'MM Intensive 2027 Final',
          'clonedFromCourseId': '660000000000000000000001',
          'batchTag': 'Batch 2',
          'status': 'Published',
          'createdAt': '2026-05-01T00:00:00.000Z',
        }),
      ];

      final result = CourseBatchDeduplicator.deduplicateLatestPublished(courses);
      expect(result.length, 1);
      expect(result.first.id, 'crs-mm-crash-3');
    });

    testWidgets('AddEditStudentDialog shows only latest published batches in Add mode and keeps assigned legacy courses in Edit mode', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 960);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final catalog = [
        CourseModel.fromJson({
          '_id': 'm1',
          'courseId': 'crs-test',
          'courseTitle': 'test',
          'status': 'Published',
        }),
        CourseModel.fromJson({
          '_id': 'm2',
          'courseId': 'crs-test-b2',
          'courseTitle': 'test — Batch 2',
          'sourceCourseId': 'm1',
          'status': 'Published',
        }),
        CourseModel.fromJson({
          '_id': 'm3',
          'courseId': 'crs-kpsc',
          'courseTitle': 'KPSC',
          'status': 'Published',
        }),
        CourseModel.fromJson({
          '_id': 'm4',
          'courseId': 'crs-kpsc-b2',
          'courseTitle': 'KPSC BATCH 2',
          'status': 'Published',
        }),
        CourseModel.fromJson({
          '_id': 'm5',
          'courseId': 'crs-draft',
          'courseTitle': 'Secret Draft Course',
          'isDraft': true,
          'status': 'Draft',
        }),
      ];

      final provider = _FakeStudentProvider(catalog);

      // 1. Add Student mode -> deduplicated published batches only
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AddEditStudentDialog(
              key: const ValueKey('add_dialog'),
              studentProvider: provider,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.widgetWithText(FilterChip, 'test — Batch 2'), findsOneWidget);
      expect(find.widgetWithText(FilterChip, 'KPSC BATCH 2'), findsOneWidget);
      expect(find.widgetWithText(FilterChip, 'test'), findsNothing);
      expect(find.widgetWithText(FilterChip, 'KPSC'), findsNothing);
      expect(find.widgetWithText(FilterChip, 'Secret Draft Course'), findsNothing);

      // 2. Edit Student mode -> already-assigned legacy 'test' remains visible/selected
      final existingStudent = StudentModel(
        id: 'stu-legacy',
        name: 'Legacy Student',
        email: 'legacy@wca.edu',
        phone: '9876543210',
        courseIds: const ['crs-test'],
        course: 'test',
        status: 'Active',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AddEditStudentDialog(
              key: const ValueKey('edit_dialog'),
              student: existingStudent,
              studentProvider: provider,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.widgetWithText(FilterChip, 'test'), findsOneWidget);
      expect(find.widgetWithText(FilterChip, 'test — Batch 2'), findsOneWidget);
      expect(find.widgetWithText(FilterChip, 'KPSC BATCH 2'), findsOneWidget);
      expect(find.widgetWithText(FilterChip, 'KPSC'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
