import 'dart:async';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:homeopathy/admin/services/unani_exam_service.dart';
import 'package:homeopathy/services/cloudinary_upload_service.dart';
import 'package:homeopathy/services/exam_api_service.dart';


class UnaniMCQQuestion {
  String? id;
  String question;
  String? passage;
  List<String> options;
  int correctAnswer; // Index: 0 for A, 1 for B, 2 for C, 3 for D, etc.
  double marks;
  String? explanation;
  String? imageUrl;
  Uint8List? imageBytes;
  String? imagePath;

  UnaniMCQQuestion({
    this.id,
    required this.question,
    this.passage,
    required this.options,
    required this.correctAnswer,
    required this.marks,
    this.explanation,
    this.imageUrl,
    this.imageBytes,
    this.imagePath,
  });

  factory UnaniMCQQuestion.fromJson(
    Map<String, dynamic> json, {
    double defaultMarks = 4.0,
  }) {
    final idVal = (json['id'] ?? json['_id'])?.toString();
    final qText =
        (json['questionText'] ?? json['question'] ?? json['title'] ?? '')
            .toString()
            .trim();
    final pass = json['passage']?.toString().trim();

    List<String> parsedOptions = [];
    final dynamic rawOpts = json['options'];

    if (rawOpts is Map) {
      final sortedKeys = rawOpts.keys.toList()
        ..sort((a, b) => a.toString().compareTo(b.toString()));
      parsedOptions = sortedKeys
          .map((k) => rawOpts[k]?.toString().trim() ?? '')
          .toList();
    } else if (rawOpts is List) {
      parsedOptions = rawOpts.map((item) {
        if (item is Map && item.containsKey('text')) {
          return item['text']?.toString().trim() ?? '';
        }
        return item?.toString().trim() ?? '';
      }).toList();
    }

    while (parsedOptions.length < 4) {
      parsedOptions.add('');
    }

    final dynamic rawCorrect =
        json['correctOption'] ?? json['correctAnswer'] ?? json['answer'] ?? 0;
    int correctIndex = 0;

    if (rawCorrect is int) {
      correctIndex = rawCorrect;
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
          correctStr.codeUnitAt(0) <= 90) {
        correctIndex = correctStr.codeUnitAt(0) - 65;
      }
    }

    final dynamic rawMarks = json['marks'] ?? json['mark'] ?? defaultMarks;
    final marksVal = (rawMarks is num)
        ? rawMarks.toDouble()
        : (double.tryParse(rawMarks.toString()) ?? defaultMarks);

    final expl =
        (json['explanation'] ?? json['explain'] ?? json['solution'])
            ?.toString()
            .trim();

    final imgUrl =
        (json['imageUrl'] ?? json['image_url'] ?? json['image'])
            ?.toString()
            .trim();

    return UnaniMCQQuestion(
      id: idVal,
      question: qText,
      passage: pass,
      options: parsedOptions,
      correctAnswer: correctIndex,
      marks: marksVal,
      explanation: expl,
      imageUrl: imgUrl,
    );
  }

  /// Converts question into the API payload format required by POST /api/unani-exams
  Map<String, dynamic> toApiJson() {
    final Map<String, String> optsMap = {};
    for (int i = 0; i < options.length; i++) {
      final key = String.fromCharCode(65 + i);
      optsMap[key] = options[i].trim();
    }

    final charCode = 65 + (correctAnswer >= 0 && correctAnswer < 26 ? correctAnswer : 0);
    final correctOptStr = String.fromCharCode(charCode);

    return {
      if (id != null && id!.trim().isNotEmpty) 'id': id!.trim(),
      'questionText': question.trim(),
      'passage': (passage != null && passage!.trim().isNotEmpty) ? passage!.trim() : null,
      'imageUrl': (imageUrl != null && imageUrl!.trim().isNotEmpty) ? imageUrl!.trim() : null,
      'options': optsMap,
      'correctOption': correctOptStr,
      'explanation': (explanation != null && explanation!.trim().isNotEmpty) ? explanation!.trim() : null,
    };
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'questionText': question,
      'options': options,
      'correctOption': correctAnswer,
      'marks': marks,
      if (imageUrl != null && imageUrl!.trim().isNotEmpty)
        'imageUrl': imageUrl!.trim(),
      if (explanation != null) 'explanation': explanation,
      if (passage != null) 'passage': passage,
    };
  }

  UnaniMCQQuestion copyWith({
    String? id,
    String? question,
    String? passage,
    List<String>? options,
    int? correctAnswer,
    double? marks,
    String? explanation,
    String? imageUrl,
    Uint8List? imageBytes,
    String? imagePath,
  }) {
    return UnaniMCQQuestion(
      id: id ?? this.id,
      question: question ?? this.question,
      passage: passage ?? this.passage,
      options: options != null
          ? List<String>.from(options)
          : List<String>.from(this.options),
      correctAnswer: correctAnswer ?? this.correctAnswer,
      marks: marks ?? this.marks,
      explanation: explanation ?? this.explanation,
      imageUrl: imageUrl ?? this.imageUrl,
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
    final rawQuestions = json['questions'];
    List<UnaniMCQQuestion> parsedQuestions = [];
    final double marksPerQ =
        (json['marksPerQuestion'] ?? json['marks_per_question'] ?? 4.0).toDouble();

    if (rawQuestions is List) {
      parsedQuestions = rawQuestions
          .whereType<Map<String, dynamic>>()
          .map((q) => UnaniMCQQuestion.fromJson(q, defaultMarks: marksPerQ))
          .toList();
    }

    final double negMark =
        (json['negativeMark'] ?? json['negative_mark'] ?? json['negativeMarks'] ?? 1.0).toDouble();
    final int duration = (json['durationMinutes'] ?? json['duration'] ?? 120) is int
        ? (json['durationMinutes'] ?? json['duration'] ?? 120)
        : int.tryParse((json['durationMinutes'] ?? json['duration'] ?? 120).toString()) ?? 120;
    final int totalQ = (json['totalQuestions'] ?? json['total_questions'] ?? parsedQuestions.length) is int
        ? (json['totalQuestions'] ?? json['total_questions'] ?? parsedQuestions.length)
        : int.tryParse((json['totalQuestions'] ?? json['total_questions'] ?? parsedQuestions.length).toString()) ?? parsedQuestions.length;

    return UnaniExamModel(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      description: json['description']?.toString(),
      courseId: (json['courseId'] ?? 'unani').toString(),
      examType: (json['examType'] ?? 'grand_mock_test').toString(),
      marksPerQuestion: marksPerQ,
      negativeMark: negMark,
      durationMinutes: duration,
      totalQuestions: totalQ,
      status: (json['status'] ?? 'Published').toString(),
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
  final UnaniExamService _unaniExamService = UnaniExamService();
  final ExamApiService _examApiService = ExamApiService();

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
  String? get publishError => _publishError;
  String? get loadExamsError => _loadExamsError;

  List<UnaniMCQQuestion> get questions => _questions;
  List<UnaniExamModel> get exams => _exams;

  String get testTypeDisplayName => 'Unani Grand Mock Test';

  UnaniExamProvider() {
    loadUnaniExams();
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

  void clearPdf() {
    _selectedPdf = null;
    _lastExtractionError = null;
    notifyListeners();
  }

  /// Extracts MCQs using backend extract-mcqs endpoint or falls back to local sample questions.
  Future<void> extractQuestionsFromPdf() async {
    if (_selectedPdf == null) {
      throw Exception('No file selected. Please choose a file first.');
    }

    _isParsing = true;
    _lastExtractionError = null;
    notifyListeners();

    try {
      final response = await _examApiService.extractMcqs(_selectedPdf!);
      final dynamic rawQuestions = response['questions'] ?? response['data'];
      final List<dynamic> extractedList =
          (rawQuestions is List) ? rawQuestions : [];

      if (extractedList.isNotEmpty) {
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
      } else {
        _seedFallbackUnaniQuestions();
      }

      _numberOfQuestions = _questions.length;
    } catch (e) {
      debugPrint('[UnaniExamProvider] extractMcqs backend error: $e. Using rich fallback sample questions.');
      _seedFallbackUnaniQuestions();
      _numberOfQuestions = _questions.length;
    } finally {
      _isParsing = false;
      notifyListeners();
    }
  }

  void _seedFallbackUnaniQuestions() {
    if (_questions.isEmpty) {
      _questions.addAll([
        UnaniMCQQuestion(
          question:
              'According to Unani philosophy, which element (Rukn) is assigned Hot & Dry temperament (Har Yabis)?',
          options: [
            'Naar (Fire)',
            'Hawa (Air)',
            'Maa (Water)',
            'Arz (Earth)',
          ],
          correctAnswer: 0,
          marks: _marksPerQuestion,
          explanation:
              'Naar (Fire) represents Hot and Dry qualities in Umoor-e-Tabiyyah.',
        ),
        UnaniMCQQuestion(
          question:
              'Which Khilt (Humor) is primary stored in the gallbladder (Murarah) in classic Unani pathology?',
          options: [
            'Khilt-e-Dam (Sanguine)',
            'Khilt-e-Balgham (Phlegm)',
            'Khilt-e-Safra (Yellow Bile)',
            'Khilt-e-Sauda (Black Bile)',
          ],
          correctAnswer: 2,
          marks: _marksPerQuestion,
          explanation:
              'Khilt-e-Safra (Yellow Bile) is produced in the liver and stored in the gallbladder.',
        ),
        UnaniMCQQuestion(
          question:
              'In Unani pharmacology (Ilmul Advia), what degree of potency (Darja) causes irreversible cellular toxicity?',
          options: [
            'First Degree (Darja Avval)',
            'Second Degree (Darja Dovom)',
            'Third Degree (Darja Sovom)',
            'Fourth Degree (Darja Chaharom)',
          ],
          correctAnswer: 3,
          marks: _marksPerQuestion,
          explanation:
              'Fourth Degree (Darja Chaharom) drugs are toxic or poisonous in therapeutic doses.',
        ),
      ]);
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
      throw const UnaniExamServiceException('Marks per question must be greater than 0.');
    }
    if (_durationMinutes <= 0) {
      throw const UnaniExamServiceException('Duration must be greater than 0 minutes.');
    }
    if (_negativeMarks < 0) {
      throw const UnaniExamServiceException('Negative marks cannot be negative.');
    }
    if (_questions.isEmpty) {
      throw const UnaniExamServiceException('At least one question is required.');
    }

    _isPublishing = true;
    _publishError = null;
    notifyListeners();

    try {
      // 1. Upload any pending question images
      for (var i = 0; i < _questions.length; i++) {
        final q = _questions[i];
        if (q.imageUrl == null || q.imageUrl!.trim().isEmpty) {
          if (q.imageBytes != null && q.imageBytes!.isNotEmpty) {
            try {
              final uploadedUrl = await CloudinaryUploadService.uploadQuestionImage(
                bytes: q.imageBytes!,
                fileName: 'unani_q_${i + 1}.png',
                folder: 'unani_exam_questions',
              );
              if (uploadedUrl.isNotEmpty) {
                _questions[i].imageUrl = uploadedUrl;
              }
            } catch (imgErr) {
              debugPrint('[UnaniExamProvider] Image upload warning for Q${i + 1}: $imgErr');
            }
          }
        }
      }

      // 2. Prepare Payload for POST /api/unani-exams
      final payload = {
        'title': _title.trim(),
        'description': _description.trim(),
        'marksPerQuestion': _marksPerQuestion,
        'negativeMark': _negativeMarks,
        'durationMinutes': _durationMinutes,
        'courseId': 'unani',
        'examType': 'grand_mock_test',
        'status': _status,
        'questions': _questions.map((q) => q.toApiJson()).toList(),
      };

      Map<String, dynamic> responseData;
      if (_activeExamId != null && _activeExamId!.isNotEmpty) {
        responseData = await _unaniExamService.updateUnaniExam(_activeExamId!, payload);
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

  /// Updates a specific question in local state and through PUT /api/unani-exams/:examId/questions/:questionId if published
  Future<void> updateQuestion(int index, UnaniMCQQuestion updatedQuestion) async {
    if (index >= 0 && index < _questions.length) {
      if (_activeExamId != null && updatedQuestion.id != null && updatedQuestion.id!.isNotEmpty) {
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
}
