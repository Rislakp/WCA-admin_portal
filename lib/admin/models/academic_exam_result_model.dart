import 'package:homeopathy/models/pagination_meta.dart';
import 'package:intl/intl.dart';

class AcademicExamResultModel {
  final Map<String, dynamic> data;

  const AcademicExamResultModel({required this.data});

  factory AcademicExamResultModel.fromJson(Map<String, dynamic> json) {
    final nestedResult = json['result'];
    return AcademicExamResultModel(
      data: Map<String, dynamic>.from(
        nestedResult is Map ? nestedResult : json,
      ),
    );
  }

  String? get resultId => _stringValue(['_id', 'id', 'resultId']);
  String? get examId =>
      _stringValue(['examId', 'exam_id', 'exam.id', 'exam._id']);
  String? get studentId => _stringValue([
    'studentId',
    'student_id',
    'student._id',
    'student.id',
    'userId',
  ]);
  String? get studentName =>
      _stringValue(['student.name', 'user.name', 'studentName', 'name']) ??
      _stringValue(['student']) ??
      _stringValue(['studentId', 'student_id', 'userId']);
  String? get studentEmail =>
      _stringValue(['student.email', 'user.email', 'studentEmail', 'email']);
  Object? get score =>
      _firstValue(['score', 'marksObtained', 'totalScore', 'finalScore']);
  Object? get totalMarks =>
      _firstValue(['totalMarks', 'maxMarks', 'maximumScore']);
  Object? get percentage => _firstValue(['percentage']);
  Object? get totalAttempted =>
      _firstValue(['totalAttempted', 'attempted', 'questionsAttempted']);
  Object? get correct =>
      _firstValue(['correct', 'totalCorrect', 'correctAnswers']);
  Object? get wrong =>
      _firstValue(['wrong', 'totalWrong', 'incorrect', 'wrongAnswers']);
  Object? get unanswered =>
      _firstValue(['unanswered', 'totalUnanswered', 'unansweredQuestions']);
  Object? get attemptNumber => _firstValue([
    'attemptNumber',
    'attempt_number',
    'attempt',
    'attemptsNumber',
    'attemptCount',
    'totalAttempts',
    'attempts',
  ]);
  Object? get attempts => _firstValue([
    'attempts',
    'attemptNumber',
    'attempt_number',
    'totalAttempts',
  ]);
  int? get parsedAttemptNumber {
    final att = attemptNumber ?? attempts;
    if (att is int) return att;
    if (att is num) return att.toInt();
    if (att != null) return int.tryParse(att.toString().trim());
    return null;
  }

  String? get attemptStatus => _stringValue(['attemptStatus', 'status']);
  String? get submittedAt => _stringValue([
    'submittedAt',
    'submitted_at',
    'submittedDate',
    'createdAt',
  ]);

  String? get formattedSubmittedDate {
    final raw = submittedAt;
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final parsed = DateTime.tryParse(raw.trim());
      if (parsed != null) {
        final ist = parsed.toUtc().add(const Duration(hours: 5, minutes: 30));
        return '${DateFormat('dd MMM yyyy, hh:mm a').format(ist)} IST';
      }
    } catch (_) {}
    return raw;
  }

  List<({String label, Object value})> get availableDetails => [
    if (resultId != null) (label: 'Result ID', value: resultId!),
    if (studentName != null) (label: 'Student', value: studentName!),
    if (studentEmail != null) (label: 'Email', value: studentEmail!),
    if (score != null) (label: 'Score', value: score!),
    if (totalMarks != null) (label: 'Total Marks', value: totalMarks!),
    if (percentage != null) (label: 'Percentage', value: percentage!),
    if (totalAttempted != null)
      (label: 'Total Attempted', value: totalAttempted!),
    if (correct != null) (label: 'Correct', value: correct!),
    if (wrong != null) (label: 'Wrong', value: wrong!),
    if (unanswered != null) (label: 'Unanswered', value: unanswered!),
    if (attemptNumber != null) (label: 'Attempt Number', value: attemptNumber!),
    if (attempts != null) (label: 'Attempts', value: attempts!),
    if (attemptStatus != null) (label: 'Attempt Status', value: attemptStatus!),
    if (formattedSubmittedDate != null)
      (label: 'Submitted Date', value: formattedSubmittedDate!)
    else if (submittedAt != null)
      (label: 'Submitted Date', value: submittedAt!),
  ];

  Object? _firstValue(List<String> paths) {
    for (final path in paths) {
      Object? value = data;
      for (final segment in path.split('.')) {
        if (value is Map) {
          value = value[segment];
        } else {
          value = null;
          break;
        }
      }
      if (value != null && value.toString().trim().isNotEmpty) return value;
    }
    return null;
  }

  String? _stringValue(List<String> paths) {
    final value = _firstValue(paths);
    if (value == null) return null;
    if (value is Map) {
      final display = value['name'] ?? value['fullName'] ?? value['email'];
      return display?.toString();
    }
    return value.toString();
  }
}

/// Rich container for exam results API responses, maintaining full
/// backward compatibility with [PaginatedResponse<AcademicExamResultModel>].
class AdminExamResultsResponse
    extends PaginatedResponse<AcademicExamResultModel> {
  final int? total;
  final int? studentsAttended;
  final int? totalAttempts;
  final int? totalQuestions;
  final int? durationMinutes;
  final String? examTitle;
  final String? examTestType;
  final String? examStatus;
  final Map<String, dynamic>? rawResponse;

  const AdminExamResultsResponse({
    required super.data,
    required super.pagination,
    this.total,
    this.studentsAttended,
    this.totalAttempts,
    this.totalQuestions,
    this.durationMinutes,
    this.examTitle,
    this.examTestType,
    this.examStatus,
    this.rawResponse,
  });
}

/// Represents a unique student and all their exam attempts for an exam.
class StudentExamGroup {
  final String studentKey;
  final String? studentId;
  final String? studentName;
  final String? studentEmail;
  final List<AcademicExamResultModel> attempts;

  const StudentExamGroup({
    required this.studentKey,
    this.studentId,
    this.studentName,
    this.studentEmail,
    required this.attempts,
  });

  /// The most recent attempt submitted by the student (chronologically last)
  AcademicExamResultModel get latestAttempt => attempts.isNotEmpty
      ? attempts.last
      : const AcademicExamResultModel(data: {});

  /// The initial attempt submitted by the student (chronologically first)
  AcademicExamResultModel get firstAttempt => attempts.isNotEmpty
      ? attempts.first
      : const AcademicExamResultModel(data: {});

  /// Total number of attempts recorded for this student
  int get attemptCount => attempts.length;

  /// The highest score achieved across all recorded attempts for this student.
  Object? get bestScore {
    if (attempts.isEmpty) return null;
    num? maxNumeric;
    Object? bestRaw;
    for (final att in attempts) {
      final s = att.score;
      if (s == null) continue;
      num? numeric;
      if (s is num) {
        numeric = s;
      } else {
        numeric = num.tryParse(s.toString().trim());
      }
      if (numeric != null) {
        if (maxNumeric == null || numeric > maxNumeric) {
          maxNumeric = numeric;
          bestRaw = s;
        }
      } else {
        bestRaw ??= s;
      }
    }
    return bestRaw ?? latestAttempt.score;
  }

  /// Groups raw exam result records into distinct students with chronological attempts.
  static List<StudentExamGroup> groupResults(
    List<AcademicExamResultModel> rawResults,
  ) {
    if (rawResults.isEmpty) return const [];

    // 1. Expand any pre-grouped or nested attempts from backend
    final flatResults = <AcademicExamResultModel>[];
    for (final result in rawResults) {
      final attemptsData =
          result.data['attempts'] ??
          result.data['attemptHistory'] ??
          result.data['history'];
      if (attemptsData is List && attemptsData.isNotEmpty) {
        for (final item in attemptsData) {
          if (item is Map) {
            final merged = Map<String, dynamic>.from(item);
            if (!merged.containsKey('student') &&
                result.data.containsKey('student')) {
              merged['student'] = result.data['student'];
            }
            if (!merged.containsKey('studentId') && result.studentId != null) {
              merged['studentId'] = result.studentId;
            }
            if (!merged.containsKey('examId') && result.examId != null) {
              merged['examId'] = result.examId;
            }
            flatResults.add(AcademicExamResultModel.fromJson(merged));
          }
        }
      } else {
        flatResults.add(result);
      }
    }

    // 2. Resolve aliases and group by unique student
    final aliasToCanonical = <String, String>{};
    var fallbackIdCounter = 0;

    String resolveCanonicalKey(AcademicExamResultModel r) {
      final email = r.studentEmail?.trim().toLowerCase();
      final id = r.studentId?.trim().toLowerCase();
      final name = r.studentName?.trim().toLowerCase();

      String? canonical;
      if (email != null &&
          email.isNotEmpty &&
          aliasToCanonical.containsKey('email:$email')) {
        canonical = aliasToCanonical['email:$email'];
      } else if (id != null &&
          id.isNotEmpty &&
          aliasToCanonical.containsKey('id:$id')) {
        canonical = aliasToCanonical['id:$id'];
      } else if (name != null &&
          name.isNotEmpty &&
          aliasToCanonical.containsKey('name:$name') &&
          (email == null || email.isEmpty)) {
        canonical = aliasToCanonical['name:$name'];
      }

      canonical ??= (email != null && email.isNotEmpty
          ? 'email:$email'
          : (id != null && id.isNotEmpty
                ? 'id:$id'
                : (name != null && name.isNotEmpty
                      ? 'name:$name'
                      : 'res:${r.resultId ?? (++fallbackIdCounter)}')));

      if (email != null && email.isNotEmpty)
        aliasToCanonical['email:$email'] = canonical;
      if (id != null && id.isNotEmpty) aliasToCanonical['id:$id'] = canonical;
      if (name != null && name.isNotEmpty)
        aliasToCanonical['name:$name'] = canonical;

      return canonical;
    }

    final groupsMap = <String, List<AcademicExamResultModel>>{};
    final keyOrder = <String>[];

    for (final result in flatResults) {
      final key = resolveCanonicalKey(result);
      if (!groupsMap.containsKey(key)) {
        groupsMap[key] = [];
        keyOrder.add(key);
      }

      final existing = groupsMap[key]!;
      final alreadyExists =
          result.resultId != null &&
          result.resultId!.isNotEmpty &&
          existing.any((e) => e.resultId == result.resultId);
      if (!alreadyExists) {
        existing.add(result);
      }
    }

    // 3. Sort each student's attempts chronologically / by attempt number
    final groups = <StudentExamGroup>[];
    for (final key in keyOrder) {
      final list = groupsMap[key]!;
      list.sort((a, b) {
        final aNum = _parseAttemptNum(a);
        final bNum = _parseAttemptNum(b);
        if (aNum != null && bNum != null && aNum != bNum) {
          return aNum.compareTo(bNum);
        }
        final aDate = _parseDate(a.submittedAt);
        final bDate = _parseDate(b.submittedAt);
        if (aDate != null && bDate != null) {
          return aDate.compareTo(bDate);
        }
        return 0;
      });

      String? name;
      String? email;
      String? studentId;
      for (final att in list) {
        if (name == null || name.isEmpty) name = att.studentName;
        if (email == null || email.isEmpty) email = att.studentEmail;
        if (studentId == null || studentId.isEmpty) studentId = att.studentId;
      }

      groups.add(
        StudentExamGroup(
          studentKey: key,
          studentId: studentId,
          studentName: name,
          studentEmail: email,
          attempts: list,
        ),
      );
    }

    return groups;
  }

  static int? parseAttemptNum(AcademicExamResultModel r) =>
      r.parsedAttemptNumber;
  static int? _parseAttemptNum(AcademicExamResultModel r) =>
      r.parsedAttemptNumber;

  static DateTime? _parseDate(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    return DateTime.tryParse(raw.trim());
  }
}
