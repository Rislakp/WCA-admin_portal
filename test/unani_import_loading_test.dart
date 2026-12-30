import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/admin/screens/unani/exams/provider/unani_exam_provider.dart';
import 'package:homeopathy/admin/screens/unani/exams/widgets/unani_mcq_preview.dart';
import 'package:homeopathy/admin/screens/unani/exams/widgets/unani_question_builder.dart';
import 'package:provider/provider.dart';

class _TestUnaniExamProvider extends UnaniExamProvider {
  bool _fakeParsing = false;
  bool _fakePublishing = false;
  String? _fakeMessage;

  @override
  bool get isParsing => _fakeParsing;

  @override
  bool get isPublishing => _fakePublishing;

  @override
  String? get extractionProgressMessage => _fakeMessage;

  void setImporting(bool value, [String? message]) {
    _fakeParsing = value;
    _fakeMessage = message;
    notifyListeners();
  }

  void setPublishing(bool value) {
    _fakePublishing = value;
    notifyListeners();
  }
}

void main() {
  testWidgets(
      'UnaniQuestionBuilder shows blocking loading overlay & banner while importing and dismisses on completion/failure',
      (tester) async {
    final provider = _TestUnaniExamProvider();

    await tester.pumpWidget(
      ChangeNotifierProvider<UnaniExamProvider>.value(
        value: provider,
        child: MaterialApp(
          home: Scaffold(
            body: UnaniQuestionBuilder(onContinue: () {}),
          ),
        ),
      ),
    );

    // 1. Idle state: no loading overlay or progress bar
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(
      find.text('Please wait while questions are extracted...'),
      findsNothing,
    );

    // 2. Importing state: banner + blocking overlay + disabled Continue
    provider.setImporting(true, 'Extracting Unani MCQs...');
    await tester.pump();

    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNWidgets(2));
    expect(find.text('Extracting Unani MCQs...'), findsNWidgets(2));
    expect(
      find.text('Please wait while questions are extracted...'),
      findsOneWidget,
    );

    final continueBtn = tester.widget<ElevatedButton>(
      find.ancestor(
        of: find.text('Continue'),
        matching: find.byType(ElevatedButton),
      ),
    );
    expect(continueBtn.onPressed, isNull);

    // 3. Completion or failure resets state: overlay disappears & Continue re-enables
    provider.setImporting(false, null);
    await tester.pump();

    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(
      find.text('Please wait while questions are extracted...'),
      findsNothing,
    );
    final reenabledBtn = tester.widget<ElevatedButton>(
      find.ancestor(
        of: find.text('Continue'),
        matching: find.byType(ElevatedButton),
      ),
    );
    expect(reenabledBtn.onPressed, isNotNull);
  });

  test('UnaniExamProvider duplicateQuestion and moveQuestion preserve data and renumber', () async {
    final provider = _TestUnaniExamProvider();
    await provider.addSingleQuestion(
      UnaniMCQQuestion(
        questionNumber: 1,
        question: 'First question',
        options: ['A1', 'B1', 'C1', 'D1'],
        correctAnswer: 0,
        marks: 4.0,
      ),
    );
    await provider.addSingleQuestion(
      UnaniMCQQuestion(
        questionNumber: 2,
        question: 'Second question',
        options: ['A2', 'B2', 'C2', 'D2'],
        correctAnswer: 1,
        marks: 4.0,
      ),
    );

    provider.duplicateQuestion(0);
    expect(provider.questions.length, 3);
    expect(provider.questions[0].question, 'First question');
    expect(provider.questions[1].question, 'First question');
    expect(provider.questions[2].question, 'Second question');
    expect(provider.questions.map((q) => q.questionNumber).toList(), [1, 2, 3]);

    // Mutating duplicated question options does not mutate original
    provider.questions[1].options[0] = 'Changed';
    expect(provider.questions[0].options[0], 'A1');

    provider.moveQuestion(2, 0);
    expect(provider.questions[0].question, 'Second question');
    expect(provider.questions.map((q) => q.questionNumber).toList(), [1, 2, 3]);
  });

  testWidgets(
      'UnaniMcqPreview renders Save Draft, reorder/duplicate actions, and blocking Saving Unani Exam overlay',
      (tester) async {
    final provider = _TestUnaniExamProvider();
    await provider.addSingleQuestion(
      UnaniMCQQuestion(
        questionNumber: 1,
        question: 'Preview Q1',
        options: ['Opt A', 'Opt B', 'Opt C', 'Opt D'],
        correctAnswer: 0,
        marks: 4.0,
      ),
    );
    await provider.addSingleQuestion(
      UnaniMCQQuestion(
        questionNumber: 2,
        question: 'Preview Q2',
        options: ['Opt A2', 'Opt B2', 'Opt C2', 'Opt D2'],
        correctAnswer: 1,
        marks: 4.0,
      ),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<UnaniExamProvider>.value(
        value: provider,
        child: const MaterialApp(
          home: Scaffold(
            body: UnaniMcqPreview(),
          ),
        ),
      ),
    );

    expect(find.text('Save Draft'), findsOneWidget);
    expect(find.byTooltip('Move Down'), findsOneWidget);
    expect(find.byTooltip('Duplicate Question'), findsAtLeastNWidgets(1));
    await tester.scrollUntilVisible(
      find.byTooltip('Move Up'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byTooltip('Move Up'), findsOneWidget);
    expect(find.text('Saving Unani Exam...'), findsNothing);

    provider.setPublishing(true);
    await tester.pump();

    expect(find.text('Saving Unani Exam...'), findsOneWidget);

    provider.setPublishing(false);
    await tester.pump();

    expect(find.text('Saving Unani Exam...'), findsNothing);
  });
}
