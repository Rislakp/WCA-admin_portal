import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/models/course_model.dart';
import 'package:homeopathy/utils/course_batch_deduplicator.dart';

CourseModel _makeCourse({
  required String id,
  String? mongoId,
  required String title,
  String status = 'Published',
  bool isDraft = false,
  bool isActive = true,
  String? sourceCourseId,
  String? clonedFromCourseId,
  String? batchTag,
  DateTime? createdAt,
}) {
  return CourseModel(
    id: id,
    mongoId: mongoId ?? 'mongo_$id',
    title: title,
    instructor: 'Dr. Test',
    category: 'Medical',
    duration: '6 months',
    price: 5000,
    students: 0,
    status: status,
    description: 'Test description',
    image: '',
    isDraft: isDraft,
    isActive: isActive,
    sourceCourseId: sourceCourseId,
    clonedFromCourseId: clonedFromCourseId,
    batchTag: batchTag,
    createdAt: createdAt ?? DateTime(2026, 1, 1),
  );
}

void main() {
  group('CourseBatchDeduplicator (Admin Portal)', () {
    test('excludes draft and unpublished courses', () {
      final courses = [
        _makeCourse(id: 'C1', title: 'Published Course', status: 'Published'),
        _makeCourse(id: 'C2', title: 'Draft Flag Course', isDraft: true),
        _makeCourse(id: 'C3', title: 'Draft Status Course', status: 'Draft'),
        _makeCourse(id: 'C4', title: 'Inactive Course', isActive: false),
      ];

      final result = CourseBatchDeduplicator.deduplicateLatestPublished(courses);
      expect(result.map((c) => c.id).toList(), ['C1']);
    });

    test('deduplicates "test" + "test — Batch 2" to only "test — Batch 2"', () {
      final courses = [
        _makeCourse(
          id: 'CRS-001',
          title: 'test',
          createdAt: DateTime(2026, 1, 1),
        ),
        _makeCourse(
          id: 'CRS-002',
          title: 'test — Batch 2',
          sourceCourseId: 'CRS-001',
          batchTag: 'Batch 2',
          createdAt: DateTime(2026, 2, 1),
        ),
      ];

      final result = CourseBatchDeduplicator.deduplicateLatestPublished(courses);
      expect(result.length, 1);
      expect(result.first.id, 'CRS-002');
      expect(result.first.title, 'test — Batch 2');
    });

    test('deduplicates "KPSC" + "KPSC BATCH 2" without lineage IDs via title fallback', () {
      final courses = [
        _makeCourse(
          id: 'K1',
          title: 'KPSC',
          createdAt: DateTime(2026, 1, 1),
        ),
        _makeCourse(
          id: 'K2',
          title: 'KPSC BATCH 2',
          createdAt: DateTime(2026, 2, 1),
        ),
      ];

      final result = CourseBatchDeduplicator.deduplicateLatestPublished(courses);
      expect(result.length, 1);
      expect(result.first.id, 'K2');
      expect(result.first.title, 'KPSC BATCH 2');
    });

    test('keeps standalone courses intact and sorts alphabetically', () {
      final courses = [
        _makeCourse(id: 'A1', title: 'AIAPGET'),
        _makeCourse(id: 'U1', title: 'UPSC'),
        _makeCourse(id: 'K1', title: 'KPSC'),
        _makeCourse(
          id: 'K2',
          title: 'KPSC BATCH 2',
          clonedFromCourseId: 'K1',
          batchTag: 'Batch 2',
        ),
      ];

      final result = CourseBatchDeduplicator.deduplicateLatestPublished(courses);
      expect(result.map((c) => c.title).toList(), [
        'AIAPGET',
        'KPSC BATCH 2',
        'UPSC',
      ]);
    });

    test('preserves alwaysIncludeIds for existing student legacy assignments', () {
      final courses = [
        _makeCourse(id: 'K1', title: 'KPSC'),
        _makeCourse(
          id: 'K2',
          title: 'KPSC BATCH 2',
          sourceCourseId: 'K1',
          batchTag: 'Batch 2',
        ),
      ];

      final result = CourseBatchDeduplicator.deduplicateLatestPublished(
        courses,
        alwaysIncludeIds: ['K1'],
      );
      expect(result.map((c) => c.id).toSet(), {'K1', 'K2'});
    });
  });
}
