import 'dart:async';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:homeopathy/admin/service/unani_exam_service.dart';
import 'package:homeopathy/services/cloudinary_upload_service.dart';
import '../widgets/unani_structured_question_widgets.dart';

class UnaniMCQQuestion {
  String? id;
  int? questionNumber;
  String questionType;
  String question;
  Map<String, dynamic>? questionData;
  String? passage;
  dynamic tableData;
  List<String> options;
  int correctAnswer; // Index: 0 for A, 1 for B, 2 for C, 3 for D
  double marks;
  String? explanation;
  String? imageUrl;
  String? imageCaption;
  Map<String, String>? optionImages;
  Map<String, String>? optionLabels;
  String? optionLabelStyle;
  Uint8List? imageBytes;
  String? imagePath;

  UnaniMCQQuestion({
    this.id,
    this.questionNumber,
    String questionType = 'standard_mcq',
    required this.question,
    this.questionData,
    this.passage,
    this.tableData,
    required this.options,
    required this.correctAnswer,
    required this.marks,
    this.explanation,
    this.imageUrl,
    this.imageCaption,
    this.optionImages,
    this.optionLabels,
    this.optionLabelStyle,
    this.imageBytes,
    this.imagePath,
  }) : questionType = normalizeUnaniQuestionType(questionType);

  static Map<String, dynamic>? _cloneMap(dynamic raw) {
    if (raw is! Map) return null;
    final out = <String, dynamic>{};
    raw.forEach((k, v) {
      final key = k.toString();
      if (v is Map) {
        out[key] = _cloneMap(v);
      } else if (v is List) {
        out[key] = v
            .map((e) => e is Map ? _cloneMap(e) : e)
            .toList();
      } else {
        out[key] = v;
      }
    });
    return out;
  }

  static Map<String, String>? _parseStringMap(dynamic raw) {
    if (raw is! Map || raw.isEmpty) return null;
    final out = <String, String>{};
    raw.forEach((k, v) {
      if (v != null && v.toString().trim().isNotEmpty) {
        out[k.toString().trim().toUpperCase()] = v.toString().trim();
      }
    });
    return out.isEmpty ? null : out;
  }

  factory UnaniMCQQuestion.fromJson(
    Map<String, dynamic> json, {
    double defaultMarks = 4.0,
  }) {
    final idVal = (json['id'] ?? json['_id'])?.toString();
    final qNum = json['questionNumber'] is int
        ? json['questionNumber'] as int
        : int.tryParse(json['questionNumber']?.toString() ?? '');
    final qType = normalizeUnaniQuestionType(
      json['questionType']?.toString() ?? json['type']?.toString(),
    );
    final qText =
        (json['questionText'] ?? json['question'] ?? json['title'] ?? '')
            .toString()
            .trim();
    final pass = json['passage']?.toString().trim();
    final qData = _cloneMap(json['questionData']);
    final tblData = json['tableData'];

    final List<String> parsedOptions = ['', '', '', ''];
    final dynamic rawOpts = json['options'];

    if (rawOpts is Map) {
      const canonicalKeys = ['A', 'B', 'C', 'D'];
      final normalizedMap = <String, String>{};
      rawOpts.forEach((k, v) {
        final key = k.toString().trim().toUpperCase();
        final text = (v is Map && v.containsKey('text'))
            ? (v['text']?.toString().trim() ?? '')
            : (v?.toString().trim() ?? '');
        normalizedMap[key] = text;
      });
      for (int i = 0; i < canonicalKeys.length; i++) {
        parsedOptions[i] = normalizedMap[canonicalKeys[i]] ?? '';
      }
    } else if (rawOpts is List) {
      for (int i = 0; i < rawOpts.length && i < 4; i++) {
        final item = rawOpts[i];
        if (item is Map && item.containsKey('text')) {
          parsedOptions[i] = item['text']?.toString().trim() ?? '';
        } else {
          parsedOptions[i] = item?.toString().trim() ?? '';
        }
      }
    }

    final dynamic rawCorrect =
        json['correctOption'] ?? json['correctAnswer'] ?? json['answer'] ?? 0;
    int correctIndex = 0;

    if (rawCorrect is int) {
      correctIndex = rawCorrect.clamp(0, 3);
    } else {
      final correctStr = rawCorrect.toString().trim().toUpperCase();
      if (correctStr == 'A' || correctStr == '0' || correctStr == 'OPTION A') {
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
      } else if (correctStr.length == 1 &&
          correctStr.codeUnitAt(0) >= 65 &&
          correctStr.codeUnitAt(0) <= 68) {
        correctIndex = correctStr.codeUnitAt(0) - 65;
      }
    }

    final dynamic rawMarks = json['marks'] ?? json['mark'] ?? defaultMarks;
    final marksVal = (rawMarks is num)
        ? rawMarks.toDouble()
        : (double.tryParse(rawMarks.toString()) ?? defaultMarks);

    final expl = (json['explanation'] ?? json['explain'] ?? json['solution'])
        ?.toString()
        .trim();

    final imgUrl = (json['imageUrl'] ?? json['image_url'] ?? json['image'])
        ?.toString()
        .trim();
    final imgCaption = json['imageCaption']?.toString().trim();
    final optImages = _parseStringMap(json['optionImages']);
    final optLabels = _parseStringMap(json['optionLabels']);
    final optLabelStyle = json['optionLabelStyle']?.toString().trim();

    return UnaniMCQQuestion(
      id: idVal,
      questionNumber: qNum,
      questionType: qType,
      question: qText,
      questionData: qData,
      passage: pass,
      tableData: tblData,
      options: parsedOptions,
      correctAnswer: correctIndex,
      marks: marksVal,
      explanation: expl,
      imageUrl: imgUrl,
      imageCaption: imgCaption,
      optionImages: optImages,
      optionLabels: optLabels,
      optionLabelStyle: (optLabelStyle != null && optLabelStyle.isNotEmpty)
          ? optLabelStyle
          : null,
    );
  }

  /// Converts question into the API payload format required by POST /api/unani-exams
  Map<String, dynamic> toApiJson() {
    final Map<String, String> optsMap = {};
    final maxOpts = options.length < 4 ? options.length : 4;
    for (int i = 0; i < maxOpts; i++) {
      final key = String.fromCharCode(65 + i);
      optsMap[key] = options[i].trim();
    }

    final charCode =
        65 + (correctAnswer >= 0 && correctAnswer < 4 ? correctAnswer : 0);
    final correctOptStr = String.fromCharCode(charCode);

    return {
      if (id != null && id!.trim().isNotEmpty) 'id': id!.trim(),
      if (questionNumber != null) 'questionNumber': questionNumber,
      'questionType': normalizeUnaniQuestionType(questionType),
      'questionText': question.trim(),
      if (questionData != null && questionData!.isNotEmpty)
        'questionData': _cloneMap(questionData),
      'passage': (passage != null && passage!.trim().isNotEmpty)
          ? passage!.trim()
          : null,
      if (tableData != null) 'tableData': tableData,
      'imageUrl': (imageUrl != null && imageUrl!.trim().isNotEmpty)
          ? imageUrl!.trim()
          : null,
      if (imageCaption != null && imageCaption!.trim().isNotEmpty)
        'imageCaption': imageCaption!.trim(),
      if (optionImages != null && optionImages!.isNotEmpty)
        'optionImages': Map<String, String>.from(optionImages!),
      if (optionLabels != null && optionLabels!.isNotEmpty)
        'optionLabels': Map<String, String>.from(optionLabels!),
      if (optionLabelStyle != null && optionLabelStyle!.trim().isNotEmpty)
        'optionLabelStyle': optionLabelStyle!.trim(),
      'options': optsMap,
      'correctOption': correctOptStr,
      'explanation': (explanation != null && explanation!.trim().isNotEmpty)
          ? explanation!.trim()
          : null,
    };
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      if (questionNumber != null) 'questionNumber': questionNumber,
      'questionType': normalizeUnaniQuestionType(questionType),
      'questionText': question,
      if (questionData != null) 'questionData': _cloneMap(questionData),
      'options': options,
      'correctOption': correctAnswer,
      'marks': marks,
      if (imageUrl != null && imageUrl!.trim().isNotEmpty)
        'imageUrl': imageUrl!.trim(),
      if (imageCaption != null && imageCaption!.trim().isNotEmpty)
        'imageCaption': imageCaption!.trim(),
      if (optionImages != null && optionImages!.isNotEmpty)
        'optionImages': Map<String, String>.from(optionImages!),
      if (optionLabels != null && optionLabels!.isNotEmpty)
        'optionLabels': Map<String, String>.from(optionLabels!),
      if (optionLabelStyle != null && optionLabelStyle!.trim().isNotEmpty)
        'optionLabelStyle': optionLabelStyle!.trim(),
      if (tableData != null) 'tableData': tableData,
      if (explanation != null) 'explanation': explanation,
      if (passage != null) 'passage': passage,
    };
  }

  UnaniMCQQuestion copyWith({
    String? id,
    int? questionNumber,
    String? questionType,
    String? question,
    Map<String, dynamic>? questionData,
    String? passage,
    dynamic tableData,
    List<String>? options,
    int? correctAnswer,
    double? marks,
    String? explanation,
    String? imageUrl,
    String? imageCaption,
    Map<String, String>? optionImages,
    Map<String, String>? optionLabels,
    String? optionLabelStyle,
    Uint8List? imageBytes,
    String? imagePath,
  }) {
    return UnaniMCQQuestion(
      id: id ?? this.id,
      questionNumber: questionNumber ?? this.questionNumber,
      questionType: questionType ?? this.questionType,
      question: question ?? this.question,
      questionData: questionData != null
          ? _cloneMap(questionData)
          : _cloneMap(this.questionData),
      passage: passage ?? this.passage,
      tableData: tableData ?? this.tableData,
      options: options != null
          ? List<String>.from(options)
          : List<String>.from(this.options),
      correctAnswer: correctAnswer ?? this.correctAnswer,
      marks: marks ?? this.marks,
      explanation: explanation ?? this.explanation,
      imageUrl: imageUrl ?? this.imageUrl,
      imageCaption: imageCaption ?? this.imageCaption,
      optionImages: optionImages != null
          ? Map<String, String>.from(optionImages)
          : (this.optionImages != null
                ? Map<String, String>.from(this.optionImages!)
                : null),
      optionLabels: optionLabels != null
          ? Map<String, String>.from(optionLabels)
          : (this.optionLabels != null
                ? Map<String, String>.from(this.optionLabels!)
                : null),
      optionLabelStyle: optionLabelStyle ?? this.optionLabelStyle,
      imageBytes: imageBytes ?? this.imageBytes,
      imagePath: imagePath ?? this.imagePath,
    );
  }
}

class UnaniExamModel {
  final String id;
  final String title;
  final String? description;
  final String courseId;
  final String examType;
  final double marksPerQuestion;
  final double negativeMark;
  final int durationMinutes;
  final int totalQuestions;
  final String status;
  final List<UnaniMCQQuestion> questions;

  const UnaniExamModel({
    required this.id,
    required this.title,
    this.description,
    this.courseId = 'unani',
    this.examType = 'grand_mock_test',
    required this.marksPerQuestion,
    required this.negativeMark,
    required this.durationMinutes,
    required this.totalQuestions,
    required this.status,
    this.questions = const [],
  });

  factory UnaniExamModel.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> data = (json['data'] is Map<String, dynamic>)
        ? json['data'] as Map<String, dynamic>
        : (json['exam'] is Map<String, dynamic>)
        ? json['exam'] as Map<String, dynamic>
        : json;

    final rawQuestions = data['questions'];
    List<UnaniMCQQuestion> parsedQuestions = [];
    final rawMarks =
        data['marksPerQuestion'] ?? data['marks_per_question'] ?? 4.0;
    final double marksPerQ = (rawMarks is num)
        ? rawMarks.toDouble()
        : (double.tryParse(rawMarks.toString()) ?? 4.0);

    if (rawQuestions is List) {
      parsedQuestions = rawQuestions
          .whereType<Map<String, dynamic>>()
          .map((q) => UnaniMCQQuestion.fromJson(q, defaultMarks: marksPerQ))
          .toList();
    }

    final rawNeg =
        data['negativeMark'] ??
        data['negative_mark'] ??
        data['negativeMarks'] ??
        1.0;
    final double negMark = (rawNeg is num)
        ? rawNeg.toDouble()
        : (double.tryParse(rawNeg.toString()) ?? 1.0);

    final int duration =
        (data['durationMinutes'] ?? data['duration'] ?? 180) is int
        ? (data['durationMinutes'] ?? data['duration'] ?? 180)
        : int.tryParse(
                (data['durationMinutes'] ?? data['duration'] ?? 180).toString(),
              ) ??
              180;

    final rawTotal =
        data['totalQuestions'] ??
        data['total_questions'] ??
        data['questionsCount'] ??
        parsedQuestions.length;
    final int totalQ = rawTotal is int
        ? rawTotal
        : int.tryParse(rawTotal.toString()) ?? parsedQuestions.length;

    return UnaniExamModel(
      id: (data['id'] ?? data['_id'] ?? '').toString(),
      title: (data['title'] ?? '').toString(),
      description: data['description']?.toString(),
      courseId: (data['courseId'] ?? 'unani').toString(),
      examType: (data['examType'] ?? data['testType'] ?? 'grand_mock_test')
          .toString(),
      marksPerQuestion: marksPerQ,
      negativeMark: negMark,
      durationMinutes: duration,
      totalQuestions: totalQ,
      status: (data['status'] ?? 'Published').toString(),
      questions: parsedQuestions,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      if (description != null) 'description': description,
      'courseId': 'unani',
      'examType': 'grand_mock_test',
      'marksPerQuestion': marksPerQuestion,
      'negativeMark': negativeMark,
      'durationMinutes': durationMinutes,
      'totalQuestions': totalQuestions,
      'status': status,
      'questions': questions.map((q) => q.toApiJson()).toList(),
    };
  }
}

class UnaniExamProvider extends ChangeNotifier {
  final UnaniExamService _unaniExamService;
  final Future<String> Function({
    required Uint8List bytes,
    required String fileName,
    String folder,
  })? _imageUploader;

  int _currentStep = 0;
  final String _testType = 'grand_mock';
  String _title = 'Unani Grand Mock Test 2026';
  String _description = 'Unani Grand Mock Test';
  double _marksPerQuestion = 4.0;
  double _negativeMarks = 1.0;
  int _durationMinutes = 180;
  int _numberOfQuestions = 0;
  String _status = 'Published';
  String? _activeExamId;

  PlatformFile? _selectedPdf;
  bool _isParsing = false;
  bool _isPublishing = false;
  bool _isLoadingExams = false;
  String? _lastExtractionError;
  String? _extractionProgressMessage;
  int _extractionProgressPercent = 0;
  String? _publishError;
  String? _loadExamsError;

  final List<UnaniMCQQuestion> _questions = [];
  final List<UnaniExamModel> _exams = [];

  // Getters
  int get currentStep => _currentStep;
  String get testType => _testType;
  String get title => _title;
  String get description => _description;
  double get marksPerQuestion => _marksPerQuestion;
  double get negativeMarks => _negativeMarks;
  int get durationMinutes => _durationMinutes;
  int get numberOfQuestions => _numberOfQuestions;
  String get status => _status;
  String? get activeExamId => _activeExamId;

  PlatformFile? get selectedPdf => _selectedPdf;
  bool get isParsing => _isParsing;
  bool get isPublishing => _isPublishing;
  bool get isLoadingExams => _isLoadingExams;
  String? get lastExtractionError => _lastExtractionError;
  String? get extractionProgressMessage => _extractionProgressMessage;
  int get extractionProgressPercent => _extractionProgressPercent;
  String? get publishError => _publishError;
  String? get loadExamsError => _loadExamsError;

  List<UnaniMCQQuestion> get questions => _questions;
  List<UnaniExamModel> get exams => _exams;

  String get testTypeDisplayName => 'Unani Grand Mock Test';

  UnaniExamProvider({
    UnaniExamService? service,
    bool autoLoad = true,
    Future<String> Function({
      required Uint8List bytes,
      required String fileName,
      String folder,
    })?
    imageUploader,
  }) : _unaniExamService = service ?? UnaniExamService(),
       _imageUploader = imageUploader {
    if (autoLoad) {
      loadUnaniExams();
    }
  }

  // Setters & Actions
  void setTestType(String type) {
    // Unani only has Grand Mock Test
    _title = 'Unani Grand Mock Test 2026';
    _durationMinutes = 180;
    _marksPerQuestion = 4.0;
    _negativeMarks = 1.0;
    notifyListeners();
  }

  void setStep(int step) {
    if (step >= 0 && step <= 2) {
      _currentStep = step;
      notifyListeners();
    }
  }

  void nextStep() {
    if (_currentStep < 2) {
      _currentStep++;
      notifyListeners();
    }
  }

  void previousStep() {
    if (_currentStep > 0) {
      _currentStep--;
      notifyListeners();
    }
  }

  void setTitle(String val) {
    _title = val;
    notifyListeners();
  }

  void setDescription(String val) {
    _description = val;
    notifyListeners();
  }

  void setMarks(double val) {
    _marksPerQuestion = val;
    notifyListeners();
  }

  void setNegativeMarks(double val) {
    _negativeMarks = val;
    notifyListeners();
  }

  void setDuration(int val) {
    _durationMinutes = val;
    notifyListeners();
  }

  void setStatus(String val) {
    _status = val;
    notifyListeners();
  }

  void setQuestionCount(int val) {
    _numberOfQuestions = val;
    notifyListeners();
  }

  void setPdf(PlatformFile file) {
    _selectedPdf = file;
    _lastExtractionError = null;
    notifyListeners();
  }

  void beginFileImport([String message = 'Reading file...']) {
    _isParsing = true;
    _lastExtractionError = null;
    _extractionProgressPercent = 0;
    _extractionProgressMessage = message;
    notifyListeners();
  }

  void endFileImport() {
    _isParsing = false;
    _extractionProgressPercent = 0;
    _extractionProgressMessage = null;
    notifyListeners();
  }

  void clearPdf() {
    _selectedPdf = null;
    _lastExtractionError = null;
    notifyListeners();
  }

  /// Extracts MCQs using the Unani-owned extraction endpoint (supports HTTP 200 & 202 polling).
  /// No static fallback questions are injected — all data must come from the API.
  Future<void> extractQuestionsFromPdf() async {
    if (_selectedPdf == null) {
      throw Exception('No file selected. Please choose a file first.');
    }

    _isParsing = true;
    _lastExtractionError = null;
    _extractionProgressPercent = 0;
    _extractionProgressMessage = 'Uploading document...';
    notifyListeners();

    try {
      final response = await _unaniExamService.extractUnaniMcqs(
        _selectedPdf!,
        onProgressPercent: (percent, msg) {
          _extractionProgressPercent = percent.clamp(0, 100);
          if (msg.trim().isNotEmpty) {
            _extractionProgressMessage = msg.trim();
          }
          notifyListeners();
        },
      );
      final dynamic rawQuestions = response['questions'] ?? response['data'];
      final List<dynamic> extractedList = (rawQuestions is List)
          ? rawQuestions
          : [];

      _questions.clear();
      for (final q in extractedList) {
        if (q is! Map) continue;
        final mcq = UnaniMCQQuestion.fromJson(
          Map<String, dynamic>.from(q),
          defaultMarks: _marksPerQuestion,
        );
        if (mcq.question.isNotEmpty) {
          _questions.add(mcq);
        }
      }

      if (_questions.isEmpty) {
        _lastExtractionError =
            'No questions could be extracted from the uploaded file. '
            'Please verify the file format and content, then try again.';
      }

      _numberOfQuestions = _questions.length;
    } catch (e) {
      debugPrint('[UnaniExamProvider] extractUnaniMcqs error: $e');
      _questions.clear();
      _numberOfQuestions = 0;
      _lastExtractionError =
          'Failed to extract questions: ${e.toString().replaceFirst("Exception: ", "")}. '
          'Please check your file and try again.';
    } finally {
      _isParsing = false;
      _extractionProgressPercent = 0;
      _extractionProgressMessage = null;
      notifyListeners();
    }
  }

  /// Fetches the existing list of Unani Grand Mock Tests from GET /api/unani-exams
  Future<void> loadUnaniExams() async {
    _isLoadingExams = true;
    _loadExamsError = null;
    notifyListeners();

    try {
      final rawExams = await _unaniExamService.getUnaniExams();
      _exams.clear();
      for (final item in rawExams) {
        _exams.add(UnaniExamModel.fromJson(item));
      }
    } catch (e) {
      _loadExamsError = e.toString();
      debugPrint('[UnaniExamProvider] loadUnaniExams error: $e');
    } finally {
      _isLoadingExams = false;
      notifyListeners();
    }
  }

  /// Submits and publishes the Unani Grand Mock Test using POST /api/unani-exams
  Future<UnaniExamModel> publishMockExam() async {
    if (_title.trim().isEmpty) {
      throw const UnaniExamServiceException('Exam title is required.');
    }
    if (_marksPerQuestion <= 0) {
      throw const UnaniExamServiceException(
        'Marks per question must be greater than 0.',
      );
    }
    if (_durationMinutes <= 0) {
      throw const UnaniExamServiceException(
        'Duration must be greater than 0 minutes.',
      );
    }
    if (_negativeMarks < 0) {
      throw const UnaniExamServiceException(
        'Negative marks cannot be negative.',
      );
    }
    if (_questions.isEmpty) {
      throw const UnaniExamServiceException(
        'At least one question is required.',
      );
    }

    _isPublishing = true;
    _publishError = null;
    notifyListeners();

    try {
      Future<String> uploadBytes(Uint8List bytes, String fileName) {
        if (_imageUploader != null) {
          return _imageUploader(
            bytes: bytes,
            fileName: fileName,
            folder: 'unani_exam_questions',
          );
        }
        return CloudinaryUploadService.uploadQuestionImage(
          bytes: bytes,
          fileName: fileName,
          folder: 'unani_exam_questions',
        );
      }

      // 1. Upload any pending primary, option, or attachment images
      for (var i = 0; i < _questions.length; i++) {
        final q = _questions[i];

        // 1a. Primary image (bytes or data:image/... URI)
        final rawPrimaryBytes =
            (q.imageBytes != null && q.imageBytes!.isNotEmpty)
            ? q.imageBytes
            : decodeUnaniDataImageBytes(q.imageUrl);
        if (rawPrimaryBytes != null && rawPrimaryBytes.isNotEmpty) {
          final isNewOrEmbedded =
              q.imageUrl == null ||
              q.imageUrl!.trim().isEmpty ||
              isUnaniDataImageUri(q.imageUrl);
          if (isNewOrEmbedded) {
            final uploadedUrl = await uploadBytes(
              rawPrimaryBytes,
              'unani_q_${i + 1}.png',
            );
            if (uploadedUrl.trim().isEmpty) {
              throw UnaniExamServiceException(
                'Image upload returned an empty URL for Question ${i + 1}.',
              );
            }
            q.imageUrl = uploadedUrl.trim();
            q.imageBytes = null;
          }
        } else if (isUnaniDataImageUri(q.imageUrl)) {
          throw UnaniExamServiceException(
            'Question ${i + 1} has invalid embedded image data.',
          );
        }

        // 1b. Option images (data:image/... URIs)
        if (q.optionImages != null && q.optionImages!.isNotEmpty) {
          final updatedOptionImages = Map<String, String>.from(q.optionImages!);
          for (final entry in q.optionImages!.entries) {
            if (isUnaniDataImageUri(entry.value)) {
              final optBytes = decodeUnaniDataImageBytes(entry.value);
              if (optBytes == null || optBytes.isEmpty) {
                throw UnaniExamServiceException(
                  'Question ${i + 1} option ${entry.key} has invalid image data.',
                );
              }
              final uploadedOptUrl = await uploadBytes(
                optBytes,
                'unani_q_${i + 1}_opt_${entry.key}.png',
              );
              if (uploadedOptUrl.trim().isEmpty) {
                throw UnaniExamServiceException(
                  'Option ${entry.key} image upload failed for Question ${i + 1}.',
                );
              }
              updatedOptionImages[entry.key] = uploadedOptUrl.trim();
            }
          }
          q.optionImages = updatedOptionImages;
        }

        // 1c. questionData.attachments (data:image/... URIs)
        final rawAtts = q.questionData?['attachments'];
        if (rawAtts is List && rawAtts.isNotEmpty) {
          final updatedAtts = <Map<String, dynamic>>[];
          for (int aIdx = 0; aIdx < rawAtts.length; aIdx++) {
            final att = rawAtts[aIdx];
            if (att is! Map) continue;
            final attMap = Map<String, dynamic>.from(att);
            final attUrl = (attMap['url'] ?? attMap['imageUrl'] ?? '').toString();
            if (isUnaniDataImageUri(attUrl)) {
              final attBytes = decodeUnaniDataImageBytes(attUrl);
              if (attBytes == null || attBytes.isEmpty) {
                throw UnaniExamServiceException(
                  'Question ${i + 1} attachment ${aIdx + 1} has invalid image data.',
                );
              }
              final uploadedAttUrl = await uploadBytes(
                attBytes,
                'unani_q_${i + 1}_att_${aIdx + 1}.png',
              );
              if (uploadedAttUrl.trim().isEmpty) {
                throw UnaniExamServiceException(
                  'Attachment ${aIdx + 1} upload failed for Question ${i + 1}.',
                );
              }
              attMap['url'] = uploadedAttUrl.trim();
              if (attMap.containsKey('imageUrl')) {
                attMap['imageUrl'] = uploadedAttUrl.trim();
              }
            }
            updatedAtts.add(attMap);
          }
          q.questionData = {
            ...?q.questionData,
            'attachments': updatedAtts,
          };
        }
      }

      // 2. Prepare Payload for POST /api/unani-exams
      final payload = {
        'title': _title.trim(),
        'description': _description.trim(),
        'marksPerQuestion': _marksPerQuestion,
        'negativeMark': _negativeMarks,
        'durationMinutes': _durationMinutes,
        'totalQuestions': _questions.length,
        'courseId': 'unani',
        'examType': 'grand_mock_test',
        'status': _status,
        'questions': _questions.map((q) => q.toApiJson()).toList(),
      };

      Map<String, dynamic> responseData;
      if (_activeExamId != null && _activeExamId!.isNotEmpty) {
        responseData = await _unaniExamService.updateUnaniExam(
          _activeExamId!,
          payload,
        );
      } else {
        responseData = await _unaniExamService.createUnaniExam(payload);
      }

      final createdExam = UnaniExamModel.fromJson(responseData);

      // Reset builder state
      clearAll();
      _currentStep = 0;

      // Refresh exams list
      await loadUnaniExams();

      return createdExam;
    } catch (e) {
      _publishError = e.toString();
      rethrow;
    } finally {
      _isPublishing = false;
      notifyListeners();
    }
  }

  /// Deletes a question locally or via DELETE /api/unani-exams/:examId/questions/:questionId if published
  Future<void> deleteQuestion(int index) async {
    if (index >= 0 && index < _questions.length) {
      final target = _questions[index];
      if (_activeExamId != null && target.id != null && target.id!.isNotEmpty) {
        try {
          await _unaniExamService.deleteQuestion(_activeExamId!, target.id!);
        } catch (e) {
          debugPrint('[UnaniExamProvider] deleteQuestion API error: $e');
          rethrow;
        }
      }
      _questions.removeAt(index);
      _numberOfQuestions = _questions.length;
      notifyListeners();
    }
  }

  void duplicateQuestion(int index) {
    if (index < 0 || index >= _questions.length) return;
    final src = _questions[index];
    final clonedData = src.questionData != null
        ? Map<String, dynamic>.from(src.questionData!)
        : null;
    final copy = UnaniMCQQuestion(
      questionType: src.questionType,
      question: src.question,
      questionData: clonedData,
      passage: src.passage,
      tableData: src.tableData,
      options: List<String>.from(src.options),
      correctAnswer: src.correctAnswer,
      marks: src.marks,
      explanation: src.explanation,
      imageUrl: src.imageUrl,
      imageCaption: src.imageCaption,
      optionImages: src.optionImages != null
          ? Map<String, String>.from(src.optionImages!)
          : null,
      optionLabels: src.optionLabels != null
          ? Map<String, String>.from(src.optionLabels!)
          : null,
      optionLabelStyle: src.optionLabelStyle,
      imageBytes: src.imageBytes,
      imagePath: src.imagePath,
    );
    _questions.insert(index + 1, copy);
    for (var i = 0; i < _questions.length; i++) {
      _questions[i].questionNumber = i + 1;
    }
    _numberOfQuestions = _questions.length;
    notifyListeners();
  }

  void moveQuestion(int fromIndex, int toIndex) {
    if (fromIndex < 0 ||
        fromIndex >= _questions.length ||
        toIndex < 0 ||
        toIndex >= _questions.length ||
        fromIndex == toIndex) {
      return;
    }
    final item = _questions.removeAt(fromIndex);
    _questions.insert(toIndex, item);
    for (var i = 0; i < _questions.length; i++) {
      _questions[i].questionNumber = i + 1;
    }
    notifyListeners();
  }

  /// Updates a specific question in local state and through PUT /api/unani-exams/:examId/questions/:questionId if published
  Future<void> updateQuestion(
    int index,
    UnaniMCQQuestion updatedQuestion,
  ) async {
    if (index >= 0 && index < _questions.length) {
      if (_activeExamId != null &&
          updatedQuestion.id != null &&
          updatedQuestion.id!.isNotEmpty) {
        try {
          await _unaniExamService.updateQuestion(
            _activeExamId!,
            updatedQuestion.id!,
            updatedQuestion.toApiJson(),
          );
        } catch (e) {
          debugPrint('[UnaniExamProvider] updateQuestion API error: $e');
          rethrow;
        }
      }
      _questions[index] = updatedQuestion;
      notifyListeners();
    }
  }

  /// Adds a single question locally or through POST /api/unani-exams/:examId/questions if published
  Future<void> addSingleQuestion(UnaniMCQQuestion question) async {
    if (_activeExamId != null && _activeExamId!.isNotEmpty) {
      try {
        final res = await _unaniExamService.addQuestion(
          _activeExamId!,
          question.toApiJson(),
        );
        if (res.isNotEmpty) {
          question.id = (res['id'] ?? res['_id'])?.toString();
        }
      } catch (e) {
        debugPrint('[UnaniExamProvider] addQuestion API error: $e');
        rethrow;
      }
    }
    _questions.add(question);
    _numberOfQuestions = _questions.length;
    notifyListeners();
  }

  /// Bulk adds questions to an active exam or locally
  Future<void> bulkAddQuestions(List<UnaniMCQQuestion> newQuestions) async {
    if (newQuestions.isEmpty) return;

    if (_activeExamId != null && _activeExamId!.isNotEmpty) {
      try {
        await _unaniExamService.bulkAddQuestions(
          _activeExamId!,
          newQuestions.map((q) => q.toApiJson()).toList(),
        );
      } catch (e) {
        debugPrint('[UnaniExamProvider] bulkAddQuestions API error: $e');
        rethrow;
      }
    }
    _questions.addAll(newQuestions);
    _numberOfQuestions = _questions.length;
    notifyListeners();
  }

  /// Deletes an exam using DELETE /api/unani-exams/:id
  Future<void> deleteExam(String examId) async {
    try {
      await _unaniExamService.deleteUnaniExam(examId);
      _exams.removeWhere((e) => e.id == examId);
      if (_activeExamId == examId) {
        clearAll();
      }
      notifyListeners();
    } catch (e) {
      debugPrint('[UnaniExamProvider] deleteExam error: $e');
      rethrow;
    }
  }

  /// Loads an existing exam into the builder for editing
  void loadExamForEditing(UnaniExamModel exam) {
    _activeExamId = exam.id;
    _title = exam.title;
    _description = exam.description ?? 'Unani Grand Mock Test';
    _marksPerQuestion = exam.marksPerQuestion;
    _negativeMarks = exam.negativeMark;
    _durationMinutes = exam.durationMinutes;
    _status = exam.status;
    _questions
      ..clear()
      ..addAll(exam.questions);
    _numberOfQuestions = _questions.length;
    _currentStep = 0;
    notifyListeners();
  }

  void clearAll() {
    _questions.clear();
    _selectedPdf = null;
    _numberOfQuestions = 0;
    _activeExamId = null;
    _title = 'Unani Grand Mock Test 2026';
    _description = 'Unani Grand Mock Test';
    _marksPerQuestion = 4.0;
    _negativeMarks = 1.0;
    _durationMinutes = 180;
    _status = 'Published';
    _lastExtractionError = null;
    _publishError = null;
    notifyListeners();
  }

  void reset() => clearAll();
}
