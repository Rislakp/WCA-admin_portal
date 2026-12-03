import 'package:homeopathy/admin/screens/students/model/student_model.dart';
import 'package:homeopathy/models/exam_summary_model.dart';
import 'package:intl/intl.dart';
import 'activity_log_model.dart';

const String kUnavailableFromApi = 'Unavailable from current API';

enum StudentHistoryDetailSection {
  loginSession('Student Login / Session'),
  courseLesson('Course & Lesson Activity'),
  courseTests('Course Test History'),
  grandMockTests('Grand Mock Test History');

  final String label;
  const StudentHistoryDetailSection(this.label);
}

String formatActivityISTDateTime(DateTime? dt) {
  if (dt == null) return kUnavailableFromApi;
  final ist = dt.toUtc().add(const Duration(hours: 5, minutes: 30));
  return '${DateFormat('dd MMM yyyy, hh:mm:ss a').format(ist)} IST';
}

/// Login/logout and account/session summary derived strictly from existing
/// `ActivityLog` entries and `StudentModel` without inventing session duration
/// or failed login records.
class StudentLoginSessionDetails {
  final StudentModel? student;
  final List<ActivityLogModel> authEvents;
  final DateTime? latestLoginAt;
  final DateTime? latestLogoutAt;
  final String ipAddress;
  final String userAgent;

  const StudentLoginSessionDetails({
    this.student,
    this.authEvents = const [],
    this.latestLoginAt,
    this.latestLogoutAt,
    this.ipAddress = '',
    this.userAgent = '',
  });

  factory StudentLoginSessionDetails.build({
    StudentModel? student,
    required List<ActivityLogModel> studentActivities,
  }) {
    final authEvents = studentActivities.where((item) {
      final act = item.actionType.toLowerCase().trim();
      final cat = item.category.toLowerCase().trim();
      return item.hasTimestamp &&
          (cat == 'login' ||
              act == 'login' ||
              act == 'logout' ||
              act.contains('login') ||
              act.contains('logout'));
    }).toList()..sort((a, b) => b.timestamp.compareTo(a.timestamp));

    DateTime? latestLogin;
    DateTime? latestLogout;
    String ip = '';
    String ua = '';

    for (final ev in authEvents) {
      final act = ev.actionType.toLowerCase().trim();
      if (act.contains('logout')) {
        latestLogout ??= ev.timestamp;
      } else {
        latestLogin ??= ev.timestamp;
      }
      if (ip.isEmpty) {
        final rawIp = (ev.metadata['ipAddress'] ?? ev.metadata['ip'] ?? '')
            .toString()
            .trim();
        if (rawIp.isNotEmpty) ip = rawIp;
      }
      if (ua.isEmpty) {
        final rawUa = (ev.metadata['userAgent'] ?? ev.metadata['device'] ?? '')
            .toString()
            .trim();
        if (rawUa.isNotEmpty) ua = rawUa;
      }
    }

    return StudentLoginSessionDetails(
      student: student,
      authEvents: authEvents,
      latestLoginAt: latestLogin,
      latestLogoutAt: latestLogout,
      ipAddress: ip,
      userAgent: ua,
    );
  }
}

/// Grouped Course & Lesson activity item after client-side duplicate collapsing.
class GroupedLearningActivityItem {
  final ActivityLogModel primary;
  final int occurrenceCount;

  const GroupedLearningActivityItem({
    required this.primary,
    this.occurrenceCount = 1,
  });

  bool get isGrouped => occurrenceCount > 1;
}

class CourseLessonGroupingResult {
  final List<GroupedLearningActivityItem> items;
  final int rawCount;
  final int collapsedCount;

  const CourseLessonGroupingResult({
    this.items = const [],
    this.rawCount = 0,
    this.collapsedCount = 0,
  });
}

bool isCourseOrLessonActivity(ActivityLogModel item) {
  final act = item.actionType.toLowerCase().trim();
  final cat = item.category.toLowerCase().trim();
  return cat == 'lesson_view' ||
      cat == 'student_learning' ||
      act == 'course_viewed' ||
      act == 'lesson_viewed' ||
      act == 'video_watched' ||
      act == 'pdf_viewed' ||
      act == 'lesson_completed' ||
      act == 'content_item_completed' ||
      act == 'content_item_progressed' ||
      act == 'study_time_recorded' ||
      act == 'course_progress_updated' ||
      act == 'lesson_progressed' ||
      act.contains('lesson') ||
      act.contains('video') ||
      act.contains('pdf') ||
      act.contains('study_time') ||
      act.contains('content_item') ||
      act.contains('course_progress') ||
      act.contains('course_viewed');
}

/// Filters Course & Lesson activity events and applies client-side duplicate
/// grouping ONLY to repeated progress ticks (`lesson_progressed`,
/// `content_item_progressed`, and rapid identical views within 5 minutes)
/// without collapsing distinct completion/study/video/PDF events.
CourseLessonGroupingResult groupCourseLessonActivities(
  List<ActivityLogModel> source, {
  Duration groupingWindow = const Duration(minutes: 5),
}) {
  final learning = source.where(isCourseOrLessonActivity).toList()
    ..sort((a, b) => b.timestamp.compareTo(a.timestamp));

  if (learning.isEmpty) {
    return const CourseLessonGroupingResult();
  }

  final grouped = <GroupedLearningActivityItem>[];
  final lastIndexByKey = <String, int>{};
  int collapsed = 0;

  for (final item in learning) {
    final act = item.actionType.toLowerCase().trim();
    final isCollapsibleProgressEvent =
        act == 'lesson_progressed' ||
        act == 'content_item_progressed' ||
        act == 'lesson_viewed' ||
        act == 'course_viewed';

    if (isCollapsibleProgressEvent) {
      final courseName =
          (item.metadata['courseName'] ?? item.metadata['courseTitle'] ?? '')
              .toString()
              .trim()
              .toLowerCase();
      final lessonTitle = (item.metadata['lessonTitle'] ?? '')
          .toString()
          .trim()
          .toLowerCase();
      final key = [
        (item.actorId ?? item.actorEmail).trim().toLowerCase(),
        act,
        item.title.trim().toLowerCase(),
        item.description.trim().toLowerCase(),
        courseName,
        lessonTitle,
      ].join('|');

      final existingIdx = lastIndexByKey[key];
      if (existingIdx != null) {
        final existing = grouped[existingIdx];
        final diff = existing.primary.timestamp
            .difference(item.timestamp)
            .abs();
        if (diff <= groupingWindow) {
          grouped[existingIdx] = GroupedLearningActivityItem(
            primary: existing.primary,
            occurrenceCount: existing.occurrenceCount + 1,
          );
          collapsed++;
          continue;
        }
      }
      lastIndexByKey[key] = grouped.length;
    }

    grouped.add(GroupedLearningActivityItem(primary: item, occurrenceCount: 1));
  }

  return CourseLessonGroupingResult(
    items: grouped,
    rawCount: learning.length,
    collapsedCount: collapsed,
  );
}

/// Exam attempt record parsed strictly from `GET /api/admin/students/:id/results`
/// and classified via exam metadata or `GET /api/exams` catalog.
class StudentExamHistoryItem {
  final String id;
  final String examId;
  final String examTitle;
  final String testType; // 'course_test', 'grand_mock', 'unknown'
  final String courseName;
  final String moduleName;
  final int attemptNumber;
  final DateTime? attemptedAt;
  final String status; // 'Completed', 'In Progress', 'Abandoned', or raw
  final double score;
  final double totalMarks;
  final double percentage;
  final int? correctCount;
  final int? wrongCount;
  final int? unansweredCount;

  const StudentExamHistoryItem({
    required this.id,
    required this.examId,
    required this.examTitle,
    required this.testType,
    this.courseName = '',
    this.moduleName = '',
    required this.attemptNumber,
    this.attemptedAt,
    required this.status,
    required this.score,
    required this.totalMarks,
    required this.percentage,
    this.correctCount,
    this.wrongCount,
    this.unansweredCount,
  });

  bool get isCourseTest => testType == 'course_test';
  bool get isGrandMock => testType == 'grand_mock';

  String get formattedIST => formatActivityISTDateTime(attemptedAt);

  static String normalizeStatus(String? raw) {
    final clean = (raw ?? '').trim().toLowerCase();
    if (clean == 'completed' || clean == 'attempted' || clean == 'submitted') {
      return 'Completed';
    }
    if (clean == 'in progress' ||
        clean == 'in_progress' ||
        clean == 'started') {
      return 'In Progress';
    }
    if (clean == 'abandoned' || clean == 'expired') {
      return 'Abandoned';
    }
    if (clean.isEmpty) return kUnavailableFromApi;
    return (raw ?? '').trim();
  }

  /// Returns null if [json] does not look like a real exam result document.
  static StudentExamHistoryItem? tryFromJson(
    Map<String, dynamic> json, {
    Map<String, ExamSummaryModel>? examsById,
  }) {
    final hasResultShape =
        json.containsKey('examId') ||
        json.containsKey('totalMarks') ||
        json.containsKey('attemptNumber') ||
        json.containsKey('totalCorrect') ||
        json.containsKey('score');
    if (!hasResultShape) return null;

    final dynamic examField = json['examId'] ?? json['exam'];
    String parsedExamId = '';
    String parsedTitle = '';
    String parsedType = '';
    String parsedCourseName = '';
    String parsedModuleName = '';

    if (examField is Map) {
      final em = Map<String, dynamic>.from(examField);
      parsedExamId = (em['_id'] ?? em['id'] ?? '').toString().trim();
      parsedTitle = (em['title'] ?? '').toString().trim();
      parsedType = (em['testType'] ?? '').toString().trim().toLowerCase();
      parsedCourseName = (em['courseName'] ?? '').toString().trim();
      parsedModuleName = (em['moduleName'] ?? '').toString().trim();
    } else if (examField != null) {
      parsedExamId = examField.toString().trim();
    }

    final catalog = (examsById != null && parsedExamId.isNotEmpty)
        ? examsById[parsedExamId]
        : null;
    if (catalog != null) {
      if (parsedTitle.isEmpty) parsedTitle = catalog.title;
      if (parsedType.isEmpty) {
        parsedType = catalog.isCourseTest ? 'course_test' : 'grand_mock';
      }
      if (parsedCourseName.isEmpty) {
        parsedCourseName = catalog.displayCourseName ?? '';
      }
      if (parsedModuleName.isEmpty) {
        parsedModuleName = catalog.moduleName ?? '';
      }
    }

    if (parsedType.isNotEmpty) {
      final norm = parsedType.replaceAll('-', '_').replaceAll(' ', '_');
      if (norm.contains('course')) {
        parsedType = 'course_test';
      } else if (norm.contains('grand') || norm == 'mock') {
        parsedType = 'grand_mock';
      }
    } else if (parsedCourseName.isNotEmpty) {
      parsedType = 'course_test';
    } else {
      parsedType = 'unknown';
    }

    final score = _toDouble(json['score'] ?? json['finalScore']);
    final totalMarks = _toDouble(
      json['totalMarks'] ?? json['total_marks'] ?? json['maximumScore'],
    );
    final pct = json['percentage'] != null
        ? _toDouble(json['percentage'])
        : (totalMarks > 0 ? (score / totalMarks) * 100 : 0.0);

    final int? correct = _toNullableInt(
      json['totalCorrect'] ?? json['correctAnswers'] ?? json['correct'],
    );
    final int? wrong = _toNullableInt(
      json['totalWrong'] ?? json['wrongAnswers'] ?? json['wrong'],
    );
    final int? unanswered = _toNullableInt(
      json['unansweredQuestions'] ?? json['unanswered'],
    );

    final attNum = _toNullableInt(json['attemptNumber']) ?? 1;

    return StudentExamHistoryItem(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      examId: parsedExamId,
      examTitle: parsedTitle.isNotEmpty ? parsedTitle : 'Exam Attempt',
      testType: parsedType,
      courseName: parsedCourseName,
      moduleName: parsedModuleName,
      attemptNumber: attNum > 0 ? attNum : 1,
      attemptedAt: _parseDate(
        json['createdAt'] ?? json['submittedAt'] ?? json['updatedAt'],
      ),
      status: normalizeStatus(
        (json['status'] ?? json['attemptStatus'])?.toString(),
      ),
      score: score,
      totalMarks: totalMarks,
      percentage: double.parse(pct.toStringAsFixed(2)),
      correctCount: correct,
      wrongCount: wrong,
      unansweredCount: unanswered,
    );
  }
}

double _toDouble(dynamic value) {
  if (value is double) return value;
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? 0.0;
}

int? _toNullableInt(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString().trim());
}

DateTime? _parseDate(dynamic value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  return DateTime.tryParse(value.toString().trim());
}
