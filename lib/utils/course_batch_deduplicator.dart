import 'package:homeopathy/models/course_model.dart';

/// Shared latest-batch deduplication helper for course/batch selection lists.
///
/// Rules:
/// 1. Excludes draft/unpublished courses (`isDraft == true`, `isActive == false`,
///    or `status != 'Published'`).
/// 2. Groups cloned batches by lineage (`sourceCourseId` / `clonedFromCourseId`)
///    and normalized base title fallback (e.g., stripping `— Batch N` / `Batch N`).
/// 3. Keeps ONLY the latest batch per family (highest batch number, then newest
///    `createdAt`, then `_id` / `id` tie-breaker), keeping standalone courses intact.
class CourseBatchDeduplicator {
  CourseBatchDeduplicator._();

  static final RegExp _titleBatchPattern = RegExp(
    r'(?:\s*[—–\-·|:(]+\s*|\s+)\bbatch\b\s*[-#:]?\s*(\d+)\b.*$',
    caseSensitive: false,
  );
  static final RegExp _tagBatchPattern = RegExp(
    r'\bbatch\b\s*[-#:]?\s*(\d+)\b',
    caseSensitive: false,
  );

  /// Extracts normalized base course title with trailing `Batch N` qualifiers removed.
  static String normalizeBaseTitle(String title) {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return '';
    final stripped = trimmed.replaceFirst(_titleBatchPattern, '').trim();
    final effective = stripped.isNotEmpty ? stripped : trimmed;
    return effective.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  }

  /// Extracts an explicit batch number from [batchTag] or [title], if present.
  static int? extractBatchNumber({String? title, String? batchTag}) {
    if (batchTag != null && batchTag.trim().isNotEmpty) {
      final tagMatch = _tagBatchPattern.firstMatch(batchTag.trim());
      if (tagMatch != null) {
        return int.tryParse(tagMatch.group(1)!);
      }
      final numOnly = RegExp(r'^\s*(\d+)\s*$').firstMatch(batchTag);
      if (numOnly != null) {
        return int.tryParse(numOnly.group(1)!);
      }
    }
    if (title != null && title.trim().isNotEmpty) {
      final titleMatch = _titleBatchPattern.firstMatch(title.trim());
      if (titleMatch != null) {
        return int.tryParse(titleMatch.group(1)!);
      }
    }
    return null;
  }

  /// Returns all courses (both Published and Draft) belonging to the same
  /// batch family as [currentCourse], ordered from base course to latest batch.
  static List<CourseModel> findCourseFamily(
    List<CourseModel> allCourses,
    CourseModel currentCourse,
  ) {
    final Map<String, CourseModel> mergedById = {};
    void addCourse(CourseModel c) {
      final key = c.id.trim().isNotEmpty
          ? c.id.trim()
          : (c.mongoId?.trim() ?? '');
      if (key.isEmpty) return;
      mergedById[key] = c;
    }

    for (final c in allCourses) {
      addCourse(c);
    }
    addCourse(currentCourse);

    final items = mergedById.values.toList();
    if (items.length <= 1) return items;

    final int n = items.length;
    final List<int> parent = List<int>.generate(n, (i) => i);

    int find(int x) {
      while (parent[x] != x) {
        parent[x] = parent[parent[x]];
        x = parent[x];
      }
      return x;
    }

    void union(int a, int b) {
      final ra = find(a);
      final rb = find(b);
      if (ra != rb) parent[rb] = ra;
    }

    final Map<String, int> refToIndex = {};
    for (int i = 0; i < n; i++) {
      final c = items[i];
      if (c.id.trim().isNotEmpty) {
        refToIndex.putIfAbsent(c.id.trim(), () => i);
      }
      if (c.mongoId != null && c.mongoId!.trim().isNotEmpty) {
        refToIndex.putIfAbsent(c.mongoId!.trim(), () => i);
      }
    }

    final Map<String, int> parentRefFirstIndex = {};
    for (int i = 0; i < n; i++) {
      final pRef = items[i].effectiveSourceCourseId;
      if (pRef == null || pRef.isEmpty) continue;

      final targetIdx = refToIndex[pRef];
      if (targetIdx != null) {
        union(i, targetIdx);
      }
      final prevIdx = parentRefFirstIndex[pRef];
      if (prevIdx != null) {
        union(i, prevIdx);
      } else {
        parentRefFirstIndex[pRef] = i;
      }
    }

    final Map<String, int> baseTitleFirstIndex = {};
    for (int i = 0; i < n; i++) {
      final base = normalizeBaseTitle(items[i].title);
      if (base.isEmpty) continue;
      final prevIdx = baseTitleFirstIndex[base];
      if (prevIdx == null) {
        baseTitleFirstIndex[base] = i;
      } else {
        final p1 = items[i].effectiveSourceCourseId;
        final p2 = items[prevIdx].effectiveSourceCourseId;
        final bool conflictRoots = p1 != null && p2 != null && p1 != p2;
        if (!conflictRoots) {
          union(i, prevIdx);
        }
      }
    }

    int targetIndex = items.indexWhere(
      (c) =>
          (currentCourse.id.trim().isNotEmpty &&
              c.id.trim() == currentCourse.id.trim()) ||
          (currentCourse.mongoId != null &&
              currentCourse.mongoId!.trim().isNotEmpty &&
              c.mongoId?.trim() == currentCourse.mongoId!.trim()),
    );
    if (targetIndex == -1) return [currentCourse];

    final targetRoot = find(targetIndex);
    final family = <CourseModel>[
      for (int i = 0; i < n; i++)
        if (find(i) == targetRoot) items[i],
    ];

    family.sort((a, b) {
      final int? aNum = extractBatchNumber(title: a.title, batchTag: a.batchTag);
      final int? bNum = extractBatchNumber(title: b.title, batchTag: b.batchTag);
      final int aRank = aNum ?? (a.effectiveSourceCourseId != null ? 1 : 0);
      final int bRank = bNum ?? (b.effectiveSourceCourseId != null ? 1 : 0);
      if (aRank != bRank) return aRank.compareTo(bRank);

      final DateTime? aDate = a.createdAt;
      final DateTime? bDate = b.createdAt;
      if (aDate != null && bDate != null && !aDate.isAtSameMomentAs(bDate)) {
        return aDate.compareTo(bDate);
      }
      return a.title.trim().toLowerCase().compareTo(b.title.trim().toLowerCase());
    });

    return family;
  }

  /// Deduplicates [courses] to only the latest published batch per course family.
  ///
  /// Any course IDs in [alwaysIncludeIds] (e.g. legacy courses already assigned
  /// to an existing student being edited) are preserved alongside the latest
  /// batches so editing never drops existing assignments.
  static List<CourseModel> deduplicateLatestPublished(
    List<CourseModel> courses, {
    Iterable<String> alwaysIncludeIds = const [],
  }) {
    final List<CourseModel> published = courses
        .where(
          (c) =>
              !c.isDraft &&
              c.isActive &&
              c.status.trim().toLowerCase() == 'published',
        )
        .toList();

    final List<CourseModel> selected = _deduplicateList(published);

    final Set<String> preservedIds = alwaysIncludeIds
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toSet();
    if (preservedIds.isNotEmpty) {
      final existingIds = selected.map((c) => c.id.trim()).toSet();
      for (final course in courses) {
        final cid = course.id.trim();
        if (cid.isNotEmpty &&
            preservedIds.contains(cid) &&
            !existingIds.contains(cid)) {
          selected.add(course);
          existingIds.add(cid);
        }
      }
    }

    selected.sort(
      (a, b) =>
          a.title.trim().toLowerCase().compareTo(b.title.trim().toLowerCase()),
    );
    return selected;
  }

  static List<CourseModel> _deduplicateList(List<CourseModel> items) {
    if (items.length <= 1) return List<CourseModel>.from(items);

    final int n = items.length;
    final List<int> parent = List<int>.generate(n, (i) => i);

    int find(int x) {
      while (parent[x] != x) {
        parent[x] = parent[parent[x]];
        x = parent[x];
      }
      return x;
    }

    void union(int a, int b) {
      final ra = find(a);
      final rb = find(b);
      if (ra != rb) parent[rb] = ra;
    }

    // Map every known identifier (id / mongoId) -> item index
    final Map<String, int> refToIndex = {};
    for (int i = 0; i < n; i++) {
      final c = items[i];
      if (c.id.trim().isNotEmpty) {
        refToIndex.putIfAbsent(c.id.trim(), () => i);
      }
      if (c.mongoId != null && c.mongoId!.trim().isNotEmpty) {
        refToIndex.putIfAbsent(c.mongoId!.trim(), () => i);
      }
    }

    // 1. Group by lineage ID (sourceCourseId / clonedFromCourseId)
    final Map<String, int> parentRefFirstIndex = {};
    for (int i = 0; i < n; i++) {
      final pRef = items[i].effectiveSourceCourseId;
      if (pRef == null || pRef.isEmpty) continue;

      final targetIdx = refToIndex[pRef];
      if (targetIdx != null) {
        union(i, targetIdx);
      }
      final prevIdx = parentRefFirstIndex[pRef];
      if (prevIdx != null) {
        union(i, prevIdx);
      } else {
        parentRefFirstIndex[pRef] = i;
      }
    }

    // 2. Group by normalized base title fallback (handles GET /api/courses
    // responses where sourceCourseId/clonedFromCourseId are omitted).
    final Map<String, int> baseTitleFirstIndex = {};
    for (int i = 0; i < n; i++) {
      final base = normalizeBaseTitle(items[i].title);
      if (base.isEmpty) continue;
      final prevIdx = baseTitleFirstIndex[base];
      if (prevIdx == null) {
        baseTitleFirstIndex[base] = i;
      } else {
        final p1 = items[i].effectiveSourceCourseId;
        final p2 = items[prevIdx].effectiveSourceCourseId;
        final bool conflictRoots =
            p1 != null && p2 != null && p1 != p2;
        if (!conflictRoots) {
          union(i, prevIdx);
        }
      }
    }

    // Collect groups and select latest batch in each group
    final Map<int, List<CourseModel>> groups = {};
    for (int i = 0; i < n; i++) {
      groups.putIfAbsent(find(i), () => []).add(items[i]);
    }

    return groups.values.map(_pickLatest).toList();
  }

  static CourseModel _pickLatest(List<CourseModel> group) {
    CourseModel best = group.first;
    for (int i = 1; i < group.length; i++) {
      if (_isNewerCandidate(group[i], best)) {
        best = group[i];
      }
    }
    return best;
  }

  static bool _isNewerCandidate(CourseModel candidate, CourseModel current) {
    final int? cNum = extractBatchNumber(
      title: candidate.title,
      batchTag: candidate.batchTag,
    );
    final int? curNum = extractBatchNumber(
      title: current.title,
      batchTag: current.batchTag,
    );

    final int cRank =
        cNum ?? (candidate.effectiveSourceCourseId != null ? 1 : 0);
    final int curRank =
        curNum ?? (current.effectiveSourceCourseId != null ? 1 : 0);

    if (cRank != curRank) {
      return cRank > curRank;
    }

    final DateTime? cDate = candidate.createdAt;
    final DateTime? curDate = current.createdAt;
    if (cDate != null && curDate != null && !cDate.isAtSameMomentAs(curDate)) {
      return cDate.isAfter(curDate);
    }
    if (cDate != null && curDate == null) return true;
    if (cDate == null && curDate != null) return false;

    final String cIdKey = (candidate.mongoId?.isNotEmpty == true
            ? candidate.mongoId!
            : candidate.id)
        .trim();
    final String curIdKey = (current.mongoId?.isNotEmpty == true
            ? current.mongoId!
            : current.id)
        .trim();
    if (cIdKey != curIdKey) {
      return cIdKey.compareTo(curIdKey) > 0;
    }
    return false;
  }
}
