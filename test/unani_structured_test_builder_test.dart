import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:homeopathy/admin/screens/unani/exams/provider/unani_exam_provider.dart';
import 'package:homeopathy/admin/screens/unani/exams/widgets/unani_mcq_preview.dart';
import 'package:homeopathy/admin/screens/unani/exams/widgets/unani_question_builder.dart';
import 'package:homeopathy/admin/screens/unani/exams/widgets/unani_structured_question_widgets.dart';
import 'package:homeopathy/admin/screens/unani/test_history/models/unani_test_detail_model.dart';
import 'package:homeopathy/admin/service/unani_exam_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _tinyPngBase64 =
    'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+X2ZkAAAAASUVORK5CYII=';

void main() {
  late Directory hiveDir;

  setUpAll(() async {
    hiveDir = Directory.systemTemp.createTempSync('unani_builder_test_');
    Hive.init(hiveDir.path);
    await Hive.openBox('authBox');
  });

  tearDownAll(() async {
    await Hive.close();
    if (hiveDir.existsSync()) {
      hiveDir.deleteSync(recursive: true);
    }
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({'admin_token': 'test-unani-token'});
    UnaniExamService.setAuthToken('test-unani-token');
  });

  tearDown(() {
    UnaniExamService.setAuthToken(null);
  });

  test(
    'All 9 question formats & structured fields round-trip across UnaniMCQQuestion and UnaniTestQuestion',
    () {
      for (int i = 0; i < unaniCanonicalQuestionTypes.length; i++) {
        final type = unaniCanonicalQuestionTypes[i];
        final raw = <String, dynamic>{
          'id': 'uq_$i',
          'questionNumber': i + 1,
          'questionType': type,
          'questionText': 'Question for $type',
          'passage': 'Shared Unani passage $i',
          'questionData': {
            'statement1': 'Stmt 1',
            'statement2': 'Stmt 2',
            'assertion': 'Assertion text',
            'reason': 'Reason text',
            'mainStatement': 'Main stmt',
            'caseDescription': 'Case desc',
            'statements': [
              {'label': 'I', 'text': 'Item I'},
              {'label': 'II', 'text': 'Item II'},
            ],
            'assumptions': [
              {'label': 'I', 'text': 'Assumption I'},
              {'label': 'II', 'text': 'Assumption II'},
            ],
            'conclusions': [
              {'label': 'I', 'text': 'Conclusion I'},
              {'label': 'II', 'text': 'Conclusion II'},
            ],
            'arguments': [
              {'label': 'I', 'text': 'Argument I'},
              {'label': 'II', 'text': 'Argument II'},
            ],
          },
          'tableData': {
            'headers': ['Col A', 'Col B'],
            'rows': [
              ['1', '2'],
            ],
          },
          'imageUrl': 'https://cdn.example.com/q_$i.png',
          'imageCaption': 'Figure $i',
          'optionImages': {'A': 'https://cdn.example.com/opt_a.png'},
          'optionLabels': {'A': '1', 'B': '2', 'C': '3', 'D': '4'},
          'optionLabelStyle': 'numeric',
          'options': {'A': 'Opt A', 'B': 'Opt B', 'C': 'Opt C', 'D': 'Opt D'},
          'correctOption': 'C',
          'explanation': 'Exp $i',
        };

        final q = UnaniMCQQuestion.fromJson(raw);
        expect(q.questionType, type);
        expect(q.questionNumber, i + 1);
        expect(q.passage, 'Shared Unani passage $i');
        expect(q.imageCaption, 'Figure $i');
        expect(q.optionLabels?['A'], '1');
        expect(q.optionLabelStyle, 'numeric');
        expect(q.correctAnswer, 2);

        final apiJson = q.toApiJson();
        expect(apiJson['questionType'], type);
        expect(apiJson['questionNumber'], i + 1);
        expect(apiJson['passage'], 'Shared Unani passage $i');
        expect(apiJson['tableData'], isNotNull);
        expect(apiJson['optionImages'], {'A': 'https://cdn.example.com/opt_a.png'});
        expect(apiJson['optionLabels'], {'A': '1', 'B': '2', 'C': '3', 'D': '4'});
        expect(apiJson['correctOption'], 'C');

        final detailQ = UnaniTestQuestion.fromJson(apiJson);
        expect(detailQ.questionType, type);
        expect(detailQ.questionNumber, i + 1);
        expect(detailQ.passage, 'Shared Unani passage $i');
        expect(detailQ.imageCaption, 'Figure $i');
        expect(detailQ.optionImages?['A'], 'https://cdn.example.com/opt_a.png');
        expect(detailQ.options.first.displayText, '1. Opt A');
      }
    },
  );

  test('Sparse options map preserves A-D indices without shifting', () {
    final q = UnaniMCQQuestion.fromJson({
      'questionText': 'Sparse test',
      'options': {'B': 'Gallbladder', 'D': 'Kidney'},
      'correctOption': 'D',
    });

    expect(q.options[0], '');
    expect(q.options[1], 'Gallbladder');
    expect(q.options[2], '');
    expect(q.options[3], 'Kidney');
    expect(q.correctAnswer, 3);
  });

  test(
    'UnaniExamService.getUnaniExams supports all=true and custom pagination',
    () async {
      final captured = <Uri>[];
      final client = MockClient((request) async {
        captured.add(request.url);
        return http.Response(jsonEncode({'success': true, 'data': []}), 200);
      });

      final service = UnaniExamService(client: client);
      await service.getUnaniExams(all: true);
      await service.getUnaniExams(page: 2, limit: 50, search: 'mizaj');

      expect(captured[0].queryParameters['all'], 'true');
      expect(captured[1].queryParameters['page'], '2');
      expect(captured[1].queryParameters['limit'], '50');
      expect(captured[1].queryParameters['search'], 'mizaj');
    },
  );

  test(
    'UnaniExamService.extractUnaniMcqs handles HTTP 202 async job polling and 15MB limit',
    () async {
      int pollCount = 0;
      final client = MockClient.streaming((request, bodyStream) async {
        if (request.url.path.endsWith('/extract-mcqs')) {
          final body = jsonEncode({
            'success': true,
            'async': true,
            'jobId': 'unani-job-1',
          });
          return http.StreamedResponse(
            Stream.value(utf8.encode(body)),
            202,
            headers: {'content-type': 'application/json'},
          );
        }
        pollCount++;
        final pollBody = pollCount == 1
            ? jsonEncode({'status': 'processing', 'message': 'Parsing...'})
            : jsonEncode({
                'status': 'completed',
                'result': {
                  'success': true,
                  'questions': [
                    {
                      'questionType': 'two_statement',
                      'questionText': 'Evaluate:',
                      'questionData': {'statement1': 'S1', 'statement2': 'S2'},
                      'options': {
                        'A': 'Both',
                        'B': 'Neither',
                        'C': 'Only I',
                        'D': 'Only II',
                      },
                      'correctOption': 'A',
                    },
                  ],
                },
              });
        return http.StreamedResponse(
          Stream.value(utf8.encode(pollBody)),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final service = UnaniExamService(client: client);
      final res = await service.extractUnaniMcqs(
        PlatformFile(
          name: 'unani_paper.docx',
          size: 100,
          bytes: Uint8List.fromList([1, 2, 3]),
        ),
        pollInterval: Duration.zero,
      );

      expect(pollCount, 2);
      expect((res['questions'] as List).length, 1);

      await expectLater(
        service.extractUnaniMcqs(
          PlatformFile(
            name: 'huge.pdf',
            size: UnaniExamService.maxUploadBytes + 1,
          ),
        ),
        throwsA(isA<UnaniExamServiceException>()),
      );
    },
  );

  test(
    'UnaniExamProvider.publishMockExam uploads nested data:image media and blocks publish on failure',
    () async {
      Map<String, dynamic>? postedBody;
      final client = MockClient((request) async {
        postedBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {'_id': 'exam_1', 'title': 'Unani Test', 'questions': []},
          }),
          201,
        );
      });

      int uploadCount = 0;
      final provider = UnaniExamProvider(
        service: UnaniExamService(client: client),
        autoLoad: false,
        imageUploader: ({required bytes, required fileName, folder = ''}) async {
          uploadCount++;
          return 'https://res.cloudinary.com/demo/image/upload/$fileName';
        },
      );

      provider.questions.add(
        UnaniMCQQuestion(
          questionType: 'clinical_case',
          question: 'Identify diagnosis',
          questionData: {
            'caseDescription': 'Patient case',
            'attachments': [
              {'url': _tinyPngBase64, 'caption': 'Tongue'},
            ],
          },
          imageUrl: _tinyPngBase64,
          optionImages: {'A': _tinyPngBase64},
          options: ['Opt A', 'Opt B', 'Opt C', 'Opt D'],
          correctAnswer: 0,
          marks: 4,
        ),
      );

      await provider.publishMockExam();
      expect(uploadCount, 3);
      final qJson = (postedBody!['questions'] as List).first as Map;
      expect(qJson['imageUrl'], startsWith('https://res.cloudinary.com/'));
      expect(
        (qJson['optionImages'] as Map)['A'],
        startsWith('https://res.cloudinary.com/'),
      );
      expect(
        ((qJson['questionData'] as Map)['attachments'] as List).first['url'],
        startsWith('https://res.cloudinary.com/'),
      );

      // Verify upload failure blocks publish instead of swallowing error
      final failingProvider = UnaniExamProvider(
        service: UnaniExamService(client: client),
        autoLoad: false,
        imageUploader: ({required bytes, required fileName, folder = ''}) async {
          throw Exception('Cloudinary down');
        },
      );
      failingProvider.questions.add(
        UnaniMCQQuestion(
          questionType: 'image_based',
          question: 'Identify',
          imageUrl: _tinyPngBase64,
          options: ['A', 'B', 'C', 'D'],
          correctAnswer: 0,
          marks: 4,
        ),
      );
      await expectLater(failingProvider.publishMockExam(), throwsException);
    },
  );

  testWidgets(
    'UnaniQuestionBuilder enforces 4-option cap, shows format fields, and preserves passage',
    (WidgetTester tester) async {
      final provider = UnaniExamProvider(autoLoad: false);
      provider.questions.add(
        UnaniMCQQuestion(
          questionType: 'assertion_reason',
          question: 'Evaluate A and R',
          passage: 'Unani passage',
          questionData: {'assertion': 'A text', 'reason': 'R text'},
          options: ['Opt 1', 'Opt 2', 'Opt 3', 'Opt 4'],
          correctAnswer: 1,
          marks: 4,
        ),
      );

      bool continued = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ChangeNotifierProvider<UnaniExamProvider>.value(
              value: provider,
              child: UnaniQuestionBuilder(onContinue: () => continued = true),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 4-option cap: Add Option button is hidden when 4 options exist
      expect(find.text('Add Option'), findsNothing);
      expect(find.text('Assertion (A)'), findsOneWidget);
      expect(find.text('Reason (R)'), findsOneWidget);

      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      expect(continued, isTrue);
      expect(provider.questions.first.questionType, 'assertion_reason');
      expect(provider.questions.first.passage, 'Unani passage');
    },
  );

  testWidgets(
    'UnaniMcqPreview renders structured question body, tableData, and base64 image',
    (WidgetTester tester) async {
      final provider = UnaniExamProvider(autoLoad: false);
      provider.questions.add(
        UnaniMCQQuestion(
          questionType: 'two_statement',
          question: 'Consider the following statements:',
          questionData: {
            'statement1': 'Mizaj of Dam is Har Ratab.',
            'statement2': 'Mizaj of Balgham is Barid Ratab.',
          },
          tableData: {
            'headers': ['Khilt', 'Mizaj'],
            'rows': [
              ['Dam', 'Har Ratab'],
            ],
          },
          imageUrl: _tinyPngBase64,
          imageCaption: 'Akhlat Chart',
          options: ['Both true', 'Both false', 'Only I', 'Only II'],
          correctAnswer: 0,
          marks: 4,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ChangeNotifierProvider<UnaniExamProvider>.value(
              value: provider,
              child: const UnaniMcqPreview(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Two Statement'), findsOneWidget);
      expect(find.text('Statement I'), findsOneWidget);
      expect(find.text('Mizaj of Dam is Har Ratab.'), findsOneWidget);
      expect(find.text('Akhlat Chart'), findsOneWidget);
      expect(find.text('Khilt'), findsOneWidget);
    },
  );
}
