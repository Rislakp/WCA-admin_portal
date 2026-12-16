import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/models/exam_detail_model.dart';
import 'package:homeopathy/models/test_question_model.dart';

void main() {
  test('formatOptionSequence formats sequences and preserves normal text + idempotency', () {
    expect(formatOptionSequence('ABCD'), 'A, B, C, D');
    expect(formatOptionSequence('D,C,B A'), 'D, C, B, A');
    expect(formatOptionSequence('ABDC'), 'A, B, D, C');
    expect(formatOptionSequence('C,ABD'), 'C, A, B, D');
    expect(formatOptionSequence('A B C D'), 'A, B, C, D');
    expect(formatOptionSequence('D,E;A;B,C'), 'D, E, A, B, C');
    expect(formatOptionSequence('AB,C,D.E'), 'A, B, C, D, E');
    expect(formatOptionSequence('A.B.C.D'), 'A, B, C, D');
    expect(formatOptionSequence('A;B;C;D'), 'A, B, C, D');
    expect(formatOptionSequence('E, D, C, B, A'), 'E, D, C, B, A');
    expect(formatOptionSequence('DNA'), 'DNA');
    expect(formatOptionSequence('USA'), 'USA');
    expect(formatOptionSequence('HTML'), 'HTML');
    expect(formatOptionSequence('Vitamin D'), 'Vitamin D');
    expect(formatOptionSequence('Kerala'), 'Kerala');
    expect(formatOptionSequence('Answer A'), 'Answer A');
    expect(formatOptionSequence('AB'), 'AB');
    expect(formatOptionSequence('AB', isSequenceContext: true), 'A, B');
    expect(formatOptionSequence('Option 1'), 'Option 1');
    expect(formatOptionSequence('All of the above'), 'All of the above');
    expect(formatOptionSequence(formatOptionSequence('ABCD')), 'A, B, C, D');
  });

  test('formatMatchPairOption fixes OCR-garbled match pairs and preserves normal text', () {
    expect(formatMatchPairOption('A-I B-II, C-III, D-IV'), 'A-I, B-II, C-III, D-IV');
    expect(formatMatchPairOption('A-I, B-II,C-III D-IV'), 'A-I, B-II, C-III, D-IV');
    expect(formatMatchPairOption('A–I; B–II; C–III; D–IV'), 'A-I, B-II, C-III, D-IV');
    expect(formatMatchPairOption('A:I, B:II, C:III, D:IV'), 'A-I, B-II, C-III, D-IV');
    expect(formatMatchPairOption('AJL BI, CII, DIV'), 'A-I, B-I, C-II, D-IV');
    expect(formatMatchPairOption('AI BIL CIV, D-1'), 'A-I, B-II, C-IV, D-I');
    expect(formatMatchPairOption('AIII, B-IV, C-I, D-II'), 'A-III, B-IV, C-I, D-II');
    expect(formatMatchPairOption('A-IV,B-II,C-I, D-I'), 'A-IV, B-II, C-I, D-I');
    expect(formatMatchPairOption('A B-II, CII, D-IV'), 'A-I, B-II, C-II, D-IV');
    expect(formatMatchPairOption('AI BIL, C-1IV, D-1'), 'A-I, B-II, C-IV, D-I');
    expect(formatMatchPairOption('AAI, BIL C-I, D-IV'), 'A-I, B-II, C-I, D-IV');
    expect(formatMatchPairOption('A-IV, B-I, C-II, D-I'), 'A-IV, B-I, C-II, D-I');
    expect(formatMatchPairOption('AJ B-I,C-II D-IV'), 'A-I, B-I, C-II, D-IV');
    expect(formatMatchPairOption('AAI BIII, CIV, D-I'), 'A-I, B-III, C-IV, D-I');
    expect(formatMatchPairOption('AAI BIII CI, D-IV'), 'A-I, B-III, C-I, D-IV');
    expect(formatMatchPairOption('A-IV,B-II, C-II, D-I'), 'A-IV, B-II, C-II, D-I');
    expect(formatMatchPairOption('Vitamin D'), 'Vitamin D');
    expect(formatMatchPairOption('Stage I'), 'Stage I');
    expect(formatMatchPairOption(formatMatchPairOption('AAI BIII, CIV, D-I')), 'A-I, B-III, C-IV, D-I');
  });

  test('QuestionModel and TestQuestionModel normalize sequence options on load/save roundtrip', () {
    final qm = QuestionModel.fromJson({
      'questionText': 'Match items:',
      'options': {'A': 'ABCD', 'B': 'D,C,B A', 'C': 'ABDC', 'D': 'C,ABD'},
      'correctOption': 'B',
    });
    expect(qm.options['A'], 'A, B, C, D');
    expect(qm.options['B'], 'D, C, B, A');
    expect(qm.options['C'], 'A, B, D, C');
    expect(qm.options['D'], 'C, A, B, D');
    expect(qm.correctOption, 'B');

    final reloaded = QuestionModel.fromJson(qm.toJson());
    expect(reloaded.options, qm.options);

    final tqm = TestQuestionModel.fromJson({
      '_id': 'q1',
      'question': 'Match items:',
      'options': {'A': 'ABCD', 'B': 'D,C,B A', 'C': 'ABDC', 'D': 'C,ABD'},
      'correctAnswer': 'B',
    });
    expect(tqm.optionA, 'A, B, C, D');
    expect(tqm.optionB, 'D, C, B, A');
    expect(tqm.optionC, 'A, B, D, C');
    expect(tqm.optionD, 'C, A, B, D');
  });
}
