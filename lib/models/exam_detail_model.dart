import 'dart:convert';

/// Deeply clones a supported tableData structure (`Map` or `List`), or returns `null`.
dynamic cloneTableData(dynamic raw) {
  if (raw == null) return null;
  dynamic value = raw;
  if (value is String) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    try {
      value = jsonDecode(trimmed);
    } catch (_) {
      return null;
    }
  }
  if (value is Map || value is List) {
    return jsonDecode(jsonEncode(value));
  }
  return null;
}

String formatMatchPairOption(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return trimmed;
  if (!RegExp(r'^[A-FIVJL1,.;:\-\u2013\u2014\s]+$', caseSensitive: false)
      .hasMatch(trimmed)) {
    return trimmed;
  }

  final chunks = trimmed
      .split(RegExp(r'[,.;\s]+'))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();
  if (chunks.length < 3) return trimmed;

  final parsed = <Map<String, dynamic>>[];
  final usedRomans = <String>{};

  for (var chunk in chunks) {
    chunk = chunk.replaceAll(RegExp(r'[\u2013\u2014:]'), '-');
    chunk = chunk.replaceFirstMapped(
      RegExp(r'^AA(I{1,3}|IV|VI?)$', caseSensitive: false),
      (m) => 'A-${m.group(1)}',
    );
    chunk = chunk.replaceFirst(
      RegExp(r'^A-?(?:JL|J)$', caseSensitive: false),
      'A-I',
    );

    if (RegExp(r'^[A-F]$', caseSensitive: false).hasMatch(chunk)) {
      parsed.add({
        'key': chunk.toUpperCase(),
        'roman': null,
        'ambiguousIL': false,
      });
      continue;
    }

    final m = RegExp(
      r'^([A-F])\s*-?\s*([IVJL1]{1,4})$',
      caseSensitive: false,
    ).firstMatch(chunk);
    if (m == null) return trimmed;
    final key = m.group(1)!.toUpperCase();
    var rawRom = m.group(2)!.toUpperCase();

    if (rawRom == '1IV') {
      rawRom = 'IV';
    } else {
      rawRom = rawRom.replaceAll('1', 'I').replaceAll('J', 'I');
    }

    final isAmbiguousIL = rawRom == 'IL';
    if (isAmbiguousIL) {
      rawRom = 'II';
    } else {
      rawRom = rawRom.replaceAll('L', 'I');
    }

    if (!RegExp(r'^(?:I{1,3}|IV|VI?)$').hasMatch(rawRom)) return trimmed;
    usedRomans.add(rawRom);
    parsed.add({'key': key, 'roman': rawRom, 'ambiguousIL': isAmbiguousIL});
  }

  final romanPairCount = parsed.where((p) => p['roman'] != null).length;
  if (romanPairCount < 2) return trimmed;

  for (final item in parsed) {
    if (item['ambiguousIL'] == true &&
        usedRomans.contains('II') &&
        !usedRomans.contains('III')) {
      final otherHasII = parsed.any((p) => p != item && p['roman'] == 'II');
      if (otherHasII) {
        item['roman'] = 'III';
        usedRomans.add('III');
      }
    }
    if (item['roman'] == null) {
      item['roman'] = !usedRomans.contains('I')
          ? 'I'
          : (!usedRomans.contains('III') ? 'III' : 'I');
      usedRomans.add(item['roman'] as String);
    }
  }

  final distinctKeys = parsed.map((p) => p['key']).toSet();
  if (parsed.length < 3 || distinctKeys.length < 3) return trimmed;
  return parsed.map((p) => '${p['key']}-${p['roman']}').join(', ');
}

String formatOptionSequence(String raw, {bool isSequenceContext = false}) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return trimmed;
  if (!RegExp(r'^[A-Z,.;\-\s]+$').hasMatch(trimmed)) return trimmed;

  final hasSeparator = RegExp(r'[,.;\-\s]').hasMatch(trimmed);
  if (hasSeparator) {
    final tokens = trimmed.split(RegExp(r'[,.;\-\s]+')).where((t) => t.isNotEmpty).toList();
    if (tokens.isEmpty) return trimmed;
    final expanded = <String>[];
    for (final tok in tokens) {
      if (tok.length == 1) {
        expanded.add(tok);
      } else if (tok.length <= 5 && RegExp(r'^[A-F]+$').hasMatch(tok)) {
        expanded.addAll(tok.split(''));
      } else {
        return trimmed;
      }
    }
    if (expanded.length < 2 || expanded.length > 6) return trimmed;
    if (expanded.toSet().length != expanded.length) return trimmed;
    if (!isSequenceContext && expanded.length == 2 && !expanded.every((c) => 'ABCDEF'.contains(c))) {
      return trimmed;
    }
    return expanded.join(', ');
  }

  if (!RegExp(r'^[A-Z]{2,6}$').hasMatch(trimmed)) return trimmed;
  final chars = trimmed.split('');
  if (chars.toSet().length != chars.length) return trimmed;
  if (chars.length == 2) {
    return (isSequenceContext && RegExp(r'^[A-F]{2}$').hasMatch(trimmed))
        ? chars.join(', ')
        : trimmed;
  }
  final isOptionLabelPerm =
      (chars.length == 4 && chars.every((c) => 'ABCD'.contains(c))) ||
      (chars.length == 5 && chars.every((c) => 'ABCDE'.contains(c)));
  if (isSequenceContext || isOptionLabelPerm) {
    return chars.join(', ');
  }
  return trimmed;
}

Map<String, String> normalizeOptionMapSequences(
  Map<String, String> options, {
  String? questionType,
}) {
  final values = ['A', 'B', 'C', 'D'].map((k) => (options[k] ?? '').trim()).toList();
  final sepSeqCount = values
      .where((v) =>
          RegExp(r'^[A-Z](?:[,.;\-\s]+[A-Z]){1,5}$').hasMatch(v) ||
          RegExp(r'^[A-F]+(?:[,.;\-\s]+[A-F]+){1,5}$').hasMatch(v))
      .length;
  final compactPermCount = values
      .where((v) => RegExp(r'^[ABCD]{4}$').hasMatch(v) && v.split('').toSet().length == 4)
      .length;
  final isSeqCtx = sepSeqCount >= 1 ||
      compactPermCount >= 2 ||
      questionType == 'multiple_statement' ||
      questionType == 'match_list';

  final out = Map<String, String>.from(options);
  for (final k in ['A', 'B', 'C', 'D']) {
    final val = out[k];
    if (val != null) {
      final matchFormatted = formatMatchPairOption(val);
      out[k] = matchFormatted != val
          ? matchFormatted
          : formatOptionSequence(val, isSequenceContext: isSeqCtx);
    }
  }
  return out;
}

/// Model representing a single question with its options and correct answer.
class QuestionModel {
  final String? id;
  final String questionType;
  final String questionText;
  final Map<String, dynamic>? questionData;
  final String? passage;
  final dynamic tableData;
  final Map<String, String> options;
  final Map<String, String>? optionLabels;
  final String? optionLabelStyle;
  final String correctOption;
  final String? imageUrl;
  final String? imageCaption;
  final Map<String, dynamic>? optionImages;
  final String? explanation;
  final String? sourceQuestionId;
  final int? questionNumber;
  final String? subject;
  final String? chapter;
  final String? topic;
  final bool isExtracted;
  final bool? approved;
  final bool? needsReview;
  final List<String> reviewReasons;
  final List<String> uncertainFields;
  final double? extractionConfidence;
  final String? extractionSessionId;
  final String? extractedQuestionId;
  final String? reviewedBy;
  final DateTime? reviewedAt;

  const QuestionModel({
    this.id,
    this.questionType = 'standard_mcq',
    required this.questionText,
    this.questionData,
    this.passage,
    this.tableData,
    required this.options,
    this.optionLabels,
    this.optionLabelStyle,
    required this.correctOption,
    this.imageUrl,
    this.imageCaption,
    this.optionImages,
    this.explanation,
    this.sourceQuestionId,
    this.questionNumber,
    this.subject,
    this.chapter,
    this.topic,
    this.isExtracted = false,
    this.approved,
    this.needsReview,
    this.reviewReasons = const [],
    this.uncertainFields = const [],
    this.extractionConfidence,
    this.extractionSessionId,
    this.extractedQuestionId,
    this.reviewedBy,
    this.reviewedAt,
  });

  /// Helper getters for standard A, B, C, D options
  String get optionA => options['A'] ?? '';
  String get optionB => options['B'] ?? '';
  String get optionC => options['C'] ?? '';
  String get optionD => options['D'] ?? '';

  /// Returns the original display label for a canonical option key ('A'-'D').
  String displayLabelFor(String key) {
    final label = optionLabels?[key];
    if (label != null && label.trim().isNotEmpty) return label.trim();
    return key;
  }

  /// Factory constructor to parse a [QuestionModel] from JSON map.
  factory QuestionModel.fromJson(Map<String, dynamic> json) {
    Map<String, String> parsedOptions = {};
    final dynamic rawOpts = json['options'];
    if (rawOpts is Map) {
      parsedOptions = rawOpts.map(
        (key, value) => MapEntry(key.toString(), value?.toString() ?? ''),
      );
    } else if (rawOpts is List) {
      const letters = ['A', 'B', 'C', 'D', 'E', 'F'];
      for (var i = 0; i < rawOpts.length && i < letters.length; i++) {
        final item = rawOpts[i];
        final text = (item is Map && item.containsKey('text'))
            ? (item['text']?.toString() ?? '')
            : (item?.toString() ?? '');
        parsedOptions[letters[i]] = text;
      }
    }

    parsedOptions = normalizeOptionMapSequences(
      parsedOptions,
      questionType: json['questionType']?.toString(),
    );

    String parsedCorrect = '';
    final dynamic rawCorrect =
        json['correctOption'] ?? json['correctAnswer'] ?? json['answer'];
    if (rawCorrect != null) {
      final upper = rawCorrect.toString().trim().toUpperCase();
      if (upper == '1' || upper == 'OPTION 1' || upper == 'OPTION A') {
        parsedCorrect = 'A';
      } else if (upper == '2' || upper == 'OPTION 2' || upper == 'OPTION B') {
        parsedCorrect = 'B';
      } else if (upper == '3' || upper == 'OPTION 3' || upper == 'OPTION C') {
        parsedCorrect = 'C';
      } else if (upper == '4' || upper == 'OPTION 4' || upper == 'OPTION D') {
        parsedCorrect = 'D';
      } else if (upper == 'A' || upper == 'B' || upper == 'C' || upper == 'D') {
        parsedCorrect = upper;
      } else {
        parsedCorrect = rawCorrect.toString().trim();
      }
    }

    final List<String> reasons = [];
    if (json['reviewReasons'] is List) {
      for (final r in (json['reviewReasons'] as List)) {
        final clean = r?.toString().trim() ?? '';
        if (clean.isNotEmpty && !reasons.contains(clean)) reasons.add(clean);
      }
    }
    final List<String> uncertain = [];
    if (json['uncertainFields'] is List) {
      for (final u in (json['uncertainFields'] as List)) {
        final clean = u?.toString().trim() ?? '';
        if (clean.isNotEmpty && !uncertain.contains(clean)) uncertain.add(clean);
      }
    }
    final bool? parsedApproved = json['approved'] is bool
        ? json['approved'] as bool
        : null;
    final bool? parsedNeedsReview = json['needsReview'] is bool
        ? json['needsReview'] as bool
        : null;
    final double? parsedConfidence = json['extractionConfidence'] != null
        ? double.tryParse(json['extractionConfidence'].toString())
        : null;
    final String? parsedSessionId = json['extractionSessionId']?.toString().trim();
    final String? parsedExtractedId = json['extractedQuestionId']?.toString().trim();
    final String? parsedReviewedBy = json['reviewedBy']?.toString().trim();
    final DateTime? parsedReviewedAt = json['reviewedAt'] != null
        ? DateTime.tryParse(json['reviewedAt'].toString())
        : null;
    final bool isExtracted = json['isExtracted'] == true ||
        (parsedSessionId != null && parsedSessionId.isNotEmpty) ||
        (parsedExtractedId != null && parsedExtractedId.isNotEmpty) ||
        parsedApproved != null ||
        parsedNeedsReview != null ||
        reasons.isNotEmpty ||
        uncertain.isNotEmpty ||
        parsedConfidence != null ||
        (parsedReviewedBy != null && parsedReviewedBy.isNotEmpty) ||
        parsedReviewedAt != null;

    return QuestionModel(
      id: (json['_id'] ?? json['id'])?.toString(),
      questionType:
          (json['questionType']?.toString().trim().isNotEmpty == true)
          ? json['questionType'].toString().trim()
          : 'standard_mcq',
      questionText: (json['questionText'] ?? json['question'])?.toString() ?? '',
      questionData: json['questionData'] is Map
          ? Map<String, dynamic>.from(json['questionData'] as Map)
          : null,
      passage: json['passage']?.toString(),
      tableData: cloneTableData(json['tableData']),
      options: parsedOptions,
      correctOption: parsedCorrect,
      imageUrl:
          (json['imageUrl'] ??
                  json['image_url'] ??
                  json['image'] ??
                  json['questionImage'] ??
                  json['imgUrl'] ??
                  json['imagePath'] ??
                  json['diagramUrl'])
              ?.toString(),
      imageCaption: (json['imageCaption'] ??
              (json['questionData'] is Map
                  ? (json['questionData']['imageCaption'] ??
                        json['questionData']['image_caption'])
                  : null))
          ?.toString(),
      optionImages: json['optionImages'] is Map
          ? Map<String, dynamic>.from(json['optionImages'] as Map)
          : null,
      explanation:
          (json['explanation'] ??
                  json['rationale'] ??
                  json['description'] ??
                  json['solution'])
              ?.toString(),
      sourceQuestionId: json['sourceQuestionId']?.toString(),
      optionLabels: json['optionLabels'] is Map
          ? (json['optionLabels'] as Map).map(
              (k, v) => MapEntry(k.toString(), v?.toString() ?? k.toString()),
            )
          : null,
      optionLabelStyle: json['optionLabelStyle']?.toString(),
      questionNumber: json['questionNumber'] != null
          ? int.tryParse(json['questionNumber'].toString())
          : null,
      subject: json['subject']?.toString(),
      chapter: json['chapter']?.toString(),
      topic: json['topic']?.toString(),
      isExtracted: isExtracted,
      approved: parsedApproved,
      needsReview: parsedNeedsReview,
      reviewReasons: reasons,
      uncertainFields: uncertain,
      extractionConfidence: parsedConfidence,
      extractionSessionId:
          parsedSessionId != null && parsedSessionId.isNotEmpty
          ? parsedSessionId
          : null,
      extractedQuestionId:
          parsedExtractedId != null && parsedExtractedId.isNotEmpty
          ? parsedExtractedId
          : null,
      reviewedBy:
          parsedReviewedBy != null && parsedReviewedBy.isNotEmpty
          ? parsedReviewedBy
          : null,
      reviewedAt: parsedReviewedAt,
    );
  }

  /// Converts the question model instance back to a JSON map.
  Map<String, dynamic> toJson() {
    return {
      if (id != null) '_id': id,
      'questionType': questionType,
      'questionText': questionText,
      if (questionData != null) 'questionData': questionData,
      if (passage != null && passage!.trim().isNotEmpty) 'passage': passage,
      if (tableData != null) 'tableData': cloneTableData(tableData),
      'options': options,
      if (optionLabels != null && optionLabels!.isNotEmpty)
        'optionLabels': optionLabels,
      if (optionLabelStyle != null && optionLabelStyle!.trim().isNotEmpty)
        'optionLabelStyle': optionLabelStyle!.trim(),
      'correctOption': correctOption,
      if (imageUrl != null && imageUrl!.trim().isNotEmpty)
        'imageUrl': imageUrl!.trim(),
      if (imageCaption != null && imageCaption!.trim().isNotEmpty)
        'imageCaption': imageCaption!.trim(),
      if (optionImages != null) 'optionImages': optionImages,
      if (explanation != null && explanation!.trim().isNotEmpty)
        'explanation': explanation!.trim(),
      if (sourceQuestionId != null && sourceQuestionId!.trim().isNotEmpty)
        'sourceQuestionId': sourceQuestionId!.trim(),
      if (questionNumber != null) 'questionNumber': questionNumber,
      if (subject != null && subject!.trim().isNotEmpty)
        'subject': subject!.trim(),
      if (chapter != null && chapter!.trim().isNotEmpty)
        'chapter': chapter!.trim(),
      if (topic != null && topic!.trim().isNotEmpty) 'topic': topic!.trim(),
      if (isExtracted) 'isExtracted': true,
      if (approved != null) 'approved': approved,
      if (needsReview != null) 'needsReview': needsReview,
      if (reviewReasons.isNotEmpty) 'reviewReasons': reviewReasons,
      if (uncertainFields.isNotEmpty) 'uncertainFields': uncertainFields,
      if (extractionConfidence != null)
        'extractionConfidence': extractionConfidence,
      if (extractionSessionId != null)
        'extractionSessionId': extractionSessionId,
      if (extractedQuestionId != null)
        'extractedQuestionId': extractedQuestionId,
      if (reviewedBy != null) 'reviewedBy': reviewedBy,
      if (reviewedAt != null) 'reviewedAt': reviewedAt!.toIso8601String(),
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
