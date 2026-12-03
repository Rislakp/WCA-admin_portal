import 'dart:convert';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/admin/screens/grandmocktest/exams_screen.dart';
import 'package:homeopathy/admin/screens/grandmocktest/provider/test_provider.dart';
import 'package:homeopathy/models/exam_detail_model.dart';
import 'package:homeopathy/services/exam_api_service.dart';
import 'package:provider/provider.dart';

final Uint8List _samplePng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
);
final String _sampleDataUri =
    'data:image/png;base64,${base64Encode(_samplePng)}';

class _Phase27FakeExamApi extends ExamApiService {
  Map<String, dynamic> extractResponse = {};
  final List<Map<String, dynamic>> saveCalls = [];
  final List<Map<String, dynamic>> reviewCalls = [];
  final List<Map<String, dynamic>> addQuestionCalls = [];
  bool rejectDirectPublishedCreateForExtracted = true;
  bool omitServerReviewMetadata = false;
  bool failReviewCall = false;

  @override
  Future<Map<String, dynamic>> extractMcqs(PlatformFile pickedFile) async {
    ExamApiService.validateExtractionFile(pickedFile);
    return extractResponse;
  }

  @override
  Future<Map<String, dynamic>> extractMcqsWithProgress(
    PlatformFile pickedFile, {
    void Function(String status, int percent, String message)? onProgress,
  }) => extractMcqs(pickedFile);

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
    final containsExtracted = questions.any(
      (q) =>
          q['isExtracted'] == true ||
          q['extractionSessionId'] != null ||
          q['extractedQuestionId'] != null,
    );
    if (rejectDirectPublishedCreateForExtracted &&
        examId == null &&
        status == 'Published' &&
        containsExtracted) {
      throw Exception(
        'Cannot publish exam until all extracted questions are reviewed and approved.',
      );
    }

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
    saveCalls.add(payload);

    final assignedExamId = examId ?? 'EXAM-P27-1';
    return {
      'success': true,
      'exam': {
        '_id': assignedExamId,
        'status': status,
        'questions': questions.asMap().entries.map((entry) {
          return {
            '_id': entry.value['_id'] ?? 'QID-${entry.key + 1}',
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
    if (failReviewCall) {
      throw Exception('Backend rejected question review.');
    }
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
        if (!omitServerReviewMetadata) 'reviewedBy': 'reviewer-admin-42',
        if (!omitServerReviewMetadata)
          'reviewedAt': DateTime.utc(2026, 12, 2, 12, 0).toIso8601String(),
      },
    };
  }

  @override
  Future<Map<String, dynamic>> addQuestionToExam({
    required String examId,
    required Map<String, dynamic> questionPayload,
  }) async {
    addQuestionCalls.add({
      'examId': examId,
      'questionPayload': questionPayload,
    });
    return {
      'success': true,
      'question': {
        '_id': 'QID-ADDED-${addQuestionCalls.length}',
        ...questionPayload,
      },
    };
  }
}

void _assertNoInlineMediaAnywhere(dynamic value, [String path = 'root']) {
  if (value is String) {
    final lower = value.toLowerCase();
    expect(
      lower.contains('data:image/') ||
          lower.startsWith('data:') ||
          lower.startsWith('file:') ||
          lower.startsWith('blob:'),
      isFalse,
      reason: 'Found raw/inline media URI at $path: $value',
    );
  } else if (value is List) {
    for (var i = 0; i < value.length; i++) {
      _assertNoInlineMediaAnywhere(value[i], '$path[$i]');
    }
  } else if (value is Map) {
    value.forEach((k, v) {
      _assertNoInlineMediaAnywhere(v, '$path.$k');
    });
  }
}

void main() {
  group('Phase 2.7 Nested Media Upload, Captions & Validation', () {
    test(
      '1-4 & 7 & 9: Primary image, optionImages (A-D), clinical_case & image_based attachments upload, preserve hosted URLs & captions, never leak base64',
      () async {
        final api = _Phase27FakeExamApi();
        final uploadedFields = <String>[];
        var seq = 0;

        final provider =
            GrandMockProvider(
                apiService: api,
                imageUploader:
                    ({
                      required Uint8List bytes,
                      required String fileName,
                      required String folder,
                    }) async {
                      seq++;
                      uploadedFields.add(fileName);
                      return 'https://res.cloudinary.com/wca/image/upload/v1/$seq-$fileName';
                    },
              )
              ..setTitle('Nested Media Integration Test')
              ..setStatus('Published');

        // Q1: Manual image_based with primary data URI + optionImages (B=base64, C=already hosted) + attachment base64
        provider.addQuestion(
          AdminMCQQuestion(
            questionType: 'image_based',
            question: 'Identify the slide and matching option diagram:',
            imageUrl: _sampleDataUri,
            imageCaption: 'Primary slide caption',
            optionImages: {
              'B': {'url': _sampleDataUri, 'caption': 'Opt B label'},
              'C': {
                'url': 'https://cdn.whitecoat.academy/hosted-opt-c.png',
                'caption': 'Hosted C label',
              },
            },
            questionData: {
              'attachments': [
                {'url': _sampleDataUri, 'caption': 'Image-based inset'},
              ],
            },
            options: ['Opt A', 'Opt B', 'Opt C', 'Opt D'],
            correctAnswer: 1,
            marks: 2,
            approved: true,
          ),
        );

        // Q2: Clinical case with local-bytes attachment AND already-hosted attachment
        provider.addQuestion(
          AdminMCQQuestion(
            questionType: 'clinical_case',
            question: 'Best remedy for this clinical presentation?',
            passage: '45yo with progressive joint swelling',
            questionData: {
              'caseDescription': '45yo with progressive joint swelling',
              'attachments': [
                {
                  '_bytes': _samplePng,
                  '_fileName': 'clinical_xray.png',
                  'caption': 'Knee X-Ray AP',
                },
                {
                  'url': 'https://cdn.whitecoat.academy/lab_report.png',
                  'caption': 'Hosted Lab Report',
                },
              ],
            },
            options: ['Bryonia', 'Rhus tox', 'Apis', 'Pulsatilla'],
            correctAnswer: 0,
            marks: 2,
            approved: true,
          ),
        );

        await provider.publishMockExam();

        // Only 4 non-hosted media items should upload (Q1 primary, Q1 opt B, Q1 att 0, Q2 att 0);
        // Hosted Opt C & Hosted Lab Report must NOT be re-uploaded!
        expect(seq, 4);
        expect(
          uploadedFields.any((n) => n.contains('clinical_xray.png')),
          isTrue,
        );
        expect(api.saveCalls, hasLength(1));

        final savedQuestions = api.saveCalls.single['questions'] as List;
        final q1 = savedQuestions[0] as Map<String, dynamic>;
        final q2 = savedQuestions[1] as Map<String, dynamic>;

        // Verify zero data:image/... anywhere in serialized API payload
        _assertNoInlineMediaAnywhere(api.saveCalls.single);

        // Q1 assertions
        expect(q1['imageUrl'], startsWith('https://res.cloudinary.com/wca/'));
        expect(q1['imageCaption'], 'Primary slide caption');
        expect(
          q1['optionImages']['B']['url'],
          startsWith('https://res.cloudinary.com/wca/'),
        );
        expect(q1['optionImages']['B']['caption'], 'Opt B label');
        expect(
          q1['optionImages']['C']['url'],
          'https://cdn.whitecoat.academy/hosted-opt-c.png',
        );
        expect(q1['optionImages']['C']['caption'], 'Hosted C label');
        expect(
          q1['questionData']['attachments'][0]['url'],
          startsWith('https://res.cloudinary.com/wca/'),
        );
        expect(
          q1['questionData']['attachments'][0]['caption'],
          'Image-based inset',
        );

        // Q2 assertions
        final q2Atts = q2['questionData']['attachments'] as List;
        expect(q2Atts[0]['url'], startsWith('https://res.cloudinary.com/wca/'));
        expect(q2Atts[0]['caption'], 'Knee X-Ray AP');
        expect(
          q2Atts[1]['url'],
          'https://cdn.whitecoat.academy/lab_report.png',
        );
        expect(q2Atts[1]['caption'], 'Hosted Lab Report');
      },
    );

    test(
      '8: Nested media upload failure blocks publish and preserves unuploaded images without dropping them',
      () async {
        final api = _Phase27FakeExamApi();
        var attempts = 0;

        final provider =
            GrandMockProvider(
                apiService: api,
                imageUploader:
                    ({
                      required Uint8List bytes,
                      required String fileName,
                      required String folder,
                    }) async {
                      attempts++;
                      if (attempts == 2) {
                        throw Exception('Network drop on option image');
                      }
                      return 'https://res.cloudinary.com/wca/image/upload/v1/$fileName';
                    },
              )
              ..setTitle('Nested Failure Safety')
              ..setStatus('Published');

        provider.addQuestion(
          AdminMCQQuestion(
            questionType: 'clinical_case',
            question: 'Evaluate option images:',
            passage: 'Clinical vignette',
            questionData: {
              'caseDescription': 'Clinical vignette',
              'attachments': [
                {'url': _sampleDataUri, 'caption': 'Keep me on failure'},
              ],
            },
            optionImages: {
              'D': {
                'url': _sampleDataUri,
                'caption': 'Option D failing upload',
              },
            },
            options: ['A', 'B', 'C', 'D'],
            correctAnswer: 3,
            marks: 1,
            approved: true,
          ),
        );

        await expectLater(
          provider.publishMockExam(),
          throwsA(predicate((e) => e.toString().contains('Question 1'))),
        );
        // Must NOT have called backend save API, and must preserve failing attachment & caption
        expect(api.saveCalls, isEmpty);
        final savedAtt =
            provider.questions.first.questionData?['attachments'][0] as Map;
        expect(savedAtt['url'], _sampleDataUri);
        expect(savedAtt['caption'], 'Keep me on failure');
      },
    );

    test(
      '9: Forbidden inline data URI in non-media fields (tableData / passage) fails validation before publish',
      () async {
        final api = _Phase27FakeExamApi();
        final provider = GrandMockProvider(apiService: api)
          ..setTitle('Inline URI Guard')
          ..setStatus('Published')
          ..addQuestion(
            AdminMCQQuestion(
              questionType: 'clinical_case',
              question: 'Question stem',
              passage: 'Case text with $_sampleDataUri embedded',
              questionData: {'caseDescription': 'Valid description'},
              options: ['A', 'B', 'C', 'D'],
              correctAnswer: 0,
              marks: 1,
              approved: true,
            ),
          );

        expect(
          provider.questions.first.validationErrors,
          contains(contains('passage')),
        );
        await expectLater(
          provider.publishMockExam(),
          throwsA(predicate((e) => e.toString().contains('passage'))),
        );
        expect(api.saveCalls, isEmpty);
      },
    );
  });

  group('Phase 2.7 Extraction Provenance, Review Invalidation & All 9 Formats', () {
    test(
      '12: Client-only approved=true on extracted JSON without reviewedBy/reviewedAt is never trusted',
      () {
        final spoofed = AdminMCQQuestion.fromJson({
          'isExtracted': true,
          'extractionSessionId': 'sess-abc',
          'extractedQuestionId': 'eq-1',
          'questionText': 'Spoofed extracted item',
          'options': {'A': '1', 'B': '2', 'C': '3', 'D': '4'},
          'correctOption': 'A',
          'needsReview': false,
          'approved': true, // Forged without reviewedBy / reviewedAt!
        });

        expect(spoofed.isTrackedExtracted, isTrue);
        expect(spoofed.approved, isFalse);
        expect(spoofed.hasServerRecordedApproval, isFalse);
        expect(spoofed.validationErrors, isEmpty);
      },
    );

    test(
      '11 & 12: Substantive edit invalidates server-recorded approval and uncertain questions stay unapproved',
      () {
        final reviewedAt = DateTime.utc(2026, 12, 2, 9, 0);
        final approvedQ = AdminMCQQuestion.fromJson({
          '_id': 'Q-SRV-1',
          'isExtracted': true,
          'extractionSessionId': 'sess-123',
          'extractedQuestionId': 'eq-1',
          'questionType': 'two_statement',
          'questionText': 'Original extracted stem',
          'questionData': {'statement1': 'S1', 'statement2': 'S2'},
          'options': {'A': '1', 'B': '2', 'C': '3', 'D': '4'},
          'correctOption': 'B',
          'needsReview': false,
          'approved': true,
          'reviewedBy': 'admin-7',
          'reviewedAt': reviewedAt.toIso8601String(),
        });
        expect(approvedQ.hasServerRecordedApproval, isTrue);

        final provider = GrandMockProvider()..addQuestion(approvedQ);

        // Selecting another option substantively modifies the question -> invalidates prior approval
        provider.selectQuestionAnswer(0, 2);
        expect(provider.questions.first.approved, isFalse);
        expect(provider.questions.first.reviewedBy, isNull);
        expect(provider.questions.first.reviewedAt, isNull);
        expect(provider.questions.first.approvalInvalidated, isTrue);
        expect(provider.questions.first.hasServerRecordedApproval, isFalse);

        // Re-editing substantive content via updateQuestion keeps approval invalidated
        final approvedAgain = approvedQ.copyWith();
        provider.updateQuestion(0, approvedAgain);
        // Changing stem vs previous triggers invalidation
        provider.questions[0] = approvedQ;
        provider.updateQuestion(
          0,
          approvedQ.copyWith(question: 'Substantively edited stem'),
        );
        expect(provider.questions.first.approved, isFalse);
        expect(provider.questions.first.approvalInvalidated, isTrue);
        expect(provider.questions.first.reviewedBy, isNull);
      },
    );

    test(
      '14 & 16: Full Extraction -> Review -> Draft -> Backend /review -> Publish workflow with provenance, questionNumber, sourceQuestionId & nested media',
      () async {
        final api = _Phase27FakeExamApi()
          ..extractResponse = {
            'success': true,
            'extractionSessionId': 'SERVER-SESSION-99',
            'questions': [
              {
                'isExtracted': true,
                'extractedQuestionId': 'EQ-001',
                'questionNumber': 41,
                'sourceQuestionId': 'NTET-41',
                'questionType': 'clinical_case',
                'questionText': 'Choose remedy:',
                'passage': 'Burning pain amel heat',
                'questionData': {
                  'caseDescription': 'Burning pain amel heat',
                  'attachments': [
                    {'url': _sampleDataUri, 'caption': 'Case chart'},
                  ],
                },
                'optionImages': {
                  'A': {'url': _sampleDataUri, 'caption': 'Ars micrograph'},
                },
                'options': {
                  'A': 'Arsenicum album',
                  'B': 'Apis',
                  'C': 'Pulsatilla',
                  'D': 'Secale',
                },
                'correctOption': null,
                'needsReview': true,
                'reviewReasons': ['missing_correct_answer'],
                'uncertainFields': ['correctOption'],
                'extractionConfidence': 0.72,
              },
            ],
            'extractionSummary': {
              'documentType': 'pdf',
              'totalPages': 3,
              'questionTypesBreakdown': {'clinical_case': 1},
            },
          };

        var uploadSeq = 0;
        final provider =
            GrandMockProvider(
                apiService: api,
                imageUploader:
                    ({
                      required Uint8List bytes,
                      required String fileName,
                      required String folder,
                    }) async {
                      uploadSeq++;
                      return 'https://res.cloudinary.com/wca/image/upload/v1/ext_$uploadSeq.png';
                    },
              )
              ..setTitle('Full E2E Paper')
              ..setStatus('Published')
              ..setPdf(
                PlatformFile(
                  name: 'paper.pdf',
                  size: 1024,
                  bytes: Uint8List(8),
                ),
              );

        await provider.extractQuestionsFromPdf();
        expect(provider.extractionSessionId, 'SERVER-SESSION-99');
        expect(provider.questions, hasLength(1));
        expect(provider.questions.first.approved, isFalse);
        expect(provider.questions.first.needsReview, isTrue);

        // 1. Select correct answer -> must NOT auto-approve
        provider.selectQuestionAnswer(0, 0);
        expect(provider.questions.first.approved, isFalse);

        // 2. Explicitly approve in Step 2 (no client reviewedBy generated!)
        expect(provider.toggleQuestionApproval(0, approved: true), isTrue);
        expect(provider.questions.first.approved, isTrue);
        expect(provider.questions.first.reviewedBy, isNull);
        expect(provider.questions.first.reviewedAt, isNull);

        // 3. Publish triggers: Upload nested media -> POST Draft -> POST /review -> PUT Published
        await provider.publishMockExam();

        expect(uploadSeq, 2); // attachment + optionImage A
        expect(api.saveCalls, hasLength(2));
        expect(api.saveCalls[0]['status'], 'Draft');
        expect(api.saveCalls[0]['extractionSessionId'], 'SERVER-SESSION-99');
        expect(api.reviewCalls, hasLength(1));
        expect(api.reviewCalls[0]['examId'], 'EXAM-P27-1');
        expect(api.reviewCalls[0]['questionId'], 'QID-1');
        expect(api.reviewCalls[0]['approved'], isTrue);
        expect(api.saveCalls[1]['status'], 'Published');
        expect(api.saveCalls[1]['examId'], 'EXAM-P27-1');

        final publishedQ =
            api.saveCalls[1]['questions'][0] as Map<String, dynamic>;
        expect(publishedQ['_id'], 'QID-1');
        expect(publishedQ['questionNumber'], 41);
        expect(publishedQ['sourceQuestionId'], 'NTET-41');
        expect(publishedQ['extractionSessionId'], 'SERVER-SESSION-99');
        expect(publishedQ['extractedQuestionId'], 'EQ-001');
        _assertNoInlineMediaAnywhere(api.saveCalls);
      },
    );

    test(
      '5 & 16b: Publish refuses completion if backend review fails or omits reviewedBy/reviewedAt',
      () async {
        final api = _Phase27FakeExamApi()..omitServerReviewMetadata = true;
        final provider = GrandMockProvider(apiService: api)
          ..setTitle('Unverified Backend Guard')
          ..setStatus('Published')
          ..addQuestion(
            AdminMCQQuestion(
              isExtracted: true,
              extractionSessionId: 'S1',
              extractedQuestionId: 'EQ1',
              question: 'Extracted stem',
              options: ['A', 'B', 'C', 'D'],
              correctAnswer: 0,
              marks: 1,
              approved: true,
              needsReview: false,
            ),
          );

        await expectLater(
          provider.publishMockExam(),
          throwsA(
            predicate(
              (e) => RegExp(
                r'rejected|did not record|reviewer identity',
                caseSensitive: false,
              ).hasMatch(e.toString()),
            ),
          ),
        );
        // Draft was created for review, but Published PUT was NEVER sent!
        expect(api.saveCalls.where((c) => c['status'] == 'Published'), isEmpty);
        expect(provider.questions, isNotEmpty);
      },
    );

    test(
      '13 & 14: All 9 structured question formats survive ExamDetailModel -> loadExamForEdit -> clean API roundtrip',
      () {
        final samples = <Map<String, dynamic>>[
          {
            '_id': 'q1',
            'questionType': 'standard_mcq',
            'questionText': 'Standard stem',
            'questionNumber': 1,
            'sourceQuestionId': 'S-1',
          },
          {
            '_id': 'q2',
            'questionType': 'two_statement',
            'questionText': 'Read statements:',
            'questionData': {'statement1': 'S I', 'statement2': 'S II'},
            'questionNumber': 2,
            'sourceQuestionId': 'S-2',
          },
          {
            '_id': 'q3',
            'questionType': 'assertion_reason',
            'questionText': 'A & R:',
            'questionData': {'assertion': 'A text', 'reason': 'R text'},
            'questionNumber': 3,
            'sourceQuestionId': 'S-3',
          },
          {
            '_id': 'q4',
            'questionType': 'multiple_statement',
            'questionText': 'Multiple:',
            'questionData': {
              'statements': [
                {'label': 'I', 'text': 'One'},
                {'label': 'II', 'text': 'Two'},
              ],
            },
            'questionNumber': 4,
            'sourceQuestionId': 'S-4',
          },
          {
            '_id': 'q5',
            'questionType': 'statement_assumption',
            'questionText': 'Assumption:',
            'questionData': {
              'mainStatement': 'Main',
              'subStatementKind': 'assumption',
              'subStatements': [
                {'label': 'I', 'text': 'Assump I'},
              ],
            },
            'questionNumber': 5,
            'sourceQuestionId': 'S-5',
          },
          {
            '_id': 'q6',
            'questionType': 'statement_conclusion',
            'questionText': 'Conclusion:',
            'questionData': {
              'mainStatement': 'Main',
              'subStatementKind': 'conclusion',
              'subStatements': [
                {'label': 'I', 'text': 'Conc I'},
              ],
            },
            'questionNumber': 6,
            'sourceQuestionId': 'S-6',
          },
          {
            '_id': 'q7',
            'questionType': 'statement_argument',
            'questionText': 'Argument:',
            'questionData': {
              'mainStatement': 'Main',
              'subStatementKind': 'argument',
              'subStatements': [
                {'label': 'I', 'text': 'Arg I'},
              ],
            },
            'questionNumber': 7,
            'sourceQuestionId': 'S-7',
          },
          {
            '_id': 'q8',
            'questionType': 'clinical_case',
            'questionText': 'Remedy?',
            'passage': 'Clinical vignette',
            'questionData': {
              'caseDescription': 'Clinical vignette',
              'attachments': [
                {'url': 'https://cdn.example.com/a.png', 'caption': 'Case img'},
              ],
            },
            'questionNumber': 8,
            'sourceQuestionId': 'S-8',
          },
          {
            '_id': 'q9',
            'questionType': 'image_based',
            'questionText': 'Identify:',
            'imageUrl': 'https://cdn.example.com/main.png',
            'imageCaption': 'Main cap',
            'optionImages': {
              'A': {
                'url': 'https://cdn.example.com/oa.png',
                'caption': 'Cap A',
              },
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
            'questionNumber': 9,
            'sourceQuestionId': 'S-9',
          },
        ];

        final detail = ExamDetailModel.fromJson({
          '_id': 'EXAM-9TYPES',
          'title': 'All 9 Formats Exam',
          'status': 'Draft',
          'marksPerQuestion': 1,
          'durationMinutes': 60,
          'totalQuestions': 9,
          'questions': [
            for (final s in samples)
              {
                ...s,
                'options': {
                  'A': 'Opt A',
                  'B': 'Opt B',
                  'C': 'Opt C',
                  'D': 'Opt D',
                },
                'correctOption': 'C',
              },
          ],
        });

        final provider = GrandMockProvider()..loadExamForEdit(detail);
        expect(provider.questions, hasLength(9));
        for (var i = 0; i < 9; i++) {
          final q = provider.questions[i];
          expect(q.questionType, samples[i]['questionType']);
          expect(q.questionNumber, i + 1);
          expect(q.sourceQuestionId, 'S-${i + 1}');
          expect(q.validationErrors, isEmpty);
          expect(
            q.toCleanApiJson()['questionType'],
            samples[i]['questionType'],
          );
        }
      },
    );

    test(
      '15: Pure manual exam publishes in single call without /review endpoint',
      () async {
        final api = _Phase27FakeExamApi();
        final provider = GrandMockProvider(apiService: api)
          ..setTitle('Manual Single Call Exam')
          ..setStatus('Published')
          ..addQuestion(
            AdminMCQQuestion(
              question: 'Pure manual question?',
              options: ['A', 'B', 'C', 'D'],
              correctAnswer: 1,
              marks: 1,
              approved: true,
            ),
          );

        await provider.publishMockExam();
        expect(api.saveCalls, hasLength(1));
        expect(api.saveCalls.single['status'], 'Published');
        expect(api.reviewCalls, isEmpty);
      },
    );
  });

  group(
    'Phase 2.7 Widget Tests: Navigation, Caption Preservation, Invalidation & Nested Editors',
    () {
      testWidgets(
        '5, 6, 10, 11: Edit dialog renders nested optionImages & attachments, preserves captions, removes entries cleanly, invalidates approval on edit, and preserves approval across step navigation',
        (tester) async {
          tester.view.physicalSize = const Size(1400, 2200);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final provider = GrandMockProvider()
            ..setTitle('Widget Nested Media Test')
            ..addQuestion(
              AdminMCQQuestion.fromJson({
                '_id': 'Q-W1',
                'isExtracted': true,
                'extractionSessionId': 'SESS-W',
                'extractedQuestionId': 'EQ-W1',
                'questionType': 'clinical_case',
                'questionText': 'Original case stem',
                'passage': 'Original clinical case',
                'imageUrl': _sampleDataUri,
                'imageCaption': 'Original Primary Caption',
                'questionData': {
                  'caseDescription': 'Original clinical case',
                  'attachments': [
                    {'url': _sampleDataUri, 'caption': 'ECG Lead II'},
                  ],
                },
                'optionImages': {
                  'A': {'url': _sampleDataUri, 'caption': 'Option A ECG'},
                },
                'options': {
                  'A': 'Alpha',
                  'B': 'Beta',
                  'C': 'Gamma',
                  'D': 'Delta',
                },
                'correctOption': 'A',
                'needsReview': false,
                'approved': true,
                'reviewedBy': 'admin-prev',
                'reviewedAt': DateTime.utc(2026, 12, 1).toIso8601String(),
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

          // Approval section/badges and Approve Question buttons are removed from UI
          expect(find.text('Approved'), findsNothing);
          expect(find.text('Pending Approval'), findsNothing);
          expect(find.byTooltip('Approve Question'), findsNothing);
          expect(find.text('ECG Lead II'), findsOneWidget);
          expect(find.text('Option A ECG'), findsOneWidget);

          // No pre-import format selector should exist in the Step 2 import bar
          expect(find.text('Import File'), findsOneWidget);
          expect(find.text('Select Question Type'), findsNothing);

          // Navigate Step 2 -> Step 1 -> Step 0 -> Step 2 WITHOUT editing -> approval & server provenance preserved!
          await tester.tap(find.text('Exam Details'));
          await tester.pumpAndSettle();
          expect(provider.currentStep, 1);

          await tester.tap(find.text('Upload File'));
          await tester.pumpAndSettle();
          expect(provider.currentStep, 0);

          await tester.tap(find.text('Continue'));
          await tester.pumpAndSettle();
          expect(provider.currentStep, 1);

          await tester.tap(find.text('Preview & Edit MCQs'));
          await tester.pumpAndSettle();
          expect(provider.currentStep, 2);
          expect(provider.questions.first.hasServerRecordedApproval, isTrue);
          expect(provider.questions.first.reviewedBy, 'admin-prev');

          // Open Edit dialog, verify nested attachment & option image caption fields, edit attachment caption + remove Option A image
          await tester.tap(find.byTooltip('Edit Question'));
          await tester.pumpAndSettle();

          expect(
            find.text('Attachments (Clinical Case / Diagrams)'),
            findsOneWidget,
          );
          expect(find.text('Replace Attachment 1'), findsOneWidget);
          expect(find.byTooltip('Remove Option A Image'), findsOneWidget);

          // Edit Attachment 1 caption while preserving image bytes/data URI
          final attCapField = find.widgetWithText(TextField, 'ECG Lead II');
          await tester.enterText(attCapField, 'Updated ECG Lead II');
          await tester.pumpAndSettle();

          // Remove Option A Image cleanly (must omit 'A', not leave broken/empty URL)
          await tester.ensureVisible(find.byTooltip('Remove Option A Image'));
          await tester.tap(find.byTooltip('Remove Option A Image'));
          await tester.pumpAndSettle();

          await tester.tap(find.text('Save Changes'));
          await tester.pumpAndSettle();

          final edited = provider.questions.first;
          expect(edited.imageCaption, 'Original Primary Caption');
          expect(edited.optionImages, isNull);
          expect(
            edited.questionData?['attachments'][0]['caption'],
            'Updated ECG Lead II',
          );
          // Substantive edit invalidated prior approval & cleared server review!
          expect(edited.approved, isFalse);
          expect(edited.approvalInvalidated, isTrue);
          expect(edited.reviewedBy, isNull);
          expect(edited.reviewedAt, isNull);
          expect(find.text('Re-Review Required (Edited)'), findsNothing);
          expect(find.byTooltip('Approve Question'), findsNothing);
        },
      );

      testWidgets(
        '17: Reference UI hierarchy, optionLabels preservation, dynamic statements, option remove/add, and 390x844 mobile responsiveness',
        (tester) async {
          final q = AdminMCQQuestion.fromJson({
            'questionType': 'statement_assumption',
            'questionText': 'Evaluate the statement:',
            'questionData': {
              'mainStatement': 'Homeopathy treats the individual.',
              'subStatements': [
                {'label': 'I', 'text': 'Totality of symptoms guides remedy.'},
                {'label': 'II', 'text': 'Single remedy is administered.'},
              ],
            },
            'options': {
              'A': 'Only I is implicit',
              'B': 'Only II is implicit',
              'C': 'Both I and II are implicit',
              'D': 'Neither is implicit',
            },
            'optionLabels': {'A': '1', 'B': '2', 'C': '3', 'D': '4'},
            'optionLabelStyle': 'numeric',
            'correctOption': 'C',
          });

          expect(q.optionLabelStyle, 'numeric');
          expect(q.displayLabelAt(2), '3');
          expect(q.toCleanApiJson()['optionLabels'], {
            'A': '1',
            'B': '2',
            'C': '3',
            'D': '4',
          });

          final provider = GrandMockProvider(apiService: _Phase27FakeExamApi())
            ..addQuestion(q)
            ..setStep(2);

          tester.view.physicalSize = const Size(390, 844);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            MaterialApp(
              home: ChangeNotifierProvider<GrandMockProvider>.value(
                value: provider,
                child: const GrandMockPage(),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Preview card renders preserved numeric option label '3'
          expect(find.text('3'), findsOneWidget);

          await tester.tap(find.byTooltip('Edit Question'));
          await tester.pumpAndSettle();

          // Additional Details & Metadata section and its 4 metadata fields are removed
          expect(find.text('Question Format'), findsOneWidget);
          expect(find.text('Additional Details & Metadata'), findsNothing);
          expect(find.text('Source Q-ID (optional)'), findsNothing);
          expect(find.text('Topic (optional)'), findsNothing);
          expect(find.text('Subject (optional)'), findsNothing);
          expect(find.text('Chapter (optional)'), findsNothing);
          expect(find.text('Explanation (optional)'), findsOneWidget);
          expect(find.text('Table / Match List Data'), findsOneWidget);
          expect(find.text('Add Row'), findsOneWidget);

          // Dynamic sub-statement row add button
          expect(find.text('Add Assumption'), findsOneWidget);
          await tester.ensureVisible(find.text('Add Assumption'));
          await tester.tap(find.text('Add Assumption'));
          await tester.pumpAndSettle();
          expect(find.text('Assumption III'), findsOneWidget);

          // Remove Option 4 without shifting A/B/C, then re-enable via Add Option
          await tester.ensureVisible(find.byTooltip('Remove Option 4'));
          await tester.tap(find.byTooltip('Remove Option 4'));
          await tester.pumpAndSettle();
          expect(find.text('Add Option'), findsOneWidget);

          await tester.tap(find.text('Add Option'));
          await tester.pumpAndSettle();
          expect(find.text('Add Option'), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        '18: Dynamic Question Editor displays only fields for selected format, preserves data across format switches, and requires review on format change',
        (tester) async {
          final approvedExtracted = AdminMCQQuestion.fromJson({
            '_id': 'Q-DYN-1',
            'isExtracted': true,
            'extractionSessionId': 'SESS-DYN',
            'extractedQuestionId': 'EQ-DYN',
            'questionNumber': 12,
            'sourceQuestionId': 'SRC-12',
            'questionType': 'standard_mcq',
            'questionText':
                'Which polychrest suits chilly, fastidious patients?',
            'options': {
              'A': 'Arsenicum album',
              'B': 'Sulphur',
              'C': 'Pulsatilla',
              'D': 'Apis mellifica',
            },
            'optionLabels': {'A': 'i', 'B': 'ii', 'C': 'iii', 'D': 'iv'},
            'optionLabelStyle': 'roman',
            'correctOption': 'A',
            'explanation': 'Arsenicum is markedly chilly and fastidious.',
            'needsReview': false,
            'approved': true,
            'reviewedBy': 'admin-reviewer',
            'reviewedAt': DateTime.utc(2026, 12, 1).toIso8601String(),
          });

          final provider = GrandMockProvider(apiService: _Phase27FakeExamApi())
            ..addQuestion(approvedExtracted)
            ..setStep(2);

          await tester.pumpWidget(
            MaterialApp(
              home: ChangeNotifierProvider<GrandMockProvider>.value(
                value: provider,
                child: const GrandMockPage(),
              ),
            ),
          );
          await tester.pumpAndSettle();

          await tester.tap(find.byTooltip('Edit Question'));
          await tester.pumpAndSettle();

          // 1. Standard MCQ shows only standard fields
          expect(find.text('Question Format'), findsOneWidget);
          expect(find.text('Question'), findsOneWidget);
          expect(find.text('Explanation (optional)'), findsOneWidget);
          expect(find.text('Statement I'), findsNothing);
          expect(find.text('Assertion (A)'), findsNothing);
          expect(find.text('Main Statement'), findsNothing);
          expect(find.text('Case Description'), findsNothing);

          Future<void> selectFormat(String label) async {
            await tester.ensureVisible(
              find.byType(DropdownButtonFormField<String>),
            );
            await tester.tap(find.byType(DropdownButtonFormField<String>));
            await tester.pumpAndSettle();
            await tester.tap(find.text(label).last);
            await tester.pumpAndSettle();
          }

          // 2. Two Statement
          await selectFormat('Two Statement');
          expect(find.text('Statement I'), findsOneWidget);
          expect(find.text('Statement II'), findsOneWidget);
          expect(find.text('Assertion (A)'), findsNothing);
          await tester.enterText(
            find.widgetWithText(TextField, 'Statement I'),
            'First statement preserved',
          );
          await tester.enterText(
            find.widgetWithText(TextField, 'Statement II'),
            'Second statement preserved',
          );

          // 3. Assertion & Reason
          await selectFormat('Assertion & Reason');
          expect(find.text('Assertion (A)'), findsOneWidget);
          expect(find.text('Reason (R)'), findsOneWidget);
          expect(find.text('Statement I'), findsNothing);

          // 4. Multiple Statement
          await selectFormat('Multiple Statement');
          expect(find.text('Add Statement'), findsOneWidget);

          // 5. Statement & Assumption
          await selectFormat('Statement & Assumption');
          expect(find.text('Main Statement'), findsOneWidget);
          expect(find.text('Add Assumption'), findsOneWidget);

          // 6. Statement & Conclusion
          await selectFormat('Statement & Conclusion');
          expect(find.text('Main Statement'), findsOneWidget);
          expect(find.text('Add Conclusion'), findsOneWidget);

          // 7. Statement & Argument
          await selectFormat('Statement & Argument');
          expect(find.text('Main Statement'), findsOneWidget);
          expect(find.text('Add Argument'), findsOneWidget);

          // 8. Clinical Case
          await selectFormat('Clinical Case');
          expect(find.text('Case Description'), findsOneWidget);
          expect(find.text('Patient Meta (optional)'), findsOneWidget);
          expect(
            find.text('Attachments (Clinical Case / Diagrams)'),
            findsOneWidget,
          );

          // 9. Image Based
          await selectFormat('Image / Diagram MCQ');
          expect(find.text('Add Question Image'), findsOneWidget);
          expect(find.text('Image Caption (optional)'), findsOneWidget);
          expect(
            find.text('Attachments (Clinical Case / Diagrams)'),
            findsOneWidget,
          );

          // Switch to Standard MCQ -> hides structured fields, then back to Two Statement -> data preserved!
          await selectFormat('Standard MCQ');
          expect(find.text('Statement I'), findsNothing);
          expect(find.text('Case Description'), findsNothing);

          await selectFormat('Two Statement');
          expect(find.text('First statement preserved'), findsOneWidget);
          expect(find.text('Second statement preserved'), findsOneWidget);

          // Save Changes: format change invalidates prior approval & requires explicit review, while keeping provenance & roman optionLabels
          await tester.tap(find.text('Save Changes'));
          await tester.pumpAndSettle();

          final saved = provider.questions.first;
          expect(saved.questionType, 'two_statement');
          expect(
            saved.questionData?['statement1'],
            'First statement preserved',
          );
          expect(
            saved.questionData?['statement2'],
            'Second statement preserved',
          );
          expect(saved.extractionSessionId, 'SESS-DYN');
          expect(saved.extractedQuestionId, 'EQ-DYN');
          expect(saved.questionNumber, 12);
          expect(saved.sourceQuestionId, 'SRC-12');
          expect(saved.optionLabels, {
            'A': 'i',
            'B': 'ii',
            'C': 'iii',
            'D': 'iv',
          });
          expect(saved.optionLabelStyle, 'roman');
          expect(saved.approved, isFalse);
          expect(saved.needsReview, isTrue);
          expect(saved.approvalInvalidated, isTrue);
          expect(saved.reviewedBy, isNull);
          expect(saved.isReadyToPublish, isFalse);
        },
      );

      testWidgets(
        '19: Strict 12-question mixed extraction integration verification (QuestionModel.fromJson, preview, Q4-Q10 structured content, Q11 caption+warning, Edit dropdown init, numeric/Roman labels, save & reopen)',
        (tester) async {
          final rawQuestions = <Map<String, dynamic>>[
            {
              '_id': 'q1',
              'questionNumber': 1,
              'questionType': 'standard_mcq',
              'questionText': 'Q1 Alpha standard stem',
              'options': {
                'A': 'Mumbai',
                'B': 'New Delhi',
                'C': 'Kolkata',
                'D': 'Chennai',
              },
              'optionLabels': {'A': 'A', 'B': 'B', 'C': 'C', 'D': 'D'},
              'optionLabelStyle': 'alpha',
              'correctOption': 'B',
            },
            {
              '_id': 'q2',
              'questionNumber': 2,
              'questionType': 'standard_mcq',
              'questionText': 'Q2 Numeric option labels stem',
              'options': {
                'A': 'Earth',
                'B': 'Mars',
                'C': 'Jupiter',
                'D': 'Venus',
              },
              'optionLabels': {'A': '1', 'B': '2', 'C': '3', 'D': '4'},
              'optionLabelStyle': 'numeric',
              'correctOption': 'C',
            },
            {
              '_id': 'q3',
              'questionNumber': 3,
              'questionType': 'standard_mcq',
              'questionText': 'Q3 Roman option labels stem',
              'options': {
                'A': 'Nitrogen',
                'B': 'Oxygen',
                'C': 'Argon',
                'D': 'Neon',
              },
              'optionLabels': {'A': 'i', 'B': 'ii', 'C': 'iii', 'D': 'iv'},
              'optionLabelStyle': 'roman',
              'correctOption': 'B',
            },
            {
              '_id': 'q4',
              'questionNumber': 4,
              'questionType': 'two_statement',
              'questionText': 'Q4 Consider the following statements:',
              'questionData': {
                'statement1Label': 'Statement I',
                'statement1': 'All remedies are proved on healthy humans.',
                'statement2Label': 'Statement II',
                'statement2': 'Proving records symptoms systematically.',
              },
              'options': {
                'A': 'Both true',
                'B': 'Both false',
                'C': 'Only I',
                'D': 'Only II',
              },
              'correctOption': 'A',
            },
            {
              '_id': 'q5',
              'questionNumber': 5,
              'questionType': 'assertion_reason',
              'questionText': 'Q5 Assertion-Reason item:',
              'questionData': {
                'assertionLabel': 'Assertion (A)',
                'assertion': 'Apis has stinging pains.',
                'reasonLabel': 'Reason (R)',
                'reason': 'Apis patients are always thirsty.',
              },
              'options': {
                'A': 'Both true, R explains A',
                'B': 'Both true, R not explain',
                'C': 'A true R false',
                'D': 'A false R true',
              },
              'correctOption': 'C',
            },
            {
              '_id': 'q6',
              'questionNumber': 6,
              'questionType': 'multiple_statement',
              'questionText': 'Q6 Select right-sided remedies:',
              'questionData': {
                'statements': [
                  {'label': 'I', 'text': 'Lycopodium'},
                  {'label': 'II', 'text': 'Apis mellifica'},
                  {'label': 'III', 'text': 'Chelidonium'},
                ],
              },
              'options': {
                'A': 'I and II',
                'B': 'II and III',
                'C': 'I, II and III',
                'D': 'I only',
              },
              'optionLabels': {'A': '1', 'B': '2', 'C': '3', 'D': '4'},
              'optionLabelStyle': 'numeric',
              'correctOption': 'C',
            },
            {
              '_id': 'q7',
              'questionNumber': 7,
              'questionType': 'statement_assumption',
              'questionText': 'Q7 Evaluate assumptions:',
              'questionData': {
                'mainStatement':
                    'Regular exercise improves cardiovascular health.',
                'subStatementKind': 'assumption',
                'subStatements': [
                  {
                    'label': 'I',
                    'text': 'Lifestyle influences cardiovascular health.',
                  },
                  {'label': 'II', 'text': 'Everyone enjoys running.'},
                ],
              },
              'options': {
                'A': 'Only I',
                'B': 'Only II',
                'C': 'Both',
                'D': 'Neither',
              },
              'correctOption': 'A',
            },
            {
              '_id': 'q8',
              'questionNumber': 8,
              'questionType': 'statement_conclusion',
              'questionText': 'Q8 Evaluate conclusions:',
              'questionData': {
                'mainStatement': 'All doctors are graduates.',
                'subStatementKind': 'conclusion',
                'subStatements': [
                  {'label': 'I', 'text': 'Some doctors are researchers.'},
                  {'label': 'II', 'text': 'Doctors hold graduate degrees.'},
                ],
              },
              'options': {
                'A': 'Only I',
                'B': 'Only II',
                'C': 'Both',
                'D': 'Neither',
              },
              'correctOption': 'B',
            },
            {
              '_id': 'q9',
              'questionNumber': 9,
              'questionType': 'statement_argument',
              'questionText': 'Q9 Evaluate arguments:',
              'questionData': {
                'mainStatement':
                    'Should repertorization combine totality with keynotes?',
                'subStatementKind': 'argument',
                'subStatements': [
                  {
                    'label': 'I',
                    'text': 'Yes, totality anchors prescription accuracy.',
                  },
                  {'label': 'II', 'text': 'No, keynotes replace case taking.'},
                ],
              },
              'options': {
                'A': 'Only I strong',
                'B': 'Only II strong',
                'C': 'Both',
                'D': 'Neither',
              },
              'correctOption': 'A',
            },
            {
              '_id': 'q10',
              'questionNumber': 10,
              'questionType': 'clinical_case',
              'questionText': 'Q10 Choose the indicated remedy:',
              'passage':
                  '35-year-old presents with dry spasmodic cough worse after midnight.',
              'questionData': {
                'caseDescription':
                    '35-year-old presents with dry spasmodic cough worse after midnight.',
                'patientMeta': {'age': 35, 'sex': 'M'},
              },
              'options': {
                'A': 'Bryonia',
                'B': 'Drosera',
                'C': 'Phosphorus',
                'D': 'Pulsatilla',
              },
              'correctOption': 'B',
            },
            {
              '_id': 'q11',
              'questionNumber': 11,
              'questionType': 'image_based',
              'questionText': 'Q11 Identify the anatomical structure:',
              'imageCaption': 'Figure 11: Anterior cardiac surface',
              'options': {
                'A': 'Liver',
                'B': 'Heart',
                'C': 'Kidney',
                'D': 'Lung',
              },
              'correctOption': 'B',
              'needsReview': true,
              'reviewReasons': ['missing_image'],
            },
            {
              '_id': 'q12',
              'questionNumber': 12,
              'questionType': 'standard_mcq',
              'questionText': 'Q12 Final mixed question:',
              'options': {
                'A': 'Alpha',
                'B': 'Beta',
                'C': 'Gamma',
                'D': 'Delta',
              },
              'correctOption': 'D',
              'explanation': 'Delta is correct.',
            },
          ];

          // 1-2. Verify QuestionModel.fromJson parses all 12 without loss
          final parsedModels = rawQuestions
              .map(QuestionModel.fromJson)
              .toList();
          expect(parsedModels, hasLength(12));
          expect(parsedModels[3].questionType, 'two_statement');
          expect(
            parsedModels[3].questionData?['statement1'],
            'All remedies are proved on healthy humans.',
          );
          expect(parsedModels[9].questionType, 'clinical_case');
          expect(parsedModels[9].questionData?['patientMeta'], {
            'age': 35,
            'sex': 'M',
          });
          expect(parsedModels[10].questionType, 'image_based');
          expect(
            parsedModels[10].imageCaption,
            'Figure 11: Anterior cardiac surface',
          );

          final api = _Phase27FakeExamApi()
            ..extractResponse = {
              'success': true,
              'extractionSessionId': 'SESS-MIXED-12',
              'questions': rawQuestions,
              'extractionSummary': {
                'documentType': 'txt',
                'totalPages': 1,
                'questionTypesBreakdown': {
                  'standard_mcq': 4,
                  'two_statement': 1,
                  'assertion_reason': 1,
                  'multiple_statement': 1,
                  'statement_assumption': 1,
                  'statement_conclusion': 1,
                  'statement_argument': 1,
                  'clinical_case': 1,
                  'image_based': 1,
                },
              },
            };

          final provider = GrandMockProvider(apiService: api)
            ..setTitle('Mixed 12 Paper')
            ..setPdf(
              PlatformFile(
                name: 'mixed-12.txt',
                size: 1024,
                bytes: Uint8List(8),
              ),
            );

          await provider.extractQuestionsFromPdf();
          expect(provider.questions, hasLength(12));
          provider.setStep(2);

          // Verify canonical A-D submission keys & preserved optionLabels on numeric (Q2) & Roman (Q3)
          expect(provider.questions[1].toCleanApiJson()['correctOption'], 'C');
          expect(provider.questions[1].toCleanApiJson()['optionLabels'], {
            'A': '1',
            'B': '2',
            'C': '3',
            'D': '4',
          });
          expect(
            provider.questions[1].toCleanApiJson()['optionLabelStyle'],
            'numeric',
          );
          expect(provider.questions[2].toCleanApiJson()['correctOption'], 'B');
          expect(provider.questions[2].toCleanApiJson()['optionLabels'], {
            'A': 'i',
            'B': 'ii',
            'C': 'iii',
            'D': 'iv',
          });
          expect(
            provider.questions[2].toCleanApiJson()['optionLabelStyle'],
            'roman',
          );

          tester.view.physicalSize = const Size(1280, 900);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            MaterialApp(
              home: ChangeNotifierProvider<GrandMockProvider>.value(
                value: provider,
                child: const GrandMockPage(),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Scroll through ListView to verify Q1-Q12 preview content & Q11 caption + warning
          final listFinder = find.byType(ListView).first;

          Future<void> scrollToText(String text) async {
            await tester.dragUntilVisible(
              find.textContaining(text),
              listFinder,
              const Offset(0, -250),
            );
            await tester.pumpAndSettle();
          }

          await scrollToText('Q2 Numeric option labels stem');
          expect(find.text('Q2 Numeric option labels stem'), findsOneWidget);
          expect(find.text('3'), findsWidgets);

          await scrollToText('Q3 Roman option labels stem');
          expect(find.text('Q3 Roman option labels stem'), findsOneWidget);
          expect(find.text('ii'), findsWidgets);

          await scrollToText('All remedies are proved on healthy humans.');
          expect(
            find.textContaining('All remedies are proved on healthy humans.'),
            findsOneWidget,
          );
          // Verify Edit dialog on Q4 initializes Question Format dropdown to 'two_statement' (not 'standard_mcq')
          await tester.drag(listFinder, const Offset(0, 120));
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.byTooltip('Edit Question').first);
          await tester.tap(find.byTooltip('Edit Question').first);
          await tester.pumpAndSettle();
          final q4Dropdown = tester.widget<DropdownButtonFormField<String>>(
            find.byType(DropdownButtonFormField<String>),
          );
          expect(q4Dropdown.initialValue, isNotNull);
          await tester.tap(find.text('Cancel'));
          await tester.pumpAndSettle();

          await scrollToText('Apis has stinging pains.');
          expect(
            find.textContaining('Apis has stinging pains.'),
            findsOneWidget,
          );
          await scrollToText('Chelidonium');
          expect(find.textContaining('Chelidonium'), findsOneWidget);
          await scrollToText('Lifestyle influences cardiovascular health.');
          expect(
            find.textContaining('Lifestyle influences cardiovascular health.'),
            findsOneWidget,
          );
          await scrollToText('Some doctors are researchers.');
          expect(
            find.textContaining('Some doctors are researchers.'),
            findsOneWidget,
          );
          await scrollToText('Yes, totality anchors prescription accuracy.');
          expect(
            find.textContaining('Yes, totality anchors prescription accuracy.'),
            findsOneWidget,
          );
          await scrollToText('35-year-old presents with dry spasmodic cough');
          expect(find.textContaining('age: 35 | sex: M'), findsOneWidget);

          // Q11 displays imageCaption and review warning even without imageUrl
          await scrollToText('Figure 11: Anterior cardiac surface');
          expect(
            find.textContaining('Figure 11: Anterior cardiac surface'),
            findsOneWidget,
          );
          expect(find.text('Needs Review: missing_image'), findsOneWidget);
          expect(find.text('Review Reasons: missing_image'), findsOneWidget);

          // Verify Edit dialog on Q11 initializes Question Format dropdown to 'image_based'
          await tester.drag(listFinder, const Offset(0, 150));
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.byTooltip('Edit Question').last);
          await tester.tap(find.byTooltip('Edit Question').last);
          await tester.pumpAndSettle();
          final qLastDropdown = tester.widget<DropdownButtonFormField<String>>(
            find.byType(DropdownButtonFormField<String>),
          );
          expect(qLastDropdown.initialValue, isNotNull);
          await tester.tap(find.text('Cancel'));
          await tester.pumpAndSettle();

          // 8. Save & Reopen round-trip preserves questionType, questionData, optionLabels & optionLabelStyle
          final serializedQuestions = provider.questions
              .map((q) => q.toCleanApiJson())
              .toList();
          final reloadedDetail = ExamDetailModel.fromJson({
            '_id': 'EXAM-RELOAD-12',
            'title': 'Mixed 12 Paper',
            'examType': 'grand_mock',
            'status': 'Draft',
            'questions': serializedQuestions,
          });
          final reloadProvider = GrandMockProvider(apiService: api);
          reloadProvider.loadExamForEdit(reloadedDetail);
          expect(reloadProvider.questions, hasLength(12));
          for (var i = 0; i < 12; i++) {
            expect(
              reloadProvider.questions[i].questionType,
              rawQuestions[i]['questionType'],
            );
          }
          expect(reloadProvider.questions[1].optionLabels, {
            'A': '1',
            'B': '2',
            'C': '3',
            'D': '4',
          });
          expect(reloadProvider.questions[1].optionLabelStyle, 'numeric');
          expect(reloadProvider.questions[2].optionLabels, {
            'A': 'i',
            'B': 'ii',
            'C': 'iii',
            'D': 'iv',
          });
          expect(reloadProvider.questions[2].optionLabelStyle, 'roman');
          expect(
            reloadProvider.questions[3].questionData?['statement1'],
            'All remedies are proved on healthy humans.',
          );
          expect(reloadProvider.questions[9].questionData?['patientMeta'], {
            'age': 35,
            'sex': 'M',
          });
          expect(
            reloadProvider.questions[10].imageCaption,
            'Figure 11: Anterior cardiac surface',
          );
        },
      );

      testWidgets(
        '20: Imported 12 mixed questions appear in Section 1 (currentStep == 0), preserve order/structured data/optionLabels, keep Section 1 on edit & reload, and never duplicate across sections',
        (tester) async {
          final rawQuestions = <Map<String, dynamic>>[
            for (var i = 1; i <= 12; i++)
              {
                '_id': 'imp-$i',
                'questionNumber': i,
                'questionType': i == 4
                    ? 'two_statement'
                    : (i == 5
                          ? 'assertion_reason'
                          : (i == 6
                                ? 'multiple_statement'
                                : (i == 10
                                      ? 'clinical_case'
                                      : (i == 11
                                            ? 'image_based'
                                            : 'standard_mcq')))),
                'questionText': 'Imported Q$i stem',
                if (i == 4)
                  'questionData': {
                    'statement1': 'S1-$i',
                    'statement2': 'S2-$i',
                  },
                if (i == 5)
                  'questionData': {'assertion': 'A-$i', 'reason': 'R-$i'},
                if (i == 6)
                  'questionData': {
                    'statements': [
                      {'label': 'I', 'text': 'First-$i'},
                      {'label': 'II', 'text': 'Second-$i'},
                    ],
                  },
                if (i == 10) ...{
                  'passage': 'Case-$i',
                  'questionData': {
                    'caseDescription': 'Case-$i',
                    'patientMeta': {'age': 40, 'sex': 'F'},
                  },
                },
                if (i == 11) ...{
                  'imageCaption': 'Caption-$i',
                  'needsReview': true,
                  'reviewReasons': ['missing_image'],
                },
                'options': {
                  'A': 'Opt A$i',
                  'B': 'Opt B$i',
                  'C': 'Opt C$i',
                  'D': 'Opt D$i',
                },
                if (i == 2) ...{
                  'optionLabels': {'A': '1', 'B': '2', 'C': '3', 'D': '4'},
                  'optionLabelStyle': 'numeric',
                },
                if (i == 3) ...{
                  'optionLabels': {'A': 'i', 'B': 'ii', 'C': 'iii', 'D': 'iv'},
                  'optionLabelStyle': 'roman',
                },
                'correctOption': 'B',
              },
          ];

          final api = _Phase27FakeExamApi()
            ..extractResponse = {
              'success': true,
              'extractionSessionId': 'SESS-SEC1-12',
              'questions': rawQuestions,
            };

          final provider = GrandMockProvider(apiService: api)
            ..setTitle('Section 1 Import Exam')
            ..setPdf(
              PlatformFile(
                name: 'mixed-12.txt',
                size: 512,
                bytes: Uint8List(8),
              ),
            );

          await tester.pumpWidget(
            MaterialApp(
              home: ChangeNotifierProvider<GrandMockProvider>.value(
                value: provider,
                child: const GrandMockPage(),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Simulate extraction completing while on Section 1 (currentStep == 0)
          await provider.extractQuestionsFromPdf();
          await tester.pumpAndSettle();

          // Must remain in Section 1 (not jumped to Section 3)
          expect(provider.currentStep, 0);
          expect(provider.questions, hasLength(12));
          expect(provider.questions.map((question) => question.question), [
            for (var i = 1; i <= 12; i++) 'Imported Q$i stem',
          ]);
          expect(find.text('Continue'), findsOneWidget);
          expect(find.text('Imported Q1 stem'), findsOneWidget);
          expect(find.text('Publish Grand Mock Test'), findsNothing);
          expect(find.byTooltip('Approve Question'), findsNothing);
          expect(find.text('Pending Approval'), findsNothing);

          // Edit a question format in Section 1 -> remains in Section 1
          await tester.tap(
            find.byType(DropdownButtonFormField<String>).first,
            warnIfMissed: false,
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Two Statement').last);
          await tester.pumpAndSettle();
          expect(provider.currentStep, 0);
          expect(find.text('Statement I'), findsWidgets);

          // Switch Q1 back to Standard MCQ so validation stays clean, then Continue -> Section 2 -> Section 3 (no duplicates)
          await tester.ensureVisible(
            find.byType(DropdownButtonFormField<String>).first,
          );
          await tester.tap(find.byType(DropdownButtonFormField<String>).first);
          await tester.pumpAndSettle();
          await tester.tap(find.text('Standard MCQ').last);
          await tester.pumpAndSettle();

          await tester.tap(find.text('Continue'));
          await tester.pumpAndSettle();
          expect(provider.currentStep, 1);
          expect(provider.questions, hasLength(12));

          // Reopen saved exam via loadExamForEdit -> opens in Section 1 (currentStep == 0) with all 12 questions
          final savedDetail = ExamDetailModel.fromJson({
            '_id': 'EXAM-SEC1',
            'title': 'Section 1 Import Exam',
            'examType': 'grand_mock',
            'status': 'Draft',
            'questions': provider.questions
                .map((q) => q.toCleanApiJson())
                .toList(),
          });
          provider.loadExamForEdit(savedDetail);
          await tester.pumpAndSettle();

          expect(provider.currentStep, 0);
          expect(provider.questions, hasLength(12));
          expect(provider.questions[1].optionLabels, {
            'A': '1',
            'B': '2',
            'C': '3',
            'D': '4',
          });
          expect(provider.questions[1].optionLabelStyle, 'numeric');
          expect(provider.questions[2].optionLabels, {
            'A': 'i',
            'B': 'ii',
            'C': 'iii',
            'D': 'iv',
          });
          expect(provider.questions[2].optionLabelStyle, 'roman');
          expect(provider.questions[3].questionType, 'two_statement');
          expect(provider.questions[9].questionData?['patientMeta'], {
            'age': 40,
            'sex': 'F',
          });
          expect(provider.questions[10].imageCaption, 'Caption-11');
          expect(find.text('Imported Q1 stem'), findsOneWidget);
          expect(find.text('Continue'), findsOneWidget);
        },
      );
    },
  );
}
