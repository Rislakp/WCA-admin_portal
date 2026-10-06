/// Dedicated model for Unani Grand Mock Test History
class UnaniTestHistoryItem {
  final String id;
  final String title;
  final String courseId;
  final String examType;
  final int totalQuestions;
  final int duration;
  final num marksPerQuestion;
  final int attended;
  final String status;
  final DateTime? createdAt;
  final String? createdAtRaw;

  UnaniTestHistoryItem({
    required this.id,
    required this.title,
    required this.courseId,
    required this.examType,
    required this.totalQuestions,
    required this.duration,
    required this.marksPerQuestion,
    required this.attended,
    this.status = '',
    this.createdAt,
    this.createdAtRaw,
  });

  factory UnaniTestHistoryItem.fromJson(Map<String, dynamic> json) {
    final rawId = json['_id'] ?? json['id'] ?? '';
    final rawDate = json['createdAt']?.toString();
    DateTime? parsedDate;
    if (rawDate != null && rawDate.isNotEmpty) {
      parsedDate = DateTime.tryParse(rawDate);
    }

    return UnaniTestHistoryItem(
      id: rawId.toString(),
      title: json['title']?.toString() ?? 'Untitled Unani Test',
      courseId: json['courseId']?.toString() ?? 'unani',
      examType: (json['examType'] ?? json['testType'] ?? 'grand_mock_test')
          .toString(),
      totalQuestions:
          (json['totalQuestions'] as num?)?.toInt() ??
          (json['questions'] is List ? (json['questions'] as List).length : 0),
      duration:
          (json['durationMinutes'] as num?)?.toInt() ??
          (json['duration'] as num?)?.toInt() ??
          0,
      marksPerQuestion:
          (json['marksPerQuestion'] as num?) ??
          (json['marks'] as num?) ??
          (json['marks_per_question'] as num?) ??
          4,
      attended:
          ((json['attended'] ?? json['attendedCount']) as num?)?.toInt() ?? 0,
      status: json['status']?.toString() ?? '',
      createdAt: parsedDate,
      createdAtRaw: rawDate,
    );
  }

  /// Ensures strict isolation and validity: only unani grand mock tests
  bool get isGrandMock =>
      courseId.toLowerCase() == 'unani' &&
      (examType.toLowerCase() == 'grand_mock_test' ||
          examType.toLowerCase() == 'grand_mock' ||
          examType.toLowerCase() == 'mock');

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      '_id': id,
      'title': title,
      'courseId': courseId,
      'examType': examType,
      'totalQuestions': totalQuestions,
      'duration': duration,
      'marksPerQuestion': marksPerQuestion,
      'attended': attended,
      'status': status,
      'createdAt': createdAtRaw ?? createdAt?.toIso8601String(),
    };
  }
}

class UnaniTestHistoryResponse {
  final bool success;
  final List<UnaniTestHistoryItem> tests;
  final int total;
  final int page;
  final int limit;

  UnaniTestHistoryResponse({
    required this.success,
    required this.tests,
    required this.total,
    required this.page,
    required this.limit,
  });

  factory UnaniTestHistoryResponse.fromJson(Map<String, dynamic> json) {
    final data = json['data'] ?? json['exams'] ?? json['tests'];
    List<UnaniTestHistoryItem> parsedTests = [];
    int total = 0;
    int page = 1;
    int limit = 10;

    if (data is Map<String, dynamic>) {
      final testsList = data['tests'] ?? data['exams'] ?? data['history'];
      if (testsList is List) {
        parsedTests = testsList
            .whereType<Map<String, dynamic>>()
            .map((item) => UnaniTestHistoryItem.fromJson(item))
            .where((item) => item.isGrandMock)
            .toList();
      }
      total = (data['total'] as num?)?.toInt() ?? parsedTests.length;
      page = (data['page'] as num?)?.toInt() ?? 1;
      limit = (data['limit'] as num?)?.toInt() ?? 10;
    } else if (data is List) {
      parsedTests = data
          .whereType<Map<String, dynamic>>()
          .map((item) => UnaniTestHistoryItem.fromJson(item))
          .where((item) => item.isGrandMock)
          .toList();
      total = parsedTests.length;
    }

    return UnaniTestHistoryResponse(
      success: json['success'] == true || json['status'] == 'success',
      tests: parsedTests,
      total: total,
      page: page,
      limit: limit,
    );
  }
}
