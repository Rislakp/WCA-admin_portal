import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/admin/screens/students/model/student_model.dart';
import 'package:homeopathy/admin/screens/students/utils/student_details_pdf_exporter.dart';
import 'package:homeopathy/admin/screens/students/widgets/view_student_scores_dialog.dart';

StudentModel _buildSampleStudent({int examCount = 2}) {
  final exams = List<ExamScore>.generate(examCount, (i) {
    final idx = i + 1;
    final passed = idx % 2 == 1;
    return ExamScore(
      examId: 'exam-$idx',
      title: 'Materia Medica Weekly Test $idx',
      score: passed ? 80 : 30,
      totalMarks: 100,
      totalAttempted: 25,
      totalCorrect: passed ? 20 : 8,
      totalWrong: passed ? 0 : 2,
      percentage: passed ? 80.0 : 28.0,
      status: passed ? 'Passed' : 'Failed',
      submittedAt: DateTime.utc(2026, 12, 10, 9, 30),
    );
  });

  return StudentModel(
    id: 'stu-export-1',
    name: 'Dr. Meera Nair',
    email: 'meera.nair@example.com',
    phone: '9876543210',
    qualification: 'BHMS',
    collegeName: 'Government Homeopathic Medical College',
    course: 'AIAPGET Intensive, KPSC Crash',
    subscription: 'Yearly VIP',
    status: 'Active',
    attendedExams: exams,
    stats: StudentStats(
      totalExamsAttended: exams.length,
      passedExams: exams.where((e) => e.status == 'Passed').length,
      averageScore: exams.isEmpty ? 0 : 54.0,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    StudentDetailsPdfExporter.testDownloadHook = null;
    StudentDetailsPdfExporter.testLogoLoader = null;
    StudentDetailsPdfExporter.resetLogoCache();
  });

  group('StudentDetailsPdfExporter', () {
    test('builds valid PDF bytes containing student details, summary stats, and exam scores', () {
      final student = _buildSampleStudent(examCount: 2);
      final bytes = StudentDetailsPdfExporter.buildPdfBytes(
        student: student,
        courseNames: student.course,
        generatedAt: DateTime.utc(2026, 12, 18, 6, 30),
      );

      final pdfText = latin1.decode(bytes, allowInvalid: true);
      expect(pdfText.startsWith('%PDF-1.4'), isTrue);
      expect(pdfText, contains('xref'));
      expect(pdfText, contains('startxref'));
      expect(pdfText.trimRight().endsWith('%%EOF'), isTrue);

      // Profile & Stats
      expect(pdfText, contains('Dr. Meera Nair'));
      expect(pdfText, contains('meera.nair@example.com'));
      expect(pdfText, contains('9876543210'));
      expect(pdfText, contains('Government Homeopathic Medical College'));
      expect(pdfText, contains('AIAPGET Intensive, KPSC Crash'));
      expect(pdfText, contains('Yearly VIP'));
      expect(pdfText, contains('Total Exams'));

      // Exam scores
      expect(pdfText, contains('Materia Medica Weekly Test 1'));
      expect(pdfText, contains('Materia Medica Weekly Test 2'));
      expect(pdfText, contains('Score: 80 / 100'));
      expect(pdfText, contains('Page 1 of 1'));
    });

    test('paginates cleanly across multiple pages for many exam attempts', () {
      final student = _buildSampleStudent(examCount: 15);
      final bytes = StudentDetailsPdfExporter.buildPdfBytes(
        student: student,
        courseNames: student.course,
      );

      final pdfText = latin1.decode(bytes, allowInvalid: true);
      expect(pdfText, contains('Page 1 of '));
      expect(pdfText, contains('Page 2 of '));
      expect(pdfText, contains('Materia Medica Weekly Test 15'));
    });

    test('handles empty exam history cleanly in generated PDF', () {
      final student = _buildSampleStudent(examCount: 0);
      final bytes = StudentDetailsPdfExporter.buildPdfBytes(
        student: student,
        courseNames: student.course,
      );

      final pdfText = latin1.decode(bytes, allowInvalid: true);
      expect(pdfText, contains('No exams attended yet.'));
    });
  });

  group('ViewStudentScoresDialog Export & Close UI', () {
    testWidgets('shows Export button next to Close and generates PDF on tap', (tester) async {
      tester.view.physicalSize = const Size(1280, 960);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      Uint8List? exportedBytes;
      String? exportedFileName;
      StudentDetailsPdfExporter.testDownloadHook = (bytes, fileName) async {
        exportedBytes = bytes;
        exportedFileName = fileName;
      };

      final student = _buildSampleStudent(examCount: 2);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (_) => ViewStudentScoresDialog(
                        student: student,
                        loadDetailsOnInit: false,
                      ),
                    );
                  },
                  child: const Text('Open Modal'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Modal'));
      await tester.pumpAndSettle();

      expect(find.text('Dr. Meera Nair - Exam Scores'), findsOneWidget);
      expect(find.text('Export'), findsOneWidget);
      expect(find.text('Close'), findsOneWidget);

      // Export should be positioned to the left of Close in the modal footer
      final exportRect = tester.getRect(find.text('Export'));
      final closeRect = tester.getRect(find.text('Close'));
      expect(exportRect.left, lessThan(closeRect.left));

      await tester.tap(find.text('Export'));
      await tester.pumpAndSettle();

      expect(exportedBytes, isNotNull);
      expect(exportedFileName, startsWith('Dr_Meera_Nair_Details_'));
      expect(exportedFileName, endsWith('.pdf'));

      final pdfText = latin1.decode(exportedBytes!, allowInvalid: true);
      expect(pdfText, contains('Dr. Meera Nair'));
      expect(pdfText, contains('Materia Medica Weekly Test 1'));
      expect(find.textContaining('Exported Dr_Meera_Nair_Details_'), findsOneWidget);

      // Close dismisses dialog cleanly
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(find.text('Dr. Meera Nair - Exam Scores'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('Exam Reattempt Grouping (Modal & PDF)', () {
    test('groupExamAttempts groups duplicate exam attempts chronologically', () {
      // Simulate backend newest-first (createdAt: -1) payload without attemptNumber
      final latestAttempt = ExamScore(
        examId: 'exam-q-demo',
        title: 'question demo',
        score: 90,
        totalMarks: 100,
        totalAttempted: 25,
        totalCorrect: 23,
        totalWrong: 2,
        percentage: 90.0,
        status: 'Passed',
        submittedAt: DateTime.utc(2026, 12, 12, 14, 0),
      );
      final firstAttempt = ExamScore(
        examId: 'exam-q-demo',
        title: 'question demo',
        score: 40,
        totalMarks: 100,
        totalAttempted: 20,
        totalCorrect: 11,
        totalWrong: 4,
        percentage: 40.0,
        status: 'Failed',
        submittedAt: DateTime.utc(2026, 12, 10, 9, 0),
      );
      final otherExam = ExamScore(
        examId: 'exam-organon',
        title: 'Organon Mock',
        score: 75,
        totalMarks: 100,
        totalAttempted: 25,
        totalCorrect: 19,
        totalWrong: 1,
        percentage: 75.0,
        status: 'Passed',
        submittedAt: DateTime.utc(2026, 12, 11, 10, 0),
      );

      final groups = StudentDetailsPdfExporter.groupExamAttempts([
        latestAttempt,
        otherExam,
        firstAttempt,
      ]);

      expect(groups.length, 2);
      // Latest group first (question demo has Dec 12 vs Organon Dec 11)
      expect(groups[0].title, 'question demo');
      expect(groups[0].totalAttempts, 2);
      expect(groups[0].attempts[0].attemptNumber, 1);
      expect(groups[0].attempts[0].isLatest, isFalse);
      expect(groups[0].attempts[0].exam.score, 40);
      expect(groups[0].attempts[1].attemptNumber, 2);
      expect(groups[0].attempts[1].isLatest, isTrue);
      expect(groups[0].attempts[1].exam.score, 90);

      expect(groups[1].title, 'Organon Mock');
      expect(groups[1].totalAttempts, 1);
      expect(groups[1].attempts[0].attemptNumber, 1);
      expect(groups[1].attempts[0].isLatest, isTrue);
    });

    test('groupExamAttempts respects explicit attemptNumber ordering', () {
      final attempt2 = ExamScore.fromJson({
        'exam_id': 'q-demo',
        'title': 'question demo',
        'score': 80,
        'total_marks': 100,
        'total_attempted': 20,
        'total_correct': 20,
        'total_wrong': 0,
        'percentage': 80,
        'status': 'Passed',
        'attempt_number': 2,
      });
      final attempt1 = ExamScore.fromJson({
        'exam_id': 'q-demo',
        'title': 'question demo',
        'score': 50,
        'total_marks': 100,
        'total_attempted': 20,
        'total_correct': 13,
        'total_wrong': 2,
        'percentage': 50,
        'status': 'Failed',
        'attempt_number': 1,
      });

      final groups = StudentDetailsPdfExporter.groupExamAttempts([
        attempt2,
        attempt1,
      ]);

      expect(groups.length, 1);
      expect(groups[0].attempts[0].attemptNumber, 1);
      expect(groups[0].attempts[0].exam.score, 50);
      expect(groups[0].attempts[0].isLatest, isFalse);
      expect(groups[0].attempts[1].attemptNumber, 2);
      expect(groups[0].attempts[1].exam.score, 80);
      expect(groups[0].attempts[1].isLatest, isTrue);
    });

    test('PDF renders grouped attempts cleanly under a single exam section', () {
      final student = StudentModel(
        id: 'stu-reattempt-1',
        name: 'Test Student',
        email: 'test0@gmail.com',
        phone: '9999999999',
        qualification: 'BHMS',
        collegeName: 'Homeopathy College',
        course: 'AIAPGET Intensive',
        subscription: 'Standard',
        status: 'Active',
        attendedExams: [
          ExamScore(
            examId: 'exam-q-demo',
            title: 'question demo',
            score: 88,
            totalMarks: 100,
            totalAttempted: 25,
            totalCorrect: 22,
            totalWrong: 0,
            percentage: 88.0,
            status: 'Passed',
            submittedAt: DateTime.utc(2026, 12, 12, 14, 0),
          ),
          ExamScore(
            examId: 'exam-q-demo',
            title: 'question demo',
            score: 36,
            totalMarks: 100,
            totalAttempted: 25,
            totalCorrect: 10,
            totalWrong: 4,
            percentage: 36.0,
            status: 'Failed',
            submittedAt: DateTime.utc(2026, 12, 10, 9, 0),
          ),
        ],
        stats: StudentStats(
          totalExamsAttended: 2,
          passedExams: 1,
          averageScore: 62.0,
        ),
      );

      final bytes = StudentDetailsPdfExporter.buildPdfBytes(
        student: student,
        courseNames: student.course,
      );
      final pdfText = latin1.decode(bytes, allowInvalid: true);

      expect(pdfText, contains('1. question demo'));
      expect(pdfText, contains('2 Attempts'));
      expect(pdfText, contains('Attempt 1'));
      expect(pdfText, contains(r'Attempt 2 \(Latest\)'));
    });

    testWidgets(
      'ViewStudentScoresDialog groups duplicate exam reattempts chronologically with Latest badge',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 960);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        Uint8List? exportedBytes;
        StudentDetailsPdfExporter.testDownloadHook = (bytes, _) async {
          exportedBytes = bytes;
        };

        final student = StudentModel(
          id: 'stu-reattempt-ui',
          name: 'Test Zero',
          email: 'test0@gmail.com',
          phone: '9999999999',
          qualification: 'BHMS',
          collegeName: 'Homeopathy College',
          course: 'AIAPGET Intensive',
          subscription: 'Standard',
          status: 'Active',
          attendedExams: [
            ExamScore(
              examId: 'exam-q-demo',
              title: 'question demo',
              score: 88,
              totalMarks: 100,
              totalAttempted: 25,
              totalCorrect: 22,
              totalWrong: 0,
              percentage: 88.0,
              status: 'Passed',
              submittedAt: DateTime.utc(2026, 12, 12, 14, 0),
            ),
            ExamScore(
              examId: 'exam-q-demo',
              title: 'question demo',
              score: 36,
              totalMarks: 100,
              totalAttempted: 25,
              totalCorrect: 10,
              totalWrong: 4,
              percentage: 36.0,
              status: 'Failed',
              submittedAt: DateTime.utc(2026, 12, 10, 9, 0),
            ),
          ],
          stats: StudentStats(
            totalExamsAttended: 2,
            passedExams: 1,
            averageScore: 62.0,
          ),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ViewStudentScoresDialog(
                student: student,
                loadDetailsOnInit: false,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Grouped under a single "question demo" exam card
        expect(find.text('question demo'), findsOneWidget);
        expect(find.text('2 Attempts'), findsOneWidget);
        expect(find.text('Attempt 1'), findsOneWidget);
        expect(find.text('Attempt 2'), findsOneWidget);
        expect(find.text('Latest'), findsOneWidget);

        // Chronological order: Attempt 1 above Attempt 2
        final attempt1Top = tester.getTopLeft(find.text('Attempt 1')).dy;
        final attempt2Top = tester.getTopLeft(find.text('Attempt 2')).dy;
        expect(attempt1Top, lessThan(attempt2Top));

        // Both attempt outcomes visible inside the grouped card
        // ('Passed' appears once in the stats summary label and once on Attempt 2 badge)
        expect(find.text('Passed'), findsNWidgets(2));
        expect(find.text('Failed'), findsOneWidget);

        // Summary metrics untouched
        expect(find.text('Total Exams'), findsOneWidget);
        expect(find.text('2'), findsOneWidget);

        // Export generates PDF with grouped attempts
        await tester.tap(find.text('Export'));
        await tester.pumpAndSettle();
        expect(exportedBytes, isNotNull);
        final pdfText = latin1.decode(exportedBytes!, allowInvalid: true);
        expect(pdfText, contains('1. question demo'));
        expect(pdfText, contains(r'Attempt 2 \(Latest\)'));

        expect(tester.takeException(), isNull);
      },
    );
  });

  group('PDF Background Watermark (White Coat Academy Logo)', () {
    test(
      'embeds WCA_LOGO.jpg via rootBundle on every PDF page strictly behind content',
      () async {
        Uint8List? exportedBytes;
        StudentDetailsPdfExporter.testDownloadHook = (bytes, _) async {
          exportedBytes = bytes;
        };

        final student = _buildSampleStudent(examCount: 15);
        await StudentDetailsPdfExporter.exportStudentDetailsPdf(
          student: student,
          courseNames: student.course,
        );

        expect(exportedBytes, isNotNull);
        final pdfText = latin1.decode(exportedBytes!, allowInvalid: true);

        // Single JPEG XObject + translucent ExtGState declared in PDF
        expect(pdfText, contains('/Subtype /Image'));
        expect(pdfText, contains('/Width 1600 /Height 1600'));
        expect(pdfText, contains('/ColorSpace /DeviceRGB'));
        expect(pdfText, contains('/Filter /DCTDecode'));
        expect(pdfText, contains('/Type /ExtGState /ca 0.18 /CA 0.18'));
        expect(pdfText, contains('/XObject << /Im1'));
        expect(pdfText, isNot(contains('(WHITE COAT ACADEMY) Tj')));

        // Watermark drawn on EVERY page, strictly at the start of each page stream
        const expectedWatermarkCmd =
            'stream\nq /GS1 gs 515.00 0 0 515.00 40.00 163.50 cm /Im1 Do Q\n';
        final pageWatermarkMatches = RegExp(
          RegExp.escape(expectedWatermarkCmd),
        ).allMatches(pdfText).length;
        expect(pageWatermarkMatches, greaterThanOrEqualTo(2));

        // Verify page 1 watermark precedes header banner, and page 2 watermark precedes page 2 card content
        final firstStreamWatermark = pdfText.indexOf(expectedWatermarkCmd);
        final headerBannerIndex = pdfText.indexOf(
          'WHITE COAT ACADEMY - STUDENT DETAILS & EXAM REPORT',
        );
        expect(firstStreamWatermark, greaterThan(0));
        expect(firstStreamWatermark, lessThan(headerBannerIndex));

        final secondStreamWatermark = pdfText.indexOf(
          expectedWatermarkCmd,
          firstStreamWatermark + 1,
        );
        final page2FooterIndex = pdfText.indexOf('Page 2 of ');
        expect(secondStreamWatermark, greaterThan(headerBannerIndex));
        expect(secondStreamWatermark, lessThan(page2FooterIndex));
      },
    );

    test(
      'falls back cleanly without crashing when logo asset bytes are unavailable',
      () async {
        Uint8List? exportedBytes;
        StudentDetailsPdfExporter.testDownloadHook = (bytes, _) async {
          exportedBytes = bytes;
        };
        StudentDetailsPdfExporter.testLogoLoader = () async {
          throw Exception('Asset missing in test environment');
        };

        final student = _buildSampleStudent(examCount: 15);
        final result = await StudentDetailsPdfExporter.exportStudentDetailsPdf(
          student: student,
          courseNames: student.course,
        );

        expect(result, startsWith('Exported '));
        expect(exportedBytes, isNotNull);

        final pdfText = latin1.decode(exportedBytes!, allowInvalid: true);
        expect(pdfText.startsWith('%PDF-1.4'), isTrue);
        expect(pdfText, isNot(contains('/Filter /DCTDecode')));
        expect(
          RegExp(
            r'stream\nq /GS1 gs BT /F2 34\.0 Tf .*?\(WHITE COAT ACADEMY\) Tj ET Q\n',
          ).allMatches(pdfText).length,
          greaterThanOrEqualTo(2),
        );

        // Corrupt / non-JPEG bytes passed directly also trigger safe fallback
        final fallbackBytes = StudentDetailsPdfExporter.buildPdfBytes(
          student: _buildSampleStudent(examCount: 1),
          courseNames: 'BHMS',
          watermarkImageBytes: Uint8List.fromList([1, 2, 3, 4]),
        );
        final fallbackText = latin1.decode(fallbackBytes, allowInvalid: true);
        expect(fallbackText, isNot(contains('/Filter /DCTDecode')));
        expect(fallbackText, contains('(WHITE COAT ACADEMY) Tj ET Q'));
      },
    );
  });
}
