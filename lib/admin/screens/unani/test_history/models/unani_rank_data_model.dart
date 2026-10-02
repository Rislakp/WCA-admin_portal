/// Model representing an individual student's test attempt and rank performance.
class UnaniStudentRankModel {
  final String studentId;
  final String studentName;
  final double score;
  final double totalMarks;
  final String? profileImage;

  UnaniStudentRankModel({
    required this.studentId,
    required this.studentName,
    required this.score,
    required this.totalMarks,
    this.profileImage,
  });

  /// Calculates percentage score rounded to nearest whole percentage or 1 decimal.
  double get percentage => totalMarks > 0 ? (score / totalMarks) * 100 : 0.0;

  String get formattedPercentage =>
      '${percentage.toStringAsFixed(percentage.truncateToDouble() == percentage ? 0 : 1)}%';

  factory UnaniStudentRankModel.fromJson(
    Map<String, dynamic> json, {
    double defaultTotalMarks = 300.0,
  }) {
    final double sc = double.tryParse(json['score']?.toString() ?? '0') ?? 0.0;
    final double tm =
        double.tryParse(
          json['totalMarks']?.toString() ?? '$defaultTotalMarks',
        ) ??
        defaultTotalMarks;
    final rawImg =
        json['profileImage'] ??
        json['profile_image'] ??
        json['avatarUrl'] ??
        json['avatar'];
    return UnaniStudentRankModel(
      studentId: json['studentId']?.toString() ?? '',
      studentName: json['studentName']?.toString() ?? 'Anonymous Student',
      score: sc,
      totalMarks: tm,
      profileImage: rawImg?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'studentId': studentId,
      'studentName': studentName,
      'score': score,
      'totalMarks': totalMarks,
      'percentage': percentage,
      if (profileImage != null) 'profileImage': profileImage,
    };
  }
}

/// Model encapsulating full ranking data for a specific Unani Test.
class UnaniTestRankData {
  final String testId;
  final String testTitle;
  final int totalQuestions;
  final double totalMarks;
  final List<UnaniStudentRankModel> students;

  UnaniTestRankData({
    required this.testId,
    required this.testTitle,
    required this.totalQuestions,
    required this.totalMarks,
    required this.students,
  });

  /// Returns students sorted by score in descending order (highest score first).
  List<UnaniStudentRankModel> get sortedStudents {
    final list = List<UnaniStudentRankModel>.from(students);
    list.sort((a, b) => b.score.compareTo(a.score));
    return list;
  }

  int get totalAttended => students.length;
}
