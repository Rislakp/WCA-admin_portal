/// Model representing a single question with its options and correct answer.
class QuestionModel {
  final String? id;
  final String questionText;
  final Map<String, String> options;
  final String correctOption;
  final String? imageUrl;
  final String? explanation;

  const QuestionModel({
    this.id,
    required this.questionText,
    required this.options,
    required this.correctOption,
    this.imageUrl,
    this.explanation,
  });

  /// Helper getters for standard A, B, C, D options
  String get optionA => options['A'] ?? '';
  String get optionB => options['B'] ?? '';
  String get optionC => options['C'] ?? '';
  String get optionD => options['D'] ?? '';

  /// Factory constructor to parse a [QuestionModel] from JSON map.
  factory QuestionModel.fromJson(Map<String, dynamic> json) {
    Map<String, String> parsedOptions = {};
    if (json['options'] is Map) {
      final Map<dynamic, dynamic> rawOptions =
          json['options'] as Map<dynamic, dynamic>;
      parsedOptions = rawOptions.map(
        (key, value) => MapEntry(key.toString(), value?.toString() ?? ''),
      );
    }

    return QuestionModel(
      id: json['_id'] as String? ?? json['id'] as String?,
      questionText: json['questionText'] as String? ?? '',
      options: parsedOptions,
      correctOption: json['correctOption'] as String? ?? '',
      imageUrl:
          (json['imageUrl'] ??
                  json['image_url'] ??
                  json['imagePath'] ??
                  json['diagramUrl'])
              ?.toString(),
      explanation:
          (json['explanation'] ??
                  json['rationale'] ??
                  json['description'] ??
                  json['solution'])
              ?.toString(),
    );
  }

  /// Converts the question model instance back to a JSON map.
  Map<String, dynamic> toJson() {
    return {
      if (id != null) '_id': id,
      'questionText': questionText,
      'options': options,
      'correctOption': correctOption,
      if (imageUrl != null && imageUrl!.trim().isNotEmpty)
        'imageUrl': imageUrl!.trim(),
      if (explanation != null && explanation!.trim().isNotEmpty)
        'explanation': explanation!.trim(),
    };
  }
}

/// Model representing the complete detailed information of a Grand Mock exam.
class ExamDetailModel {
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
  final double negativeMarks;
  final int durationMinutes;
  final int totalQuestions;
  final List<QuestionModel> questions;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final int? v;

  const ExamDetailModel({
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
    this.negativeMarks = 0.0,
    required this.durationMinutes,
    required this.totalQuestions,
    required this.questions,
    this.createdAt,
    this.updatedAt,
    this.v,
  });

  bool get isCourseTest =>
      testType == 'course_test' || testType == 'Course Test';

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
    if (courseIds.isNotEmpty) {
      return courseIds.where((id) => id.trim().isNotEmpty).join(', ');
    }
    if (courseId != null && courseId!.trim().isNotEmpty) {
      return courseId!.trim();
    }
    return null;
  }

  /// Returns a copy of this exam detail with course names resolved using [courseIdToNameMap].
  ExamDetailModel resolveCourseNames(Map<String, String> courseIdToNameMap) {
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

    if (resolved.isEmpty && courseId != null && courseId!.trim().isNotEmpty) {
      final cleanId = courseId!.trim();
      final name = courseIdToNameMap[cleanId] ??
          courseIdToNameMap[cleanId.toLowerCase()] ??
          courseIdToNameMap[cleanId.toUpperCase()];
      if (name != null) {
        addName(name);
      }
    }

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
  ExamDetailModel copyWith({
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
    double? negativeMarks,
    int? durationMinutes,
    int? totalQuestions,
    List<QuestionModel>? questions,
    DateTime? createdAt,
    DateTime? updatedAt,
    int? v,
  }) {
    return ExamDetailModel(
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
      negativeMarks: negativeMarks ?? this.negativeMarks,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      totalQuestions: totalQuestions ?? this.totalQuestions,
      questions: questions ?? this.questions,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      v: v ?? this.v,
    );
  }

  String? get displayModuleName {
    if (moduleName != null && moduleName!.trim().isNotEmpty) {
      return moduleName!.trim();
    }
    if (moduleId != null && moduleId!.trim().isNotEmpty) {
      return moduleId!.trim();
    }
    return null;
  }

  /// Computed total maximum marks for the exam
  double get totalMarks =>
      marksPerQuestion *
      (totalQuestions > 0 ? totalQuestions : questions.length);

  /// Factory constructor to parse an [ExamDetailModel] from JSON map.
  factory ExamDetailModel.fromJson(Map<String, dynamic> json) {
    List<QuestionModel> parsedQuestions = [];
    if (json['questions'] is List) {
      parsedQuestions = (json['questions'] as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map((item) => QuestionModel.fromJson(item))
          .toList();
    }

    String? extractName(dynamic field, List<String> keys) {
      if (field == null) return null;
      if (field is String && field.trim().isNotEmpty) return field.trim();
      if (field is Map) {
        for (final k in keys) {
          final v = field[k];
          if (v != null && v.toString().trim().isNotEmpty) {
            return v.toString().trim();
          }
        }
      }
      return null;
    }

    final String rawTestType =
        json['testType'] as String? ?? json['type'] as String? ?? 'grand_mock';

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

    final String? rawCourseId =
        parsedCourseIds.isNotEmpty ? parsedCourseIds.first : null;

    String? rawCourseName = extractName(
      json['courseName'] ?? json['courseTitle'],
      ['title', 'courseTitle', 'name', 'courseName'],
    );
    if (rawCourseName == null && json['course'] is Map) {
      rawCourseName = extractName(
        json['course'],
        ['title', 'courseTitle', 'name', 'courseName'],
      );
    }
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

    final String? resolvedCourseName = parsedCourseNames.isNotEmpty
        ? parsedCourseNames.join(', ')
        : rawCourseName;

    final List<dynamic> moduleIdCandidates = [
      json['moduleIds'],
      json['modules'],
      json['moduleId'],
      json['module'],
    ];

    final Set<String> parsedModuleIds = {};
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
      } else if (candidate != null) {
        final id = candidate.toString().trim();
        if (id.isNotEmpty) {
          parsedModuleIds.add(id);
        }
      }
    }

    final String? rawModuleId =
        parsedModuleIds.isNotEmpty ? parsedModuleIds.first : null;

    final String? rawModuleName = extractName(
      json['moduleName'] ?? json['moduleTitle'] ?? json['module'],
      ['title', 'moduleName', 'name', 'moduleTitle'],
    );
    final dynamic rawNegativeMarks =
        json['negativeMarks'] ?? json['negativeMark'];
    final double parsedNegativeMarks = rawNegativeMarks is num
        ? rawNegativeMarks.toDouble()
        : (double.tryParse(rawNegativeMarks?.toString() ?? '') ?? 0.0);

    return ExamDetailModel(
      id: json['_id'] as String? ?? json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      testType: rawTestType,
      status: (json['status'] ?? 'Published').toString(),
      courseId: rawCourseId,
      courseIds: parsedCourseIds.toList(),
      courseName: resolvedCourseName,
      courseNames: parsedCourseNames,
      moduleId: rawModuleId,
      moduleIds: parsedModuleIds.toList(),
      moduleName: rawModuleName,
      marksPerQuestion: (json['marksPerQuestion'] as num?)?.toDouble() ?? 0.0,
      negativeMarks: parsedNegativeMarks,
      durationMinutes: (json['durationMinutes'] as num?)?.toInt() ?? 0,
      totalQuestions:
          (json['totalQuestions'] as num?)?.toInt() ?? parsedQuestions.length,
      questions: parsedQuestions,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'].toString())
          : null,
      v: (json['__v'] as num?)?.toInt(),
    );
  }

  /// Converts the exam detail model instance back to a JSON map.
  Map<String, dynamic> toJson() {
    return {
      '_id': id,
      'title': title,
      'testType': testType,
      'status': status,
      if (courseId != null) 'courseId': courseId,
      if (courseIds.isNotEmpty) 'courseIds': courseIds,
      if (courseIds.isNotEmpty) 'courses': courseIds,
      if (courseIds.isNotEmpty) 'registeredCourseIds': courseIds,
      if (courseNames.isNotEmpty) 'courseNames': courseNames,
      if (courseName != null) 'courseName': courseName,
      if (moduleId != null) 'moduleId': moduleId,
      if (moduleIds.isNotEmpty) 'moduleIds': moduleIds,
      if (moduleIds.isNotEmpty) 'modules': moduleIds,
      if (moduleName != null) 'moduleName': moduleName,
      'marksPerQuestion': marksPerQuestion,
      'negativeMarks': negativeMarks,
      'durationMinutes': durationMinutes,
      'totalQuestions': totalQuestions,
      'questions': questions.map((q) => q.toJson()).toList(),
      if (createdAt != null) 'createdAt': createdAt!.toIso8601String(),
      if (updatedAt != null) 'updatedAt': updatedAt!.toIso8601String(),
      if (v != null) '__v': v,
    };
  }
}
