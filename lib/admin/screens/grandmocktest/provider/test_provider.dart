import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:homeopathy/services/exam_api_service.dart';

class AdminMCQQuestion {
  String question;
  List<String> options;
  int correctAnswer; // Index: 0 for A, 1 for B, 2 for C, 3 for D, etc.
  double marks;
  String? explanation;

  AdminMCQQuestion({
    required this.question,
    required this.options,
    required this.correctAnswer,
    required this.marks,
    this.explanation,
  });

  factory AdminMCQQuestion.fromJson(Map<String, dynamic> json, {double defaultMarks = 1.0}) {
    final qText = (json['questionText'] ?? json['question'] ?? json['title'] ?? '')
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
      } else if (correctStr == 'B' || correctStr == '1' || correctStr == 'OPTION B') {
        correctIndex = 1;
      } else if (correctStr == 'C' || correctStr == '2' || correctStr == 'OPTION C') {
        correctIndex = 2;
      } else if (correctStr == 'D' || correctStr == '3' || correctStr == 'OPTION D') {
        correctIndex = 3;
      } else {
        final foundIdx = parsedOptions.indexWhere(
          (opt) => opt.toLowerCase() == rawCorrect.toString().trim().toLowerCase(),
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
        json['explanation'] ?? json['rationale'] ?? json['description'] ?? json['solution'];
    final String? explanation = (rawExplanation != null && rawExplanation.toString().trim().isNotEmpty)
        ? rawExplanation.toString().trim()
        : null;

    return AdminMCQQuestion(
      question: qText,
      options: parsedOptions,
      correctAnswer: correctIndex,
      marks: (json['marks'] != null)
          ? (double.tryParse(json['marks'].toString()) ?? defaultMarks)
          : defaultMarks,
      explanation: explanation,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'questionText': question,
      'options': options,
      'correctOption': correctAnswer,
      'marks': marks,
      if (explanation != null) 'explanation': explanation,
    };
  }

  AdminMCQQuestion copyWith({
    String? question,
    List<String>? options,
    int? correctAnswer,
    double? marks,
    String? explanation,
  }) {
    return AdminMCQQuestion(
      question: question ?? this.question,
      options: options != null
          ? List<String>.from(options)
          : List<String>.from(this.options),
      correctAnswer: correctAnswer ?? this.correctAnswer,
      marks: marks ?? this.marks,
      explanation: explanation ?? this.explanation,
    );
  }
}

typedef MCQQuestion = AdminMCQQuestion;

class GrandMockProvider extends ChangeNotifier {
  int currentStep = 0;

  String title = '';
  String testType = 'grand_mock';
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

  void setTestType(String value) {
    if (value == 'course_test' || value == 'Course Test') {
      testType = 'course_test';
    } else {
      testType = 'grand_mock';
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

  Future<void> extractQuestionsFromPdf() async {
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
    if (title.trim().isEmpty) {
      throw Exception('Exam title cannot be empty.');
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
      final mappedQuestions = questions.map((q) {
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

        if (q.explanation != null && q.explanation!.trim().isNotEmpty) {
          item['explanation'] = q.explanation!.trim();
        }

        return item;
      }).toList();

      final double normalizedNegativeMark = negativeMarks.abs();

      await _apiService.saveGrandMock(
        title: title.trim(),
        testType: testType,
        marksPerQuestion: marksPerQuestion,
        negativeMarks: normalizedNegativeMark,
        durationMinutes: durationMinutes,
        totalQuestions: questions.length,
        questions: mappedQuestions,
      );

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
