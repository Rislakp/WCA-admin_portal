import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

import 'package:homeopathy/admin/screens/grandmocktest/exams_screen.dart';
import 'package:homeopathy/admin/screens/grandmocktest/provider/test_provider.dart';
import 'package:homeopathy/core/constants/api_constants.dart';
import 'package:homeopathy/services/exam_browser_upload_transport.dart';
import 'package:homeopathy/services/exam_api_service.dart';

class _FakeBrowserUploadTransport implements BrowserMultipartUploadTransport {
  _FakeBrowserUploadTransport({
    required this.response,
    this.error,
    this.completer,
  });

  final BrowserMultipartUploadResponse response;
  final Object? error;
  final Completer<void>? completer;
  int calls = 0;
  BrowserMultipartUploadRequest? request;

  @override
  Future<BrowserMultipartUploadResponse> send(
    BrowserMultipartUploadRequest uploadRequest, {
    required void Function(BrowserUploadProgress progress) onProgress,
  }) async {
    calls++;
    request = uploadRequest;
    onProgress(const BrowserUploadProgress(loaded: 25, total: 100));
    await completer?.future;
    if (error != null) throw error!;
    onProgress(
      const BrowserUploadProgress(loaded: 100, total: 100, isComplete: true),
    );
    return response;
  }
}

void main() {
  PlatformFile makePdfFile({
    String name = 'ntet_paper.pdf',
    int size = 8881400,
  }) {
    return PlatformFile(
      name: name,
      size: size,
      bytes: Uint8List.fromList(<int>[37, 80, 68, 70, 45, 49, 46, 52]),
    );
  }

  group('ExamApiService HTTP 200 & HTTP 202 Async Extraction', () {
    test(
      'HTTP 200 synchronous extraction returns questions immediately',
      () async {
        final client = MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.path, '/api/exams/extract-mcqs');
          expect(request.headers['Authorization'], 'Bearer test-token');
          return http.Response(
            jsonEncode({
              'success': true,
              'extractionSessionId': 'SESS-200',
              'questions': [
                {
                  '_id': 'Q1',
                  'extractedQuestionId': 'EQ-200-1',
                  'questionNumber': 1,
                  'questionType': 'standard_mcq',
                  'questionText': 'Sync extracted question?',
                  'options': {'A': '1', 'B': '2', 'C': '3', 'D': '4'},
                  'correctOption': 'A',
                },
              ],
            }),
            200,
          );
        });

        final api = ExamApiService(
          httpClient: client,
          tokenProvider: () async => 'test-token',
          pollInterval: Duration.zero,
        );

        final result = await api.extractMcqs(
          makePdfFile(name: 'sync_200.pdf', size: 1024),
        );
        expect(result['success'], isTrue);
        expect(result['extractionSessionId'], 'SESS-200');
        expect((result['questions'] as List).length, 1);
      },
    );

    test(
      'browser transport reports genuine completion progress and preserves multipart authentication',
      () async {
        final transport = _FakeBrowserUploadTransport(
          response: BrowserMultipartUploadResponse(
            statusCode: 200,
            body: jsonEncode({
              'success': true,
              'questions': [
                {
                  'questionNumber': 1,
                  'questionText': 'Browser upload question?',
                  'options': {'A': '1', 'B': '2', 'C': '3', 'D': '4'},
                  'correctOption': 'A',
                },
              ],
            }),
          ),
        );
        final events = <String>[];
        final api = ExamApiService(
          tokenProvider: () async => 'browser-token',
          browserUploadTransport: transport,
          useBrowserUploadTransport: true,
        );

        final result = await api.extractMcqsWithProgress(
          makePdfFile(name: 'browser_progress.pdf'),
          onProgress: (status, percent, message) {
            events.add('$status:$percent:$message');
          },
        );

        expect(transport.calls, 1);
        expect(transport.request?.fieldName, 'document');
        expect(
          transport.request?.headers['Authorization'],
          'Bearer browser-token',
        );
        expect(transport.request?.contentType, 'application/pdf');
        expect(result['success'], isTrue);
        expect(
          events,
          containsAllInOrder([
            'uploading:25:Uploading document (25%)...',
            'uploading:100:Upload complete. Starting extraction...',
          ]),
        );
      },
    );

    test(
      'browser upload failure surfaces without starting extraction polling',
      () async {
        final transport = _FakeBrowserUploadTransport(
          error: Exception('Browser upload was interrupted.'),
          response: const BrowserMultipartUploadResponse(
            statusCode: 200,
            body: '',
          ),
        );
        final api = ExamApiService(
          tokenProvider: () async => 'browser-token',
          browserUploadTransport: transport,
          useBrowserUploadTransport: true,
        );

        await expectLater(
          api.extractMcqsWithProgress(
            makePdfFile(name: 'browser_failure.pdf'),
            onProgress: (_, _, _) {},
          ),
          throwsA(
            predicate((error) => error.toString().contains('interrupted')),
          ),
        );
        expect(transport.calls, 1);
      },
    );

    test(
      'browser HTTP 202 response continues through the existing extraction poller',
      () async {
        const jobId = 'browser-job-202';
        final transport = _FakeBrowserUploadTransport(
          response: BrowserMultipartUploadResponse(
            statusCode: 202,
            body: jsonEncode({
              'success': true,
              'jobId': jobId,
              'progress': {'percent': 5, 'message': 'Queued from browser'},
            }),
          ),
        );
        final client = MockClient((request) async {
          expect(request.method, 'GET');
          expect(request.headers['Authorization'], 'Bearer browser-token');
          return http.Response(
            jsonEncode({
              'success': true,
              'jobId': jobId,
              'status': 'completed',
              'progress': {'percent': 100, 'message': 'Extraction complete'},
              'questions': [
                {
                  'questionNumber': 1,
                  'questionText': 'Queued browser question?',
                  'options': {'A': '1', 'B': '2', 'C': '3', 'D': '4'},
                  'correctOption': 'A',
                },
              ],
            }),
            200,
          );
        });
        final events = <String>[];
        final api = ExamApiService(
          httpClient: client,
          tokenProvider: () async => 'browser-token',
          browserUploadTransport: transport,
          useBrowserUploadTransport: true,
          pollInterval: Duration.zero,
        );

        final result = await api.extractMcqsWithProgress(
          makePdfFile(name: 'browser_202.pdf'),
          onProgress: (status, percent, message) {
            events.add('$status:$percent:$message');
          },
        );

        expect(result['status'], 'completed');
        expect(events, contains('queued:5:Queued from browser'));
        expect(events, contains('completed:100:Extraction complete'));
      },
    );

    test(
      'browser transport requests are deduplicated while an upload is active',
      () async {
        final uploadCompleter = Completer<void>();
        final transport = _FakeBrowserUploadTransport(
          completer: uploadCompleter,
          response: BrowserMultipartUploadResponse(
            statusCode: 200,
            body: jsonEncode({'success': true, 'questions': const []}),
          ),
        );
        final api = ExamApiService(
          tokenProvider: () async => 'browser-token',
          browserUploadTransport: transport,
          useBrowserUploadTransport: true,
        );
        final file = makePdfFile(name: 'browser_duplicate.pdf');

        final first = api.extractMcqsWithProgress(
          file,
          onProgress: (_, _, _) {},
        );
        final second = api.extractMcqsWithProgress(
          file,
          onProgress: (_, _, _) {},
        );
        uploadCompleter.complete();
        await Future.wait([first, second]);
        expect(transport.calls, 1);
      },
    );

    test(
      'HTTP 202 queued response polls until completed and returns full questions without throwing',
      () async {
        const jobId = 'bc5f5d79-96a1-4360-9789-55f74c03cf08';
        int pollCount = 0;
        final progressEvents = <String>[];

        final client = MockClient((request) async {
          if (request.method == 'POST' &&
              request.url.path == '/api/exams/extract-mcqs') {
            return http.Response(
              jsonEncode({
                'success': true,
                'async': true,
                'jobId': jobId,
                'status': 'queued',
                'message': 'Document queued for background extraction.',
              }),
              202,
            );
          }

          if (request.method == 'GET' &&
              request.url.path == '/api/exams/extract-jobs/$jobId') {
            expect(
              request.url.toString(),
              'https://api.whitecoat.academy/api/exams/extract-jobs/$jobId',
            );
            expect(request.url.toString().contains('/api/api/'), isFalse);
            expect(request.headers['Authorization'], 'Bearer test-token');
            pollCount++;
            if (pollCount == 1) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'jobId': jobId,
                  'status': 'processing',
                  'progress': {
                    'stage': 'extracting',
                    'percent': 45,
                    'message': 'Extracting pages 1-20...',
                  },
                }),
                200,
              );
            }
            return http.Response(
              jsonEncode({
                'success': true,
                'jobId': jobId,
                'status': 'completed',
                'progress': {
                  'stage': 'completed',
                  'percent': 100,
                  'message': 'Extraction complete',
                },
                'extractionSessionId': 'SESS-202',
                'questions': [
                  {
                    'extractedQuestionId': 'EQ-1',
                    'questionNumber': 1,
                    'questionType': 'standard_mcq',
                    'questionText': 'Clean async question?',
                    'options': {'A': 'A1', 'B': 'B1', 'C': 'C1', 'D': 'D1'},
                    'correctOption': 'B',
                    'needsReview': false,
                  },
                  {
                    'extractedQuestionId': 'EQ-2',
                    'questionNumber': 2,
                    'questionType': 'two_statement',
                    'questionText': 'Review-flagged async question?',
                    'questionData': {'statement1': 'S1', 'statement2': 'S2'},
                    'options': {'A': 'A2', 'B': 'B2', 'C': 'C2', 'D': 'D2'},
                    'correctOption': null,
                    'needsReview': true,
                    'reviewReasons': ['missing_correct_answer'],
                  },
                ],
              }),
              200,
            );
          }

          return http.Response('Not Found', 404);
        });

        final api = ExamApiService(
          httpClient: client,
          tokenProvider: () async => 'test-token',
          pollInterval: Duration.zero,
          maxPollAttempts: 5,
        );

        final result = await api.extractMcqsWithProgress(
          makePdfFile(name: 'async_202.pdf', size: 8881400),
          onProgress: (status, percent, message) {
            progressEvents.add('$status:$percent:$message');
          },
        );

        expect(pollCount, 2);
        expect(result['status'], 'completed');
        expect(result['extractionSessionId'], 'SESS-202');
        expect((result['questions'] as List).length, 2);
        expect(
          progressEvents,
          containsAllInOrder([
            'queued:5:Queued for background extraction...',
            'processing:45:Extracting pages 1-20...',
            'completed:100:Extraction complete',
          ]),
        );
      },
    );

    test('Failed background job throws job error message', () async {
      const jobId = 'failed-job-1';
      final client = MockClient((request) async {
        if (request.method == 'POST') {
          return http.Response(
            jsonEncode({
              'success': true,
              'async': true,
              'jobId': jobId,
              'status': 'queued',
            }),
            202,
          );
        }
        return http.Response(
          jsonEncode({
            'success': true,
            'jobId': jobId,
            'status': 'failed',
            'progress': {
              'stage': 'failed',
              'percent': 100,
              'message': 'OCR failed',
            },
            'error': 'Unable to parse scanned PDF pages.',
          }),
          200,
        );
      });

      final api = ExamApiService(
        httpClient: client,
        tokenProvider: () async => 'test-token',
        pollInterval: Duration.zero,
      );

      await expectLater(
        api.extractMcqsWithProgress(
          makePdfFile(name: 'failed_job.pdf', size: 2048),
        ),
        throwsA(
          predicate(
            (e) => e.toString().contains('Unable to parse scanned PDF pages.'),
          ),
        ),
      );
    });

    test('Polling timeout throws timeout exception', () async {
      const jobId = 'timeout-job-1';
      final client = MockClient((request) async {
        if (request.method == 'POST') {
          return http.Response(
            jsonEncode({
              'success': true,
              'async': true,
              'jobId': jobId,
              'status': 'queued',
            }),
            202,
          );
        }
        return http.Response(
          jsonEncode({
            'success': true,
            'jobId': jobId,
            'status': 'processing',
            'progress': {
              'stage': 'processing',
              'percent': 30,
              'message': 'Still working',
            },
          }),
          200,
        );
      });

      final api = ExamApiService(
        httpClient: client,
        tokenProvider: () async => 'test-token',
        pollInterval: Duration.zero,
        maxPollAttempts: 3,
      );

      await expectLater(
        api.extractMcqsWithProgress(
          makePdfFile(name: 'timeout_job.pdf', size: 3072),
        ),
        throwsA(predicate((e) => e.toString().contains('timed out'))),
      );
    });

    test('Persistent polling network failure throws network error', () async {
      const jobId = 'net-err-job-1';
      final client = MockClient((request) async {
        if (request.method == 'POST') {
          return http.Response(
            jsonEncode({
              'success': true,
              'async': true,
              'jobId': jobId,
              'status': 'queued',
            }),
            202,
          );
        }
        throw http.ClientException('Connection reset by peer');
      });

      final api = ExamApiService(
        httpClient: client,
        tokenProvider: () async => 'test-token',
        pollInterval: Duration.zero,
        maxPollAttempts: 5,
      );

      await expectLater(
        api.extractMcqsWithProgress(
          makePdfFile(name: 'net_err_job.pdf', size: 4096),
        ),
        throwsA(
          predicate(
            (e) => e.toString().contains('Network error while polling'),
          ),
        ),
      );
    });

    test(
      'Duplicate upload protection deduplicates concurrent identical requests',
      () async {
        int postCalls = 0;
        final uploadCompleter = Completer<void>();
        final client = MockClient((request) async {
          postCalls++;
          await uploadCompleter.future;
          return http.Response(
            jsonEncode({
              'success': true,
              'extractionSessionId': 'SESS-DEDUP',
              'questions': [
                {
                  'questionNumber': 1,
                  'questionText': 'Dedup question?',
                  'options': {'A': '1', 'B': '2', 'C': '3', 'D': '4'},
                  'correctOption': 'A',
                },
              ],
            }),
            200,
          );
        });

        final api = ExamApiService(
          httpClient: client,
          tokenProvider: () async => 'test-token',
        );
        final file = makePdfFile(name: 'dup_test.pdf', size: 5555);

        final f1 = api.extractMcqsWithProgress(file);
        final f2 = api.extractMcqsWithProgress(file);
        uploadCompleter.complete();

        final results = await Future.wait([f1, f2]);
        expect(postCalls, 1);
        expect(results[0]['extractionSessionId'], 'SESS-DEDUP');
        expect(results[1]['extractionSessionId'], 'SESS-DEDUP');
      },
    );

    testWidgets(
      'GrandMockProvider + Section 1 receive all HTTP 202 extracted questions including needsReview with provenance intact',
      (tester) async {
        const jobId = 'bc5f5d79-96a1-4360-9789-55f74c03cf08';
        int pollCount = 0;

        final client = MockClient((request) async {
          if (request.method == 'POST') {
            return http.Response(
              jsonEncode({
                'success': true,
                'async': true,
                'jobId': jobId,
                'status': 'queued',
                'message': 'Document queued for background extraction.',
              }),
              202,
            );
          }
          pollCount++;
          return http.Response(
            jsonEncode({
              'success': true,
              'jobId': jobId,
              'status': 'completed',
              'progress': {
                'stage': 'completed',
                'percent': 100,
                'message': 'Done',
              },
              'extractionSessionId': 'SESS-SEC1-202',
              'questions': [
                {
                  'extractedQuestionId': 'EQ-A',
                  'questionNumber': 1,
                  'questionType': 'standard_mcq',
                  'questionText': 'Async Section 1 Clean Q',
                  'options': {'A': '1', 'B': '2', 'C': '3', 'D': '4'},
                  'correctOption': 'A',
                  'needsReview': false,
                },
                {
                  'extractedQuestionId': 'EQ-B',
                  'questionNumber': 2,
                  'questionType': 'assertion_reason',
                  'questionText': 'Async Section 1 Review Q',
                  'questionData': {'assertion': 'A text', 'reason': 'R text'},
                  'options': {'A': '1', 'B': '2', 'C': '3', 'D': '4'},
                  'correctOption': null,
                  'needsReview': true,
                  'reviewReasons': ['missing_correct_answer'],
                },
              ],
            }),
            200,
          );
        });

        final api = ExamApiService(
          httpClient: client,
          tokenProvider: () async => 'test-token',
          pollInterval: Duration.zero,
        );
        final provider = GrandMockProvider(apiService: api)
          ..setTitle('NTET Async 202 Paper')
          ..setPdf(makePdfFile(name: 'ntet_202_widget.pdf', size: 8881400));

        tester.view.physicalSize = const Size(1280, 1200);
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

        // Trigger extraction and ensure concurrent duplicate call is ignored while isParsing is true
        final f1 = provider.extractQuestionsFromPdf();
        final f2 = provider.extractQuestionsFromPdf();
        await Future.wait([f1, f2]);
        await tester.pumpAndSettle();

        expect(pollCount, 1);
        expect(provider.lastExtractionError, isNull);
        expect(provider.currentStep, 0);
        expect(provider.extractionSessionId, 'SESS-SEC1-202');
        expect(provider.questions, hasLength(2));
        expect(provider.questions[0].extractedQuestionId, 'EQ-A');
        expect(provider.questions[0].isTrackedExtracted, isTrue);
        expect(provider.questions[0].approved, isFalse);
        expect(provider.questions[1].extractedQuestionId, 'EQ-B');
        expect(provider.questions[1].needsReview, isTrue);
        expect(
          provider.questions[1].reviewReasons,
          contains('missing_correct_answer'),
        );
        expect(find.text('Async Section 1 Clean Q'), findsOneWidget);
        expect(find.text('Async Section 1 Review Q'), findsOneWidget);
        expect(find.text('Select Answer'), findsOneWidget);
      },
    );

    test(
      'Canonical ApiConstants.extractJobStatus never emits /api/api/ for production or baseUrl variants',
      () {
        const jobId = '457f10f5-1f00-4d03-836a-c24a9a501753';
        ApiConstants.resetBaseUrl();
        final prodUrl = ApiConstants.extractJobStatus(jobId);
        expect(
          prodUrl,
          'https://api.whitecoat.academy/api/exams/extract-jobs/$jobId',
        );
        expect(prodUrl.contains('/api/api/'), isFalse);

        ApiConstants.setBaseUrl('https://api.whitecoat.academy');
        final noSuffixUrl = ApiConstants.extractJobStatus(jobId);
        expect(
          noSuffixUrl,
          'https://api.whitecoat.academy/api/exams/extract-jobs/$jobId',
        );
        expect(noSuffixUrl.contains('/api/api/'), isFalse);
        ApiConstants.resetBaseUrl();
      },
    );

    testWidgets(
      'Single loading/progress section is shown during active HTTP 202 polling (no duplicate loading banner)',
      (tester) async {
        const jobId = '036dfc9c-38db-4673-a5bc-00bd0c39367e';
        final pollCompleter = Completer<void>();
        final polledUrls = <String>[];

        final client = MockClient((request) async {
          if (request.method == 'POST') {
            return http.Response(
              jsonEncode({
                'success': true,
                'async': true,
                'jobId': jobId,
                'status': 'queued',
              }),
              202,
            );
          }
          polledUrls.add(request.url.toString());
          await pollCompleter.future;
          return http.Response(
            jsonEncode({
              'success': true,
              'jobId': jobId,
              'status': 'completed',
              'progress': {
                'stage': 'completed',
                'percent': 100,
                'message': 'Completed',
              },
              'extractionSessionId': 'SESS-SINGLE-LOADER',
              'questions': [
                {
                  'extractedQuestionId': 'EQ-1',
                  'questionNumber': 1,
                  'questionType': 'standard_mcq',
                  'questionText': 'Single loader Q1?',
                  'options': {'A': '1', 'B': '2', 'C': '3', 'D': '4'},
                  'correctOption': 'A',
                },
              ],
            }),
            200,
          );
        });

        final api = ExamApiService(
          httpClient: client,
          tokenProvider: () async => 'test-token',
          pollInterval: Duration.zero,
        );
        final provider = GrandMockProvider(apiService: api)
          ..setTitle('Single Loader Paper')
          ..setPdf(makePdfFile(name: 'single_loader.pdf', size: 2048));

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

        final future = provider.extractQuestionsFromPdf();
        await tester.pump();

        expect(provider.isParsing, isTrue);
        // Exactly ONE LinearProgressIndicator and ONE progress text widget (never duplicated)
        expect(find.byType(LinearProgressIndicator), findsOneWidget);
        expect(
          find.text('Queued for background extraction...'),
          findsOneWidget,
        );
        expect(find.text('Importing...'), findsOneWidget);

        pollCompleter.complete();
        await future;
        await tester.pumpAndSettle();

        expect(provider.isParsing, isFalse);
        expect(polledUrls, [
          'https://api.whitecoat.academy/api/exams/extract-jobs/$jobId',
        ]);
        expect(polledUrls.any((u) => u.contains('/api/api/')), isFalse);
        expect(find.byType(LinearProgressIndicator), findsNothing);
        expect(find.text('Single loader Q1?'), findsOneWidget);
      },
    );

    testWidgets(
      'Single upload progress section (Uploading document...) is shown during HTTP 200 synchronous extraction',
      (tester) async {
        final uploadCompleter = Completer<void>();

        final client = MockClient((request) async {
          await uploadCompleter.future;
          return http.Response(
            jsonEncode({
              'success': true,
              'extractionSessionId': 'SESS-SYNC-SINGLE',
              'questions': [
                {
                  'extractedQuestionId': 'EQ-S1',
                  'questionNumber': 1,
                  'questionType': 'standard_mcq',
                  'questionText': 'Sync single loader Q1?',
                  'options': {'A': '1', 'B': '2', 'C': '3', 'D': '4'},
                  'correctOption': 'A',
                },
              ],
            }),
            200,
          );
        });

        final api = ExamApiService(
          httpClient: client,
          tokenProvider: () async => 'test-token',
        );
        final provider = GrandMockProvider(apiService: api)
          ..setTitle('Sync Single Loader Paper')
          ..setPdf(makePdfFile(name: 'sync_single_loader.pdf', size: 1024));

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

        final future = provider.extractQuestionsFromPdf();
        await tester.pump();

        expect(provider.isParsing, isTrue);
        expect(find.byType(LinearProgressIndicator), findsOneWidget);
        expect(find.textContaining('Uploading document'), findsOneWidget);
        expect(find.text('Importing...'), findsOneWidget);

        uploadCompleter.complete();
        await future;
        await tester.pumpAndSettle();

        expect(provider.isParsing, isFalse);
        expect(find.byType(LinearProgressIndicator), findsNothing);
        expect(find.text('Sync single loader Q1?'), findsOneWidget);
      },
    );
  });
}
