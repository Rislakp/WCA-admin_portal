import 'package:homeopathy/admin/screens/students/model/student_batch_helper.dart';
import 'package:homeopathy/admin/screens/students/model/student_model.dart';

/// Single pending student row returned by `GET /api/admin/queries/students`.
class PendingQueryStudentItem {
  final String id;
  final String name;
  final String email;
  final String phone;
  final String collegeName;
  final List<EnrolledCourse> courses;
  final List<String> courseNames;
  final List<String> courseIds;
  final String planName;
  final String status;
  final DateTime? joinedAt;
  final String? dateOfBirth;
  final String? qualification;
  final String? batchTag;

  const PendingQueryStudentItem({
    required this.id,
    required this.name,
    required this.email,
    this.phone = '',
    this.collegeName = '',
    this.courses = const [],
    this.courseNames = const [],
    this.courseIds = const [],
    this.planName = 'None',
    this.status = 'Pending',
    this.joinedAt,
    this.dateOfBirth,
    this.qualification,
    this.batchTag,
  });

  String get initials {
    if (name.trim().isEmpty) return '?';
    final parts = name.trim().split(RegExp(r'\s+'));
    final filtered = parts.where((part) {
      final norm = part.toLowerCase();
      return norm != 'dr.' &&
          norm != 'dr' &&
          norm != 'mr.' &&
          norm != 'mr' &&
          norm != 'ms.' &&
          norm != 'ms';
    }).toList();
    final use = filtered.isNotEmpty ? filtered : parts;
    if (use.length >= 2) {
      return '${use[0][0]}${use[1][0]}'.toUpperCase();
    }
    if (use[0].length >= 2) {
      return use[0].substring(0, 2).toUpperCase();
    }
    return use[0][0].toUpperCase();
  }

  /// Displays backend-provided `courseNames`, falling back to parsed
  /// `courses` titles or `'—'`.
  String get formattedCourseNames {
    final cleanedNames = courseNames
        .map((c) => c.trim())
        .where((c) => c.isNotEmpty && c != '—' && c.toLowerCase() != 'null')
        .toList();
    if (cleanedNames.isNotEmpty) {
      return cleanedNames.join(', ');
    }
    final fromCourses = courses
        .map((c) => c.title.trim())
        .where((t) => t.isNotEmpty && t != '—' && t.toLowerCase() != 'null')
        .toSet()
        .toList();
    if (fromCourses.isNotEmpty) {
      return fromCourses.join(', ');
    }
    return '—';
  }

  StudentModel toStudentModel() {
    final effectiveIds = <String>{
      ...courseIds.where((id) => id.trim().isNotEmpty),
      ...courses.map((c) => c.id.trim()).where((id) => id.isNotEmpty),
    }.toList();

    final effectiveCourses = courses.isNotEmpty
        ? courses
        : [
            for (int i = 0; i < courseNames.length; i++)
              EnrolledCourse(
                id: i < effectiveIds.length ? effectiveIds[i] : '',
                title: courseNames[i],
              ),
          ];

    final effectivePlan =
        planName.trim().isNotEmpty ? planName.trim() : 'None';
    final effectiveStatus =
        status.trim().isNotEmpty ? status.trim() : 'Pending';
    final bool approved = effectiveStatus.toLowerCase() == 'approved';

    return StudentModel(
      id: id,
      studentId: id,
      name: name,
      email: email,
      phone: phone,
      collegeName: collegeName.isEmpty ? null : collegeName,
      dateOfBirth: dateOfBirth,
      qualification: qualification,
      isApproved: approved,
      accountStatus: effectiveStatus,
      enrolledCourse: effectiveCourses.isNotEmpty
          ? effectiveCourses.first
          : EnrolledCourse(title: formattedCourseNames == '—' ? '' : formattedCourseNames),
      enrolledCourses: effectiveCourses,
      courseIds: effectiveIds,
      subscriptionDetails: StudentSubscription(
        status: effectivePlan.toLowerCase() == 'none' ? 'No Subscription' : 'Pending',
        type: effectivePlan,
        joinedDate: joinedAt,
      ),
      createdAt: joinedAt,
      batchTag: batchTag,
      course: formattedCourseNames == '—' ? '' : formattedCourseNames,
      subscription: effectivePlan,
      status: effectiveStatus,
      avatarText: initials,
    );
  }

  factory PendingQueryStudentItem.fromJson(Map<String, dynamic> json) {
    final String parsedId =
        (json['id'] ?? json['_id'] ?? json['studentId'] ?? json['student_id'] ?? '')
            .toString()
            .trim();
    final String parsedName =
        (json['name'] ?? json['fullName'] ?? json['studentName'] ?? 'Unnamed Student')
            .toString()
            .trim();
    final String parsedEmail = (json['email'] ?? '').toString().trim();
    final String parsedPhone =
        (json['phone'] ??
                json['phoneNumber'] ??
                json['contactNumber'] ??
                json['contact_number'] ??
                '')
            .toString()
            .trim();
    final String parsedCollege =
        (json['collegeName'] ??
                json['college_name'] ??
                json['college'] ??
                '')
            .toString()
            .trim();

    final List<EnrolledCourse> parsedCourses = [];
    final Set<String> parsedCourseIds = {};
    final List<String> parsedCourseNames = [];

    final rawCourses =
        json['courses'] ?? json['enrolledCourses'] ?? json['enrolled_courses'];
    if (rawCourses is List) {
      for (final entry in rawCourses) {
        if (entry is Map) {
          final map = Map<String, dynamic>.from(entry);
          final ec = EnrolledCourse.fromJson(map);
          if (ec.id.trim().isNotEmpty) parsedCourseIds.add(ec.id.trim());
          if (ec.title.trim().isNotEmpty || ec.id.trim().isNotEmpty) {
            parsedCourses.add(ec);
          }
        } else if (entry != null) {
          final s = entry.toString().trim();
          if (s.isNotEmpty) {
            parsedCourseIds.add(s);
          }
        }
      }
    }

    final rawCourseIds =
        json['courseIds'] ?? json['registeredCourseIds'] ?? json['registered_course_ids'];
    if (rawCourseIds is List) {
      for (final cid in rawCourseIds) {
        final s = cid?.toString().trim() ?? '';
        if (s.isNotEmpty) parsedCourseIds.add(s);
      }
    }

    final rawCourseNames = json['courseNames'] ?? json['course_names'];
    if (rawCourseNames is List) {
      for (final cn in rawCourseNames) {
        final s = cn?.toString().trim() ?? '';
        if (s.isNotEmpty) parsedCourseNames.add(s);
      }
    } else if (rawCourseNames is String && rawCourseNames.trim().isNotEmpty) {
      for (final part in rawCourseNames.split(',')) {
        final s = part.trim();
        if (s.isNotEmpty) parsedCourseNames.add(s);
      }
    }

    if (parsedCourseNames.isEmpty && parsedCourses.isNotEmpty) {
      for (final c in parsedCourses) {
        if (c.title.trim().isNotEmpty) {
          parsedCourseNames.add(c.title.trim());
        }
      }
    } else if (parsedCourseNames.isEmpty &&
        json['course'] is String &&
        (json['course'] as String).trim().isNotEmpty) {
      parsedCourseNames.add((json['course'] as String).trim());
    }

    String parsedPlan =
        (json['planName'] ??
                json['plan_name'] ??
                json['subscriptionPlan'] ??
                json['subscription'] ??
                '')
            .toString()
            .trim();
    if (parsedPlan.isEmpty && json['subscription'] is Map) {
      final sub = json['subscription'] as Map;
      parsedPlan =
          (sub['planName'] ?? sub['plan'] ?? sub['type'] ?? '').toString().trim();
    }
    if (parsedPlan.isEmpty || parsedPlan.toLowerCase() == 'null') {
      parsedPlan = 'None';
    }

    final String rawStatus =
        (json['status'] ?? json['accountStatus'] ?? json['account_status'] ?? 'Pending')
            .toString()
            .trim();

    DateTime? parsedJoinedAt;
    final rawDate = json['joinedAt'] ?? json['joined_at'] ?? json['createdAt'] ?? json['created_at'];
    if (rawDate != null && rawDate.toString().trim().isNotEmpty) {
      parsedJoinedAt = DateTime.tryParse(rawDate.toString().trim());
    }

    final parsedBatch = StudentBatchHelper.extractRawBatchFromDynamic(
      json['batchLabel'] ??
          json['batch_label'] ??
          json['batchTag'] ??
          json['batch_tag'] ??
          json['batchName'] ??
          json['batch_name'] ??
          json['batch'],
      batchNumber: json['batchNumber'] ?? json['batch_number'],
      month: json['batchMonth'] ?? json['batch_month'],
      year: json['batchYear'] ?? json['batch_year'],
      startDate: json['batchStartDate'] ?? json['batch_start_date'],
    );

    return PendingQueryStudentItem(
      id: parsedId,
      name: parsedName.isEmpty ? 'Unnamed Student' : parsedName,
      email: parsedEmail,
      phone: parsedPhone,
      collegeName: parsedCollege,
      courses: parsedCourses,
      courseNames: parsedCourseNames,
      courseIds: parsedCourseIds.toList(),
      planName: parsedPlan,
      status: rawStatus.isEmpty ? 'Pending' : rawStatus,
      joinedAt: parsedJoinedAt,
      dateOfBirth:
          (json['dateOfBirth'] ?? json['date_of_birth'])?.toString().trim(),
      qualification:
          (json['qualification'] ?? json['degree'])?.toString().trim(),
      batchTag: parsedBatch.isEmpty ? null : parsedBatch,
    );
  }
}

/// Paginated response envelope for `GET /api/admin/queries/students`.
class PendingQueriesResponse {
  final int pendingCount;
  final int filteredTotal;
  final int page;
  final int limit;
  final int totalPages;
  final List<PendingQueryStudentItem> items;

  const PendingQueriesResponse({
    this.pendingCount = 0,
    this.filteredTotal = 0,
    this.page = 1,
    this.limit = 20,
    this.totalPages = 1,
    this.items = const [],
  });

  static int? _parseInt(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString().trim());
  }

  factory PendingQueriesResponse.fromJson(
    Map<String, dynamic> json, {
    int defaultPage = 1,
    int defaultLimit = 20,
  }) {
    final Map<String, dynamic> root = json['data'] is Map
        ? Map<String, dynamic>.from(json['data'] as Map)
        : json;
    final Map<String, dynamic>? pag = root['pagination'] is Map
        ? Map<String, dynamic>.from(root['pagination'] as Map)
        : (json['pagination'] is Map
            ? Map<String, dynamic>.from(json['pagination'] as Map)
            : null);

    final rawList = root['items'] ??
        root['students'] ??
        root['rows'] ??
        (json['data'] is List ? json['data'] : null) ??
        const [];

    final items = rawList is List
        ? rawList
            .whereType<Map>()
            .map(
              (entry) => PendingQueryStudentItem.fromJson(
                Map<String, dynamic>.from(entry),
              ),
            )
            .toList()
        : const <PendingQueryStudentItem>[];

    final int parsedFilteredTotal =
        _parseInt(
          root['filteredTotal'] ??
              root['filtered_total'] ??
              pag?['total'] ??
              root['total'],
        ) ??
        items.length;

    final int parsedPendingCount =
        _parseInt(root['pendingCount'] ?? root['pending_count']) ??
        parsedFilteredTotal;

    final int parsedPage =
        (_parseInt(root['page'] ?? pag?['page']) ?? defaultPage).clamp(1, 999999);
    final int parsedLimit =
        (_parseInt(root['limit'] ?? pag?['limit']) ?? defaultLimit).clamp(1, 500);
    final int computedTotalPages = parsedFilteredTotal == 0
        ? 1
        : (parsedFilteredTotal / parsedLimit).ceil();
    final int parsedTotalPages =
        (_parseInt(root['totalPages'] ?? root['total_pages'] ?? pag?['totalPages']) ??
                computedTotalPages)
            .clamp(1, 999999);

    return PendingQueriesResponse(
      pendingCount: parsedPendingCount < 0 ? 0 : parsedPendingCount,
      filteredTotal: parsedFilteredTotal < 0 ? 0 : parsedFilteredTotal,
      page: parsedPage,
      limit: parsedLimit,
      totalPages: parsedTotalPages,
      items: items,
    );
  }
}
