import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:homeopathy/services/cloudinary_upload_service.dart';
import 'package:homeopathy/services/exam_api_service.dart';
import 'package:homeopathy/services/exam_service.dart';
import 'package:homeopathy/models/exam_detail_model.dart';

class AdminMCQQuestion {
  String question;
  List<String> options;
  int correctAnswer; // Index: 0 for A, 1 for B, 2 for C, 3 for D, etc.
  double marks;
  String? explanation;
  String? imageUrl;
  Uint8List? imageBytes;
  String? imagePath;

  AdminMCQQuestion({
    required this.question,
    required this.options,
    required this.correctAnswer,
    required this.marks,
    this.explanation,
    this.imageUrl,
    this.imageBytes,
    this.imagePath,
  });

  factory AdminMCQQuestion.fromJson(
    Map<String, dynamic> json, {
    double defaultMarks = 1.0,
  }) {
    final qText =
        (json['questionText'] ?? json['question'] ?? json['title'] ?? '')
            .toString()
            .trim();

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
        json['correctOption'] ?? json['correctAnswer'] ?? json['answer'] ?? 'A';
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
      } else {
        final foundIdx = parsedOptions.indexWhere(
          (opt) =>
              opt.toLowerCase() == rawCorrect.toString().trim().toLowerCase(),
        );
        if (foundIdx != -1) {
          correctIndex = foundIdx;
        }
      }
    }

    if (correctIndex < 0 || correctIndex >= parsedOptions.length) {
      correctIndex = 0;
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
                json['imagePath'] ??
                json['diagramUrl'])
            ?.toString()
            .trim();

    return AdminMCQQuestion(
      question: qText,
      options: parsedOptions,
      correctAnswer: correctIndex,
      marks: (json['marks'] != null)
          ? (double.tryParse(json['marks'].toString()) ?? defaultMarks)
          : defaultMarks,
      explanation: explanation,
      imageUrl: imageUrl != null && imageUrl.isNotEmpty ? imageUrl : null,
      imageBytes: null,
      imagePath: (json['imagePath'] ?? json['image_path'])?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'questionText': question,
      'options': options,
      'correctOption': correctAnswer,
      'marks': marks,
      if (imageUrl != null && imageUrl!.trim().isNotEmpty)
        'imageUrl': imageUrl!.trim(),
      if (explanation != null) 'explanation': explanation,
    };
  }

  AdminMCQQuestion copyWith({
    String? question,
    List<String>? options,
    int? correctAnswer,
    double? marks,
    String? explanation,
    String? imageUrl,
    Uint8List? imageBytes,
    String? imagePath,
  }) {
    return AdminMCQQuestion(
      question: question ?? this.question,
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

  final List<AdminMCQQuestion> questions = [];

  bool isParsing = false;
  bool isPublishing = false;

  final _apiService = ExamApiService();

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
    currentStep = 2;
    selectedPdf = null;
    lastExtractionError = null;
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
    if (index >= 0 && index < questions.length) {
      questions[index] = question;
      notifyListeners();
    }
  }

  void deleteQuestion(int index) {
    if (index >= 0 && index < questions.length) {
      questions.removeAt(index);
      numberOfQuestions = questions.length;
      notifyListeners();
    }
  }

  // -----------------------------
  // API INTEGRATION
  // -----------------------------

  Future<String?> _resolveQuestionImageUrl(
    AdminMCQQuestion question,
    int questionNumber,
  ) async {
    // ── 1. Already a valid remote URL — return immediately ───────────────────
    final currentUrl = question.imageUrl?.trim();
    if (currentUrl != null &&
        (currentUrl.startsWith('http://') ||
            currentUrl.startsWith('https://'))) {
      debugPrint(
        '[ImageResolve] Q$questionNumber: already has remote URL → $currentUrl',
      );
      return currentUrl;
    }

    // ── 2. Determine whether there is uploadable local data ─────────────────
    final hasBytes =
        question.imageBytes != null && question.imageBytes!.isNotEmpty;
    final localPath = kIsWeb ? null : question.imagePath?.trim();
    final hasLocalPath = localPath != null && localPath.isNotEmpty;

    if (!hasBytes && !hasLocalPath) {
      // Nothing to upload — log clearly and return null
      debugPrint(
        '[ImageResolve] Q$questionNumber: no bytes and no local path → skipping upload',
      );
      return null;
    }

    debugPrint(
      '[ImageResolve] Q$questionNumber: uploading to Cloudinary '
      '(hasBytes=$hasBytes, hasLocalPath=$hasLocalPath)...',
    );

    // ── 3. Upload with explicit error handling ──────────────────────────────
    try {
      final fileName =
          'question_${questionNumber}_${DateTime.now().millisecondsSinceEpoch}.png';

      final String uploadedUrl;
      if (hasBytes) {
        uploadedUrl = await CloudinaryUploadService.uploadQuestionImage(
          bytes: question.imageBytes!,
          fileName: fileName,
          folder: 'grand_mock_questions',
        );
      } else {
        final asset = await CloudinaryUploadService.uploadFile(
          file: PlatformFile(name: fileName, size: 0, path: localPath),
          folder: 'grand_mock_questions',
          resourceTypeOverride: 'image',
        );
        final urlCandidate =
            CloudinaryUploadService.extractCloudinaryUrl(asset.toMap()) ??
            (asset.secureUrl.isNotEmpty ? asset.secureUrl : asset.url);

        if (urlCandidate.trim().isEmpty) {
          throw Exception(
            'Image upload succeeded at HTTP level but backend returned no Cloudinary URL',
          );
        }
        uploadedUrl = urlCandidate.trim();
      }

      question.imageUrl = uploadedUrl;
      debugPrint(
        '[ImageResolve] Q$questionNumber: imageUrl assigned successfully',
      );
      return uploadedUrl;
    } catch (e, stackTrace) {
      debugPrint('[ImageResolve] Q$questionNumber: ✗ upload EXCEPTION → $e');
      debugPrint('[ImageResolve] StackTrace:\n$stackTrace');
      rethrow;
    }
  }

  Future<void> extractQuestionsFromPdf() async {
    if (isParsing) return;
    if (selectedPdf == null) {
      throw Exception('No file selected. Please choose a file first.');
    }

    isParsing = true;
    lastExtractionError = null;
    notifyListeners();

    try {
      final response = await _apiService.extractMcqs(selectedPdf!);
      final dynamic rawQuestions = response['questions'] ?? response['data'];
      final List<dynamic> extractedList = (rawQuestions is List)
          ? rawQuestions
          : [];

      if (extractedList.isEmpty) {
        throw Exception('No MCQs could be extracted from the provided file.');
      }

      questions.clear();
      for (final q in extractedList) {
        if (q is! Map) continue;
        final mcq = MCQQuestion.fromJson(
          Map<String, dynamic>.from(q),
          defaultMarks: marksPerQuestion,
        );
        if (mcq.question.isNotEmpty) {
          questions.add(mcq);
        }
      }

      if (questions.isNotEmpty) {
        numberOfQuestions = questions.length;
      }
    } catch (e) {
      lastExtractionError = e.toString().replaceFirst('Exception: ', '');
      rethrow;
    } finally {
      isParsing = false;
      notifyListeners();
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

    isPublishing = true;
    notifyListeners();

    try {
      final optionLetters = const ['A', 'B', 'C', 'D', 'E', 'F'];
      final List<Map<String, dynamic>> mappedQuestions = [];

      for (int qIdx = 0; qIdx < questions.length; qIdx++) {
        final q = questions[qIdx];
        final hasImageSource =
            (q.imageBytes != null && q.imageBytes!.isNotEmpty) ||
            (q.imagePath != null && q.imagePath!.trim().isNotEmpty);

        // Resolve and persist the Cloudinary URL before creating the JSON item.
        try {
          final imageUrl = await _resolveQuestionImageUrl(q, qIdx + 1);
          if (imageUrl != null && imageUrl.isNotEmpty) {
            q.imageUrl = imageUrl;
          }
        } catch (e) {
          debugPrint(
            '[GrandMockProvider] Cloudinary upload error for Q${qIdx + 1}: $e',
          );
        }

        final currentUrl = q.imageUrl?.trim();
        if (hasImageSource &&
            (currentUrl == null ||
                currentUrl.isEmpty ||
                !currentUrl.startsWith('http'))) {
          throw Exception(
            'Image upload failed for Question ${qIdx + 1}. Please try again.',
          );
        }

        final optionsMap = <String, String>{};
        for (int i = 0; i < q.options.length; i++) {
          final letter = i < optionLetters.length
              ? optionLetters[i]
              : 'Option ${i + 1}';
          optionsMap[letter] = q.options[i];
        }
        final correctLetter =
            (q.correctAnswer >= 0 && q.correctAnswer < optionLetters.length)
            ? optionLetters[q.correctAnswer]
            : 'A';

        final Map<String, dynamic> item = {
          'questionText': q.question,
          'options': optionsMap,
          'correctOption': correctLetter,
        };

        final assignedImageUrl = q.imageUrl?.trim();
        if (assignedImageUrl != null &&
            (assignedImageUrl.startsWith('http://') ||
                assignedImageUrl.startsWith('https://'))) {
          item['imageUrl'] = assignedImageUrl;
          item['image_url'] = assignedImageUrl;
          item['image'] = assignedImageUrl;
        }

        if (q.explanation != null && q.explanation!.trim().isNotEmpty) {
          item['explanation'] = q.explanation!.trim();
        }

        mappedQuestions.add(item);
      }

      final double normalizedNegativeMark = negativeMarks.abs();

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
    questions.clear();
    isParsing = false;
    isPublishing = false;

    notifyListeners();
  }
}
