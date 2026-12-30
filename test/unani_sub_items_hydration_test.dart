import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/admin/screens/unani/exams/widgets/unani_structured_question_widgets.dart';

void main() {
  testWidgets(
      'UnaniStructuredQuestionBody and Editor hydrate subStatements for Conclusion, Assumption, and Argument (2 and 3+ items)',
      (tester) async {
    final conclusionData = <String, dynamic>{
      'mainStatement': 'All Unani drugs are natural.',
      'subStatementKind': 'conclusion',
      'subStatements': [
        {'label': 'I', 'text': 'Some natural things are Unani drugs.'},
        {'label': 'II', 'text': 'No synthetic drug is Unani.'},
      ],
    };

    final assumptionData = <String, dynamic>{
      'mainStatement': 'Regular sleep restores vitality.',
      'assumption1': 'Sleep affects Mizaj.',
      'assumption2': 'Vitality can be restored.',
      'assumption3': 'Patients can follow sleep advice.',
    };

    final argumentData = <String, dynamic>{
      'mainStatement': 'Should clinics adopt digital case sheets?\nArguments:\nI. Yes, faster retrieval.\nII. No, training is needed.',
    };

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                UnaniStructuredQuestionBody(
                  questionType: 'statement_conclusion',
                  questionData: conclusionData,
                ),
                UnaniStructuredFieldsEditor(
                  questionType: 'statement_conclusion',
                  questionData: conclusionData,
                ),
                UnaniStructuredFieldsEditor(
                  questionType: 'statement_assumption',
                  questionData: assumptionData,
                ),
                UnaniStructuredFieldsEditor(
                  questionType: 'statement_argument',
                  questionData: argumentData,
                ),
              ],
            ),
          ),
        ),
      ),
    );

    // Body + Editor hydrate subStatements
    expect(find.text('All Unani drugs are natural.'), findsNWidgets(2));
    expect(find.text('Some natural things are Unani drugs.'), findsNWidgets(2));
    expect(find.text('No synthetic drug is Unani.'), findsNWidgets(2));

    // Numbered 3-item assumption hydration
    expect(find.text('Sleep affects Mizaj.'), findsOneWidget);
    expect(find.text('Vitality can be restored.'), findsOneWidget);
    expect(find.text('Patients can follow sleep advice.'), findsOneWidget);

    // Bundled mainStatement split cleans Main Statement and populates Argument 1 & 2
    expect(find.text('Should clinics adopt digital case sheets?'), findsOneWidget);
    expect(find.text('Yes, faster retrieval.'), findsOneWidget);
    expect(find.text('No, training is needed.'), findsOneWidget);
  });
}
