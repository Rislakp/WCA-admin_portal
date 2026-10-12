
/// Model representing the summary details of a Grand Mock exam.
class ExamSummaryModel {
  final String id;
  final String title;
  final String testType;
  final String status;
  final String? courseId;
  final List<String> courseIds;
  final String? courseName;
  final List<String> courseNames;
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
    this.courseNames = const [],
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

  /// Formatted course name(s) for display.
  /// If multiple courses are associated, returns comma-separated distinct names:
  /// e.g. "multiple course 2, multiple course 1".
  String? get displayCourseName {
    final distinctNames = courseNames
        .map((n) => n.trim())
        .where((n) => n.isNotEmpty)
        .toSet()
        .toList();
    if (distinctNames.isNotEmpty) {
      return distinctNames.join(', ');
    }
    if (courseName != null && courseName!.trim().isNotEmpty) {
      return courseName!.trim();
    }
    return null;
  }

  /// Helper to check if the exam is a Course Test regardless of casing or formatting.
  bool get isCourseTest {
    final clean = testType.toLowerCase().trim().replaceAll('-', '_').replaceAll(' ', '_');
    return clean == 'course_test' ||
        clean == 'course' ||
        courseIds.isNotEmpty ||
        (courseId != null && courseId!.trim().isNotEmpty);
  }

  /// Returns a copy of this exam with course names resolved using [courseIdToNameMap].
  ExamSummaryModel resolveCourseNames(Map<String, String> courseIdToNameMap) {
    if (courseIdToNameMap.isEmpty) {
      return this;
    }

    final List<String> resolved = [];
    final Set<String> seen = {};

    void addName(String? name) {
      if (name == null) return;
      final clean = name.trim();
      if (clean.isNotEmpty && seen.add(clean.toLowerCase())) {
        resolved.add(clean);
      }
    }

    // 1. Resolve every ID in courseIds
    for (final id in courseIds) {
      final cleanId = id.trim();
      if (cleanId.isEmpty) continue;
      final name = courseIdToNameMap[cleanId] ??
          courseIdToNameMap[cleanId.toLowerCase()] ??
          courseIdToNameMap[cleanId.toUpperCase()];
      if (name != null) {
        addName(name);
      }
    }

    // 2. If courseIds didn't resolve anything, try courseId
    if (resolved.isEmpty && courseId != null && courseId!.trim().isNotEmpty) {
      final cleanId = courseId!.trim();
      final name = courseIdToNameMap[cleanId] ??
          courseIdToNameMap[cleanId.toLowerCase()] ??
          courseIdToNameMap[cleanId.toUpperCase()];
      if (name != null) {
        addName(name);
      }
    }

    // 3. If still empty, fall back to existing courseNames / courseName
    if (resolved.isEmpty) {
      for (final name in courseNames) {
        addName(name);
      }
      if (resolved.isEmpty && courseName != null && courseName!.trim().isNotEmpty) {
        for (final part in courseName!.split(',')) {
          addName(part);
        }
      }
    }

    if (resolved.isEmpty) {
      return this;
    }

    return copyWith(
      courseNames: resolved,
      courseName: resolved.join(', '),
    );
  }

  /// Creates a copy with optional updated fields.
  ExamSummaryModel copyWith({
    String? id,
    String? title,
    String? testType,
    String? status,
    String? courseId,
    List<String>? courseIds,
    String? courseName,
    List<String>? courseNames,
    String? moduleId,
    List<String>? moduleIds,
    String? moduleName,
    double? marksPerQuestion,
    int? durationMinutes,
    int? totalQuestions,
    int? studentsAttended,
    DateTime? createdAt,
    DateTime? updatedAt,
    int? v,
  }) {
    return ExamSummaryModel(
      id: id ?? this.id,
      title: title ?? this.title,
      testType: testType ?? this.testType,
      status: status ?? this.status,
      courseId: courseId ?? this.courseId,
      courseIds: courseIds ?? this.courseIds,
      courseName: courseName ?? this.courseName,
      courseNames: courseNames ?? this.courseNames,
      moduleId: moduleId ?? this.moduleId,
      moduleIds: moduleIds ?? this.moduleIds,
      moduleName: moduleName ?? this.moduleName,
      marksPerQuestion: marksPerQuestion ?? this.marksPerQuestion,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      totalQuestions: totalQuestions ?? this.totalQuestions,
      studentsAttended: studentsAttended ?? this.studentsAttended,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      v: v ?? this.v,
    );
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
    final List<String> parsedCourseNames = [];
    final Set<String> seenCourseNames = {};

    void addCourseName(dynamic name) {
      if (name == null) return;
      final str = name.toString().trim();
      if (str.isNotEmpty &&
          !parsedCourseIds.contains(str) &&
          seenCourseNames.add(str.toLowerCase())) {
        parsedCourseNames.add(str);
      }
    }

    // Direct courseNames candidate (e.g. ['course 1', 'course 2'])
    if (json['courseNames'] is List) {
      for (final item in json['courseNames'] as List) {
        addCourseName(item);
      }
    } else if (json['courseTitles'] is List) {
      for (final item in json['courseTitles'] as List) {
        addCourseName(item);
      }
    }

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
            final title = (item['title'] ??
                    item['name'] ??
                    item['courseTitle'] ??
                    item['courseName'])
                ?.toString();
            addCourseName(title);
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
        final title = (candidate['title'] ??
                candidate['name'] ??
                candidate['courseTitle'] ??
                candidate['courseName'])
            ?.toString();
        addCourseName(title);
      } else if (candidate != null) {
        final id = candidate.toString().trim();
        if (id.isNotEmpty) {
          parsedCourseIds.add(id);
        }
      }
    }

    final rawCourseName = (json['courseName'] ?? json['courseTitle'])?.toString();
    if (rawCourseName != null &&
        rawCourseName.trim().isNotEmpty &&
        !parsedCourseIds.contains(rawCourseName.trim())) {
      if (rawCourseName.contains(',')) {
        for (final part in rawCourseName.split(',')) {
          if (!parsedCourseIds.contains(part.trim())) {
            addCourseName(part);
          }
        }
      } else {
        addCourseName(rawCourseName);
      }
    }

    final String? extractedCourseId =
        parsedCourseIds.isNotEmpty ? parsedCourseIds.first : null;

    final String? extractedCourseName = parsedCourseNames.isNotEmpty
        ? parsedCourseNames.join(', ')
        : (rawCourseName?.trim().isNotEmpty == true ? rawCourseName!.trim() : null);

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
      courseNames: parsedCourseNames,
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
      if (courseNames.isNotEmpty) 'courseNames': courseNames,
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
    return 'ExamSummaryModel(id: $id, title: $title, testType: $testType, courseId: $courseId, courseIds: $courseIds, courseName: $courseName, courseNames: $courseNames, moduleId: $moduleId, moduleIds: $moduleIds, moduleName: $moduleName, marksPerQuestion: $marksPerQuestion, durationMinutes: $durationMinutes, totalQuestions: $totalQuestions, studentsAttended: $studentsAttended, createdAt: $createdAt, updatedAt: $updatedAt, v: $v)';
  }
}
