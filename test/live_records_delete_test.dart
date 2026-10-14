import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:homeopathy/admin/service/course/live_records_service.dart';
import 'package:homeopathy/core/constants/api_constants.dart';
import 'package:homeopathy/models/live_record_model.dart';
import 'package:homeopathy/services/course_api_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('live_records_delete_test_');
    Hive.init(tempDir.path);
    final box = await Hive.openBox('authBox');
    await box.put('token', 'test_admin_jwt_token_123');
  });

  tearDownAll(() async {
    await Hive.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  setUp(() async {
    ApiConstants.resetBaseUrl();
    SharedPreferences.setMockInitialValues({
      'admin_token': 'test_admin_jwt_token_123',
    });
  });

  group('Live Recording Delete API - Exact URL and Parameter Verification', () {
    test('1. Endpoint URL matches DELETE /api/recordings/{recordingId}', () {
      const recordingId = '6acf1de992b8baa17a2bd71a';
      final endpoint = ApiConstants.recordingById(recordingId);

      expect(endpoint, equals('${ApiConstants.baseUrl}/recordings/$recordingId'));
      expect(endpoint, contains('/recordings/6acf1de992b8baa17a2bd71a'));
    });

    test('2. LiveRecordModel uses MongoDB _id as recording document identifier', () {
      final json = {
        '_id': '6acf1de992b8baa17a2bd71a',
        'courseId': 'course_id_11',
        'moduleId': 'module_id_22',
        'lessonId': 'lesson_id_33',
        'courseTitle': 'Homeopathy Course',
        'moduleName': 'Module 1',
        'lessonTitle': 'Lesson 1',
      };
      final record = LiveRecordModel.fromJson(json);

      // Verifies only the recording document _id is assigned to record.id
      expect(record.id, equals('6acf1de992b8baa17a2bd71a'));
      expect(record.id, isNot(equals(record.courseId)));
      expect(record.id, isNot(equals(record.moduleId)));
      expect(record.id, isNot(equals(record.lessonId)));
    });
  });

  group('Live Recording Delete API - HTTP Method, Headers, and Body Verification', () {
    test('3. Sends DELETE request with Bearer token, no request body, and succeeds on 200/204', () async {
      const testId = 'rec_success_999';
      bool requestReceived = false;

      final mockClient = MockClient((request) async {
        requestReceived = true;
        // Verify HTTP Method
        expect(request.method, equals('DELETE'));
        // Verify Exact URL path
        expect(request.url.path, endsWith('/recordings/$testId'));
        // Verify no request body is sent
        expect(request.body, isEmpty);
        // Verify Authorization header with Bearer token
        expect(request.headers['Authorization'], equals('Bearer test_admin_jwt_token_123'));

        return http.Response(jsonEncode({'success': true, 'message': 'Recording deleted successfully'}), 200);
      });

      final apiService = CourseApiService();
      final result = await apiService.deleteRecording(testId, client: mockClient);

      expect(requestReceived, isTrue);
      expect(result, isTrue);
    });

    test('4. Handles HTTP 204 No Content as successful deletion', () async {
      const testId = 'rec_204_id';
      final mockClient = MockClient((request) async {
        expect(request.method, equals('DELETE'));
        return http.Response('', 204);
      });

      final apiService = CourseApiService();
      final result = await apiService.deleteRecording(testId, client: mockClient);
      expect(result, isTrue);
    });
  });

  group('Live Recording Delete API - Error Status Codes (400, 401, 403, 404, 500)', () {
    test('5. Handles 400 Bad Request and throws CourseApiException', () async {
      final mockClient = MockClient((request) async {
        return http.Response(jsonEncode({'message': 'Invalid recording ID format'}), 400);
      });

      final apiService = CourseApiService();
      expect(
        apiService.deleteRecording('invalid_id', client: mockClient),
        throwsA(isA<CourseApiException>().having((e) => e.statusCode, 'statusCode', 400)),
      );
    });

    test('6. Handles 401 Unauthorized and throws CourseApiException with 401', () async {
      final mockClient = MockClient((request) async {
        return http.Response(jsonEncode({'message': 'Unauthorized access'}), 401);
      });

      final apiService = CourseApiService();
      expect(
        apiService.deleteRecording('rec_401', client: mockClient),
        throwsA(isA<CourseApiException>().having((e) => e.statusCode, 'statusCode', 401)),
      );
    });

    test('7. Handles 403 Forbidden and throws CourseApiException with 403', () async {
      final mockClient = MockClient((request) async {
        return http.Response(jsonEncode({'message': 'Forbidden'}), 403);
      });

      final apiService = CourseApiService();
      expect(
        apiService.deleteRecording('rec_403', client: mockClient),
        throwsA(isA<CourseApiException>().having((e) => e.statusCode, 'statusCode', 403)),
      );
    });

    test('8. Handles 404 Not Found and throws CourseApiException with 404', () async {
      final mockClient = MockClient((request) async {
        return http.Response(jsonEncode({'message': 'Recording not found'}), 404);
      });

      final apiService = CourseApiService();
      expect(
        apiService.deleteRecording('6acf1de992b8baa17a2bd71a', client: mockClient),
        throwsA(isA<CourseApiException>().having((e) => e.statusCode, 'statusCode', 404)),
      );
    });

    test('9. Handles 500 Internal Server Error and throws CourseApiException with 500', () async {
      final mockClient = MockClient((request) async {
        return http.Response(jsonEncode({'message': 'Database connection error'}), 500);
      });

      final apiService = CourseApiService();
      expect(
        apiService.deleteRecording('rec_500', client: mockClient),
        throwsA(isA<CourseApiException>().having((e) => e.statusCode, 'statusCode', 500)),
      );
    });
  });

  group('LiveRecordsService - Cache Management (200, 404 Stale Cleanup, 401/403/500/Network)', () {
    const storageKey = 'homeopathy_live_records_local_cache_v1';

    test('10. HTTP 200/204: Successfully deletes from backend and evicts from local cache & SharedPreferences', () async {
      final record = LiveRecordModel(
        id: 'rec_to_delete_1',
        courseId: 'c1',
        courseTitle: 'Course 1',
        moduleId: 'm1',
        moduleName: 'Module 1',
        lessonId: 'l1',
        lessonTitle: 'Lesson 1',
      );

      final service = LiveRecordsService.instance;
      await service.saveLiveRecord(record, skipBackendPost: true);

      final mockClient = MockClient((request) async {
        expect(request.method, equals('DELETE'));
        expect(request.url.path, endsWith('/recordings/rec_to_delete_1'));
        return http.Response(jsonEncode({'success': true}), 200);
      });

      final success = await service.deleteLiveRecord(record, client: mockClient);
      expect(success, isTrue);

      // Verify evicted from SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      final rawCache = prefs.getString(storageKey);
      expect(rawCache, isNotNull);
      expect(rawCache!.contains('rec_to_delete_1'), isFalse);
    });

    test('11. HTTP 404: Safely cleans up stale record (e.g. 6acf1de992b8baa17a2bd71a) from local cache & SharedPreferences', () async {
      const staleId = '6acf1de992b8baa17a2bd71a';
      final staleRecord = LiveRecordModel(
        id: staleId,
        courseId: 'c_stale',
        courseTitle: 'Stale Course',
        moduleId: 'm_stale',
        moduleName: 'Stale Module',
        lessonId: 'l_stale',
        lessonTitle: 'Stale Lesson Card',
      );

      final validRecord = LiveRecordModel(
        id: 'rec_valid_keep',
        courseId: 'c_valid',
        courseTitle: 'Valid Course',
        moduleId: 'm_valid',
        moduleName: 'Valid Module',
        lessonId: 'l_valid',
        lessonTitle: 'Valid Lesson Card',
      );

      final service = LiveRecordsService.instance;
      await service.saveLiveRecord(validRecord, skipBackendPost: true);
      await service.saveLiveRecord(staleRecord, skipBackendPost: true);

      // Verify stale record is initially in cache
      final prefs = await SharedPreferences.getInstance();
      var rawCache = prefs.getString(storageKey)!;
      expect(rawCache.contains(staleId), isTrue);
      expect(rawCache.contains('rec_valid_keep'), isTrue);

      // Backend returns 404 because staleId does not exist in the database
      final mockClient = MockClient((request) async {
        expect(request.method, equals('DELETE'));
        expect(request.url.path, endsWith('/recordings/$staleId'));
        return http.Response(jsonEncode({'message': 'Recording not found'}), 404);
      });

      // deleteLiveRecord should safely catch 404, remove stale record, and return true
      final result = await service.deleteLiveRecord(staleRecord, client: mockClient);
      expect(result, isTrue);

      // Verify staleId is completely removed from SharedPreferences cache
      rawCache = prefs.getString(storageKey)!;
      expect(rawCache.contains(staleId), isFalse);
      // Valid record is retained
      expect(rawCache.contains('rec_valid_keep'), isTrue);
    });

    test('12. HTTP 401 Unauthorized: Preserves record in cache and rethrows error', () async {
      final record = LiveRecordModel(
        id: 'rec_auth_fail',
        courseId: 'c1',
        courseTitle: 'Course 1',
        moduleId: 'm1',
        moduleName: 'Module 1',
        lessonId: 'l_auth',
        lessonTitle: 'Auth Fail Lesson',
      );

      final service = LiveRecordsService.instance;
      await service.saveLiveRecord(record, skipBackendPost: true);

      final mockClient = MockClient((request) async {
        return http.Response(jsonEncode({'message': 'Session expired'}), 401);
      });

      expect(
        service.deleteLiveRecord(record, client: mockClient),
        throwsA(isA<CourseApiException>().having((e) => e.statusCode, 'statusCode', 401)),
      );

      // Verify cache NOT removed
      final prefs = await SharedPreferences.getInstance();
      final rawCache = prefs.getString(storageKey)!;
      expect(rawCache.contains('rec_auth_fail'), isTrue);
    });

    test('13. HTTP 403 Forbidden: Preserves record in cache and rethrows error', () async {
      final record = LiveRecordModel(
        id: 'rec_forbidden_fail',
        courseId: 'c1',
        courseTitle: 'Course 1',
        moduleId: 'm1',
        moduleName: 'Module 1',
        lessonId: 'l_forbidden',
        lessonTitle: 'Forbidden Lesson',
      );

      final service = LiveRecordsService.instance;
      await service.saveLiveRecord(record, skipBackendPost: true);

      final mockClient = MockClient((request) async {
        return http.Response(jsonEncode({'message': 'Access denied'}), 403);
      });

      expect(
        service.deleteLiveRecord(record, client: mockClient),
        throwsA(isA<CourseApiException>().having((e) => e.statusCode, 'statusCode', 403)),
      );

      final prefs = await SharedPreferences.getInstance();
      final rawCache = prefs.getString(storageKey)!;
      expect(rawCache.contains('rec_forbidden_fail'), isTrue);
    });

    test('14. HTTP 500 Server Error: Preserves record in cache and rethrows error', () async {
      final record = LiveRecordModel(
        id: 'rec_server_fail',
        courseId: 'c1',
        courseTitle: 'Course 1',
        moduleId: 'm1',
        moduleName: 'Module 1',
        lessonId: 'l_server',
        lessonTitle: 'Server Error Lesson',
      );

      final service = LiveRecordsService.instance;
      await service.saveLiveRecord(record, skipBackendPost: true);

      final mockClient = MockClient((request) async {
        return http.Response(jsonEncode({'message': 'Database connection lost'}), 500);
      });

      expect(
        service.deleteLiveRecord(record, client: mockClient),
        throwsA(isA<CourseApiException>().having((e) => e.statusCode, 'statusCode', 500)),
      );

      final prefs = await SharedPreferences.getInstance();
      final rawCache = prefs.getString(storageKey)!;
      expect(rawCache.contains('rec_server_fail'), isTrue);
    });

    test('15. Network error: Preserves record in cache and rethrows exception', () async {
      final record = LiveRecordModel(
        id: 'rec_network_fail',
        courseId: 'c1',
        courseTitle: 'Course 1',
        moduleId: 'm1',
        moduleName: 'Module 1',
        lessonId: 'l_net',
        lessonTitle: 'Network Fail Lesson',
      );

      final service = LiveRecordsService.instance;
      await service.saveLiveRecord(record, skipBackendPost: true);

      final mockClient = MockClient((request) async {
        throw const SocketException('Connection refused');
      });

      expect(
        service.deleteLiveRecord(record, client: mockClient),
        throwsA(isA<SocketException>()),
      );

      final prefs = await SharedPreferences.getInstance();
      final rawCache = prefs.getString(storageKey)!;
      expect(rawCache.contains('rec_network_fail'), isTrue);
    });
  });
}
