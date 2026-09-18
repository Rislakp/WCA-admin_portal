class DashboardData {
  final int totalEnrolledStudents;
  final int activeMedicalCourses;
  final num monthlyRevenue;
  final int liveWebinarsCompleted;
  final Map<String, String>? growth;

  DashboardData({
    required this.totalEnrolledStudents,
    required this.activeMedicalCourses,
    required this.monthlyRevenue,
    required this.liveWebinarsCompleted,
    this.growth,
  });
}
