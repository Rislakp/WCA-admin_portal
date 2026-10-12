
/// Model representing the summary details of a Grand Mock exam.
class ExamSummaryModel {
  final String id;
  final String title;
  final String testType;
  final String status;
  final String? courseId;
  final List<String> courseIds;
  final String? courseName;
  final String? moduleId;
  final List<String> moduleIds;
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
    this.courseIds = const [],
    this.courseName,
    this.moduleId,
    this.moduleIds = const [],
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
        courseIds.isNotEmpty ||
        (courseId != null && courseId!.trim().isNotEmpty);
  }

  /// Factory constructor to create an [ExamSummaryModel] from JSON map.
  factory ExamSummaryModel.fromJson(Map<String, dynamic> json) {
    final rawType = (json['testType'] ?? json['type'] ?? '').toString();
    final cleanType = rawType.toLowerCase().trim().replaceAll('-', '_').replaceAll(' ', '_');

    final List<dynamic> courseIdCandidates = [
      json['courseIds'],
      json['courses'],
      json['registeredCourseIds'],
      json['registered_course_ids'],
      json['enrolled_courses'],
      json['enrolledCourses'],
      json['courseId'],
      json['course'],
    ];

    final Set<String> parsedCourseIds = {};
    String? extractedCourseName = json['courseName']?.toString();

    for (final candidate in courseIdCandidates) {
      if (candidate is List) {
        for (final item in candidate) {
          if (item is Map) {
            final id = (item['_id'] ??
                    item['id'] ??
                    item['courseId'] ??
                    item['course_id'])
                ?.toString()
                .trim();
            if (id != null && id.isNotEmpty) {
              parsedCourseIds.add(id);
            }
            extractedCourseName ??=
                (item['title'] ?? item['name'] ?? item['courseTitle'])
                    ?.toString();
          } else if (item != null) {
            final id = item.toString().trim();
            if (id.isNotEmpty) {
              parsedCourseIds.add(id);
            }
          }
        }
      } else if (candidate is Map) {
        final id = (candidate['_id'] ??
                candidate['id'] ??
                candidate['courseId'] ??
                candidate['course_id'])
            ?.toString()
            .trim();
        if (id != null && id.isNotEmpty) {
          parsedCourseIds.add(id);
        }
        extractedCourseName ??=
            (candidate['title'] ??
                    candidate['name'] ??
                    candidate['courseTitle'])
                ?.toString();
      } else if (candidate != null) {
        final id = candidate.toString().trim();
        if (id.isNotEmpty) {
          parsedCourseIds.add(id);
        }
      }
    }

    final String? extractedCourseId =
        parsedCourseIds.isNotEmpty ? parsedCourseIds.first : null;

    final List<dynamic> moduleIdCandidates = [
      json['moduleIds'],
      json['modules'],
      json['moduleId'],
      json['module'],
    ];

    final Set<String> parsedModuleIds = {};
    String? extractedModuleName = json['moduleName']?.toString();

    for (final candidate in moduleIdCandidates) {
      if (candidate is List) {
        for (final item in candidate) {
          if (item is Map) {
            final id = (item['_id'] ??
                    item['id'] ??
                    item['moduleId'] ??
                    item['module_id'])
                ?.toString()
                .trim();
            if (id != null && id.isNotEmpty) {
              parsedModuleIds.add(id);
            }
            extractedModuleName ??=
                (item['title'] ?? item['name'] ?? item['moduleTitle'])
                    ?.toString();
          } else if (item != null) {
            final id = item.toString().trim();
            if (id.isNotEmpty) {
              parsedModuleIds.add(id);
            }
          }
        }
      } else if (candidate is Map) {
        final id = (candidate['_id'] ??
                candidate['id'] ??
                candidate['moduleId'] ??
                candidate['module_id'])
            ?.toString()
            .trim();
        if (id != null && id.isNotEmpty) {
          parsedModuleIds.add(id);
        }
        extractedModuleName ??=
            (candidate['title'] ??
                    candidate['name'] ??
                    candidate['moduleTitle'])
                ?.toString();
      } else if (candidate != null) {
        final id = candidate.toString().trim();
        if (id.isNotEmpty) {
          parsedModuleIds.add(id);
        }
      }
    }

    final String? extractedModuleId =
        parsedModuleIds.isNotEmpty ? parsedModuleIds.first : null;

    final isCourse = cleanType == 'course_test' ||
        cleanType == 'course' ||
        parsedCourseIds.isNotEmpty ||
        (extractedCourseId != null && extractedCourseId.trim().isNotEmpty);

    final normalizedType = isCourse ? 'course_test' : 'grand_mock';

    return ExamSummaryModel(
      id: json['_id'] as String? ?? json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      testType: normalizedType,
      status: (json['status'] ?? 'Published').toString(),
      courseId: extractedCourseId,
      courseIds: parsedCourseIds.toList(),
      courseName: extractedCourseName,
      moduleId: extractedModuleId,
      moduleIds: parsedModuleIds.toList(),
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
      if (courseIds.isNotEmpty) 'courseIds': courseIds,
      if (courseIds.isNotEmpty) 'courses': courseIds,
      if (courseName != null) 'courseName': courseName,
      if (moduleId != null) 'moduleId': moduleId,
      if (moduleIds.isNotEmpty) 'moduleIds': moduleIds,
      if (moduleIds.isNotEmpty) 'modules': moduleIds,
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
    return 'ExamSummaryModel(id: $id, title: $title, testType: $testType, courseId: $courseId, courseIds: $courseIds, courseName: $courseName, moduleId: $moduleId, moduleIds: $moduleIds, moduleName: $moduleName, marksPerQuestion: $marksPerQuestion, durationMinutes: $durationMinutes, totalQuestions: $totalQuestions, studentsAttended: $studentsAttended, createdAt: $createdAt, updatedAt: $updatedAt, v: $v)';
  }
}
