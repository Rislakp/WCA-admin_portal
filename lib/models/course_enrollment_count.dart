class CourseEnrollmentCount {
  final String courseId;
  final String courseName;
  final int enrolledStudentCount;

  const CourseEnrollmentCount({
    required this.courseId,
    required this.courseName,
    required this.enrolledStudentCount,
  });

  factory CourseEnrollmentCount.fromJson(Map<String, dynamic> json) {
    return CourseEnrollmentCount(
      courseId: json['courseId']?.toString() ?? '',
      courseName: json['courseName']?.toString() ?? '',
      enrolledStudentCount: (json['enrolledStudentCount'] as num?)?.toInt() ?? 0,
    );
  }
}
