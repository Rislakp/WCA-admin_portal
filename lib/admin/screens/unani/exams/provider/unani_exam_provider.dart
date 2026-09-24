import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

class UnaniMCQQuestion {
  String question;
  List<String> options;
  int correctAnswer; // Index: 0 for A, 1 for B, 2 for C, 3 for D, etc.
  double marks;
  String? explanation;
  String? imageUrl;
  Uint8List? imageBytes;
  String? imagePath;

  UnaniMCQQuestion({
    required this.question,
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
      }
    }

    if (correctIndex < 0 || correctIndex >= parsedOptions.length) {
      correctIndex = 0;
    }

    return UnaniMCQQuestion(
      question: qText,
      options: parsedOptions,
      correctAnswer: correctIndex,
      marks: (json['marks'] != null)
          ? (double.tryParse(json['marks'].toString()) ?? defaultMarks)
          : defaultMarks,
      explanation: json['explanation']?.toString().trim(),
      imageUrl: json['imageUrl']?.toString().trim(),
      imageBytes: null,
      imagePath: json['imagePath']?.toString(),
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

  UnaniMCQQuestion copyWith({
    String? question,
    List<String>? options,
    int? correctAnswer,
    double? marks,
    String? explanation,
    String? imageUrl,
    Uint8List? imageBytes,
    String? imagePath,
  }) {
    return UnaniMCQQuestion(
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

class UnaniExamProvider extends ChangeNotifier {
  int _currentStep = 0;
  String _testType = 'grand_mock'; // 'grand_mock' or 'course_test'
  String _title = 'Unani Grand Mock Test 2026';
  double _marksPerQuestion = 4.0;
  double _negativeMarks = 1.0;
  int _durationMinutes = 180;
  int _numberOfQuestions = 0;
  String? _selectedCourseId;
  String? _selectedModuleId;

  PlatformFile? _selectedPdf;
  bool _isParsing = false;
  bool _isPublishing = false;
  String? _lastExtractionError;

  final List<UnaniMCQQuestion> _questions = [];

  // Mock Unani Courses & Modules for local state
  final List<Map<String, String>> unaniCourses = const [
    {'id': 'unani_course_1', 'title': 'BUMS Final Year Comprehensive Course'},
    {'id': 'unani_course_2', 'title': 'Kulliyat & Umoor-e-Tabiyyah Fundamentals'},
    {'id': 'unani_course_3', 'title': 'Ilmul Advia & Pharmacognosy Specialization'},
    {'id': 'unani_course_4', 'title': 'Moalajat Clinical Practice & Therapeutics'},
  ];

  final Map<String, List<Map<String, String>>> unaniModulesMap = const {
    'unani_course_1': [
      {'id': 'mod_1', 'title': 'Module 1: Kulliyat & Mizaj Theory'},
      {'id': 'mod_2', 'title': 'Module 2: Tashreeh & Munafeul Aaza'},
      {'id': 'mod_3', 'title': 'Module 3: Clinical Moalajat'},
    ],
    'unani_course_2': [
      {'id': 'mod_4', 'title': 'Module 1: Arkan & Akhlaat Principles'},
      {'id': 'mod_5', 'title': 'Module 2: Temperament Assessment (Mizaj)'},
    ],
    'unani_course_3': [
      {'id': 'mod_6', 'title': 'Module 1: Mufrad Advia (Single Drugs)'},
      {'id': 'mod_7', 'title': 'Module 2: Murakkabat (Compound Formulations)'},
    ],
    'unani_course_4': [
      {'id': 'mod_8', 'title': 'Module 1: Amraz-e-Ras (Head & Brain)'},
      {'id': 'mod_9', 'title': 'Module 2: Amraz-e-Qalb (Cardiovascular)'},
    ],
  };

  // Getters
  int get currentStep => _currentStep;
  String get testType => _testType;
  String get title => _title;
  double get marksPerQuestion => _marksPerQuestion;
  double get negativeMarks => _negativeMarks;
  int get durationMinutes => _durationMinutes;
  int get numberOfQuestions => _numberOfQuestions;
  String? get selectedCourseId => _selectedCourseId;
  String? get selectedModuleId => _selectedModuleId;
  PlatformFile? get selectedPdf => _selectedPdf;
  bool get isParsing => _isParsing;
  bool get isPublishing => _isPublishing;
  String? get lastExtractionError => _lastExtractionError;
  List<UnaniMCQQuestion> get questions => _questions;

  String get testTypeDisplayName {
    if (_testType == 'course_test' || _testType == 'Course Test') {
      return 'Unani Course Test';
    }
    return 'Unani Grand Mock Test';
  }

  List<Map<String, String>> get availableModules {
    if (_selectedCourseId == null) return [];
    return unaniModulesMap[_selectedCourseId] ?? [];
  }

  // Setters & Actions
  void setTestType(String type) {
    _testType = type;
    if (_testType == 'course_test' || _testType == 'Course Test') {
      _title = 'Unani Course Test 2026';
      _durationMinutes = 60;
      _marksPerQuestion = 4.0;
      _negativeMarks = 1.0;
    } else {
      _title = 'Unani Grand Mock Test 2026';
      _durationMinutes = 180;
      _marksPerQuestion = 4.0;
      _negativeMarks = 1.0;
    }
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

  void setQuestionCount(int val) {
    _numberOfQuestions = val;
    notifyListeners();
  }

  void setSelectedCourseId(String? id) {
    _selectedCourseId = id;
    _selectedModuleId = null;
    notifyListeners();
  }

  void setSelectedModuleId(String? id) {
    _selectedModuleId = id;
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

  Future<void> extractQuestionsFromPdf() async {
    _isParsing = true;
    _lastExtractionError = null;
    notifyListeners();

    // Simulate short parsing delay locally
    await Future.delayed(const Duration(milliseconds: 600));

    // Provide rich sample Unani questions if none exist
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
      _numberOfQuestions = _questions.length;
    }

    _isParsing = false;
    notifyListeners();
  }

  void deleteQuestion(int index) {
    if (index >= 0 && index < _questions.length) {
      _questions.removeAt(index);
      _numberOfQuestions = _questions.length;
      notifyListeners();
    }
  }

  void clearAll() {
    _questions.clear();
    _selectedPdf = null;
    _numberOfQuestions = 0;
    notifyListeners();
  }

  Future<void> publishMockExam() async {
    _isPublishing = true;
    notifyListeners();

    await Future.delayed(const Duration(milliseconds: 700));

    _isPublishing = false;
    notifyListeners();
  }
}
