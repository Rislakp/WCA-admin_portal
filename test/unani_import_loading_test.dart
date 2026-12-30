import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/admin/screens/unani/exams/provider/unani_exam_provider.dart';
import 'package:homeopathy/admin/screens/unani/exams/widgets/unani_question_builder.dart';
import 'package:provider/provider.dart';

class _TestUnaniExamProvider extends UnaniExamProvider {
  bool _fakeParsing = false;
  String? _fakeMessage;

  @override
  bool get isParsing => _fakeParsing;

  @override
  String? get extractionProgressMessage => _fakeMessage;

  void setImporting(bool value, [String? message]) {
    _fakeParsing = value;
    _fakeMessage = message;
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
}
