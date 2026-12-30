import 'dart:async';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/admin/screens/unani/exams/provider/unani_exam_provider.dart';
import 'package:homeopathy/admin/screens/unani/exams/unani_exams_screen.dart';
import 'package:homeopathy/admin/screens/unani/exams/widgets/unani_mcq_preview.dart';
import 'package:homeopathy/admin/screens/unani/exams/widgets/unani_question_builder.dart';
import 'package:provider/provider.dart';

class _TestUnaniExamProvider extends UnaniExamProvider {
  bool _fakeParsing = false;
  bool _fakePublishing = false;
  String? _fakeMessage;
  int _fakePercent = 0;

  @override
  bool get isParsing => _fakeParsing;

  @override
  bool get isPublishing => _fakePublishing;

  @override
  String? get extractionProgressMessage => _fakeMessage;

  @override
  int get extractionProgressPercent => _fakePercent;

  void setImporting(bool value, [String? message, int percent = 0]) {
    _fakeParsing = value;
    _fakeMessage = message;
    _fakePercent = percent;
    notifyListeners();
  }

  void setPublishing(bool value) {
    _fakePublishing = value;
    notifyListeners();
  }
}

void main() {
  testWidgets(
      'UnaniQuestionBuilder shows inline progress bar with percentage and disables Clear All & Continue while importing',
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

    // 1. Idle state: no inline progress bar
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.text('44%'), findsNothing);

    // 2. Indeterminate importing state (percent == 0)
    provider.setImporting(true, 'Uploading document...', 0);
    await tester.pump();

    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Uploading document...'), findsOneWidget);
    expect(
      tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator)).value,
      isNull,
    );

    final continueBtn = tester.widget<ElevatedButton>(
      find.ancestor(
        of: find.text('Continue'),
        matching: find.byType(ElevatedButton),
      ),
    );
    expect(continueBtn.onPressed, isNull);

    final clearBtn = tester.widget<OutlinedButton>(
      find.ancestor(
        of: find.text('Clear All'),
        matching: find.byType(OutlinedButton),
      ),
    );
    expect(clearBtn.onPressed, isNull);

    // 3. Determinate upload progress state (44%)
    provider.setImporting(true, 'Uploading document (44%)...', 44);
    await tester.pump();

    expect(find.text('Uploading document (44%)...'), findsOneWidget);
    expect(find.text('44%'), findsOneWidget);
    expect(
      tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator)).value,
      closeTo(0.44, 0.001),
    );

    // 4. Completion or failure resets state: bar disappears & buttons re-enable
    provider.setImporting(false, null, 0);
    await tester.pump();

    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.text('44%'), findsNothing);
    final reenabledContinue = tester.widget<ElevatedButton>(
      find.ancestor(
        of: find.text('Continue'),
        matching: find.byType(ElevatedButton),
      ),
    );
    expect(reenabledContinue.onPressed, isNotNull);

    final reenabledClear = tester.widget<OutlinedButton>(
      find.ancestor(
        of: find.text('Clear All'),
        matching: find.byType(OutlinedButton),
      ),
    );
    expect(reenabledClear.onPressed, isNotNull);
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

  testWidgets(
      'UnaniExamsScreen shows inline progress banner simultaneously with Importing... button and disabled Clear All / Continue',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final provider = _TestUnaniExamProvider();

    await tester.pumpWidget(
      ChangeNotifierProvider<UnaniExamProvider>.value(
        value: provider,
        child: const MaterialApp(
          home: UnaniExamsScreen(),
        ),
      ),
    );

    expect(find.text('Import File'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);

    provider.setImporting(true, 'Uploading document (44%)...', 44);
    await tester.pump();

    // Top-right button shows Importing..., bottom buttons disabled, and inline banner visible with 44%
    expect(find.text('Importing...'), findsOneWidget);
    expect(find.text('Uploading document (44%)...'), findsOneWidget);
    expect(find.text('44%'), findsOneWidget);
    final bar = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(bar.value, closeTo(0.44, 0.001));
    expect(tester.getSize(find.byType(LinearProgressIndicator)).height, 4.0);

    final clearBtn = tester.widget<OutlinedButton>(
      find.ancestor(
        of: find.text('Clear All'),
        matching: find.byType(OutlinedButton),
      ),
    );
    expect(clearBtn.onPressed, isNull);

    final continueBtn = tester.widget<ElevatedButton>(
      find.ancestor(
        of: find.text('Continue'),
        matching: find.byType(ElevatedButton),
      ),
    );
    expect(continueBtn.onPressed, isNull);
  });

  testWidgets(
      'UnaniQuestionBuilder importFile shows Reading file... immediately before upload and clears cleanly on cancel, error, and success',
      (tester) async {
    final provider = UnaniExamProvider(autoLoad: false);
    final builderKey = GlobalKey<UnaniQuestionBuilderState>();
    Completer<FilePickerResult?>? pickerCompleter;

    await tester.pumpWidget(
      ChangeNotifierProvider<UnaniExamProvider>.value(
        value: provider,
        child: MaterialApp(
          home: Scaffold(
            body: UnaniQuestionBuilder(
              key: builderKey,
              onContinue: () {},
              filePicker: () => pickerCompleter!.future,
            ),
          ),
        ),
      ),
    );

    // 1. Cancel flow: Reading file... appears immediately while awaiting filePicker, clears on null
    pickerCompleter = Completer<FilePickerResult?>();
    unawaited(builderKey.currentState!.importFile());
    await tester.pump();

    expect(find.text('Reading file...'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(
      tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator)).value,
      isNull,
    );

    pickerCompleter.complete(null);
    await tester.pumpAndSettle();

    expect(find.text('Reading file...'), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(provider.isParsing, isFalse);

    // 2. Error flow: clears cleanly on exception
    pickerCompleter = Completer<FilePickerResult?>();
    unawaited(builderKey.currentState!.importFile());
    await tester.pump();
    expect(find.text('Reading file...'), findsOneWidget);

    pickerCompleter.completeError(Exception('Picker read error'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.textContaining('Picker read error'), findsOneWidget);
    expect(provider.isParsing, isFalse);

    ScaffoldMessenger.of(
      tester.element(find.byType(UnaniQuestionBuilder)),
    ).clearSnackBars();
    await tester.pump();

    // 3. Oversized file (> 15 MB) flow: clears cleanly
    pickerCompleter = Completer<FilePickerResult?>();
    unawaited(builderKey.currentState!.importFile());
    await tester.pump();
    expect(find.text('Reading file...'), findsOneWidget);

    pickerCompleter.complete(
      FilePickerResult([
        PlatformFile(
          name: 'huge.pdf',
          size: 16 * 1024 * 1024,
        ),
      ]),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.textContaining('15 MB upload limit'), findsOneWidget);
    expect(provider.isParsing, isFalse);
  });
}
