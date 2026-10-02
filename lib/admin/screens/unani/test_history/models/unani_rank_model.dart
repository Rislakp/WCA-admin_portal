/// Dedicated model for Unani Exam Rank & Leaderboard Data
class UnaniExamSummary {
  final String id;
  final String title;
  final String courseId;
  final String examType;
  final int totalQuestions;
  final int duration;

  UnaniExamSummary({
    required this.id,
    required this.title,
    required this.courseId,
    required this.examType,
    required this.totalQuestions,
    required this.duration,
  });

  factory UnaniExamSummary.fromJson(Map<String, dynamic> json) {
    return UnaniExamSummary(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      title: json['title']?.toString() ?? '',
      courseId: json['courseId']?.toString() ?? 'unani',
      examType: json['examType']?.toString() ?? 'grand_mock_test',
      totalQuestions: (json['totalQuestions'] as num?)?.toInt() ?? 0,
      duration: (json['duration'] as num?)?.toInt() ?? 0,
    );
  }
}

class UnaniRankingStudent {
  final int rank;
  final String studentId;
  final String studentName;
  final num score;
  final int correct;
  final int wrong;
  final int unanswered;
  final num percentage;
  final int timeTakenSeconds;
  final DateTime? submittedAt;
  final String? submittedAtRaw;
  final String? profileImage;

  UnaniRankingStudent({
    required this.rank,
    required this.studentId,
    required this.studentName,
    required this.score,
    required this.correct,
    required this.wrong,
    required this.unanswered,
    required this.percentage,
    required this.timeTakenSeconds,
    this.submittedAt,
    this.submittedAtRaw,
    this.profileImage,
  });

  factory UnaniRankingStudent.fromJson(
    Map<String, dynamic> json,
    int fallbackRank,
  ) {
    final rawDate = json['submittedAt']?.toString();
    DateTime? parsedDate;
    if (rawDate != null && rawDate.isNotEmpty) {
      parsedDate = DateTime.tryParse(rawDate);
    }

    final rawImage =
        json['profileImage'] ??
        json['profile_image'] ??
        json['avatarUrl'] ??
        json['avatar'] ??
        json['imageUrl'];
    final String? profileImg =
        (rawImage != null && rawImage.toString().trim().isNotEmpty)
        ? rawImage.toString().trim()
        : null;

    return UnaniRankingStudent(
      rank: (json['rank'] as num?)?.toInt() ?? fallbackRank,
      studentId: (json['studentId'] ?? json['regId'] ?? json['id'] ?? '')
          .toString(),
      studentName: (json['studentName'] ?? json['name'] ?? 'Student')
          .toString(),
      score: (json['score'] as num?) ?? 0,
      correct: (json['correct'] as num?)?.toInt() ?? 0,
      wrong: (json['wrong'] as num?)?.toInt() ?? 0,
      unanswered: (json['unanswered'] as num?)?.toInt() ?? 0,
      percentage: (json['percentage'] as num?) ?? 0,
      timeTakenSeconds:
          (json['timeTakenSeconds'] as num?)?.toInt() ??
          (json['timeTaken'] is num ? (json['timeTaken'] as num).toInt() : 0),
      submittedAt: parsedDate,
      submittedAtRaw: rawDate,
      profileImage: profileImg,
    );
  }

  UnaniRankingStudent copyWith({
    int? rank,
    String? studentId,
    String? studentName,
    num? score,
    int? correct,
    int? wrong,
    int? unanswered,
    num? percentage,
    int? timeTakenSeconds,
    DateTime? submittedAt,
    String? submittedAtRaw,
    String? profileImage,
    bool clearProfileImage = false,
  }) {
    return UnaniRankingStudent(
      rank: rank ?? this.rank,
      studentId: studentId ?? this.studentId,
      studentName: studentName ?? this.studentName,
      score: score ?? this.score,
      correct: correct ?? this.correct,
      wrong: wrong ?? this.wrong,
      unanswered: unanswered ?? this.unanswered,
      percentage: percentage ?? this.percentage,
      timeTakenSeconds: timeTakenSeconds ?? this.timeTakenSeconds,
      submittedAt: submittedAt ?? this.submittedAt,
      submittedAtRaw: submittedAtRaw ?? this.submittedAtRaw,
      profileImage: clearProfileImage
          ? null
          : (profileImage ?? this.profileImage),
    );
  }

  String get formattedTimeTaken {
    if (timeTakenSeconds <= 0) return '0s';
    final int minutes = timeTakenSeconds ~/ 60;
    final int seconds = timeTakenSeconds % 60;
    if (minutes > 0 && seconds > 0) {
      return '${minutes}m ${seconds}s';
    } else if (minutes > 0) {
      return '${minutes}m';
    } else {
      return '${seconds}s';
    }
  }

  String get formattedPercentage {
    return '${percentage.toStringAsFixed(percentage.truncateToDouble() == percentage ? 0 : 1)}%';
  }
}

class UnaniExamRankResponse {
  final bool success;
  final UnaniExamSummary? exam;
  final List<UnaniRankingStudent> rankings;

  UnaniExamRankResponse({
    required this.success,
    this.exam,
    required this.rankings,
  });

  factory UnaniExamRankResponse.fromJson(Map<String, dynamic> json) {
    final data = json['data'];
    UnaniExamSummary? exam;
    List<UnaniRankingStudent> rankings = [];

    if (data is Map<String, dynamic>) {
      if (data['exam'] is Map<String, dynamic>) {
        exam = UnaniExamSummary.fromJson(data['exam'] as Map<String, dynamic>);
      }
      final rawRankings = data['rankings'];
      if (rawRankings is List) {
        int idx = 1;
        for (final item in rawRankings) {
          if (item is Map<String, dynamic>) {
            rankings.add(UnaniRankingStudent.fromJson(item, idx));
            idx++;
          }
        }
      }
    }

    return UnaniExamRankResponse(
      success: json['success'] == true || json['status'] == 'success',
      exam: exam,
      rankings: rankings,
    );
  }
}
