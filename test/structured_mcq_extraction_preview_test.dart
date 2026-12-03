import 'dart:convert';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/admin/screens/grandmocktest/exams_screen.dart';
import 'package:homeopathy/admin/screens/grandmocktest/provider/test_provider.dart';
import 'package:homeopathy/admin/screens/grandmocktest/widgets/structured_mcq_widgets.dart';
import 'package:homeopathy/models/exam_detail_model.dart';
import 'package:homeopathy/services/exam_api_service.dart';
import 'package:provider/provider.dart';

// 1x1 transparent PNG bytes for deterministic widget/upload tests
final Uint8List _kSamplePngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
);
final String _kSampleDataUri =
    'data:image/png;base64,${base64Encode(_kSamplePngBytes)}';

Map<String, dynamic> _validQuestionDataFor(String type) {
  switch (type) {
    case 'two_statement':
      return {
        'statement1': 'Statement I text',
        'statement2': 'Statement II text',
      };
    case 'assertion_reason':
      return {'assertion': 'Assertion A text', 'reason': 'Reason R text'};
    case 'multiple_statement':
      return {
        'statements': [
          {'label': 'I', 'text': 'First statement'},
          {'label': 'II', 'text': 'Second statement'},
        ],
      };
    case 'statement_assumption':
    case 'statement_conclusion':
    case 'statement_argument':
      return {
        'mainStatement': 'Main premise text',
        'subStatementKind': type.replaceFirst('statement_', ''),
        'subStatements': [
          {'label': 'I', 'text': 'Sub statement one'},
        ],
      };
    case 'clinical_case':
      return {'caseDescription': 'Patient vignette text'};
    default:
      return {'sampleKey': type};
  }
}

class _FakeExamApiService extends ExamApiService {
  Map<String, dynamic>? lastSavedPayload;
  final List<Map<String, dynamic>> savedPayloads = [];
  final List<Map<String, dynamic>> reviewCalls = [];
  Map<String, dynamic> nextExtractResponse = {};

  @override
  Future<Map<String, dynamic>> extractMcqs(PlatformFile pickedFile) async {
    ExamApiService.validateExtractionFile(pickedFile);
    return nextExtractResponse;
  }

  @override
  Future<Map<String, dynamic>> extractMcqsWithProgress(
    PlatformFile pickedFile, {
    void Function(String status, int percent, String message)? onProgress,
  }) =>
      extractMcqs(pickedFile);

  @override
  Future<Map<String, dynamic>> saveGrandMock({
    required String title,
    String status = 'Published',
    String? examId,
    String testType = 'grand_mock',
    required double marksPerQuestion,
    double negativeMarks = 0.0,
    required int durationMinutes,
    required int totalQuestions,
    required List<Map<String, dynamic>> questions,
    String? extractionSessionId,
    String? courseId,
    List<String>? courseIds,
    String? moduleId,
    List<String>? moduleIds,
  }) async {
    final payload = {
      'title': title,
      'status': status,
      'examId': examId,
      'testType': testType,
      'marksPerQuestion': marksPerQuestion,
      'negativeMarks': negativeMarks,
      'durationMinutes': durationMinutes,
      'totalQuestions': totalQuestions,
      'extractionSessionId': ?extractionSessionId,
      'questions': questions,
    };
    lastSavedPayload = payload;
    savedPayloads.add(payload);
    final resolvedExamId = examId ?? 'EXAM-DRAFT-1';
    return {
      'success': true,
      'exam': {
        '_id': resolvedExamId,
        'status': status,
        'questions': questions.asMap().entries.map((entry) {
          return {
            '_id': entry.value['_id'] ?? 'Q-PERSISTED-${entry.key + 1}',
            ...entry.value,
          };
        }).toList(),
      },
    };
  }

  @override
  Future<Map<String, dynamic>> reviewExamQuestion({
    required String examId,
    required String questionId,
    bool approved = true,
    Map<String, dynamic>? questionPayload,
  }) async {
    reviewCalls.add({
      'examId': examId,
      'questionId': questionId,
      'approved': approved,
      'questionPayload': questionPayload,
    });
    return {
      'success': true,
      'question': {
        '_id': questionId,
        ...?questionPayload,
        'approved': approved,
        'needsReview': !approved,
        'reviewedBy': 'admin-server-1',
        'reviewedAt': DateTime.utc(2026, 12, 2, 11, 0).toIso8601String(),
      },
    };
  }
}

void main() {
  group('Structured MCQ Model, Validation & Serialization', () {
    test(
      'AdminMCQQuestion preserves all 9 question types, Map options, questionNumber & metadata',
      () {
        for (final type in kSupportedQuestionTypes) {
          final q = AdminMCQQuestion.fromJson({
            'questionType': type,
            'questionText': 'Sample prompt for $type',
            'questionData': _validQuestionDataFor(type),
            'passage': type == 'clinical_case' ? 'Patient vignette text' : null,
            'imageUrl': type == 'image_based'
                ? 'https://cdn.example.com/diagram.png'
                : null,
            'sourceQuestionId': 'QID-99',
            'questionNumber': 42,
            'subject': 'Organon',
            'chapter': 'Aphorisms',
            'topic': 'NTET',
            'options': {'A': 'Opt A', 'B': 'Opt B', 'C': 'Opt C', 'D': 'Opt D'},
            'correctOption': 'C',
          });

          expect(q.questionType, type);
          expect(q.correctAnswer, 2);
          expect(q.sourceQuestionId, 'QID-99');
          expect(q.questionNumber, 42);
          expect(q.subject, 'Organon');
          expect(q.chapter, 'Aphorisms');
          expect(q.topic, 'NTET');
          expect(q.needsReview, isFalse);
          expect(q.approved, isTrue);
          expect(q.validationErrors, isEmpty);
          expect(q.isReadyToPublish, isTrue);

          final json = q.toJson();
          expect(json['questionType'], type);
          expect(json['sourceQuestionId'], 'QID-99');
          expect(json['questionNumber'], 42);
          expect(json['topic'], 'NTET');
          expect(json['correctOption'], 'C');
          expect(json['options'], isA<Map<String, String>>());
          expect(json['options'], {
            'A': 'Opt A',
            'B': 'Opt B',
            'C': 'Opt C',
            'D': 'Opt D',
          });
        }
      },
    );

    test(
      'Sparse option map keeps B at index 1 and D at index 3 without shifting',
      () {
        final q = AdminMCQQuestion.fromJson({
          'questionText': 'Sparse map test',
          'options': {'B': 'Second option', 'D': 'Fourth option'},
          'correctOption': 'D',
        });

        expect(q.options, ['', 'Second option', '', 'Fourth option']);
        expect(q.correctAnswer, 3);
        expect(q.hasIncompleteOptions, isTrue);
        expect(q.needsReview, isTrue);
        expect(q.reviewReasons, contains('incomplete_options'));
      },
    );

    test(
      'Missing correct answer stays null (never guessed as A) and blocks publish',
      () async {
        final q = AdminMCQQuestion.fromJson({
          'questionType': 'two_statement',
          'questionText': 'Read statements I and II:',
          'questionData': {
            'statement1': 'Statement one',
            'statement2': 'Statement two',
          },
          'options': {
            'A': 'Both true',
            'B': 'Both false',
            'C': 'Only I',
            'D': 'Only II',
          },
          'correctOption': null,
        });

        expect(q.correctAnswer, isNull);
        expect(q.hasMissingAnswer, isTrue);
        expect(q.needsReview, isTrue);
        expect(q.approved, isFalse);
        expect(q.isReadyToPublish, isFalse);
        expect(q.reviewReasons, contains('missing_correct_answer'));

        final provider = GrandMockProvider()
          ..setTitle('NTET Structured Test')
          ..addQuestion(q);

        await expectLater(
          provider.publishMockExam(),
          throwsA(
            predicate(
              (e) => e.toString().contains('missing a selected correct answer'),
            ),
          ),
        );
      },
    );

    test(
      'Both Map and List tableData round-trip on QuestionModel and AdminMCQQuestion',
      () {
        final mapTable = {
          'headers': ['List I', 'List II'],
          'rows': [
            {
              'label': 'A',
              'left': 'Hahnemann',
              'rightLabel': 'I',
              'right': 'Organon',
            },
            {
              'label': 'B',
              'left': 'Kent',
              'rightLabel': 'II',
              'right': 'Repertory',
            },
          ],
        };
        final listTable = [
          ['Remedy', 'Source'],
          ['Apis', 'Honeybee'],
        ];

        final qMap = QuestionModel.fromJson({
          'questionType': 'image_based',
          'questionText': 'Match List I with List II',
          'imageUrl': _kSampleDataUri,
          'tableData': mapTable,
          'options': {'A': '1', 'B': '2', 'C': '3', 'D': '4'},
          'correctOption': 'A',
          'questionNumber': 7,
        });
        expect(qMap.tableData, isA<Map<String, dynamic>>());
        expect(qMap.questionNumber, 7);
        expect(qMap.toJson()['tableData'], isA<Map>());

        final qList = AdminMCQQuestion.fromJson({
          'questionType': 'standard_mcq',
          'questionText': 'List table question',
          'tableData': listTable,
          'options': {'A': '1', 'B': '2', 'C': '3', 'D': '4'},
          'correctOption': 'B',
        });
        expect(qList.tableData, isA<List>());
        expect(qList.toJson()['tableData'], listTable);
      },
    );

    test(
      'loadExamForEdit preserves structured fields on QuestionModel roundtrip',
      () {
        final exam = ExamDetailModel.fromJson({
          '_id': 'EXAM-STRUCT-1',
          'title': 'Existing Structured Exam',
          'testType': 'grand_mock',
          'status': 'Draft',
          'marksPerQuestion': 2,
          'durationMinutes': 90,
          'totalQuestions': 1,
          'questions': [
            {
              '_id': 'Q-1',
              'questionType': 'assertion_reason',
              'questionText': 'Examine Assertion and Reason:',
              'questionData': {
                'assertionLabel': 'Assertion (A)',
                'assertion': 'Thuja is antisycotic.',
                'reasonLabel': 'Reason (R)',
                'reason': 'Indicated in fig-warts.',
              },
              'options': {
                'A': 'Both true & explains',
                'B': 'Both true & not explains',
                'C': 'A true R false',
                'D': 'A false R true',
              },
              'correctOption': 'A',
              'sourceQuestionId': '2055',
              'questionNumber': 12,
              'subject': 'Materia Medica',
              'topic': 'Polychrests',
            },
          ],
        });

        final provider = GrandMockProvider()..loadExamForEdit(exam);
        expect(provider.questions.length, 1);
        final loaded = provider.questions.first;
        expect(loaded.questionType, 'assertion_reason');
        expect(loaded.questionData?['assertion'], 'Thuja is antisycotic.');
        expect(loaded.questionData?['reason'], 'Indicated in fig-warts.');
        expect(loaded.sourceQuestionId, '2055');
        expect(loaded.questionNumber, 12);
        expect(loaded.subject, 'Materia Medica');
        expect(loaded.topic, 'Polychrests');
        expect(loaded.correctAnswer, 0);
      },
    );
  });

  group('Image Handling, Publish Validation & Upload Limits', () {
    test(
      'Base64 data URI decodes and uploads to hosted HTTPS URL on publish; HTTP URLs not re-uploaded',
      () async {
        final fakeApi = _FakeExamApiService();
        var uploadCount = 0;
        final provider = GrandMockProvider(
          apiService: fakeApi,
          imageUploader:
              ({
                required Uint8List bytes,
                required String fileName,
                required String folder,
              }) async {
                uploadCount++;
                expect(bytes, _kSamplePngBytes);
                expect(folder, 'grand_mock_questions');
                return 'https://res.cloudinary.com/demo/image/upload/v1/q_$uploadCount.png';
              },
        )..setTitle('Image Upload Verification');

        final dataUriQ = AdminMCQQuestion.fromJson({
          'questionType': 'image_based',
          'questionText': 'Identify the Match List table image:',
          'imageUrl': _kSampleDataUri,
          'imageCaption': 'NTET Match List Q1',
          'options': {'A': 'A-I', 'B': 'A-II', 'C': 'A-III', 'D': 'A-IV'},
          'correctOption': 'B',
          'needsReview': false,
          'approved': true,
        });

        final httpImageQ = AdminMCQQuestion.fromJson({
          'questionType': 'image_based',
          'questionText': 'Hosted diagram question:',
          'imageUrl': 'https://cdn.whitecoat.academy/diagrams/q2.png',
          'options': {'A': 'Opt 1', 'B': 'Opt 2', 'C': 'Opt 3', 'D': 'Opt 4'},
          'correctOption': 'A',
          'needsReview': false,
          'approved': true,
        });

        provider
          ..addQuestion(dataUriQ)
          ..addQuestion(httpImageQ);

        await provider.publishMockExam();

        expect(uploadCount, 1);
        expect(fakeApi.lastSavedPayload, isNotNull);
        final savedQuestions = fakeApi.lastSavedPayload!['questions'] as List;
        expect(
          savedQuestions[0]['imageUrl'],
          'https://res.cloudinary.com/demo/image/upload/v1/q_1.png',
        );
        expect(
          savedQuestions[0]['imageUrl'].toString().startsWith('data:'),
          isFalse,
        );
        expect(
          savedQuestions[1]['imageUrl'],
          'https://cdn.whitecoat.academy/diagrams/q2.png',
        );
      },
    );

    test(
      'Failed base64 upload preserves original imageUrl and blocks publish',
      () async {
        final fakeApi = _FakeExamApiService();
        final provider = GrandMockProvider(
          apiService: fakeApi,
          imageUploader:
              ({
                required Uint8List bytes,
                required String fileName,
                required String folder,
              }) async {
                throw Exception('Cloudinary timeout');
              },
        )..setTitle('Failed Upload Preserves Image');

        final q = AdminMCQQuestion.fromJson({
          'questionType': 'image_based',
          'questionText': 'Match List Diagram',
          'imageUrl': _kSampleDataUri,
          'options': {'A': '1', 'B': '2', 'C': '3', 'D': '4'},
          'correctOption': 'A',
          'needsReview': false,
          'approved': true,
        });
        provider.addQuestion(q);

        await expectLater(
          provider.publishMockExam(),
          throwsA(
            predicate((e) => e.toString().contains('Image upload failed')),
          ),
        );
        expect(provider.questions.first.imageUrl, _kSampleDataUri);
        expect(fakeApi.lastSavedPayload, isNull);
      },
    );

    test(
      'Unapproved, needsReview, incomplete options & invalid structured types block publish',
      () async {
        final fakeApi = _FakeExamApiService();
        final provider = GrandMockProvider(apiService: fakeApi)
          ..setTitle('Strict Publish Gate');

        // 1. Clean extracted question without manual Approve button -> publishes via backend review
        final cleanExtracted = AdminMCQQuestion.fromJson({
          'questionType': 'standard_mcq',
          'questionText': 'Clean valid stem?',
          'options': {'A': '1', 'B': '2', 'C': '3', 'D': '4'},
          'correctOption': 'A',
          'approved': false,
          'needsReview': false,
        });
        provider.addQuestion(cleanExtracted);
        await provider.publishMockExam();
        expect(fakeApi.savedPayloads, hasLength(1));
        fakeApi.lastSavedPayload = null;

        // 2. needsReview: true -> blocked even if options/answer present
        provider.setTitle('Strict Publish Gate');
        provider.questions
          ..clear()
          ..add(
            AdminMCQQuestion.fromJson({
              'questionType': 'image_based',
              'questionText': 'Match list garbled OCR',
              'imageUrl': _kSampleDataUri,
              'options': {'A': '1', 'B': '2', 'C': '3', 'D': '4'},
              'correctOption': 'B',
              'reviewReasons': ['corrupted_table_ocr'],
              'needsReview': true,
              'approved': false,
            }),
          );
        await expectLater(
          provider.publishMockExam(),
          throwsA(
            predicate((e) => e.toString().contains('flagged for review')),
          ),
        );

        // 3. assertion_reason missing reason cannot even be approved
        provider.questions[0] = AdminMCQQuestion(
          questionType: 'assertion_reason',
          question: 'Examine:',
          questionData: {'assertion': 'Only assertion present'},
          options: ['A', 'B', 'C', 'D'],
          correctAnswer: 0,
          marks: 1,
          approved: false,
          needsReview: false,
        );
        expect(provider.toggleQuestionApproval(0, approved: true), isFalse);
        expect(provider.questions[0].approved, isFalse);

        // 4. Incomplete options block publish
        provider.questions[0] = AdminMCQQuestion(
          questionType: 'standard_mcq',
          question: 'Incomplete options?',
          options: ['A', '', 'C', 'D'],
          correctAnswer: 0,
          marks: 1,
          approved: true,
          needsReview: false,
        );
        await expectLater(
          provider.publishMockExam(),
          throwsA(
            predicate((e) => e.toString().contains('4 non-empty options')),
          ),
        );
        expect(fakeApi.lastSavedPayload, isNull);
      },
    );

    test('Upload validation rejects >15 MB files and accepts DOCX & TXT', () {
      final oversized = PlatformFile(name: 'huge.pdf', size: 16 * 1024 * 1024);
      expect(
        () => ExamApiService.validateExtractionFile(oversized),
        throwsA(predicate((e) => e.toString().contains('15 MB'))),
      );

      final docx = PlatformFile(name: 'paper.docx', size: 1024);
      final txt = PlatformFile(name: 'paper.txt', size: 512);
      expect(
        () => ExamApiService.validateExtractionFile(docx),
        returnsNormally,
      );
      expect(() => ExamApiService.validateExtractionFile(txt), returnsNormally);
    });
  });

  group('Widget Tests: Preview, Table, Images, Preservation & Review Workflow', () {
    testWidgets(
      'StructuredQuestionImage handles valid base64 PNG & broken base64; StructuredQuestionContent renders saved exam types',
      (tester) async {
        final listTable = [
          ['Remedy', 'Source'],
          ['Apis', 'Honeybee'],
        ];
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    StructuredQuestionImage(url: _kSampleDataUri, height: 60),
                    const StructuredQuestionImage(
                      url: 'data:image/png;base64,!!!not-valid-base64!!!',
                      height: 60,
                    ),
                    StructuredQuestionContent(
                      questionType: 'clinical_case',
                      passage: 'Patient vignette text',
                      questionData: const {
                        'caseDescription': 'Patient vignette text',
                        'patientMeta': {'age': 40, 'sex': 'M'},
                      },
                      tableData: listTable,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(Image), findsOneWidget);
        expect(
          find.text('Invalid or corrupted base64 image data URI.'),
          findsOneWidget,
        );
        expect(find.text('Patient vignette text'), findsOneWidget);
        expect(find.textContaining('age: 40'), findsOneWidget);
        expect(find.text('Apis'), findsOneWidget);
        expect(find.text('Honeybee'), findsOneWidget);
      },
    );

    testWidgets(
      'Review workflow: selecting option does NOT auto-approve; OCR reasons, confidence & uncertainFields visible; edit preserves metadata & structured fields',
      (tester) async {
        tester.view.physicalSize = const Size(1400, 2000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final provider = GrandMockProvider()
          ..setTitle('NTET 2026 Preview Check')
          ..extractionSummary = {
            'documentType': 'hybrid_pdf',
            'totalPages': 43,
            'totalExtracted': 2,
            'ignoredNoiseBlocks': 18,
          }
          ..extractionWarnings = [
            '1 extracted question(s) are flagged for admin review.',
          ]
          ..addQuestion(
            AdminMCQQuestion.fromJson({
              'questionType': 'assertion_reason',
              'questionText': 'Examine Assertion and Reason:',
              'questionData': {
                'assertionLabel': 'Custom Assertion (A)',
                'assertion': 'Lachesis is left-sided.',
                'reasonLabel': 'Custom Reason (R)',
                'reason': 'Direction of symptoms matters.',
              },
              'sourceQuestionId': '2002',
              'questionNumber': 41,
              'topic': 'NTET',
              'options': {
                'A': 'Both A and R true',
                'B': 'Both true, R not reason',
                'C': 'A true R false',
                'D': 'A false R true',
              },
              'correctOption': null,
              'reviewReasons': ['low_ocr_confidence'],
              'uncertainFields': ['correctOption', 'questionText'],
              'extractionConfidence': 0.64,
            }),
          );
        provider.setStep(2);

        await tester.pumpWidget(
          MaterialApp(
            home: ChangeNotifierProvider<GrandMockProvider>.value(
              value: provider,
              child: const GrandMockPage(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('hybrid_pdf'), findsOneWidget);
        expect(
          find.textContaining('18 noise section(s) ignored'),
          findsOneWidget,
        );
        expect(find.text('Assertion & Reason'), findsOneWidget);
        expect(find.text('Paper Q#41'), findsOneWidget);
        expect(find.text('ID: 2002'), findsOneWidget);
        expect(find.text('Topic: NTET'), findsOneWidget);
        expect(find.text('Confidence: 64%'), findsOneWidget);
        expect(find.text('Lachesis is left-sided.'), findsOneWidget);
        expect(find.text('Custom Assertion (A)'), findsOneWidget);
        // OCR reason must stay visible even when correct answer is missing
        expect(find.textContaining('low_ocr_confidence'), findsWidgets);
        expect(find.textContaining('Uncertain Fields:'), findsOneWidget);

        // Tap Option B: must update correctAnswer WITHOUT auto-approving!
        await tester.tap(find.text('Both true, R not reason'));
        await tester.pumpAndSettle();

        expect(provider.questions.first.correctAnswer, 1);
        expect(provider.questions.first.approved, isFalse);
        expect(provider.questions.first.needsReview, isTrue);
        expect(provider.questions.first.reviewReasons, ['low_ocr_confidence']);
        expect(provider.questions.first.extractionConfidence, 0.64);
        expect(find.text('Approved'), findsNothing);

        // Open Edit modal, update stem -> must preserve image/metadata/confidence/reasons & NOT auto-approve
        await tester.tap(find.byTooltip('Edit Question'));
        await tester.pumpAndSettle();

        expect(find.text('Edit Question 1'), findsOneWidget);
        final stemField = find.widgetWithText(
          TextField,
          'Examine Assertion and Reason:',
        );
        await tester.enterText(stemField, 'Updated Assertion Stem');
        await tester.tap(find.text('Save Changes'));
        await tester.pumpAndSettle();

        final edited = provider.questions.first;
        expect(edited.question, 'Updated Assertion Stem');
        expect(edited.approved, isFalse);
        expect(edited.needsReview, isTrue);
        expect(edited.reviewReasons, contains('low_ocr_confidence'));
        expect(edited.extractionConfidence, 0.64);
        expect(edited.questionNumber, 41);
        expect(edited.questionData?['assertionLabel'], 'Custom Assertion (A)');
        expect(edited.questionData?['reasonLabel'], 'Custom Reason (R)');
        expect(find.text('Updated Assertion Stem'), findsOneWidget);

        // No separate Approve button or Approval badge appears in the question card
        expect(find.byTooltip('Approve Question'), findsNothing);
        expect(find.byTooltip('Approved (click to unapprove)'), findsNothing);
        expect(find.text('Approved'), findsNothing);
        expect(find.text('Pending Approval'), findsNothing);
        // Unresolved extraction warning remains visible until fixed
        expect(find.text('Needs Review: low_ocr_confidence'), findsOneWidget);
      },
    );

    testWidgets(
      'Editing clinical_case, multiple_statement (A-Z / I-X labels) & image_based Match List tableData preserves structured fields and attachments',
      (tester) async {
        tester.view.physicalSize = const Size(1400, 2000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final provider = GrandMockProvider()
          ..setTitle('Structured Preservation Test')
          ..addQuestion(
            AdminMCQQuestion.fromJson({
              'questionType': 'clinical_case',
              'questionText': 'Most likely remedy?',
              'passage': '35yo patient with stitching chest pain',
              'questionData': {
                'caseDescription': '35yo patient with stitching chest pain',
                'patientMeta': {'age': 35, 'sex': 'F'},
                'attachments': [
                  {
                    'url': 'https://cdn.example.com/xray.png',
                    'caption': 'Chest XR',
                  },
                ],
              },
              'options': {
                'A': 'Bryonia',
                'B': 'Pulsatilla',
                'C': 'Nux',
                'D': 'Apis',
              },
              'correctOption': 'A',
            }),
          )
          ..addQuestion(
            AdminMCQQuestion.fromJson({
              'questionType': 'multiple_statement',
              'questionText': 'Which statements apply to Vygotsky?',
              'questionData': {
                'statements': [
                  {'label': 'A', 'text': 'Social interaction'},
                  {'label': 'IX', 'text': 'Scaffolding'},
                  {'label': 'X', 'text': 'ZPD'},
                ],
              },
              'options': {
                'A': 'A & IX',
                'B': 'A & X',
                'C': 'IX & X',
                'D': 'All',
              },
              'correctOption': 'D',
            }),
          )
          ..addQuestion(
            AdminMCQQuestion.fromJson({
              'questionType': 'image_based',
              'questionText': 'Match List I with List II:',
              'imageUrl': _kSampleDataUri,
              'imageCaption': 'NTET Page 12 Match List',
              'questionData': {
                'attachments': [
                  {'url': 'https://cdn.example.com/ref.png', 'caption': 'Ref'},
                ],
              },
              'tableData': {
                'headers': ['List I', 'List II'],
                'rows': [
                  {
                    'label': 'A',
                    'left': 'Organon',
                    'rightLabel': 'I',
                    'right': 'Hahnemann',
                  },
                ],
              },
              'options': {'A': 'A-I', 'B': 'A-II', 'C': 'A-III', 'D': 'A-IV'},
              'correctOption': 'A',
              'reviewReasons': ['corrupted_table_ocr'],
              'needsReview': true,
              'approved': false,
            }),
          );
        provider.setStep(2);

        await tester.pumpWidget(
          MaterialApp(
            home: ChangeNotifierProvider<GrandMockProvider>.value(
              value: provider,
              child: const GrandMockPage(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Edit Q1 (clinical_case): must preserve patientMeta & attachments
        await tester.tap(find.byTooltip('Edit Question').at(0));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save Changes'));
        await tester.pumpAndSettle();
        expect(provider.questions[0].questionData?['patientMeta'], {
          'age': 35,
          'sex': 'F',
        });
        expect(
          provider.questions[0].questionData?['attachments'],
          hasLength(1),
        );

        // Edit Q2 (multiple_statement): must preserve A, IX, X labels!
        await tester.tap(find.byTooltip('Edit Question').at(1));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save Changes'));
        await tester.pumpAndSettle();
        final stmts =
            provider.questions[1].questionData?['statements'] as List<dynamic>;
        expect(stmts[0]['label'], 'A');
        expect(stmts[1]['label'], 'IX');
        expect(stmts[2]['label'], 'X');

        // Verify Match List image & table preview render on Q3
        await tester.dragUntilVisible(
          find.textContaining('Organon'),
          find.byType(ListView).first,
          const Offset(0, -150),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('Organon'), findsOneWidget);
        expect(find.textContaining('Hahnemann'), findsOneWidget);

        // Edit Q3 (image_based Match List): scroll to Q3's Edit button (top of card)
        await tester.drag(find.byType(ListView).first, const Offset(0, 300));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Edit Question').at(2));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Add Row'));
        await tester.tap(find.text('Add Row'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save Changes'));
        await tester.pumpAndSettle();

        final editedQ3 = provider.questions[2];
        expect(editedQ3.imageUrl, _kSampleDataUri);
        expect(editedQ3.imageCaption, 'NTET Page 12 Match List');
        expect(editedQ3.questionData?['attachments'], hasLength(1));
        expect((editedQ3.tableData['rows'] as List), hasLength(2));
        expect(editedQ3.approved, isFalse);
      },
    );

    testWidgets(
      'Manual Builder: missing answers / incomplete options do NOT block opening Review step',
      (tester) async {
        tester.view.physicalSize = const Size(1400, 2000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final fakeApi = _FakeExamApiService()
          ..nextExtractResponse = {
            'success': true,
            'questions': [
              {
                'questionType': 'standard_mcq',
                'questionText': 'Extracted incomplete Q1',
                'options': {'A': 'Only A', 'B': '', 'C': '', 'D': ''},
                'correctOption': null,
                'needsReview': true,
              },
            ],
            'extractionSummary': {
              'documentType': 'digital_pdf',
              'totalPages': 1,
              'totalExtracted': 1,
              'ignoredNoiseBlocks': 0,
            },
            'warnings': [
              '1 extracted question(s) are flagged for admin review.',
            ],
          };

        final provider = GrandMockProvider(apiService: fakeApi)
          ..setPdf(
            PlatformFile(
              name: 'incomplete.pdf',
              size: 100,
              bytes: Uint8List(10),
            ),
          );
        await provider.extractQuestionsFromPdf();
        provider.setStep(0);

        await tester.pumpWidget(
          MaterialApp(
            home: ChangeNotifierProvider<GrandMockProvider>.value(
              value: provider,
              child: const GrandMockPage(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Click Continue on Step 0 -> Step 1 Details -> Step 2 Review without blocking!
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();
        expect(provider.currentStep, 1);

        // Fill title and advance to Review screen
        provider.setTitle('Incomplete Paper Test');
        provider.nextStep();
        await tester.pumpAndSettle();
        expect(provider.currentStep, 2);
        expect(find.text('Extracted incomplete Q1'), findsOneWidget);
        expect(find.textContaining('Required Fixes:'), findsOneWidget);
      },
    );
  });
}
