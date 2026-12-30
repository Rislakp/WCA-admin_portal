import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:homeopathy/admin/screens/students/model/student_model.dart';
import 'package:homeopathy/services/student_api_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _jsonHeaders = {'content-type': 'application/json; charset=utf-8'};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory hiveDir;

  setUpAll(() async {
    hiveDir = Directory.systemTemp.createTempSync('wca_stu_sub_sync_test_');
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
    SharedPreferences.setMockInitialValues({'admin_token': 'admin-jwt-123'});
  });

  test(
      'createStudent sends subscriptionPlan/start/expiry and syncs POST /api/students/:id/subscription',
      () async {
    final calls = <String>[];
    Map<String, dynamic>? createBody;
    Map<String, dynamic>? syncBody;

    final mockClient = MockClient((request) async {
      calls.add('${request.method} ${request.url.path}');
      if (request.method == 'POST' && request.url.path == '/api/admin/students') {
        createBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              '_id': 'stu-test-1',
              'name': 'test',
              'email': 'test@wca.test',
              'subscription': 'Quarterly',
              'status': 'Active',
            },
          }),
          201,
          headers: _jsonHeaders,
        );
      }
      if (request.method == 'POST' &&
          request.url.path == '/api/students/stu-test-1/subscription') {
        syncBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'studentId': 'stu-test-1',
              'plan': 'Quarterly',
              'status': 'Active',
            },
          }),
          201,
          headers: _jsonHeaders,
        );
      }
      return http.Response('Not Found', 404);
    });

    final api = StudentApiService(client: mockClient);
    final start = DateTime.utc(2026, 12, 24);
    final expiry = DateTime.utc(2027, 3, 24);

    final created = await api.createStudent(
      name: 'test',
      email: 'test@wca.test',
      password: 'Password@123',
      subscription: 'Quarterly',
      status: 'Active',
      subscriptionStartDate: start,
      subscriptionExpiresAt: expiry,
    );

    expect(created.id, 'stu-test-1');
    expect(calls, [
      'POST /api/admin/students',
      'POST /api/students/stu-test-1/subscription',
    ]);
    expect(createBody?['subscriptionPlan'], 'Quarterly');
    expect(createBody?['subscriptionStartDate'], '2026-12-24T00:00:00.000Z');
    expect(createBody?['subscriptionExpiresAt'], '2027-03-24T00:00:00.000Z');
    expect(syncBody?['plan'], 'Quarterly');
    expect(syncBody?['startDate'], '2026-12-24T00:00:00.000Z');
    expect(syncBody?['expiryDate'], '2027-03-24T00:00:00.000Z');
  });

  test(
      'updateStudent and renewStudentSubscription persist dates to backend subscription endpoints',
      () async {
    final calls = <String>[];
    Map<String, dynamic>? putSubBody;
    Map<String, dynamic>? renewBody;

    final mockClient = MockClient((request) async {
      calls.add('${request.method} ${request.url.path}');
      if (request.method == 'PUT' &&
          request.url.path == '/api/admin/students/stu-test-1') {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              '_id': 'stu-test-1',
              'name': 'test',
              'email': 'test@wca.test',
              'subscription': 'Half Yearly',
              'status': 'Active',
            },
          }),
          200,
          headers: _jsonHeaders,
        );
      }
      if (request.method == 'PUT' &&
          request.url.path == '/api/students/stu-test-1/subscription') {
        putSubBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({'success': true, 'data': {'plan': 'Half Yearly'}}),
          200,
          headers: _jsonHeaders,
        );
      }
      if (request.method == 'POST' &&
          request.url.path == '/api/students/stu-test-1/subscription/renew') {
        renewBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'success': true,
            'activated': true,
            'data': {'plan': 'Yearly', 'status': 'Active'},
          }),
          200,
          headers: _jsonHeaders,
        );
      }
      return http.Response('Not Found', 404);
    });

    final api = StudentApiService(client: mockClient);
    final student = StudentModel(
      id: 'stu-test-1',
      name: 'test',
      email: 'test@wca.test',
      phone: '9999999999',
      course: 'test',
      courseIds: const ['CRS-1'],
      subscription: 'Half Yearly',
      subscriptionDetails: StudentSubscription(
        type: 'Half Yearly',
        status: 'Active',
        startDate: DateTime.utc(2026, 12, 24),
        expiryDate: DateTime.utc(2027, 6, 24),
      ),
      status: 'Active',
    );

    await api.updateStudent(student);
    await api.renewStudentSubscription(
      studentId: 'stu-test-1',
      plan: 'Yearly',
      paymentStatus: 'Paid',
      paymentMethod: 'UPI',
      transactionRef: 'WCA-TXN-123',
      renewalDate: DateTime.utc(2026, 12, 28),
      expiryDate: DateTime.utc(2027, 12, 28),
    );

    expect(calls, [
      'PUT /api/admin/students/stu-test-1',
      'PUT /api/students/stu-test-1/subscription',
      'POST /api/students/stu-test-1/subscription/renew',
    ]);
    expect(putSubBody?['plan'], 'Half Yearly');
    expect(putSubBody?['expiryDate'], '2027-06-24T00:00:00.000Z');
    expect(renewBody?['plan'], 'Yearly');
    expect(renewBody?['paymentStatus'], 'Paid');
  });
}
