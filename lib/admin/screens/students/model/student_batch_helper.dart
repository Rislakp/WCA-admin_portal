import 'package:homeopathy/models/course_model.dart';
import 'package:homeopathy/utils/course_batch_deduplicator.dart';
import 'student_model.dart';

/// Scoped batch option belonging to a selected course family inside
/// [AddEditStudentDialog].
class StudentCourseBatchOption {
  final String uniqueKey;
  final String courseId;
  final String courseTitle;
  final String familyKey;
  final String familyTitle;
  final String batchLabel;

  const StudentCourseBatchOption({
    required this.uniqueKey,
    required this.courseId,
    required this.courseTitle,
    required this.familyKey,
    required this.familyTitle,
    required this.batchLabel,
  });
}

/// Utilities for extracting, normalizing, sorting, and matching student/course
/// batch metadata into display labels such as `"Batch 1 — July 2027"`.
class StudentBatchHelper {
  StudentBatchHelper._();

  static const String allBatchesLabel = 'All Batches';

  static const List<String> _monthNames = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static const Map<String, String> _monthAliases = {
    'jan': 'January',
    'january': 'January',
    'feb': 'February',
    'february': 'February',
    'mar': 'March',
    'march': 'March',
    'apr': 'April',
    'april': 'April',
    'may': 'May',
    'jun': 'June',
    'june': 'June',
    'jul': 'July',
    'july': 'July',
    'aug': 'August',
    'august': 'August',
    'sep': 'September',
    'sept': 'September',
    'september': 'September',
    'oct': 'October',
    'october': 'October',
    'nov': 'November',
    'november': 'November',
    'dec': 'December',
    'december': 'December',
  };

  static final RegExp _batchWithDatePattern = RegExp(
    r'^(?:batch\s*[-#:]?\s*(\d+))\s*[—–\-·|/:,]+\s*(.+)$',
    caseSensitive: false,
  );

  static final RegExp _batchOnlyPattern = RegExp(
    r'^batch\s*[-#:]?\s*(\d+)$',
    caseSensitive: false,
  );

  static final RegExp _embeddedBatchTagPattern = RegExp(
    r'\bbatch\s*[-#:]?\s*(\d+)\s*[—–\-·|/:,]+\s*([A-Za-z]+\s+\d{4}|\d{4}[-/]\d{1,2})\b',
    caseSensitive: false,
  );

  static final RegExp _monthYearPattern = RegExp(
    r'^([A-Za-z]+)\s+(\d{4})$',
    caseSensitive: false,
  );

  static bool _isPlaceholder(String? raw) {
    if (raw == null) return true;
    final clean = raw.trim().toLowerCase();
    return clean.isEmpty ||
        clean == 'null' ||
        clean == 'none' ||
        clean == 'na' ||
        clean == 'n/a' ||
        clean == 'unassigned' ||
        clean == '-' ||
        clean == '—' ||
        clean == 'all batches';
  }

  /// Parses raw batch JSON (String, num, or Map) into an unformatted label.
  static String extractRawBatchFromDynamic(
    dynamic raw, {
    dynamic batchNumber,
    dynamic month,
    dynamic year,
    dynamic startDate,
  }) {
    String? text;
    DateTime? date = _parseDate(startDate);
    int? number = _parseInt(batchNumber);
    String? monthStr = _cleanString(month);
    String? yearStr = _cleanString(year);

    if (raw is Map) {
      final map = Map<String, dynamic>.from(raw);
      text = _firstNonEmpty([
        map['batchLabel'],
        map['batch_label'],
        map['label'],
        map['batchTag'],
        map['batch_tag'],
        map['tag'],
        map['batchName'],
        map['batch_name'],
        map['name'],
        map['title'],
      ]);
      number ??= _parseInt(
        map['batchNumber'] ?? map['batch_number'] ?? map['number'],
      );
      monthStr ??= _cleanString(
        map['month'] ?? map['batchMonth'] ?? map['batch_month'],
      );
      yearStr ??= _cleanString(
        map['year'] ?? map['batchYear'] ?? map['batch_year'],
      );
      date ??= _parseDate(
        map['startDate'] ??
            map['start_date'] ??
            map['batchDate'] ??
            map['batch_date'] ??
            map['date'],
      );
    } else if (raw != null) {
      final s = raw.toString().trim();
      if (!_isPlaceholder(s)) {
        text = s;
      }
    }

    if (text != null && !_isPlaceholder(text)) {
      // Pure integer like "1" -> treat as batch number
      final numericOnly = int.tryParse(text);
      if (numericOnly != null && numericOnly > 0) {
        number ??= numericOnly;
        text = null;
      }
    } else {
      text = null;
    }

    final String? datePart = _formatDatePart(
      month: monthStr,
      year: yearStr,
      date: date,
    );

    if (text != null) {
      return formatBatchLabel(
            rawTag: text,
            batchNumber: number,
            fallbackDate: date,
            explicitDatePart: datePart,
          ) ??
          '';
    }

    if (number != null && number > 0) {
      return datePart != null ? 'Batch $number — $datePart' : 'Batch $number';
    }

    return '';
  }

  /// Formats batch metadata into a canonical label such as
  /// `"Batch 1 — July 2027"`, or returns `null` if no batch metadata exists.
  static String? formatBatchLabel({
    String? rawTag,
    String? courseTitle,
    int? batchNumber,
    DateTime? fallbackDate,
    String? explicitDatePart,
  }) {
    final String? cleanRaw = _isPlaceholder(rawTag) ? null : rawTag!.trim();

    if (cleanRaw != null) {
      final withDateMatch = _batchWithDatePattern.firstMatch(cleanRaw);
      if (withDateMatch != null) {
        final numStr = withDateMatch.group(1)!;
        final tail = _normalizeDateText(withDateMatch.group(2)!);
        return 'Batch $numStr — $tail';
      }

      final onlyBatchMatch = _batchOnlyPattern.firstMatch(cleanRaw);
      if (onlyBatchMatch != null) {
        final numStr = onlyBatchMatch.group(1)!;
        final datePart =
            explicitDatePart ?? _formatDatePart(date: fallbackDate);
        return datePart != null
            ? 'Batch $numStr — $datePart'
            : 'Batch $numStr';
      }

      // Check if a course-like string embeds `"Batch 1 — July 2027"`
      final embeddedMatch = _embeddedBatchTagPattern.firstMatch(cleanRaw);
      if (embeddedMatch != null) {
        final numStr = embeddedMatch.group(1)!;
        final tail = _normalizeDateText(embeddedMatch.group(2)!);
        return 'Batch $numStr — $tail';
      }

      // If rawTag is just a month-year like "July 2027" and we have a number
      final normalizedRawDate = _normalizeDateText(cleanRaw);
      final int? resolvedNum = batchNumber ??
          CourseBatchDeduplicator.extractBatchNumber(title: courseTitle);
      if (_monthYearPattern.hasMatch(normalizedRawDate) &&
          resolvedNum != null &&
          resolvedNum > 0) {
        return 'Batch $resolvedNum — $normalizedRawDate';
      }

      // Non-empty explicit batch tag (e.g., "Batch Alpha" or "July 2027 Batch")
      if (resolvedNum != null &&
          resolvedNum > 0 &&
          !RegExp(r'\bbatch\b', caseSensitive: false).hasMatch(cleanRaw)) {
        return 'Batch $resolvedNum — $normalizedRawDate';
      }
      return normalizedRawDate;
    }

    // Check course title if rawTag was absent
    if (!_isPlaceholder(courseTitle)) {
      final embeddedInTitle =
          _embeddedBatchTagPattern.firstMatch(courseTitle!.trim());
      if (embeddedInTitle != null) {
        final numStr = embeddedInTitle.group(1)!;
        final tail = _normalizeDateText(embeddedInTitle.group(2)!);
        return 'Batch $numStr — $tail';
      }
    }

    final int? extractedNum = batchNumber ??
        CourseBatchDeduplicator.extractBatchNumber(title: courseTitle);
    if (extractedNum != null && extractedNum > 0) {
      final datePart =
          explicitDatePart ?? _formatDatePart(date: fallbackDate);
      return datePart != null
          ? 'Batch $extractedNum — $datePart'
          : 'Batch $extractedNum';
    }

    return null;
  }

  /// Extracts normalized batch label(s) from a [CourseModel], or returns `null`
  /// for standalone courses without batch metadata.
  static String? batchLabelForCourse(CourseModel course) {
    final bool hasBatchHint = !_isPlaceholder(course.batchTag) ||
        course.effectiveSourceCourseId != null ||
        CourseBatchDeduplicator.extractBatchNumber(
              title: course.title,
              batchTag: course.batchTag,
            ) !=
            null;
    if (!hasBatchHint) return null;

    return formatBatchLabel(
      rawTag: course.batchTag,
      courseTitle: course.title,
      fallbackDate: course.createdAt,
    );
  }

  /// Extracts all distinct normalized batch labels associated with [student],
  /// consulting explicit student batch fields, enrolled course batch metadata,
  /// and [courseCatalog] lookup. Returns an empty list if the student has no
  /// batch metadata.
  static List<String> batchLabelsForStudent(
    StudentModel student, {
    List<CourseModel> courseCatalog = const [],
  }) {
    final List<String> rawCandidates = [];

    void addCandidate(String? label) {
      if (label == null || _isPlaceholder(label)) return;
      rawCandidates.add(label.trim());
    }

    // 1. Student-level explicit batch tag
    if (student.batchTag != null && !_isPlaceholder(student.batchTag)) {
      addCandidate(formatBatchLabel(rawTag: student.batchTag));
    }

    // 2. Enrolled course objects & courseIds resolved against catalog
    final Set<String> resolvedCatalogIds = {};

    CourseModel? findCatalogCourse({String? id, String? title}) {
      final cleanId = id?.trim().toLowerCase() ?? '';
      final cleanTitle = title?.trim().toLowerCase() ?? '';
      for (final c in courseCatalog) {
        if (cleanId.isNotEmpty &&
            (c.id.trim().toLowerCase() == cleanId ||
                (c.mongoId?.trim().toLowerCase() ?? '') == cleanId)) {
          return c;
        }
      }
      if (cleanTitle.isNotEmpty) {
        for (final c in courseCatalog) {
          if (c.title.trim().toLowerCase() == cleanTitle) {
            return c;
          }
        }
      }
      return null;
    }

    void resolveEnrollment({
      String? id,
      String? title,
      String? enrolledBatchTag,
      DateTime? enrolledCreatedAt,
    }) {
      final catalogCourse = findCatalogCourse(id: id, title: title);
      if (catalogCourse != null && catalogCourse.id.trim().isNotEmpty) {
        resolvedCatalogIds.add(catalogCourse.id.trim().toLowerCase());
      }

      final effectiveTag = !_isPlaceholder(enrolledBatchTag)
          ? enrolledBatchTag
          : catalogCourse?.batchTag;
      final effectiveTitle =
          !_isPlaceholder(title) ? title : catalogCourse?.title;
      final effectiveDate = enrolledCreatedAt ?? catalogCourse?.createdAt;

      final bool hasHint = !_isPlaceholder(effectiveTag) ||
          catalogCourse?.effectiveSourceCourseId != null ||
          CourseBatchDeduplicator.extractBatchNumber(
                title: effectiveTitle,
                batchTag: effectiveTag,
              ) !=
              null;
      if (!hasHint) return;

      addCandidate(
        formatBatchLabel(
          rawTag: effectiveTag,
          courseTitle: effectiveTitle,
          fallbackDate: effectiveDate,
        ),
      );
    }

    for (final ec in student.enrolledCourses) {
      resolveEnrollment(
        id: ec.id,
        title: ec.title,
        enrolledBatchTag: ec.batchTag,
        enrolledCreatedAt: ec.createdAt,
      );
    }

    if (student.enrolledCourses.isEmpty &&
        (student.enrolledCourse.title.isNotEmpty ||
            student.enrolledCourse.id.isNotEmpty ||
            student.enrolledCourse.batchTag.isNotEmpty)) {
      resolveEnrollment(
        id: student.enrolledCourse.id,
        title: student.enrolledCourse.title,
        enrolledBatchTag: student.enrolledCourse.batchTag,
        enrolledCreatedAt: student.enrolledCourse.createdAt,
      );
    }

    for (final cid in student.courseIds) {
      final cleanCid = cid.trim();
      if (cleanCid.isEmpty) continue;
      if (resolvedCatalogIds.contains(cleanCid.toLowerCase())) continue;
      final catalogCourse = findCatalogCourse(id: cleanCid);
      if (catalogCourse != null) {
        resolveEnrollment(
          id: catalogCourse.id,
          title: catalogCourse.title,
          enrolledBatchTag: catalogCourse.batchTag,
          enrolledCreatedAt: catalogCourse.createdAt,
        );
      }
    }

    // Legacy string fallback when no enrolledCourses / catalog match produced one
    if (rawCandidates.isEmpty &&
        !_isPlaceholder(student.course) &&
        student.course.toLowerCase() != 'general course') {
      for (final part in student.course.split(',')) {
        final trimmed = part.trim();
        if (trimmed.isEmpty) continue;
        resolveEnrollment(title: trimmed);
      }
    }

    // Deduplicate: prefer dated labels ("Batch 1 — July 2027") over bare "Batch 1"
    final deduped = _deduplicateCandidateLabels(rawCandidates);
    if (deduped.length <= 1) return deduped;

    final datedBatchNumbers = <int>{};
    for (final label in deduped) {
      if (label.contains('—')) {
        final numVal = _extractLeadingBatchNumber(label);
        if (numVal != null) datedBatchNumbers.add(numVal);
      }
    }
    if (datedBatchNumbers.isEmpty) return deduped;

    return deduped.where((label) {
      if (!_batchOnlyPattern.hasMatch(label.trim())) return true;
      final numVal = _extractLeadingBatchNumber(label);
      return numVal == null || !datedBatchNumbers.contains(numVal);
    }).toList();
  }

  /// Collects sorted distinct batch labels across [students] and [courseCatalog].
  static List<String> collectAvailableBatchLabels({
    required List<StudentModel> students,
    List<CourseModel> courseCatalog = const [],
    String? selectedBatch,
  }) {
    final List<String> raw = [];
    for (final student in students) {
      raw.addAll(
        batchLabelsForStudent(student, courseCatalog: courseCatalog),
      );
    }
    for (final course in courseCatalog) {
      final label = batchLabelForCourse(course);
      if (label != null) raw.add(label);
    }
    if (selectedBatch != null &&
        selectedBatch.trim().isNotEmpty &&
        selectedBatch.trim() != allBatchesLabel) {
      raw.add(selectedBatch.trim());
    }

    final deduped = _deduplicateCandidateLabels(raw);
    deduped.sort(_compareBatchLabels);
    return deduped;
  }

  /// Resolves only the batches belonging to the selected courses in
  /// [selectedCourseIds], grouping multi-course selections cleanly by course family.
  ///
  /// Standalone courses without batch metadata return no batch options so the UI
  /// can show a disabled/empty placeholder cleanly.
  static List<StudentCourseBatchOption> resolveBatchOptionsForCourses({
    required List<String> selectedCourseIds,
    required List<CourseModel> allCourses,
    List<CourseModel> chipCourses = const [],
  }) {
    final cleanSelected = selectedCourseIds
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toList();
    if (cleanSelected.isEmpty) return const [];

    final Map<String, CourseModel> catalogById = {};
    for (final c in allCourses) {
      final cid = c.id.trim();
      if (cid.isNotEmpty) catalogById[cid] = c;
    }
    for (final c in chipCourses) {
      final cid = c.id.trim();
      if (cid.isNotEmpty) catalogById.putIfAbsent(cid, () => c);
    }
    final mergedCatalog = catalogById.values.toList();
    final Set<String> preservedIds = cleanSelected.toSet();

    final List<StudentCourseBatchOption> results = [];
    final Set<String> seenOptionKeys = {};
    final Set<String> visitedFamilyKeys = {};

    for (final selectedId in cleanSelected) {
      final selectedCourse = catalogById[selectedId];
      if (selectedCourse == null) continue;

      final family = CourseBatchDeduplicator.findCourseFamily(
        mergedCatalog,
        selectedCourse,
      );

      final publishedOrSelected = family.where((member) {
        final cid = member.id.trim();
        if (preservedIds.contains(cid)) return true;
        return !member.isDraft &&
            member.isActive &&
            member.status.trim().toLowerCase() == 'published';
      }).toList();

      if (publishedOrSelected.isEmpty) continue;

      final baseMember = publishedOrSelected.firstWhere(
        (m) =>
            m.effectiveSourceCourseId == null &&
            CourseBatchDeduplicator.extractBatchNumber(
                  title: m.title,
                  batchTag: m.batchTag,
                ) ==
                null,
        orElse: () => publishedOrSelected.first,
      );
      final String normalizedBase =
          CourseBatchDeduplicator.normalizeBaseTitle(baseMember.title);
      final String familyKey =
          normalizedBase.isNotEmpty ? normalizedBase : baseMember.id.trim();

      if (!visitedFamilyKeys.add(familyKey)) {
        continue;
      }

      String familyTitle = baseMember.title.trim();
      if (CourseBatchDeduplicator.extractBatchNumber(title: familyTitle) !=
          null) {
        final stripped = familyTitle
            .replaceFirst(
              RegExp(
                r'(?:\s*[—–\-·|:(]+\s*|\s+)\bbatch\b\s*[-#:]?\s*\d+\b.*$',
                caseSensitive: false,
              ),
              '',
            )
            .trim();
        if (stripped.isNotEmpty) {
          familyTitle = stripped;
        }
      }
      if (familyTitle.isEmpty) familyTitle = selectedCourse.title.trim();

      final bool hasBatch1Claimed = publishedOrSelected.any(
        (m) =>
            CourseBatchDeduplicator.extractBatchNumber(
              title: m.title,
              batchTag: m.batchTag,
            ) ==
            1,
      );

      final List<StudentCourseBatchOption> familyOptions = [];
      for (final member in publishedOrSelected) {
        String? label = batchLabelForCourse(member);
        if (label == null) {
          if (member.effectiveSourceCourseId != null) {
            label = (member.batchTag != null &&
                    member.batchTag!.trim().isNotEmpty)
                ? member.batchTag!.trim()
                : member.title.trim();
          } else if (publishedOrSelected.length > 1 && !hasBatch1Claimed) {
            label = formatBatchLabel(
              rawTag: 'Batch 1',
              fallbackDate: member.createdAt,
            );
          }
        }
        if (label == null || _isPlaceholder(label)) continue;

        final uniqueKey = '${member.id.trim()}::${label.toLowerCase()}';
        if (!seenOptionKeys.add(uniqueKey)) continue;

        familyOptions.add(
          StudentCourseBatchOption(
            uniqueKey: uniqueKey,
            courseId: member.id.trim(),
            courseTitle: member.title.trim(),
            familyKey: familyKey,
            familyTitle: familyTitle,
            batchLabel: label,
          ),
        );
      }

      familyOptions.sort(
        (a, b) => _compareBatchLabels(a.batchLabel, b.batchLabel),
      );
      results.addAll(familyOptions);
    }

    return results;
  }

  static List<String> _deduplicateCandidateLabels(List<String> candidates) {
    final Map<String, String> byLower = {};
    for (final c in candidates) {
      final clean = c.trim();
      if (_isPlaceholder(clean)) continue;
      byLower.putIfAbsent(clean.toLowerCase(), () => clean);
    }
    return byLower.values.toList();
  }

  static int _compareBatchLabels(String a, String b) {
    final int? numA = _extractLeadingBatchNumber(a);
    final int? numB = _extractLeadingBatchNumber(b);
    if (numA != null && numB != null && numA != numB) {
      return numA.compareTo(numB);
    }
    if (numA != null && numB == null) return -1;
    if (numA == null && numB != null) return 1;
    return a.toLowerCase().compareTo(b.toLowerCase());
  }

  static int? _extractLeadingBatchNumber(String label) {
    final m = RegExp(r'\bbatch\s*[-#:]?\s*(\d+)\b', caseSensitive: false)
        .firstMatch(label);
    return m != null ? int.tryParse(m.group(1)!) : null;
  }

  static String _normalizeDateText(String raw) {
    final collapsed = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    final match = _monthYearPattern.firstMatch(collapsed);
    if (match != null) {
      final monthKey = match.group(1)!.toLowerCase();
      final yearStr = match.group(2)!;
      final fullMonth = _monthAliases[monthKey];
      if (fullMonth != null) {
        return '$fullMonth $yearStr';
      }
    }
    return collapsed;
  }

  static String? _formatDatePart({
    String? month,
    String? year,
    DateTime? date,
  }) {
    if (month != null && month.trim().isNotEmpty && year != null && year.trim().isNotEmpty) {
      final mKey = month.trim().toLowerCase();
      final fullMonth = _monthAliases[mKey] ??
          _monthFromNumeric(int.tryParse(mKey)) ??
          month.trim();
      return '$fullMonth ${year.trim()}';
    }
    if (date != null) {
      return '${_monthNames[date.month - 1]} ${date.year}';
    }
    return null;
  }

  static String? _monthFromNumeric(int? monthNum) {
    if (monthNum == null || monthNum < 1 || monthNum > 12) return null;
    return _monthNames[monthNum - 1];
  }

  static String? _cleanString(dynamic value) {
    if (value == null) return null;
    final s = value.toString().trim();
    return _isPlaceholder(s) ? null : s;
  }

  static String? _firstNonEmpty(List<dynamic> values) {
    for (final v in values) {
      final s = _cleanString(v);
      if (s != null) return s;
    }
    return null;
  }

  static int? _parseInt(dynamic raw) {
    if (raw == null) return null;
    if (raw is num) return raw.toInt();
    return int.tryParse(raw.toString().trim());
  }

  static DateTime? _parseDate(dynamic raw) {
    if (raw == null) return null;
    final s = raw.toString().trim();
    if (_isPlaceholder(s)) return null;
    return DateTime.tryParse(s);
  }
}
