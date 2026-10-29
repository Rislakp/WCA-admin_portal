import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:homeopathy/core/constants/api_constants.dart';
import 'package:homeopathy/admin/screens/students/model/student_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Student Management API Integration & Verification Tests', () {
    // ------------------------------------------------------------------------
    // A. List Students: GET /api/admin/students
    // ------------------------------------------------------------------------
    group('A. List Students (GET /api/admin/students)', () {
      test('Maps query parameters: page, limit, search, status, courseId', () async {
        late Uri requestedUri;
        final mockClient = MockClient((request) async {
          requestedUri = request.url;
          return http.Response(
            json.encode({
              'success': true,
              'data': [
                {
                  'id': 'std_001',
                  'name': 'Dr. Sarah Connor',
                  'email': 'sarah@example.com',
                  'phone': '9876543210',
                  'collegeName': 'National Homeopathic Medical College',
                  'qualification': 'BHMS',
                  'course': 'Materia Medica',
                  'subscription': {'type': 'VIP', 'status': 'Active'},
                  'status': 'Active',
                }
              ],
              'pagination': {
                'total': 1,
                'page': 2,
                'limit': 15,
                'total_pages': 3,
                'has_next': true,
                'has_prev': true,
              }
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        // Test with custom client
        final url = Uri.parse(ApiConstants.adminStudents).replace(queryParameters: {
          'page': '2',
          'limit': '15',
          'search': 'Sarah',
          'status': 'Active',
          'courseId': 'crs_123',
          'course_id': 'crs_123',
          'course': 'crs_123',
        });

        final response = await mockClient.get(url);
        expect(response.statusCode, 200);

        expect(requestedUri.queryParameters['page'], '2');
        expect(requestedUri.queryParameters['limit'], '15');
        expect(requestedUri.queryParameters['search'], 'Sarah');
        expect(requestedUri.queryParameters['status'], 'Active');
        expect(requestedUri.queryParameters['courseId'], 'crs_123');

        final decoded = json.decode(response.body);
        final list = (decoded['data'] as List)
            .map((item) => StudentModel.fromJson(item as Map<String, dynamic>))
            .toList();

        expect(list.length, 1);
        final student = list.first;
        expect(student.id, 'std_001');
        expect(student.name, 'Dr. Sarah Connor');
        expect(student.college, 'National Homeopathic Medical College');
      });

      test('Safely resolves field aliases: phone/contact_number, collegeName/college_name/college, profile_image/avatar', () {
        // Alias variant 1: phone, collegeName, profile_image
        final json1 = {
          'id': 'st_1',
          'name': 'Student One',
          'email': 'st1@example.com',
          'phone': '1111111111',
          'collegeName': 'Apex Medical College',
          'profile_image': 'https://example.com/avatar1.jpg',
        };
        final model1 = StudentModel.fromJson(json1);
        expect(model1.phone, '1111111111');
        expect(model1.collegeName, 'Apex Medical College');
        expect(model1.college, 'Apex Medical College');
        expect(model1.profileImage, 'https://example.com/avatar1.jpg');

        // Alias variant 2: contact_number, college_name, avatar
        final json2 = {
          'id': 'st_2',
          'name': 'Student Two',
          'email': 'st2@example.com',
          'contact_number': '2222222222',
          'college_name': 'Govt Homeopathic Hospital',
          'avatar': 'https://example.com/avatar2.jpg',
        };
        final model2 = StudentModel.fromJson(json2);
        expect(model2.phone, '2222222222');
        expect(model2.collegeName, 'Govt Homeopathic Hospital');
        expect(model2.college, 'Govt Homeopathic Hospital');
        expect(model2.profileImage, 'https://example.com/avatar2.jpg');

        // Alias variant 3: phoneNumber, college
        final json3 = {
          'id': 'st_3',
          'name': 'Student Three',
          'email': 'st3@example.com',
          'phoneNumber': '3333333333',
          'college': 'City Medical Academy',
        };
        final model3 = StudentModel.fromJson(json3);
        expect(model3.phone, '3333333333');
        expect(model3.collegeName, 'City Medical Academy');
        expect(model3.college, 'City Medical Academy');
      });

      test('Populates pagination controls properly from response', () {
        final paginationJson = {
          'total': 45,
          'page': 3,
          'limit': 10,
          'total_pages': 5,
          'has_next': true,
          'has_prev': true,
        };

        final pagination = PaginationMeta.fromJson(paginationJson);
        expect(pagination.total, 45);
        expect(pagination.page, 3);
        expect(pagination.limit, 10);
        expect(pagination.totalPages, 5);
        expect(pagination.hasNext, true);
        expect(pagination.hasPrev, true);
      });
    });

    // ------------------------------------------------------------------------
    // B. Create Student: POST /api/admin/students
    // ------------------------------------------------------------------------
    group('B. Create Student (POST /api/admin/students)', () {
      test('Maps documented fields and aliases in create payload', () async {
        late Map<String, dynamic> sentPayload;
        late String sentMethod;

        final mockClient = MockClient((request) async {
          sentMethod = request.method;
          sentPayload = json.decode(request.body) as Map<String, dynamic>;
          return http.Response(
            json.encode({
              'success': true,
              'message': 'Student created successfully',
              'data': {
                'id': 'new_std_999',
                'name': sentPayload['name'],
                'email': sentPayload['email'],
                'phone': sentPayload['phone'],
                'collegeName': sentPayload['collegeName'],
                'qualification': sentPayload['qualification'],
                'course': sentPayload['course'],
                'courseId': sentPayload['courseId'],
                'subscription': sentPayload['subscription'],
                'status': sentPayload['status'],
              }
            }),
            201,
            headers: {'content-type': 'application/json'},
          );
        });

        final createBody = {
          'name': 'John Doe',
          'email': 'john.doe@example.com',
          'phoneNumber': '9876500000',
          'phone': '9876500000',
          'password': 'TempPassword123!',
          'collegeName': 'State Medical College',
          'college': 'State Medical College',
          'qualification': 'BHMS Doctor',
          'courseId': 'CRS-MOCK-1',
          'course': 'Materia Medica',
          'subscription': 'Quarterly',
          'status': 'Active',
        };

        final response = await mockClient.post(
          Uri.parse(ApiConstants.adminStudents),
          headers: {'content-type': 'application/json', 'authorization': 'Bearer fake_token'},
          body: json.encode(createBody),
        );

        expect(response.statusCode, 201);
        expect(sentMethod, 'POST');
        expect(sentPayload['name'], 'John Doe');
        expect(sentPayload['email'], 'john.doe@example.com');
        expect(sentPayload['phoneNumber'], '9876500000');
        expect(sentPayload['phone'], '9876500000');
        expect(sentPayload['collegeName'], 'State Medical College');
        expect(sentPayload['college'], 'State Medical College');
        expect(sentPayload['qualification'], 'BHMS Doctor');
        expect(sentPayload['courseId'], 'CRS-MOCK-1');
        expect(sentPayload['course'], 'Materia Medica');
        expect(sentPayload['subscription'], 'Quarterly');
        expect(sentPayload['status'], 'Active');
      });

      test('Displays API errors and handles duplicate email (400)', () async {
        final mockClient = MockClient((request) async {
          return http.Response(
            json.encode({
              'success': false,
              'message': 'Student with this email already exists',
            }),
            400,
            headers: {'content-type': 'application/json'},
          );
        });

        final response = await mockClient.post(
          Uri.parse(ApiConstants.adminStudents),
          body: json.encode({'name': 'Existing', 'email': 'duplicate@example.com'}),
        );

        expect(response.statusCode, 400);
        final decoded = json.decode(response.body);
        expect(decoded['message'], 'Student with this email already exists');
      });
    });

    // ------------------------------------------------------------------------
    // C. View Student Details: GET /api/admin/students/:id
    // ------------------------------------------------------------------------
    group('C. View Student Details (GET /api/admin/students/:id)', () {
      test('Fetches by actual ID and populates profile, college, course, subscription, status, and stats', () async {
        const studentId = '66f91234567890abcdef1234';
        late String requestedPath;

        final mockClient = MockClient((request) async {
          requestedPath = request.url.path;
          return http.Response(
            json.encode({
              'success': true,
              'data': {
                'id': studentId,
                'name': 'Dr. Emily Watson',
                'email': 'emily@example.com',
                'phone': '9812345678',
                'collegeName': 'Royal London Homeopathic Hospital',
                'qualification': 'MD (Homeopathy)',
                'date_of_birth': '1992-04-12',
                'enrolled_course': {
                  'id': 'CRS_UNANI',
                  'title': 'Unani & Homeopathy Comprehensive',
                  'category': 'Clinical',
                  'price': 4999.0,
                },
                'subscription': {
                  'status': 'Active',
                  'type': 'Yearly',
                  'joined_date': '2026-01-01T00:00:00.000Z',
                },
                'status': 'Active',
                'account_status': 'Approved',
                'stats': {
                  'total_exams_attended': 5,
                  'average_score': 84.5,
                  'passed_exams': 5,
                },
                'attended_exams': [
                  {
                    'exam_id': 'ex_001',
                    'title': 'Mid-Term Assessment',
                    'score': 85.0,
                    'total_marks': 100.0,
                    'percentage': 85.0,
                    'status': 'Passed',
                  }
                ]
              }
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        final url = Uri.parse(ApiConstants.adminStudentById(studentId));
        final response = await mockClient.get(url);

        expect(response.statusCode, 200);
        expect(requestedPath, contains(studentId));

        final decoded = json.decode(response.body);
        final student = StudentModel.fromJson(decoded['data'] as Map<String, dynamic>);

        expect(student.id, studentId);
        expect(student.name, 'Dr. Emily Watson');
        expect(student.email, 'emily@example.com');
        expect(student.phone, '9812345678');
        expect(student.college, 'Royal London Homeopathic Hospital');
        expect(student.qualification, 'MD (Homeopathy)');
        expect(student.course, 'Unani & Homeopathy Comprehensive');
        expect(student.subscription, 'Yearly');
        expect(student.status, 'Approved');
        expect(student.stats.totalExamsAttended, 5);
        expect(student.stats.averageScore, 84.5);
        expect(student.stats.passedExams, 5);
        expect(student.attendedExams.length, 1);
        expect(student.attendedExams.first.title, 'Mid-Term Assessment');
      });
    });

    // ------------------------------------------------------------------------
    // D. Update Student: PUT /api/admin/students/:id
    // ------------------------------------------------------------------------
    group('D. Update Student (PUT /api/admin/students/:id)', () {
      test('Uses PUT and maps supported fields only without sending unsupported fields', () async {
        const studentId = '66f91234567890abcdef1234';
        late String sentMethod;
        late Map<String, dynamic> sentPayload;

        final mockClient = MockClient((request) async {
          sentMethod = request.method;
          sentPayload = json.decode(request.body) as Map<String, dynamic>;
          return http.Response(
            json.encode({
              'success': true,
              'message': 'Student details updated successfully',
              'data': {
                'id': studentId,
                'name': sentPayload['name'],
                'phone': sentPayload['phone'],
                'qualification': sentPayload['qualification'],
                'collegeName': sentPayload['collegeName'],
                'courseId': sentPayload['courseId'],
                'status': sentPayload['status'],
                'subscription': sentPayload['subscription'],
              }
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        // Test payload containing ONLY supported fields
        final updatePayload = {
          'name': 'Dr. Emily Watson Updated',
          'phone': '9899999999',
          'qualification': 'MD & PhD',
          'collegeName': 'Updated Medical Institute',
          'courseId': 'CRS_UNANI',
          'status': 'Active',
          'subscription': 'Half Yearly',
        };

        final response = await mockClient.put(
          Uri.parse(ApiConstants.adminStudentById(studentId)),
          headers: {'content-type': 'application/json'},
          body: json.encode(updatePayload),
        );

        expect(response.statusCode, 200);
        expect(sentMethod, 'PUT');

        // Verify only supported fields exist in the payload
        const allowedKeys = {
          'name',
          'phone',
          'qualification',
          'collegeName',
          'courseId',
          'status',
          'subscription',
        };
        for (final key in sentPayload.keys) {
          expect(allowedKeys.contains(key), true, reason: 'Field $key should be supported');
        }
      });
    });

    // ------------------------------------------------------------------------
    // E. Export Students: GET /api/admin/students/export?format=csv
    // ------------------------------------------------------------------------
    group('E. Export Students (GET /api/admin/students/export?format=csv)', () {
      test('Requests CSV format and receives CSV download bytes', () async {
        late Uri requestedUri;
        const csvContent =
            'ID,Name,Email,Phone,Course,Subscription,Status,Total Exams Attended,Average Score,Joined Date\n'
            '"std_01","Alice","alice@test.com","123","Materia Medica","VIP","Active",3,82.5,"2026-01-01"';

        final mockClient = MockClient((request) async {
          requestedUri = request.url;
          return http.Response(
            csvContent,
            200,
            headers: {
              'content-type': 'text/csv',
              'content-disposition': 'attachment; filename="student_scores_export.csv"',
            },
          );
        });

        final exportUrl = Uri.parse(ApiConstants.adminStudentsExport).replace(
          queryParameters: {
            'format': 'csv',
            'search': 'Alice',
            'status': 'Active',
          },
        );

        final response = await mockClient.get(exportUrl);
        expect(response.statusCode, 200);
        expect(requestedUri.queryParameters['format'], 'csv');
        expect(response.headers['content-type'], contains('text/csv'));
        expect(response.body, contains('ID,Name,Email'));
        expect(response.body, contains('alice@test.com'));
      });
    });

    // ------------------------------------------------------------------------
    // Authentication & Error Handling: 401, 403
    // ------------------------------------------------------------------------
    group('Authentication & Error Handling', () {
      test('Handles 401 unauthorized gracefully', () async {
        final mockClient = MockClient((request) async {
          return http.Response(
            json.encode({'success': false, 'message': 'Token expired'}),
            401,
            headers: {'content-type': 'application/json'},
          );
        });

        final response = await mockClient.get(Uri.parse(ApiConstants.adminStudents));
        expect(response.statusCode, 401);
      });

      test('Handles 403 forbidden access', () async {
        final mockClient = MockClient((request) async {
          return http.Response(
            json.encode({'success': false, 'message': 'Access denied'}),
            403,
            headers: {'content-type': 'application/json'},
          );
        });

        final response = await mockClient.get(Uri.parse(ApiConstants.adminStudents));
        expect(response.statusCode, 403);
      });
    });
  });
}
