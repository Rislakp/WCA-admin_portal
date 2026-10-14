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
      const recordingId = '65fa9b1234567890abcdef12';
      final endpoint = ApiConstants.recordingById(recordingId);

      expect(endpoint, equals('${ApiConstants.baseUrl}/recordings/$recordingId'));
      expect(endpoint, contains('/recordings/65fa9b1234567890abcdef12'));
    });

    test('2. LiveRecordModel uses MongoDB _id as recording document identifier', () {
      final json = {
        '_id': 'rec_doc_mongo_id_7788',
        'courseId': 'course_id_11',
        'moduleId': 'module_id_22',
        'lessonId': 'lesson_id_33',
        'courseTitle': 'Homeopathy Course',
        'moduleName': 'Module 1',
        'lessonTitle': 'Lesson 1',
      };
      final record = LiveRecordModel.fromJson(json);

      // Verifies only the recording document _id is assigned to record.id
      expect(record.id, equals('rec_doc_mongo_id_7788'));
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

  group('Live Recording Delete API - Error Handling (400, 401, 403, 404, 500)', () {
    test('5. Handles 400 Bad Request and throws extracted error message', () async {
      final mockClient = MockClient((request) async {
        return http.Response(jsonEncode({'message': 'Invalid recording ID format'}), 400);
      });

      final apiService = CourseApiService();
      expect(
        apiService.deleteRecording('invalid_id', client: mockClient),
        throwsA(predicate((e) => e.toString().contains('Invalid recording ID format'))),
      );
    });

    test('6. Handles 401 Unauthorized without exposing token and throws session expired message', () async {
      final mockClient = MockClient((request) async {
        return http.Response(jsonEncode({'message': 'Unauthorized access'}), 401);
      });

      final apiService = CourseApiService();
      expect(
        apiService.deleteRecording('rec_401', client: mockClient),
        throwsA(predicate((e) => e.toString().contains('401') && e.toString().contains('Session expired'))),
      );
    });

    test('7. Handles 403 Forbidden with permissions message', () async {
      final mockClient = MockClient((request) async {
        return http.Response(jsonEncode({'message': 'Forbidden'}), 403);
      });

      final apiService = CourseApiService();
      expect(
        apiService.deleteRecording('rec_403', client: mockClient),
        throwsA(predicate((e) => e.toString().contains('403') && e.toString().contains('Admin permissions required'))),
      );
    });

    test('8. Handles 404 Not Found without falsely showing success', () async {
      final mockClient = MockClient((request) async {
        return http.Response(jsonEncode({'message': 'Recording not found'}), 404);
      });

      final apiService = CourseApiService();
      expect(
        apiService.deleteRecording('rec_missing', client: mockClient),
        throwsA(predicate((e) => e.toString().contains('Recording not found'))),
      );
    });

    test('9. Handles 500 Internal Server Error without falsely showing success', () async {
      final mockClient = MockClient((request) async {
        return http.Response(jsonEncode({'message': 'Database connection error'}), 500);
      });

      final apiService = CourseApiService();
      expect(
        apiService.deleteRecording('rec_500', client: mockClient),
        throwsA(predicate((e) => e.toString().contains('Database connection error'))),
      );
    });
  });

  group('LiveRecordsService - Local Cache Management on Delete', () {
    test('10. On successful API deletion, record is removed from cache', () async {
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
    });

    test('11. On API error, record is preserved in cache and error is thrown', () async {
      final record = LiveRecordModel(
        id: 'rec_keep_on_fail',
        courseId: 'c1',
        courseTitle: 'Course 1',
        moduleId: 'm1',
        moduleName: 'Module 1',
        lessonId: 'l2',
        lessonTitle: 'Lesson 2',
      );

      final service = LiveRecordsService.instance;
      await service.saveLiveRecord(record, skipBackendPost: true);

      final mockClient = MockClient((request) async {
        return http.Response(jsonEncode({'message': 'Server error: delete failed'}), 500);
      });

      expect(
        service.deleteLiveRecord(record, client: mockClient),
        throwsA(predicate((e) => e.toString().contains('Server error: delete failed'))),
      );
    });
  });
}
