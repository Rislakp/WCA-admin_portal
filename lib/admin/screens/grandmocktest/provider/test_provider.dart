import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:homeopathy/admin/screens/grandmocktest/widgets/structured_mcq_widgets.dart';
import 'package:homeopathy/services/cloudinary_upload_service.dart';
import 'package:homeopathy/services/exam_api_service.dart';
import 'package:homeopathy/services/exam_service.dart';
import 'package:homeopathy/models/exam_detail_model.dart';

class PublishIssueEntry {
  final int questionIndex;
  final int questionNumber;
  final List<String> hardErrors;
  final bool isSoftFlagged;
  final String description;

  const PublishIssueEntry({
    required this.questionIndex,
    required this.questionNumber,
    required this.hardErrors,
    required this.isSoftFlagged,
    required this.description,
  });
}

const List<String> kSupportedQuestionTypes = [
  'standard_mcq',
  'two_statement',
  'assertion_reason',
  'multiple_statement',
  'statement_assumption',
  'statement_conclusion',
  'statement_argument',
  'clinical_case',
  'image_based',
];

String questionTypeDisplayLabel(String type) {
  switch (type) {
    case 'two_statement':
      return 'Two Statement';
    case 'assertion_reason':
      return 'Assertion & Reason';
    case 'multiple_statement':
      return 'Multiple Statement';
    case 'statement_assumption':
      return 'Statement & Assumption';
    case 'statement_conclusion':
      return 'Statement & Conclusion';
    case 'statement_argument':
      return 'Statement & Argument';
    case 'clinical_case':
      return 'Clinical Case';
    case 'image_based':
      return 'Image / Diagram MCQ';
    case 'standard_mcq':
    default:
      return 'Standard MCQ';
  }
}

class AdminMCQQuestion {
  String? id;
  String question;
  String questionType;
  Map<String, dynamic>? questionData;
  String? passage;
  dynamic tableData;
  List<String> options;
  Map<String, String>? optionLabels;
  String? optionLabelStyle;
  int? correctAnswer; // Index: 0=A, 1=B, 2=C, 3=D, null when missing/uncertain
  double marks;
  String? explanation;
  String? imageUrl;
  String? imageCaption;
  Map<String, dynamic>? optionImages;
  Uint8List? imageBytes;
  String? imagePath;
  String? sourceQuestionId;
  int? questionNumber;
  String? subject;
  String? chapter;
  String? topic;
  List<int> pageNumbers;
  bool isExtracted;
  String? extractionSessionId;
  String? extractedQuestionId;
  String? reviewedBy;
  DateTime? reviewedAt;
  bool approvalInvalidated;
  bool needsReview;
  List<String> reviewReasons;
  List<String> uncertainFields;
  double? extractionConfidence;
  bool approved;

  AdminMCQQuestion({
    this.id,
    required this.question,
    this.questionType = 'standard_mcq',
    this.questionData,
    this.passage,
    this.tableData,
    required this.options,
    this.optionLabels,
    this.optionLabelStyle,
    this.correctAnswer,
    required this.marks,
    this.explanation,
    this.imageUrl,
    this.imageCaption,
    this.optionImages,
    this.imageBytes,
    this.imagePath,
    this.sourceQuestionId,
    this.questionNumber,
    this.subject,
    this.chapter,
    this.topic,
    this.pageNumbers = const [1],
    this.isExtracted = false,
    this.extractionSessionId,
    this.extractedQuestionId,
    this.reviewedBy,
    this.reviewedAt,
    this.approvalInvalidated = false,
    this.needsReview = false,
    this.reviewReasons = const [],
    this.uncertainFields = const [],
    this.extractionConfidence,
    this.approved = true,
  });

  bool get isTrackedExtracted =>
      isExtracted ||
      (extractionSessionId != null && extractionSessionId!.trim().isNotEmpty) ||
      (extractedQuestionId != null && extractedQuestionId!.trim().isNotEmpty) ||
      needsReview ||
      reviewReasons.isNotEmpty ||
      uncertainFields.isNotEmpty ||
      extractionConfidence != null ||
      reviewedBy != null ||
      reviewedAt != null ||
      approvalInvalidated;

  /// Returns the preserved original display label for a canonical key ('A'-'D').
  String displayLabelFor(String key) {
    final upper = key.trim().toUpperCase();
    final label = optionLabels?[upper] ?? optionLabels?[key];
    if (label != null && label.trim().isNotEmpty) return label.trim();
    return upper.isNotEmpty ? upper : key;
  }

  /// Returns the preserved original display label for an option index (0-3).
  String displayLabelAt(int index) {
    const keys = ['A', 'B', 'C', 'D'];
    if (index < 0 || index >= keys.length) return '${index + 1}';
    return displayLabelFor(keys[index]);
  }

  /// True ONLY when backend review recorded reviewer identity & timestamp
  /// and no subsequent substantive edit invalidated approval.
  bool get hasServerRecordedApproval =>
      approved &&
      !needsReview &&
      !approvalInvalidated &&
      reviewedBy != null &&
      reviewedBy!.trim().isNotEmpty &&
      reviewedAt != null;

  bool get hasMissingAnswer =>
      correctAnswer == null || correctAnswer! < 0 || correctAnswer! >= 4;

  bool get hasIncompleteOptions =>
      options.length != 4 || options.any((o) => o.trim().isEmpty);

  bool get hasValidImageSource {
    final trimmedUrl = imageUrl?.trim() ?? '';
    if (isValidHostedMediaUrl(trimmedUrl) ||
        decodeDataImageUri(trimmedUrl) != null) {
      return true;
    }
    if (imageBytes != null && imageBytes!.isNotEmpty) return true;
    if (!kIsWeb && imagePath != null && imagePath!.trim().isNotEmpty) {
      return true;
    }
    final attachments = questionData?['attachments'];
    if (attachments is List &&
        attachments.any((att) => mediaEntryHasSource(att))) {
      return true;
    }
    if (optionImages != null &&
        optionImages!.values.any((entry) => mediaEntryHasSource(entry))) {
      return true;
    }
    return false;
  }

  /// Validates question content & nested media against the backend schema contract.
  List<String> get validationErrors {
    final errors = <String>[];
    if (question.trim().isEmpty) {
      errors.add('missing question text');
    } else if (isForbiddenInlineMediaString(question)) {
      errors.add('questionText contains forbidden inline/local media URI');
    }
    if (hasIncompleteOptions) {
      errors.add('requires 4 non-empty options (A-D)');
    } else {
      for (var i = 0; i < 4; i++) {
        if (isForbiddenInlineMediaString(options[i])) {
          errors.add(
            'option ${String.fromCharCode(65 + i)} contains forbidden inline media URI',
          );
        }
      }
    }
    if (hasMissingAnswer) {
      errors.add('missing a selected correct answer');
    }

    final primaryErr = validateDraftMediaSource(
      url: imageUrl,
      bytes: imageBytes,
      path: imagePath,
      fieldLabel: 'imageUrl',
    );
    if (primaryErr != null) {
      errors.add(primaryErr);
    }

    if (imageCaption != null && isForbiddenInlineMediaString(imageCaption)) {
      errors.add('imageCaption contains forbidden inline media URI');
    }
    if (passage != null && isForbiddenInlineMediaString(passage)) {
      errors.add('passage contains forbidden inline media URI');
    }
    if (explanation != null && isForbiddenInlineMediaString(explanation)) {
      errors.add('explanation contains forbidden inline media URI');
    }

    if (optionImages != null) {
      for (final entry in optionImages!.entries) {
        final keyStr = entry.key.toString().trim().toUpperCase();
        if (!const {'A', 'B', 'C', 'D'}.contains(keyStr)) {
          errors.add('optionImages has unsupported key "${entry.key}"');
          continue;
        }
        final err = validateDraftMediaSource(
          url: extractMediaUrl(entry.value),
          bytes: extractMediaBytes(entry.value),
          path: extractMediaLocalPath(entry.value),
          fieldLabel: 'optionImages.$keyStr',
        );
        if (err != null) errors.add(err);
        final cap = extractMediaCaption(entry.value);
        if (isForbiddenInlineMediaString(cap)) {
          errors.add(
            'optionImages.$keyStr.caption contains forbidden inline media URI',
          );
        }
      }
    }

    final data = questionData ?? const <String, dynamic>{};
    if (data.containsKey('attachments') && data['attachments'] != null) {
      final rawAtts = data['attachments'];
      if (rawAtts is! List) {
        errors.add('questionData.attachments must be an array');
      } else {
        for (var i = 0; i < rawAtts.length; i++) {
          final att = rawAtts[i];
          final err = validateDraftMediaSource(
            url: extractMediaUrl(att),
            bytes: extractMediaBytes(att),
            path: extractMediaLocalPath(att),
            fieldLabel: 'attachments[$i]',
          );
          if (err != null) errors.add(err);
          final cap = extractMediaCaption(att);
          if (isForbiddenInlineMediaString(cap)) {
            errors.add(
              'attachments[$i].caption contains forbidden inline media URI',
            );
          }
        }
      }
    }

    if (tableData != null) {
      final tableErr = findForbiddenInlineMediaInValue(tableData, 'tableData');
      if (tableErr != null) errors.add(tableErr);
    }
    if (data['patientMeta'] != null) {
      final metaErr = findForbiddenInlineMediaInValue(
        data['patientMeta'],
        'patientMeta',
      );
      if (metaErr != null) errors.add(metaErr);
    }

    switch (questionType) {
      case 'two_statement':
        if ((data['statement1']?.toString().trim() ?? '').isEmpty ||
            (data['statement2']?.toString().trim() ?? '').isEmpty) {
          errors.add('two_statement requires Statement I and Statement II');
        }
        break;
      case 'assertion_reason':
        if ((data['assertion']?.toString().trim() ?? '').isEmpty ||
            (data['reason']?.toString().trim() ?? '').isEmpty) {
          errors.add('assertion_reason requires Assertion (A) and Reason (R)');
        }
        break;
      case 'multiple_statement':
        final stmts = data['statements'];
        final validCount = stmts is List
            ? stmts.where((s) {
                if (s is Map) return (s['text']?.toString().trim() ?? '').isNotEmpty;
                return s != null && s.toString().trim().isNotEmpty;
              }).length
            : 0;
        if (validCount < 2) {
          errors.add('multiple_statement requires at least 2 statements');
        }
        break;
      case 'statement_assumption':
      case 'statement_conclusion':
      case 'statement_argument':
        if ((data['mainStatement']?.toString().trim() ?? '').isEmpty) {
          errors.add('$questionType requires Main Statement');
        }
        final subList = data['subStatements'] ?? data['statements'];
        final subCount = subList is List
            ? subList.where((s) {
                if (s is Map) return (s['text']?.toString().trim() ?? '').isNotEmpty;
                return s != null && s.toString().trim().isNotEmpty;
              }).length
            : 0;
        if (subCount < 1) {
          errors.add('$questionType requires at least 1 sub-statement');
        }
        break;
      case 'clinical_case':
        final caseText = (data['caseDescription'] ?? passage)?.toString().trim() ?? '';
        if (caseText.isEmpty) {
          errors.add('clinical_case requires case description');
        }
        break;
      case 'image_based':
        if (!hasValidImageSource) {
          errors.add('image_based requires an image');
        }
        break;
    }
    return errors;
  }

  bool get isReadyToApprove => validationErrors.isEmpty;

  bool get isReadyToPublish =>
      !needsReview &&
      validationErrors.isEmpty;

  List<String> get publishBlockReasons {
    final reasons = <String>[
      ...validationErrors,
      if (needsReview) 'flagged for review',
    ];
    return reasons.toSet().toList();
  }

  static dynamic _canonicalCompareValue(dynamic val) {
    if (val == null) return null;
    if (val is Uint8List) return 'bytes:${val.length}';
    if (val is List) {
      return val.map(_canonicalCompareValue).toList();
    }
    if (val is Map) {
      final sortedKeys = val.keys.map((k) => k.toString()).toList()..sort();
      final out = <String, dynamic>{};
      for (final k in sortedKeys) {
        final normalized = _canonicalCompareValue(val[k]);
        if (normalized != null) out[k] = normalized;
      }
      return out;
    }
    if (val is String) return val.trim();
    return val;
  }

  /// Mirrors backend `haveSubstantiveFieldsChanged` to detect content edits
  /// that must invalidate previous question approval.
  bool hasSubstantiveChangesComparedTo(AdminMCQQuestion other) {
    Map<String, dynamic>? cleanQuestionDataForCompare(
      Map<String, dynamic>? raw,
    ) {
      if (raw == null) return null;
      final copy = Map<String, dynamic>.from(raw)
        ..remove('imageCaption')
        ..remove('image_caption');
      return copy.isEmpty ? null : copy;
    }

    Map<String, dynamic> snapshot(AdminMCQQuestion q) {
      return {
        'questionType': q.questionType.trim(),
        'question': q.question.trim(),
        'options': List<String>.generate(
          4,
          (i) => i < q.options.length ? q.options[i].trim() : '',
        ),
        'correctAnswer': q.correctAnswer,
        'questionData': _canonicalCompareValue(
          cleanQuestionDataForCompare(q.questionData),
        ),
        'tableData': _canonicalCompareValue(cloneTableData(q.tableData)),
        'imageUrl': q.imageUrl?.trim() ?? '',
        'imageBytes': q.imageBytes?.length ?? 0,
        'imagePath': q.imagePath?.trim() ?? '',
        'imageCaption': q.imageCaption?.trim() ?? '',
        'optionImages': _canonicalCompareValue(q.optionImages),
        'passage': q.passage?.trim() ?? '',
        'explanation': q.explanation?.trim() ?? '',
      };
    }

    return jsonEncode(snapshot(this)) != jsonEncode(snapshot(other));
  }

  factory AdminMCQQuestion.fromJson(
    Map<String, dynamic> json, {
    double defaultMarks = 1.0,
  }) {
    final qText =
        (json['questionText'] ?? json['question'] ?? json['title'] ?? '')
            .toString()
            .trim();

    final rawType = (json['questionType'] ?? json['type'] ?? 'standard_mcq')
        .toString()
        .trim();
    final String normalizedType = kSupportedQuestionTypes.contains(rawType)
        ? rawType
        : 'standard_mcq';

    List<String> parsedOptions = ['', '', '', ''];
    final dynamic rawOpts = json['options'];

    if (rawOpts is Map) {
      final upperMap = <String, String>{};
      rawOpts.forEach((key, value) {
        upperMap[key.toString().trim().toUpperCase()] =
            value?.toString().trim() ?? '';
      });
      parsedOptions = [
        upperMap['A'] ?? upperMap['OPTION A'] ?? upperMap['1'] ?? '',
        upperMap['B'] ?? upperMap['OPTION B'] ?? upperMap['2'] ?? '',
        upperMap['C'] ?? upperMap['OPTION C'] ?? upperMap['3'] ?? '',
        upperMap['D'] ?? upperMap['OPTION D'] ?? upperMap['4'] ?? '',
      ];
    } else if (rawOpts is List) {
      for (var i = 0; i < 4 && i < rawOpts.length; i++) {
        final item = rawOpts[i];
        parsedOptions[i] = (item is Map && item.containsKey('text'))
            ? (item['text']?.toString().trim() ?? '')
            : (item?.toString().trim() ?? '');
      }
    }

    final dynamic rawCorrect =
        json['correctOption'] ?? json['correctAnswer'] ?? json['answer'];
    int? correctIndex;

    if (rawCorrect is int) {
      if (rawCorrect >= 0 && rawCorrect < 4) {
        correctIndex = rawCorrect;
      }
    } else if (rawCorrect != null) {
      final correctStr = rawCorrect.toString().trim().toUpperCase();
      if (correctStr.isNotEmpty) {
        if (correctStr == 'A' ||
            correctStr == '0' ||
            correctStr == 'OPTION A') {
          correctIndex = 0;
        } else if (correctStr == 'B' ||
            correctStr == '1' ||
            correctStr == 'OPTION B') {
          correctIndex = 1;
        } else if (correctStr == 'C' ||
            correctStr == '2' ||
            correctStr == 'OPTION C') {
          correctIndex = 2;
        } else if (correctStr == 'D' ||
            correctStr == '3' ||
            correctStr == 'OPTION D') {
          correctIndex = 3;
        } else if (correctStr == '4') {
          correctIndex = 3;
        } else {
          final foundIdx = parsedOptions.indexWhere(
            (opt) =>
                opt.isNotEmpty &&
                opt.toLowerCase() == rawCorrect.toString().trim().toLowerCase(),
          );
          if (foundIdx != -1) {
            correctIndex = foundIdx;
          }
        }
      }
    }

    final rawExplanation =
        json['explanation'] ??
        json['rationale'] ??
        json['description'] ??
        json['solution'];
    final String? explanation =
        (rawExplanation != null && rawExplanation.toString().trim().isNotEmpty)
        ? rawExplanation.toString().trim()
        : null;
    final String? imageUrl =
        (json['imageUrl'] ??
                json['image_url'] ??
                json['image'] ??
                json['questionImage'] ??
                json['imgUrl'] ??
                json['imagePath'] ??
                json['diagramUrl'])
            ?.toString()
            .trim();

    final List<String> reasons = [];
    if (json['reviewReasons'] is List) {
      for (final r in (json['reviewReasons'] as List)) {
        if (r != null && r.toString().trim().isNotEmpty) {
          final clean = r.toString().trim();
          if (!reasons.contains(clean)) reasons.add(clean);
        }
      }
    }
    if (correctIndex == null && !reasons.contains('missing_correct_answer')) {
      reasons.add('missing_correct_answer');
    }
    if (parsedOptions.any((o) => o.trim().isEmpty) &&
        !reasons.contains('incomplete_options')) {
      reasons.add('incomplete_options');
    }
    if (qText.isEmpty && !reasons.contains('missing_question_text')) {
      reasons.add('missing_question_text');
    }

    final List<String> uncertain = [];
    if (json['uncertainFields'] is List) {
      for (final u in (json['uncertainFields'] as List)) {
        if (u != null && u.toString().trim().isNotEmpty) {
          final clean = u.toString().trim();
          if (!uncertain.contains(clean)) uncertain.add(clean);
        }
      }
    }

    final List<int> pages = [];
    if (json['pageNumbers'] is List) {
      for (final p in (json['pageNumbers'] as List)) {
        final parsed = int.tryParse(p.toString());
        if (parsed != null) pages.add(parsed);
      }
    }
    if (pages.isEmpty) pages.add(1);

    final bool hasInlineOrRawProvenance = json['isExtracted'] == true ||
        (json['extractionSessionId']?.toString().trim().isNotEmpty == true) ||
        (json['extractedQuestionId']?.toString().trim().isNotEmpty == true);
    final String? sessionId =
        json['extractionSessionId']?.toString().trim();
    final String? extractedQId =
        json['extractedQuestionId']?.toString().trim();
    final String? reviewedByVal = json['reviewedBy']?.toString().trim();
    final DateTime? reviewedAtVal = json['reviewedAt'] != null
        ? DateTime.tryParse(json['reviewedAt'].toString())
        : null;

    final Map<String, dynamic>? parsedQuestionData = json['questionData'] is Map
        ? Map<String, dynamic>.from(json['questionData'] as Map)
        : null;
    final dynamic rawTopAttachments = json['attachments'];
    final dynamic rawNestedAttachments = parsedQuestionData?['attachments'];
    final List<Map<String, dynamic>> normalizedAttachments =
        normalizeAttachmentsList(
      rawTopAttachments ?? rawNestedAttachments,
    );
    if (normalizedAttachments.isNotEmpty) {
      (parsedQuestionData ?? <String, dynamic>{})['attachments'] =
          normalizedAttachments;
    } else if (parsedQuestionData != null &&
        parsedQuestionData.containsKey('attachments')) {
      parsedQuestionData.remove('attachments');
    }
    final Map<String, dynamic>? finalQuestionData =
        (parsedQuestionData == null || parsedQuestionData.isEmpty)
        ? (normalizedAttachments.isNotEmpty
              ? {'attachments': normalizedAttachments}
              : null)
        : parsedQuestionData;

    final Map<String, dynamic>? parsedOptionImages = normalizeOptionImagesMap(
      json['optionImages'] ?? json['option_images'] ?? json['optionMedia'],
    );

    final bool needsReview = json['needsReview'] == true || reasons.isNotEmpty;
    final bool hasServerReviewRecord =
        reviewedByVal != null &&
        reviewedByVal.isNotEmpty &&
        reviewedAtVal != null;
    final bool isTracked = hasInlineOrRawProvenance ||
        needsReview ||
        reasons.isNotEmpty ||
        uncertain.isNotEmpty ||
        json['extractionConfidence'] != null ||
        hasServerReviewRecord;

    // Never trust client-only `approved: true` on extracted/provenance questions
    // unless the backend recorded `reviewedBy` & `reviewedAt` with no remaining review flags.
    final bool approved;
    if (needsReview) {
      approved = false;
    } else if (hasInlineOrRawProvenance) {
      approved = (json['approved'] == true) && hasServerReviewRecord;
    } else if (json.containsKey('approved')) {
      approved = json['approved'] == true;
    } else {
      approved = !needsReview;
    }

    Map<String, String>? parsedOptionLabels;
    if (json['optionLabels'] is Map) {
      final labels = <String, String>{};
      (json['optionLabels'] as Map).forEach((k, v) {
        final keyStr = k.toString().trim().toUpperCase();
        final valStr = v?.toString().trim() ?? '';
        if (keyStr.isNotEmpty && valStr.isNotEmpty) {
          labels[keyStr] = valStr;
        }
      });
      if (labels.isNotEmpty) parsedOptionLabels = labels;
    }
    final String? parsedOptionLabelStyle =
        json['optionLabelStyle']?.toString().trim().isNotEmpty == true
        ? json['optionLabelStyle'].toString().trim()
        : null;

    return AdminMCQQuestion(
      id: (json['_id'] ?? json['id'])?.toString().trim(),
      question: qText,
      questionType: normalizedType,
      questionData: finalQuestionData,
      passage: json['passage']?.toString(),
      tableData: cloneTableData(json['tableData']),
      options: parsedOptions,
      optionLabels: parsedOptionLabels,
      optionLabelStyle: parsedOptionLabelStyle,
      correctAnswer: correctIndex,
      marks: (json['marks'] != null)
          ? (double.tryParse(json['marks'].toString()) ?? defaultMarks)
          : defaultMarks,
      explanation: explanation,
      imageUrl: imageUrl != null && imageUrl.isNotEmpty ? imageUrl : null,
      imageCaption: (json['imageCaption'] ??
              finalQuestionData?['imageCaption'] ??
              finalQuestionData?['image_caption'])
          ?.toString(),
      optionImages: parsedOptionImages,
      imageBytes: null,
      imagePath: (json['imagePath'] ?? json['image_path'])?.toString(),
      sourceQuestionId: json['sourceQuestionId']?.toString(),
      questionNumber: json['questionNumber'] != null
          ? int.tryParse(json['questionNumber'].toString())
          : null,
      subject: json['subject']?.toString(),
      chapter: json['chapter']?.toString(),
      topic: json['topic']?.toString(),
      pageNumbers: pages,
      isExtracted: isTracked,
      extractionSessionId:
          sessionId != null && sessionId.isNotEmpty ? sessionId : null,
      extractedQuestionId:
          extractedQId != null && extractedQId.isNotEmpty ? extractedQId : null,
      reviewedBy: reviewedByVal != null && reviewedByVal.isNotEmpty
          ? reviewedByVal
          : null,
      reviewedAt: reviewedAtVal,
      approvalInvalidated: json['approvalInvalidated'] == true,
      needsReview: needsReview,
      reviewReasons: reasons,
      uncertainFields: uncertain,
      extractionConfidence: json['extractionConfidence'] != null
          ? double.tryParse(json['extractionConfidence'].toString())
          : null,
      approved: approved,
    );
  }

  /// Serializes clean API JSON without transient UI bytes/local paths or forged review metadata.
  Map<String, dynamic> toCleanApiJson() {
    const optionLetters = ['A', 'B', 'C', 'D'];
    final optionsMap = <String, String>{};
    for (var i = 0; i < optionLetters.length; i++) {
      optionsMap[optionLetters[i]] = i < options.length ? options[i] : '';
    }
    final correctLetter =
        (correctAnswer != null && correctAnswer! >= 0 && correctAnswer! < 4)
        ? optionLetters[correctAnswer!]
        : null;

    Map<String, dynamic>? cleanQuestionData;
    if (questionData != null) {
      cleanQuestionData = Map<String, dynamic>.from(questionData!);
      if (cleanQuestionData.containsKey('attachments')) {
        final cleanedAtts = normalizeAttachmentsList(
          cleanQuestionData['attachments'],
          stripTransient: true,
        );
        if (cleanedAtts.isNotEmpty) {
          cleanQuestionData['attachments'] = cleanedAtts;
        } else {
          cleanQuestionData.remove('attachments');
        }
      }
      final trimmedCap = imageCaption?.trim() ?? '';
      if (trimmedCap.isNotEmpty) {
        cleanQuestionData['imageCaption'] = trimmedCap;
      } else {
        cleanQuestionData.remove('imageCaption');
        cleanQuestionData.remove('image_caption');
      }
      if (cleanQuestionData.isEmpty) cleanQuestionData = null;
    }

    final cleanOptionImages = normalizeOptionImagesMap(
      optionImages,
      stripTransient: true,
    );

    final String? cleanPrimaryUrl =
        (imageUrl != null && imageUrl!.trim().isNotEmpty)
        ? imageUrl!.trim()
        : null;

    return {
      if (id != null && id!.trim().isNotEmpty) '_id': id!.trim(),
      'questionType': questionType,
      'questionText': question,
      'questionData': ?cleanQuestionData,
      if (passage != null && passage!.trim().isNotEmpty) 'passage': passage!.trim(),
      if (tableData != null) 'tableData': cloneTableData(tableData),
      'options': optionsMap,
      if (optionLabels != null && optionLabels!.isNotEmpty)
        'optionLabels': optionLabels,
      if (optionLabelStyle != null && optionLabelStyle!.trim().isNotEmpty)
        'optionLabelStyle': optionLabelStyle!.trim(),
      'correctOption': correctLetter,
      'marks': marks,
      'imageUrl': ?cleanPrimaryUrl,
      if (imageCaption != null && imageCaption!.trim().isNotEmpty)
        'imageCaption': imageCaption!.trim(),
      'optionImages': ?cleanOptionImages,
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
      if (isTrackedExtracted) 'isExtracted': true,
      if (extractionSessionId != null && extractionSessionId!.trim().isNotEmpty)
        'extractionSessionId': extractionSessionId!.trim(),
      if (extractedQuestionId != null && extractedQuestionId!.trim().isNotEmpty)
        'extractedQuestionId': extractedQuestionId!.trim(),
    };
  }

  Map<String, dynamic> toJson() => toCleanApiJson();

  AdminMCQQuestion copyWith({
    String? id,
    String? question,
    String? questionType,
    Map<String, dynamic>? questionData,
    bool clearQuestionData = false,
    String? passage,
    dynamic tableData,
    bool clearTableData = false,
    List<String>? options,
    Map<String, String>? optionLabels,
    String? optionLabelStyle,
    int? correctAnswer,
    bool clearCorrectAnswer = false,
    double? marks,
    String? explanation,
    String? imageUrl,
    bool clearImage = false,
    String? imageCaption,
    Map<String, dynamic>? optionImages,
    bool clearOptionImages = false,
    Uint8List? imageBytes,
    String? imagePath,
    String? sourceQuestionId,
    int? questionNumber,
    String? subject,
    String? chapter,
    String? topic,
    List<int>? pageNumbers,
    bool? isExtracted,
    String? extractionSessionId,
    String? extractedQuestionId,
    String? reviewedBy,
    DateTime? reviewedAt,
    bool clearServerReview = false,
    bool? approvalInvalidated,
    bool? needsReview,
    List<String>? reviewReasons,
    List<String>? uncertainFields,
    double? extractionConfidence,
    bool? approved,
  }) {
    return AdminMCQQuestion(
      id: id ?? this.id,
      question: question ?? this.question,
      questionType: questionType ?? this.questionType,
      questionData: clearQuestionData
          ? null
          : (questionData ?? this.questionData),
      passage: passage ?? this.passage,
      tableData: clearTableData
          ? null
          : (tableData != null
                ? cloneTableData(tableData)
                : cloneTableData(this.tableData)),
      options: options != null
          ? List<String>.from(options)
          : List<String>.from(this.options),
      optionLabels: optionLabels != null
          ? Map<String, String>.from(optionLabels)
          : (this.optionLabels != null
                ? Map<String, String>.from(this.optionLabels!)
                : null),
      optionLabelStyle: optionLabelStyle ?? this.optionLabelStyle,
      correctAnswer: clearCorrectAnswer
          ? null
          : (correctAnswer ?? this.correctAnswer),
      marks: marks ?? this.marks,
      explanation: explanation ?? this.explanation,
      imageUrl: clearImage ? null : (imageUrl ?? this.imageUrl),
      imageCaption: imageCaption ?? this.imageCaption,
      optionImages: clearOptionImages
          ? null
          : (optionImages ?? this.optionImages),
      imageBytes: clearImage ? null : (imageBytes ?? this.imageBytes),
      imagePath: clearImage ? null : (imagePath ?? this.imagePath),
      sourceQuestionId: sourceQuestionId ?? this.sourceQuestionId,
      questionNumber: questionNumber ?? this.questionNumber,
      subject: subject ?? this.subject,
      chapter: chapter ?? this.chapter,
      topic: topic ?? this.topic,
      pageNumbers: pageNumbers ?? this.pageNumbers,
      isExtracted: isExtracted ?? this.isExtracted,
      extractionSessionId: extractionSessionId ?? this.extractionSessionId,
      extractedQuestionId: extractedQuestionId ?? this.extractedQuestionId,
      reviewedBy: clearServerReview ? null : (reviewedBy ?? this.reviewedBy),
      reviewedAt: clearServerReview ? null : (reviewedAt ?? this.reviewedAt),
      approvalInvalidated: approvalInvalidated ?? this.approvalInvalidated,
      needsReview: needsReview ?? this.needsReview,
      reviewReasons: reviewReasons ?? this.reviewReasons,
      uncertainFields: uncertainFields ?? this.uncertainFields,
      extractionConfidence: extractionConfidence ?? this.extractionConfidence,
      approved: approved ?? this.approved,
    );
  }
}

typedef MCQQuestion = AdminMCQQuestion;

class GrandMockProvider extends ChangeNotifier {
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  @override
  void notifyListeners() {
    if (!_disposed) {
      super.notifyListeners();
    }
  }

  int currentStep = 0;
  int questionsRevision = 0;

  String title = '';
  String testType = 'grand_mock';
  String status = 'Draft';
  String? editingExamId;
  double marksPerQuestion = 1.0;
  double negativeMarks = 0.0;
  int durationMinutes = 60;
  int numberOfQuestions = 10;

  String get testTypeDisplayName =>
      testType == 'course_test' ? 'Course Test' : 'Grand Mock Test';

  PlatformFile? selectedPdf;
  String? lastExtractionError;
  int extractionProgressPercent = 0;
  String? extractionProgressMessage;
  String? extractionSessionId;
  Map<String, dynamic>? extractionSummary;
  List<String> extractionWarnings = [];

  final List<AdminMCQQuestion> questions = [];

  bool isParsing = false;
  bool isPublishing = false;

  final ExamApiService _apiService;
  final Future<String> Function({
    required Uint8List bytes,
    required String fileName,
    required String folder,
  })
  _uploadImageBytes;

  GrandMockProvider({
    ExamApiService? apiService,
    Future<String> Function({
      required Uint8List bytes,
      required String fileName,
      required String folder,
    })?
    imageUploader,
  }) : _apiService = apiService ?? ExamApiService(),
       _uploadImageBytes =
           imageUploader ?? CloudinaryUploadService.uploadQuestionImage;

  // -----------------------------
  // STEP MANAGEMENT
  // -----------------------------

  void setStep(int step) {
    if (step >= 0 && step <= 2) {
      currentStep = step;
      notifyListeners();
    }
  }

  void nextStep() {
    if (currentStep < 2) {
      currentStep++;
      notifyListeners();
    }
  }

  void previousStep() {
    if (currentStep > 0) {
      currentStep--;
      notifyListeners();
    }
  }

  // -----------------------------
  // TEST DETAILS
  // -----------------------------

  void setTitle(String value) {
    title = value;
    notifyListeners();
  }

  void setStatus(String value) {
    status = value == 'Published' ? 'Published' : 'Draft';
    notifyListeners();
  }

  void loadExamForEdit(ExamDetailModel exam) {
    editingExamId = exam.id;
    title = exam.title;
    testType = exam.testType;
    status = exam.status.toLowerCase() == 'draft' ? 'Draft' : 'Published';
    marksPerQuestion = exam.marksPerQuestion;
    negativeMarks = exam.negativeMarks.abs();
    durationMinutes = exam.durationMinutes;
    numberOfQuestions = exam.totalQuestions > 0
        ? exam.totalQuestions
        : exam.questions.length;
    selectedCourseIds = exam.courseIds.isNotEmpty
        ? List<String>.from(exam.courseIds)
        : (exam.courseId == null || exam.courseId!.trim().isEmpty
              ? <String>[]
              : <String>[exam.courseId!.trim()]);
    selectedModuleIds = exam.moduleIds.isNotEmpty
        ? List<String>.from(exam.moduleIds)
        : (exam.moduleId == null || exam.moduleId!.trim().isEmpty
              ? <String>[]
              : <String>[exam.moduleId!.trim()]);
    questions
      ..clear()
      ..addAll(
        exam.questions.map(
          (question) => AdminMCQQuestion.fromJson(
            question.toJson(),
            defaultMarks: marksPerQuestion,
          ),
        ),
      );
    currentStep = 0;
    questionsRevision++;
    selectedPdf = null;
    lastExtractionError = null;
    extractionSessionId = questions
        .map((q) => q.extractionSessionId)
        .firstWhere(
          (sid) => sid != null && sid.trim().isNotEmpty,
          orElse: () => null,
        );
    extractionSummary = null;
    extractionWarnings = [];
    notifyListeners();
  }

  List<String> selectedCourseIds = [];
  String? get selectedCourseId =>
      selectedCourseIds.isEmpty ? null : selectedCourseIds.first;
  List<String> selectedModuleIds = [];
  String? get selectedModuleId =>
      selectedModuleIds.isEmpty ? null : selectedModuleIds.first;

  void setSelectedCourseId(String? id) {
    selectedCourseIds = id == null || id.trim().isEmpty ? [] : [id.trim()];
    selectedModuleIds = [];
    notifyListeners();
  }

  void setSelectedCourseIds(Iterable<String> ids) {
    selectedCourseIds = ids
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();
    // Keep modules until the refreshed allowed-module list is known; the screen
    // prunes only IDs that do not belong to the remaining courses.
    notifyListeners();
  }

  void setSelectedModuleIds(Iterable<String> ids) {
    selectedModuleIds = ids
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();
    notifyListeners();
  }

  void toggleSelectedModuleId(String id, bool selected) {
    final cleanId = id.trim();
    if (cleanId.isEmpty) return;
    if (selected) {
      if (!selectedModuleIds.contains(cleanId)) selectedModuleIds.add(cleanId);
    } else {
      selectedModuleIds.remove(cleanId);
    }
    notifyListeners();
  }

  void removeSelectedModuleId(String id) => toggleSelectedModuleId(id, false);

  void removeSelectedCourseId(String id) {
    selectedCourseIds.remove(id);
    notifyListeners();
  }

  void setSelectedModuleId(String? id) {
    setSelectedModuleIds(id == null || id.trim().isEmpty ? [] : [id]);
  }

  void setTestType(String value) {
    if (value == 'course_test' || value == 'Course Test') {
      testType = 'course_test';
    } else {
      testType = 'grand_mock';
      selectedCourseIds = [];
      selectedModuleIds = [];
    }
    notifyListeners();
  }

  void setMarks(double value) {
    marksPerQuestion = value;
    for (final q in questions) {
      q.marks = value;
    }
    notifyListeners();
  }

  void setNegativeMarks(double value) {
    negativeMarks = value.abs();
    notifyListeners();
  }

  void setDuration(int value) {
    durationMinutes = value;
    notifyListeners();
  }

  void setQuestionCount(int value) {
    numberOfQuestions = value;
    notifyListeners();
  }

  // -----------------------------
  // PDF MANAGEMENT
  // -----------------------------

  void setPdf(PlatformFile file) {
    selectedPdf = file;
    lastExtractionError = null;

    // Auto-fill title from filename if title is currently empty
    if (title.trim().isEmpty) {
      String cleanTitle = file.name;
      if (cleanTitle.toLowerCase().endsWith('.pdf')) {
        cleanTitle = cleanTitle.substring(0, cleanTitle.length - 4);
      }
      cleanTitle = cleanTitle.replaceAll('_', ' ').replaceAll('-', ' ');
      title = cleanTitle.trim();
    }

    notifyListeners();
  }

  void clearPdf() {
    selectedPdf = null;
    lastExtractionError = null;
    extractionSessionId = null;
    extractionSummary = null;
    extractionWarnings = [];
    notifyListeners();
  }

  // -----------------------------
  // MCQ QUESTIONS CRUD
  // -----------------------------

  void addQuestion(AdminMCQQuestion question) {
    questions.add(question);
    numberOfQuestions = questions.length;
    notifyListeners();
  }

  void updateQuestion(int index, AdminMCQQuestion question) {
    if (index < 0 || index >= questions.length) return;
    final previous = questions[index];
    final substantiveChanged = question.hasSubstantiveChangesComparedTo(previous);
    final preserveTracked = previous.isTrackedExtracted || question.isTrackedExtracted;

    AdminMCQQuestion next = question.copyWith(
      id: question.id ?? previous.id,
      isExtracted: preserveTracked,
      extractionSessionId:
          question.extractionSessionId ?? previous.extractionSessionId,
      extractedQuestionId:
          question.extractedQuestionId ?? previous.extractedQuestionId,
    );

    if (preserveTracked && substantiveChanged) {
      final wasPreviouslyApproved =
          previous.approved ||
          previous.hasServerRecordedApproval ||
          previous.approvalInvalidated;
      next = next.copyWith(
        approved: false,
        clearServerReview: true,
        approvalInvalidated: wasPreviouslyApproved,
        needsReview: next.needsReview ||
            next.reviewReasons.isNotEmpty ||
            next.uncertainFields.isNotEmpty ||
            next.validationErrors.isNotEmpty,
      );
    }

    questions[index] = next;
    notifyListeners();
  }

  void deleteQuestion(int index) {
    if (index >= 0 && index < questions.length) {
      questions.removeAt(index);
      numberOfQuestions = questions.length;
      notifyListeners();
    }
  }

  bool toggleQuestionApproval(int index, {bool? approved}) {
    if (index < 0 || index >= questions.length) return false;
    final q = questions[index];
    final nextApproved = approved ?? !q.approved;
    if (nextApproved && q.validationErrors.isNotEmpty) {
      return false;
    }
    final remainingReasons = nextApproved
        ? const <String>[]
        : q.reviewReasons;
    questions[index] = q.copyWith(
      approved: nextApproved,
      needsReview: nextApproved ? false : true,
      approvalInvalidated: false,
      clearServerReview: !nextApproved,
      reviewReasons: remainingReasons,
      uncertainFields: nextApproved ? const <String>[] : q.uncertainFields,
    );
    notifyListeners();
    return true;
  }

  /// Submits an explicit question review (and if saved on backend, persists via
  /// `POST /api/exams/:examId/questions/:questionId/review` and stores server
  /// `reviewedBy` / `reviewedAt`).
  Future<bool> submitQuestionReview(int index, {bool? approved}) async {
    if (index < 0 || index >= questions.length) return false;
    final q = questions[index];
    final nextApproved = approved ?? !q.approved;
    if (nextApproved && q.validationErrors.isNotEmpty) {
      return false;
    }

    if (editingExamId != null &&
        editingExamId!.trim().isNotEmpty &&
        q.id != null &&
        q.id!.trim().isNotEmpty) {
      if (nextApproved) {
        await _resolveAllMediaForQuestion(q, index + 1);
      }
      final payload = q.toCleanApiJson();
      final res = await _apiService.reviewExamQuestion(
        examId: editingExamId!,
        questionId: q.id!,
        approved: nextApproved,
        questionPayload: payload,
      );
      final dynamic serverQuestion = res['question'] ?? res['data'];
      if (nextApproved) {
        if (serverQuestion is! Map) {
          throw Exception(
            'Question ${index + 1}: backend review response did not include verified question data.',
          );
        }
        final serverReviewedBy =
            serverQuestion['reviewedBy']?.toString().trim() ?? '';
        final serverReviewedAt = DateTime.tryParse(
          serverQuestion['reviewedAt']?.toString() ?? '',
        );
        if (serverReviewedBy.isEmpty || serverReviewedAt == null) {
          throw Exception(
            'Question ${index + 1}: backend review did not record reviewer identity or timestamp.',
          );
        }
        questions[index] = q.copyWith(
          approved: serverQuestion['approved'] == true,
          needsReview: serverQuestion['needsReview'] == true,
          reviewedBy: serverReviewedBy,
          reviewedAt: serverReviewedAt,
          approvalInvalidated: false,
          reviewReasons: const <String>[],
          uncertainFields: const <String>[],
        );
      } else {
        questions[index] = q.copyWith(
          approved: false,
          needsReview: true,
          clearServerReview: true,
          approvalInvalidated: false,
        );
      }
      notifyListeners();
      return true;
    }

    return toggleQuestionApproval(index, approved: nextApproved);
  }

  /// Selects an answer option without auto-approving or discarding non-answer OCR review flags.
  void selectQuestionAnswer(int index, int optionIndex) {
    if (index < 0 || index >= questions.length) return;
    if (optionIndex < 0 || optionIndex >= 4) return;
    final q = questions[index];
    final nextReasons = q.reviewReasons
        .where(
          (r) => r != 'missing_correct_answer' && r != 'ambiguous_correct_answer',
        )
        .toList();
    final nextUncertain = q.uncertainFields
        .where((f) => f != 'correctOption')
        .toList();
    final stillNeedsReview =
        nextReasons.isNotEmpty ||
        (q.needsReview && q.reviewReasons.isEmpty) ||
        q.hasIncompleteOptions;
    final bool wasApproved =
        q.approved || q.hasServerRecordedApproval || q.approvalInvalidated;
    final bool answerChanged = q.correctAnswer != optionIndex;
    questions[index] = q.copyWith(
      correctAnswer: optionIndex,
      reviewReasons: nextReasons,
      uncertainFields: nextUncertain,
      needsReview: stillNeedsReview,
      approved: false,
      clearServerReview: true,
      approvalInvalidated:
          q.isTrackedExtracted && answerChanged && wasApproved
          ? true
          : q.approvalInvalidated,
    );
    notifyListeners();
  }

  int get pendingReviewCount => questions
      .where(
        (q) => q.needsReview || q.validationErrors.isNotEmpty,
      )
      .length;

  /// Returns per-question blocking descriptions preventing publication.
  List<String> getBlockingPublishIssues({bool isDraft = false}) {
    return getBlockingIssueEntries(isDraft: isDraft)
        .map((e) => e.description)
        .toList();
  }

  static const Set<String> _hardReviewReasons = {
    'missing_correct_answer',
    'ambiguous_correct_answer',
    'incomplete_options',
    'missing_question_text',
    'corrupted_table_ocr',
    'corrupted_option_tokens',
    'ambiguous_question_structure',
  };

  static String _humanizeReviewReason(String reason) {
    switch (reason.trim().toLowerCase()) {
      case 'missing_correct_answer':
        return 'Missing answer';
      case 'ambiguous_correct_answer':
        return 'Ambiguous answer';
      case 'incomplete_options':
        return 'Incomplete options';
      case 'missing_question_text':
        return 'Missing question text';
      case 'low_ocr_confidence':
        return 'Low OCR confidence';
      case 'ocr_option_prefix_recovered':
        return 'OCR option prefix recovered';
      case 'corrupted_table_ocr':
        return 'Corrupted table OCR';
      case 'corrupted_option_tokens':
        return 'Corrupted option tokens';
      case 'ambiguous_question_structure':
        return 'Ambiguous structure';
      case 'unusual_ocr_characters':
        return 'Unusual OCR characters';
      default:
        return reason.replaceAll('_', ' ');
    }
  }

  /// Separates hard structural errors (missing options/text/answer) from
  /// soft extraction review flags (`flagged for review`).
  /// Draft saves only block on hard structural errors.
  List<PublishIssueEntry> getBlockingIssueEntries({bool isDraft = false}) {
    final entries = <PublishIssueEntry>[];
    for (var i = 0; i < questions.length; i++) {
      final q = questions[i];
      final hard = q.validationErrors;
      final soft = !isDraft && q.needsReview;
      final formattedReviewReasons = q.reviewReasons
          .map(_humanizeReviewReason)
          .where((r) => r.trim().isNotEmpty)
          .toList();
      final reasons = <String>{
        ...hard,
        if (soft && formattedReviewReasons.isNotEmpty)
          'flagged for review (${formattedReviewReasons.join(', ')})'
        else if (soft)
          'flagged for review',
      }.toList();
      if (reasons.isNotEmpty) {
        entries.add(
          PublishIssueEntry(
            questionIndex: i,
            questionNumber: i + 1,
            hardErrors: hard,
            isSoftFlagged: soft,
            description: 'Q${i + 1}: ${reasons.join(', ')}',
          ),
        );
      }
    }
    return entries;
  }

  /// Confirms and clears soft `needsReview` flags ONLY for questions that
  /// have no hard structural validation errors and no unresolved content/OCR
  /// corruption reasons (missing answer, incomplete options, corrupted table).
  int confirmAllCleanReviewFlags() {
    int count = 0;
    for (var i = 0; i < questions.length; i++) {
      final q = questions[i];
      final hasHardReviewReason = q.reviewReasons.any(
        (r) => _hardReviewReasons.contains(r.trim().toLowerCase()),
      );
      if (q.needsReview && q.validationErrors.isEmpty && !hasHardReviewReason) {
        questions[i] = q.copyWith(
          needsReview: false,
          approved: true,
          reviewReasons: const [],
          uncertainFields: const [],
        );
        count++;
      }
    }
    if (count > 0) {
      questionsRevision++;
      notifyListeners();
    }
    return count;
  }

  // -----------------------------
  // API INTEGRATION
  // -----------------------------

  Future<String?> _uploadMediaSource({
    required int questionNumber,
    required String fieldLabel,
    String? currentUrl,
    Uint8List? bytes,
    String? localPath,
    String? preferredFileName,
  }) async {
    final trimmedUrl = currentUrl?.trim();
    if (isHostedHttpUrl(trimmedUrl)) {
      return trimmedUrl;
    }

    final DecodedDataImage? decodedDataUri = decodeDataImageUri(trimmedUrl);
    if (trimmedUrl != null &&
        trimmedUrl.toLowerCase().startsWith('data:') &&
        decodedDataUri == null) {
      throw Exception(
        'Question $questionNumber ($fieldLabel) contains an invalid or corrupted base64 image URI.',
      );
    }

    final Uint8List? uploadBytes = decodedDataUri?.bytes ?? bytes;
    final hasBytes = uploadBytes != null && uploadBytes.isNotEmpty;
    final cleanLocalPath = kIsWeb ? null : localPath?.trim();
    final hasLocalPath = cleanLocalPath != null && cleanLocalPath.isNotEmpty;

    if (!hasBytes && !hasLocalPath) {
      if (isValidHostedMediaUrl(trimmedUrl)) {
        return trimmedUrl;
      }
      if (trimmedUrl != null && trimmedUrl.isNotEmpty) {
        throw Exception(
          'Question $questionNumber ($fieldLabel) must be a valid hosted URL or uploadable image.',
        );
      }
      return null;
    }

    final ext = decodedDataUri?.extension ?? 'png';
    final safeField = fieldLabel.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final fileName =
        (preferredFileName != null && preferredFileName.trim().isNotEmpty)
        ? preferredFileName.trim()
        : 'question_${questionNumber}_${safeField}_${DateTime.now().millisecondsSinceEpoch}.$ext';

    final String uploadedUrl;
    if (hasBytes) {
      uploadedUrl = await _uploadImageBytes(
        bytes: uploadBytes,
        fileName: fileName,
        folder: 'grand_mock_questions',
      );
    } else {
      final asset = await CloudinaryUploadService.uploadFile(
        file: PlatformFile(name: fileName, size: 0, path: cleanLocalPath),
        folder: 'grand_mock_questions',
        resourceTypeOverride: 'image',
      );
      final urlCandidate =
          CloudinaryUploadService.extractCloudinaryUrl(asset.toMap()) ??
          (asset.secureUrl.isNotEmpty ? asset.secureUrl : asset.url);

      if (urlCandidate.trim().isEmpty || !isHostedHttpUrl(urlCandidate)) {
        throw Exception(
          'Image upload succeeded at HTTP level but backend returned no hosted URL for Question $questionNumber ($fieldLabel).',
        );
      }
      uploadedUrl = urlCandidate.trim();
    }

    if (!isHostedHttpUrl(uploadedUrl)) {
      throw Exception(
        'Image upload returned invalid non-HTTP URL for Question $questionNumber ($fieldLabel).',
      );
    }
    return uploadedUrl;
  }

  /// Resolves and uploads ALL primary and nested media (`imageUrl`, `optionImages`,
  /// `questionData.attachments`) to Cloudinary before persisting to backend.
  Future<void> _resolveAllMediaForQuestion(
    AdminMCQQuestion question,
    int questionNumber,
  ) async {
    // 1. Primary question image
    final resolvedPrimary = await _uploadMediaSource(
      questionNumber: questionNumber,
      fieldLabel: 'imageUrl',
      currentUrl: question.imageUrl,
      bytes: question.imageBytes,
      localPath: question.imagePath,
    );
    if (resolvedPrimary != null && resolvedPrimary.isNotEmpty) {
      question.imageUrl = resolvedPrimary;
      question.imageBytes = null;
      question.imagePath = null;
    }

    // 2. Option images (A..D)
    if (question.optionImages != null && question.optionImages!.isNotEmpty) {
      final nextOptImages = <String, dynamic>{};
      for (final key in ['A', 'B', 'C', 'D']) {
        final rawEntry =
            question.optionImages![key] ??
            question.optionImages![key.toLowerCase()];
        if (rawEntry == null) continue;
        final origUrl = extractMediaUrl(rawEntry);
        final origBytes = extractMediaBytes(rawEntry);
        final origPath = extractMediaLocalPath(rawEntry);
        final origName = extractMediaFileName(rawEntry);
        final caption = extractMediaCaption(rawEntry);

        if ((origUrl == null || origUrl.isEmpty) &&
            origBytes == null &&
            origPath == null) {
          continue;
        }

        final uploadedUrl = await _uploadMediaSource(
          questionNumber: questionNumber,
          fieldLabel: 'optionImages.$key',
          currentUrl: origUrl,
          bytes: origBytes,
          localPath: origPath,
          preferredFileName: origName,
        );
        if (uploadedUrl == null || !isValidHostedMediaUrl(uploadedUrl)) {
          throw Exception(
            'Question $questionNumber (optionImages.$key) failed to produce a hosted URL.',
          );
        }
        nextOptImages[key] = {'url': uploadedUrl, 'caption': caption};
      }
      question.optionImages = nextOptImages.isEmpty ? null : nextOptImages;
    }

    // 3. Clinical-case / image-based / questionData attachments
    final rawAtts = question.questionData?['attachments'];
    if (rawAtts is List && rawAtts.isNotEmpty) {
      final nextAtts = <Map<String, dynamic>>[];
      for (var i = 0; i < rawAtts.length; i++) {
        final att = rawAtts[i];
        final origUrl = extractMediaUrl(att);
        final origBytes = extractMediaBytes(att);
        final origPath = extractMediaLocalPath(att);
        final origName = extractMediaFileName(att);
        final caption = extractMediaCaption(att);

        if ((origUrl == null || origUrl.isEmpty) &&
            origBytes == null &&
            origPath == null) {
          continue;
        }

        final uploadedUrl = await _uploadMediaSource(
          questionNumber: questionNumber,
          fieldLabel: 'attachments[$i]',
          currentUrl: origUrl,
          bytes: origBytes,
          localPath: origPath,
          preferredFileName: origName,
        );
        if (uploadedUrl == null || !isValidHostedMediaUrl(uploadedUrl)) {
          throw Exception(
            'Question $questionNumber (attachments[$i]) failed to produce a hosted URL.',
          );
        }
        nextAtts.add({'url': uploadedUrl, 'caption': caption});
      }
      final updatedData = Map<String, dynamic>.from(
        question.questionData ?? const <String, dynamic>{},
      );
      if (nextAtts.isNotEmpty) {
        updatedData['attachments'] = nextAtts;
      } else {
        updatedData.remove('attachments');
      }
      question.questionData = updatedData.isEmpty ? null : updatedData;
    }

    // 4. Final payload verification: assert ZERO data:image/... URIs remain in media fields
    final cleanedPayload = question.toCleanApiJson();
    final leakedMediaErr = findForbiddenInlineMediaInValue(
      {
        if (cleanedPayload['imageUrl'] != null)
          'imageUrl': cleanedPayload['imageUrl'],
        if (cleanedPayload['optionImages'] != null)
          'optionImages': cleanedPayload['optionImages'],
        if (cleanedPayload['questionData'] != null)
          'questionData': cleanedPayload['questionData'],
      },
      'Question $questionNumber',
    );
    if (leakedMediaErr != null) {
      throw Exception(leakedMediaErr);
    }
  }

  Future<void> extractQuestionsFromPdf() async {
    if (isParsing) return;
    if (selectedPdf == null) {
      throw Exception('No file selected. Please choose a file first.');
    }

    isParsing = true;
    lastExtractionError = null;
    extractionProgressPercent = 0;
    extractionProgressMessage = 'Uploading document...';
    notifyListeners();

    try {
      final response = await _apiService.extractMcqsWithProgress(
        selectedPdf!,
        onProgress: (status, percent, message) {
          extractionProgressPercent = percent;
          extractionProgressMessage = message;
          notifyListeners();
        },
      );
      final dynamic rawQuestions = response['questions'] ?? response['data'];
      final List<dynamic> extractedList = (rawQuestions is List)
          ? rawQuestions
          : [];

      if (extractedList.isEmpty) {
        throw Exception('No MCQs could be extracted from the provided file.');
      }

      extractionSessionId = response['extractionSessionId']?.toString().trim();
      extractionSummary = response['extractionSummary'] is Map
          ? Map<String, dynamic>.from(response['extractionSummary'] as Map)
          : null;
      extractionWarnings = response['warnings'] is List
          ? (response['warnings'] as List)
                .map((e) => e.toString().trim())
                .where((s) => s.isNotEmpty)
                .toList()
          : [];

      questions.clear();
      for (final q in extractedList) {
        if (q is! Map) continue;
        final rawMap = Map<String, dynamic>.from(q);
        if ((rawMap['extractionSessionId'] == null ||
                rawMap['extractionSessionId'].toString().trim().isEmpty) &&
            extractionSessionId != null &&
            extractionSessionId!.isNotEmpty) {
          rawMap['extractionSessionId'] = extractionSessionId;
        }
        // Extracted items must always start unapproved & marked extracted
        rawMap['isExtracted'] = true;
        rawMap['approved'] = false;
        rawMap.remove('reviewedBy');
        rawMap.remove('reviewedAt');

        if (rawMap['options'] is Map) {
          final optsStr = (rawMap['options'] as Map).map(
            (k, v) => MapEntry(k.toString(), v?.toString() ?? ''),
          );
          rawMap['options'] = normalizeOptionMapSequences(
            optsStr,
            questionType: rawMap['questionType']?.toString(),
          );
        }

        final mcq = MCQQuestion.fromJson(
          rawMap,
          defaultMarks: marksPerQuestion,
        );
        if (mcq.question.isNotEmpty ||
            mcq.needsReview ||
            mcq.options.any((o) => o.isNotEmpty) ||
            mcq.hasValidImageSource) {
          questions.add(mcq);
        }
      }

      if (questions.isNotEmpty) {
        numberOfQuestions = questions.length;
      }
      questionsRevision++;
    } catch (e) {
      lastExtractionError = e.toString().replaceFirst('Exception: ', '');
      rethrow;
    } finally {
      isParsing = false;
      notifyListeners();
    }
  }

  void _syncServerExamResponse(Map<String, dynamic> response) {
    final dynamic examObj = response['exam'] ?? response['data'];
    if (examObj is! Map) return;
    final serverExamId = (examObj['_id'] ?? examObj['id'])?.toString().trim();
    if (serverExamId != null && serverExamId.isNotEmpty) {
      editingExamId = serverExamId;
    }
    final dynamic serverQuestions = examObj['questions'];
    if (serverQuestions is List && serverQuestions.length == questions.length) {
      for (var i = 0; i < questions.length; i++) {
        final sq = serverQuestions[i];
        if (sq is! Map) continue;
        final sqId = (sq['_id'] ?? sq['id'])?.toString().trim();
        final sqSid = sq['extractionSessionId']?.toString().trim();
        final sqEid = sq['extractedQuestionId']?.toString().trim();
        final sqRevBy = sq['reviewedBy']?.toString().trim();
        final sqRevAt = sq['reviewedAt'] != null
            ? DateTime.tryParse(sq['reviewedAt'].toString())
            : null;
        questions[i] = questions[i].copyWith(
          id: (sqId != null && sqId.isNotEmpty) ? sqId : questions[i].id,
          extractionSessionId: (sqSid != null && sqSid.isNotEmpty)
              ? sqSid
              : questions[i].extractionSessionId,
          extractedQuestionId: (sqEid != null && sqEid.isNotEmpty)
              ? sqEid
              : questions[i].extractedQuestionId,
          reviewedBy: (sqRevBy != null && sqRevBy.isNotEmpty)
              ? sqRevBy
              : null,
          reviewedAt: sqRevAt,
        );
      }
    }
  }

  Future<void> publishMockExam() async {
    if (isPublishing) return;
    if (title.trim().isEmpty) {
      throw Exception('Exam title cannot be empty.');
    }
    if ((testType == 'course_test' || testType == 'Course Test') &&
        selectedCourseIds.isEmpty) {
      throw Exception(
        'Please select a valid course for this Course Test before publishing.',
      );
    }
    if (questions.isEmpty) {
      throw Exception(
        'No questions to publish. Please add or extract questions first.',
      );
    }

    final blockingIssues = getBlockingPublishIssues();
    if (blockingIssues.isNotEmpty) {
      final preview = blockingIssues.take(5).join('; ');
      final suffix = blockingIssues.length > 5
          ? ' (+${blockingIssues.length - 5} more)'
          : '';
      throw Exception(
        'Cannot publish until all questions are valid: $preview$suffix',
      );
    }

    isPublishing = true;
    notifyListeners();

    try {
      // 1. Upload all primary + nested media (optionImages & attachments)
      for (int qIdx = 0; qIdx < questions.length; qIdx++) {
        final q = questions[qIdx];
        try {
          await _resolveAllMediaForQuestion(q, qIdx + 1);
        } catch (e) {
          final msg = e.toString().replaceFirst('Exception: ', '');
          if (msg.toLowerCase().contains('question ${qIdx + 1}')) {
            rethrow;
          }
          throw Exception('Image upload failed for Question ${qIdx + 1}: $msg');
        }

        if (q.questionType == 'image_based' && !q.hasValidImageSource) {
          throw Exception(
            'Question ${qIdx + 1} (image_based) requires a hosted image URL before saving.',
          );
        }
      }

      final double normalizedNegativeMark = negativeMarks.abs();
      final bool hasTrackedQuestions = questions.any((q) => q.isTrackedExtracted);

      // 2. If publishing an extracted/provenance-tracked exam, enforce the
      //    backend Draft -> reviewExamQuestion -> Published provenance flow.
      if (hasTrackedQuestions && status == 'Published') {
        if (editingExamId == null || editingExamId!.trim().isEmpty) {
          final initialPayload = questions
              .map((q) => q.toCleanApiJson())
              .toList();
          final draftRes = await _apiService.saveGrandMock(
            title: title.trim(),
            status: 'Draft',
            examId: null,
            testType: testType,
            marksPerQuestion: marksPerQuestion,
            negativeMarks: normalizedNegativeMark,
            durationMinutes: durationMinutes,
            totalQuestions: questions.length,
            questions: initialPayload,
            extractionSessionId: extractionSessionId,
            courseId: selectedCourseId,
            courseIds: selectedCourseIds,
            moduleIds: selectedModuleIds,
          );
          _syncServerExamResponse(draftRes);
        } else {
          // Ensure any newly added manual question on an extracted exam gets a backend _id
          for (var i = 0; i < questions.length; i++) {
            final q = questions[i];
            if (q.id == null || q.id!.trim().isEmpty) {
              final addRes = await _apiService.addQuestionToExam(
                examId: editingExamId!,
                questionPayload: q.toCleanApiJson(),
              );
              final addedQ = addRes['question'] ?? addRes['data'];
              if (addedQ is Map) {
                final addedId = (addedQ['_id'] ?? addedQ['id'])
                    ?.toString()
                    .trim();
                if (addedId != null && addedId.isNotEmpty) {
                  questions[i] = q.copyWith(id: addedId);
                }
              }
            }
          }
        }

        if (editingExamId == null || editingExamId!.trim().isEmpty) {
          throw Exception(
            'Backend did not return exam ID while preparing extracted exam review.',
          );
        }

        // Submit dedicated server-side review for every extracted question
        // lacking verified server approval (`reviewedBy` + `reviewedAt`).
        for (var i = 0; i < questions.length; i++) {
          final q = questions[i];
          if (!q.isTrackedExtracted) continue;
          if (q.hasServerRecordedApproval) continue;
          if (q.id == null || q.id!.trim().isEmpty) {
            throw Exception(
              'Question ${i + 1}: missing backend question ID for review verification.',
            );
          }

          final reviewRes = await _apiService.reviewExamQuestion(
            examId: editingExamId!,
            questionId: q.id!,
            approved: true,
            questionPayload: q.toCleanApiJson(),
          );
          final dynamic serverQ = reviewRes['question'] ?? reviewRes['data'];
          if (serverQ is! Map) {
            throw Exception(
              'Question ${i + 1}: backend review response did not contain verified question provenance.',
            );
          }
          final revBy = serverQ['reviewedBy']?.toString().trim() ?? '';
          final revAt = DateTime.tryParse(
            serverQ['reviewedAt']?.toString() ?? '',
          );
          if (serverQ['approved'] != true ||
              serverQ['needsReview'] == true ||
              revBy.isEmpty ||
              revAt == null) {
            throw Exception(
              'Question ${i + 1}: backend rejected or did not record review approval.',
            );
          }
          questions[i] = q.copyWith(
            approved: true,
            needsReview: false,
            approvalInvalidated: false,
            reviewedBy: revBy,
            reviewedAt: revAt,
            reviewReasons: const <String>[],
            uncertainFields: const <String>[],
          );
        }

        for (var i = 0; i < questions.length; i++) {
          if (questions[i].isTrackedExtracted &&
              !questions[i].hasServerRecordedApproval) {
            throw Exception(
              'Question ${i + 1}: missing backend-recorded review approval before publishing.',
            );
          }
        }
      } else if (hasTrackedQuestions &&
          editingExamId != null &&
          editingExamId!.trim().isNotEmpty) {
        // Updating existing Draft: ensure any newly added questions receive _ids first
        for (var i = 0; i < questions.length; i++) {
          final q = questions[i];
          if (q.id == null || q.id!.trim().isEmpty) {
            final addRes = await _apiService.addQuestionToExam(
              examId: editingExamId!,
              questionPayload: q.toCleanApiJson(),
            );
            final addedQ = addRes['question'] ?? addRes['data'];
            if (addedQ is Map) {
              final addedId = (addedQ['_id'] ?? addedQ['id'])
                  ?.toString()
                  .trim();
              if (addedId != null && addedId.isNotEmpty) {
                questions[i] = q.copyWith(id: addedId);
              }
            }
          }
        }
      }

      final List<Map<String, dynamic>> mappedQuestions = questions
          .map((q) => q.toCleanApiJson())
          .toList();

      debugPrint('========== EXAM SUBMISSION PAYLOAD VERIFICATION ==========');
      for (int i = 0; i < mappedQuestions.length; i++) {
        final qItem = mappedQuestions[i];
        final img = qItem['imageUrl'];
        debugPrint(
          'Question ${i + 1} imageUrl = ${img != null && img.toString().isNotEmpty ? img : 'null'}',
        );
      }
      debugPrint('==========================================================');

      await _apiService.saveGrandMock(
        title: title.trim(),
        status: status,
        examId: editingExamId,
        testType: testType,
        marksPerQuestion: marksPerQuestion,
        negativeMarks: normalizedNegativeMark,
        durationMinutes: durationMinutes,
        totalQuestions: questions.length,
        questions: mappedQuestions,
        extractionSessionId: extractionSessionId,
        courseId: selectedCourseId,
        courseIds: selectedCourseIds,
        moduleIds: selectedModuleIds,
      );

      ExamService.invalidateCache();

      // Reset state upon successful publish
      clearAll();
    } finally {
      isPublishing = false;
      notifyListeners();
    }
  }

  // -----------------------------
  // RESET STATE
  // -----------------------------

  void clearAll() {
    currentStep = 0;

    title = '';
    testType = 'grand_mock';
    status = 'Draft';
    editingExamId = null;
    selectedCourseIds = [];
    selectedModuleIds = [];
    marksPerQuestion = 1.0;
    negativeMarks = 0.0;
    durationMinutes = 60;
    numberOfQuestions = 10;

    selectedPdf = null;
    lastExtractionError = null;
    extractionSessionId = null;
    extractionSummary = null;
    extractionWarnings = [];
    questions.clear();
    isParsing = false;
    isPublishing = false;

    notifyListeners();
  }
}
