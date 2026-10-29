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
  String? get studentId =>
      _stringValue(['studentId', 'student_id', 'student._id', 'student.id', 'userId']);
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
  Object? get attemptNumber =>
      _firstValue(['attemptNumber', 'attempt_number', 'attempt', 'attemptsNumber', 'attemptCount', 'totalAttempts', 'attempts']);
  Object? get attempts =>
      _firstValue(['attempts', 'attemptNumber', 'attempt_number', 'totalAttempts']);
  String? get attemptStatus => _stringValue(['attemptStatus', 'status']);
  String? get submittedAt =>
      _stringValue(['submittedAt', 'submitted_at', 'submittedDate', 'createdAt']);

  String? get formattedSubmittedDate {
    final raw = submittedAt;
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final parsed = DateTime.tryParse(raw.trim());
      if (parsed != null) {
        return DateFormat('dd MMM yyyy, hh:mm a').format(parsed.toLocal());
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
