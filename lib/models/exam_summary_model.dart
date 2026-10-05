
/// Model representing the summary details of a Grand Mock exam.
class ExamSummaryModel {
  final String id;
  final String title;
  final String testType;
  final String status;
  final String? courseId;
  final String? courseName;
  final String? moduleId;
  final String? moduleName;
  final double marksPerQuestion;
  final int durationMinutes;
  final int totalQuestions;
  final int studentsAttended;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final int? v;

  const ExamSummaryModel({
    required this.id,
    required this.title,
    this.testType = 'grand_mock',
    this.status = 'Published',
    this.courseId,
    this.courseName,
    this.moduleId,
    this.moduleName,
    required this.marksPerQuestion,
    required this.durationMinutes,
    required this.totalQuestions,
    this.studentsAttended = 0,
    this.createdAt,
    this.updatedAt,
    this.v,
  });

  /// Helper to check if the exam is a Course Test regardless of casing or formatting.
  bool get isCourseTest {
    final clean = testType.toLowerCase().trim().replaceAll('-', '_').replaceAll(' ', '_');
    return clean == 'course_test' ||
        clean == 'course' ||
        (courseId != null && courseId!.trim().isNotEmpty);
  }

  /// Factory constructor to create an [ExamSummaryModel] from JSON map.
  factory ExamSummaryModel.fromJson(Map<String, dynamic> json) {
    final rawType = (json['testType'] ?? json['type'] ?? '').toString();
    final cleanType = rawType.toLowerCase().trim().replaceAll('-', '_').replaceAll(' ', '_');

    // Parse course safely if it's a string, Map (populated), or missing
    String? extractedCourseId = json['courseId']?.toString();
    String? extractedCourseName = json['courseName']?.toString();
    final rawCourse = json['course'];
    if (rawCourse is Map) {
      extractedCourseId ??= rawCourse['_id']?.toString() ?? rawCourse['id']?.toString();
      extractedCourseName ??= rawCourse['name']?.toString() ?? rawCourse['title']?.toString();
    } else if (rawCourse is String && rawCourse.isNotEmpty) {
      extractedCourseId ??= rawCourse;
    }

    // Parse module safely if it's a string, Map (populated), or missing
    String? extractedModuleId = json['moduleId']?.toString();
    String? extractedModuleName = json['moduleName']?.toString();
    final rawModule = json['module'];
    if (rawModule is Map) {
      extractedModuleId ??= rawModule['_id']?.toString() ?? rawModule['id']?.toString();
      extractedModuleName ??= rawModule['name']?.toString() ?? rawModule['title']?.toString();
    } else if (rawModule is String && rawModule.isNotEmpty) {
      extractedModuleId ??= rawModule;
    }

    final isCourse = cleanType == 'course_test' ||
        cleanType == 'course' ||
        (extractedCourseId != null && extractedCourseId.trim().isNotEmpty);

    final normalizedType = isCourse ? 'course_test' : 'grand_mock';

    return ExamSummaryModel(
      id: json['_id'] as String? ?? json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      testType: normalizedType,
      status: (json['status'] ?? 'Published').toString(),
      courseId: extractedCourseId,
      courseName: extractedCourseName,
      moduleId: extractedModuleId,
      moduleName: extractedModuleName,
      marksPerQuestion: (json['marksPerQuestion'] as num?)?.toDouble() ?? 0.0,
      durationMinutes: (json['durationMinutes'] as num?)?.toInt() ?? 0,
      totalQuestions: (json['totalQuestions'] as num?)?.toInt() ?? 0,
      studentsAttended: (json['studentsAttended'] as num?)?.toInt() ?? 0,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'].toString())
          : null,
      v: (json['__v'] as num?)?.toInt(),
    );
  }

  /// Converts the model instance to a JSON map.
  Map<String, dynamic> toJson() {
    return {
      '_id': id,
      'title': title,
      'testType': testType,
      'status': status,
      if (courseId != null) 'courseId': courseId,
      if (courseName != null) 'courseName': courseName,
      if (moduleId != null) 'moduleId': moduleId,
      if (moduleName != null) 'moduleName': moduleName,
      'marksPerQuestion': marksPerQuestion,
      'durationMinutes': durationMinutes,
      'totalQuestions': totalQuestions,
      'studentsAttended': studentsAttended,
      if (createdAt != null) 'createdAt': createdAt!.toIso8601String(),
      if (updatedAt != null) 'updatedAt': updatedAt!.toIso8601String(),
      if (v != null) '__v': v,
    };
  }

  @override
  String toString() {
    return 'ExamSummaryModel(id: $id, title: $title, testType: $testType, courseId: $courseId, courseName: $courseName, moduleId: $moduleId, moduleName: $moduleName, marksPerQuestion: $marksPerQuestion, durationMinutes: $durationMinutes, totalQuestions: $totalQuestions, studentsAttended: $studentsAttended, createdAt: $createdAt, updatedAt: $updatedAt, v: $v)';
  }
}
