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
  final String? courseName;
  final String? moduleId;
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
    this.courseName,
    this.moduleId,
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
    if (courseName != null && courseName!.trim().isNotEmpty) {
      return courseName!.trim();
    }
    if (courseId != null && courseId!.trim().isNotEmpty) {
      return courseId!.trim();
    }
    return null;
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

    final String? rawCourseId = json['courseId'] as String? ??
        (json['course'] is String
            ? json['course'] as String
            : (json['course'] is Map
                ? (json['course']['_id'] ?? json['course']['id'])?.toString()
                : null));

    final String? rawCourseName = extractName(
      json['courseName'] ?? json['courseTitle'] ?? json['course'],
      ['title', 'courseTitle', 'name', 'courseName'],
    );

    final String? rawModuleId = json['moduleId'] as String? ??
        (json['module'] is String
            ? json['module'] as String
            : (json['module'] is Map
                ? (json['module']['_id'] ?? json['module']['id'])?.toString()
                : null));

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
      courseName: rawCourseName,
      moduleId: rawModuleId,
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
      if (courseName != null) 'courseName': courseName,
      if (moduleId != null) 'moduleId': moduleId,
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
