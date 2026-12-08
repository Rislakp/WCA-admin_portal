import 'package:intl/intl.dart';

enum HistoryTab {
  student('student', 'Student History'),
  admin('admin', 'Admin History'),
  all('all', 'All History');

  final String apiValue;
  final String label;
  const HistoryTab(this.apiValue, this.label);
}

enum HistoryDatePreset {
  allTime('All Time'),
  today('Today'),
  yesterday('Yesterday'),
  last7Days('Last 7 Days'),
  custom('Custom Range');

  final String label;
  const HistoryDatePreset(this.label);
}

enum ExamActivityKind {
  courseTest('Course Test'),
  grandMock('Grand Mock Test'),
  unknown('Exam');

  final String label;
  const ExamActivityKind(this.label);
}

class ActivityLogModel {
  final String id;
  final String actorType;
  final String? actorId;
  final String actorName;
  final bool hasActorName;
  final String actorEmail;
  final String actionType;
  final String category;
  final String title;
  final String description;
  final Map<String, dynamic> metadata;
  final DateTime timestamp;
  final bool hasTimestamp;
  final String formattedDateIST;
  final String serverTimeAgo;

  const ActivityLogModel({
    required this.id,
    required this.actorType,
    this.actorId,
    required this.actorName,
    this.hasActorName = true,
    required this.actorEmail,
    required this.actionType,
    required this.category,
    required this.title,
    required this.description,
    required this.metadata,
    required this.timestamp,
    this.hasTimestamp = true,
    this.formattedDateIST = '',
    this.serverTimeAgo = '',
  });

  bool get isStudent => actorType.toLowerCase() == 'student';
  bool get isAdmin => !isStudent;

  bool get isExamEvent {
    final cat = category.toLowerCase().trim();
    final act = actionType.toLowerCase().trim();
    return cat == 'exam' ||
        act.contains('exam') ||
        act.contains('course_test') ||
        act.contains('grand_mock') ||
        act.contains('mock_test');
  }

  /// Distinguishes Course Test from Grand Mock Test using backend metadata
  /// (`testType`, `examType`, `source`, course/module association), `actionType`,
  /// and safe fallback inference from exam/activity titles and descriptions.
  ExamActivityKind get examActivityKind {
    if (!isExamEvent) return ExamActivityKind.unknown;

    bool hasValue(dynamic raw) {
      final cleaned = (raw ?? '').toString().trim();
      final lower = cleaned.toLowerCase();
      return cleaned.isNotEmpty &&
          lower != 'null' &&
          lower != 'undefined' &&
          lower != '[object object]';
    }

    String normalizeToken(dynamic raw) => (raw ?? '')
        .toString()
        .toLowerCase()
        .trim()
        .replaceAll('-', '_')
        .replaceAll(' ', '_');

    final explicitType = [
      metadata['testType'],
      metadata['examType'],
      metadata['test_type'],
      metadata['exam_type'],
      metadata['source'],
      metadata['examSource'],
      metadata['type'],
    ].map(normalizeToken).firstWhere((v) => v.isNotEmpty && v != 'exam', orElse: () => '');

    if (explicitType.contains('course')) {
      return ExamActivityKind.courseTest;
    }
    if (explicitType.contains('grand') ||
        explicitType == 'mock' ||
        explicitType == 'mock_test') {
      return ExamActivityKind.grandMock;
    }

    final act = normalizeToken(actionType);
    if (act.contains('course_test') || act.contains('coursetest')) {
      return ExamActivityKind.courseTest;
    }
    if (act.contains('grand_mock') || act.contains('grandmock')) {
      return ExamActivityKind.grandMock;
    }

    bool hasNonUnaniCourseId(dynamic raw) {
      if (!hasValue(raw)) return false;
      return raw.toString().trim().toLowerCase() != 'unani';
    }

    final rawCourseIds = metadata['courseIds'] ?? metadata['course_ids'];
    final hasCourseIdsList =
        rawCourseIds is List && rawCourseIds.any(hasNonUnaniCourseId);

    final hasCourseContext =
        hasCourseIdsList ||
        hasNonUnaniCourseId(metadata['courseId']) ||
        hasNonUnaniCourseId(metadata['course_id']) ||
        [
          metadata['courseName'],
          metadata['courseTitle'],
          metadata['course_name'],
          metadata['moduleId'],
          metadata['moduleName'],
          metadata['moduleTitle'],
        ].any(hasValue);
    if (hasCourseContext) {
      return ExamActivityKind.courseTest;
    }

    final examTitleLower = (metadata['examTitle'] ?? '').toString().toLowerCase().trim();
    final combined = '${title.toLowerCase()} ${description.toLowerCase()} $examTitleLower';
    if (!combined.contains('grand mock') &&
        !combined.contains('grand_mock') &&
        (combined.contains('course test') ||
            combined.contains('course_test') ||
            combined.contains('course-test') ||
            combined.contains('module test') ||
            combined.contains('unit test') ||
            combined.contains('chapter test'))) {
      return ExamActivityKind.courseTest;
    }
    if (combined.contains('grand mock') ||
        combined.contains('grand_mock') ||
        combined.contains('grand-mock') ||
        combined.contains('mock exam') ||
        (examTitleLower.contains('mock') && !examTitleLower.contains('course'))) {
      return ExamActivityKind.grandMock;
    }

    return ExamActivityKind.unknown;
  }

  String? get resolvedExamTypeLabel =>
      isExamEvent ? examActivityKind.label : null;

  /// Returns a concise admin operation label ('Edited', 'Deleted', 'Published',
  /// 'Created') when the entry reflects an admin CRUD/publish action.
  String? get adminOperationLabel {
    if (isStudent) return null;
    final explicit = (metadata['actionLabel'] ?? '').toString().trim();
    if (explicit.isNotEmpty && explicit.toLowerCase() != 'null') {
      final low = explicit.toLowerCase();
      if (low.contains('delete')) return 'Deleted';
      if (low.contains('update') || low.contains('edit')) return 'Edited';
      if (low.contains('publish')) return 'Published';
      if (low.contains('create') || low.contains('add')) return 'Created';
    }
    final act = actionType.toLowerCase().trim();
    final t = title.toLowerCase().trim();
    if (act.endsWith('_deleted') || act.contains('deleted') || t.contains('deleted')) {
      return 'Deleted';
    }
    if (act.endsWith('_updated') || act.contains('updated') || t.contains('updated')) {
      return 'Edited';
    }
    if (act.endsWith('_published') || act.contains('published') || t.contains('published')) {
      return 'Published';
    }
    if (act.endsWith('_created') || act.contains('created') || t.contains('added') || t.contains('created')) {
      return 'Created';
    }
    return null;
  }

  /// Converts [timestamp] deterministically to IST (UTC+05:30).
  DateTime get timestampIST =>
      timestamp.toUtc().add(const Duration(hours: 5, minutes: 30));

  String get formattedISTDateTime {
    final ist = timestampIST;
    return '${DateFormat('dd MMM yyyy, hh:mm:ss a').format(ist)} IST';
  }

  String get shortISTDate {
    return DateFormat('dd MMM yyyy').format(timestampIST);
  }

  String get shortISTTime {
    return '${DateFormat('hh:mm a').format(timestampIST)} IST';
  }

  String relativeTime({DateTime? now}) {
    final ref = (now ?? DateTime.now()).toUtc();
    final diff = ref.difference(timestamp.toUtc());
    if (diff.isNegative || diff.inSeconds < 10) return 'Just now';
    if (diff.inSeconds < 60) return '${diff.inSeconds} secs ago';
    if (diff.inMinutes == 1) return '1 min ago';
    if (diff.inMinutes < 60) return '${diff.inMinutes} mins ago';
    if (diff.inHours == 1) return '1 hour ago';
    if (diff.inHours < 24) return '${diff.inHours} hours ago';
    if (diff.inDays == 1) return '1 day ago';
    if (diff.inDays < 7) return '${diff.inDays} days ago';
    return shortISTDate;
  }

  factory ActivityLogModel.fromJson(Map<String, dynamic> json) {
    final rawMeta = json['metadata'];
    final metaMap = rawMeta is Map
        ? Map<String, dynamic>.from(rawMeta)
        : <String, dynamic>{};

    final rawTime = json['timestamp'] ?? json['createdAt'];
    final parsedTime = rawTime == null
        ? null
        : DateTime.tryParse(rawTime.toString());

    final rawType = (json['actorType'] ?? '').toString().trim().toLowerCase();
    final legacyType = (json['type'] ?? '').toString().trim().toLowerCase();
    final action = (json['actionType'] ?? json['action'] ?? legacyType)
        .toString();
    final resolvedActorType = rawType.isNotEmpty
        ? rawType
        : ((legacyType == 'student' ||
                  legacyType == 'student_learning' ||
                  legacyType == 'login' ||
                  action.contains('lesson') ||
                  action.contains('exam_start') ||
                  action.contains('exam_submit'))
              ? 'student'
              : 'admin');

    final dynamic rawActor = json['actorId'] ?? json['actor'];
    final Map<String, dynamic> actorMap = rawActor is Map
        ? Map<String, dynamic>.from(rawActor)
        : const {};
    String? parsedActorId;
    if (actorMap.isNotEmpty) {
      final nestedId = (actorMap['_id'] ?? actorMap['id'])?.toString().trim();
      if (nestedId != null &&
          nestedId.isNotEmpty &&
          nestedId.toLowerCase() != 'null' &&
          nestedId.toLowerCase() != 'undefined') {
        parsedActorId = nestedId;
      }
    } else if (rawActor != null) {
      final rawStr = rawActor.toString().trim();
      if (rawStr.isNotEmpty &&
          rawStr.toLowerCase() != 'null' &&
          rawStr.toLowerCase() != 'undefined') {
        parsedActorId = rawStr;
      }
    }
    final rawActorName =
        json['actorName'] ??
        actorMap['name'] ??
        metaMap['actorName'] ??
        metaMap['studentName'] ??
        metaMap['adminName'];
    final hasActorName =
        rawActorName != null &&
        rawActorName.toString().trim().isNotEmpty &&
        rawActorName.toString().toLowerCase() != 'null';

    return ActivityLogModel(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      actorType: resolvedActorType,
      actorId: parsedActorId,
      actorName: hasActorName
          ? rawActorName.toString().trim()
          : (resolvedActorType == 'student' ? 'Student' : 'Admin'),
      hasActorName: hasActorName,
      actorEmail:
          (json['actorEmail'] ??
                  actorMap['email'] ??
                  metaMap['actorEmail'] ??
                  metaMap['email'] ??
                  '')
              .toString(),
      actionType: action,
      category: (json['category'] ?? json['type'] ?? 'general').toString(),
      title: (json['title'] ?? 'Platform Activity').toString(),
      description: (json['description'] ?? '').toString(),
      metadata: metaMap,
      timestamp:
          parsedTime ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      hasTimestamp:
          parsedTime != null ||
          (json['formattedDateIST']?.toString().trim().isNotEmpty ?? false),
      formattedDateIST: (json['formattedDateIST'] ?? '').toString(),
      serverTimeAgo: (json['timeAgo'] ?? '').toString(),
    );
  }
}

class ActivityHistoryPagination {
  final int page;
  final int limit;
  final int total;
  final int totalPages;
  final bool hasMore;
  final bool hasPrevPage;
  final bool hasNextPage;

  const ActivityHistoryPagination({
    this.page = 1,
    this.limit = 20,
    this.total = 0,
    this.totalPages = 1,
    this.hasMore = false,
    this.hasPrevPage = false,
    this.hasNextPage = false,
  });

  factory ActivityHistoryPagination.fromJson(Map<String, dynamic> json) {
    final page = int.tryParse('${json['page'] ?? 1}') ?? 1;
    final limit = int.tryParse('${json['limit'] ?? 20}') ?? 20;
    final total = int.tryParse('${json['total'] ?? 0}') ?? 0;
    final totalPages = int.tryParse('${json['totalPages'] ?? 1}') ?? 1;
    final hasMore = json['hasMore'] == true || page < totalPages;
    return ActivityHistoryPagination(
      page: page,
      limit: limit,
      total: total,
      totalPages: totalPages < 1 ? 1 : totalPages,
      hasMore: hasMore,
      hasPrevPage: json['hasPrevPage'] == true || page > 1,
      hasNextPage: json['hasNextPage'] == true || hasMore,
    );
  }
}

class ActivityHistoryPageResult {
  final List<ActivityLogModel> items;
  final ActivityHistoryPagination pagination;

  const ActivityHistoryPageResult({
    required this.items,
    required this.pagination,
  });
}

class HistoryTypeOption {
  final String value;
  final String label;
  const HistoryTypeOption(this.value, this.label);
}

const List<HistoryTypeOption> studentHistoryTypeOptions = [
  HistoryTypeOption('all', 'All Activities'),
  HistoryTypeOption('login', 'Login / Session'),
  HistoryTypeOption('lesson_view', 'Lesson & Course Views'),
  HistoryTypeOption('video_watched', 'Video Watched'),
  HistoryTypeOption('pdf_viewed', 'PDF Viewed'),
  HistoryTypeOption('lesson_completed', 'Lesson Completed'),
  HistoryTypeOption('course_test', 'Course Test'),
  HistoryTypeOption('grand_mock', 'Grand Mock Test'),
];

const List<HistoryTypeOption> adminHistoryTypeOptions = [
  HistoryTypeOption('all', 'All Actions'),
  HistoryTypeOption('course', 'Courses & Lessons'),
  HistoryTypeOption('course_test', 'Course Test'),
  HistoryTypeOption('grand_mock', 'Grand Mock Test'),
  HistoryTypeOption('exam_updated', 'Exam Updated'),
  HistoryTypeOption('exam_deleted', 'Exam Deleted'),
  HistoryTypeOption('updated', 'All Edited Actions'),
  HistoryTypeOption('deleted', 'All Deleted Actions'),
  HistoryTypeOption('student', 'Students'),
  HistoryTypeOption('faculty', 'Faculty'),
  HistoryTypeOption('subscription', 'Subscriptions'),
  HistoryTypeOption('login', 'Admin Logins'),
];
