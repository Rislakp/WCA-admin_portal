import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/core/constants/api_constants.dart';

void main() {
  tearDown(ApiConstants.resetBaseUrl);

  group('Admin dashboard API routes', () {
    test('uses the backend /api mount when base URL has no API suffix', () {
      ApiConstants.setBaseUrl('https://api.example.test');

      expect(
        ApiConstants.adminDashboardStats,
        'https://api.example.test/api/admin/dashboard-stats',
      );
      expect(
        ApiConstants.adminActivities,
        'https://api.example.test/api/admin/activities',
      );
      expect(
        ApiConstants.adminStudents,
        'https://api.example.test/api/admin/students',
      );
      expect(
        ApiConstants.adminStudentById('student-id'),
        'https://api.example.test/api/admin/students/student-id',
      );
      expect(
        ApiConstants.adminStudentsExport,
        'https://api.example.test/api/admin/students/export',
      );
      expect(ApiConstants.courses, 'https://api.example.test/courses');
      expect(
        ApiConstants.modules('CRS-000075'),
        'https://api.example.test/api/courses/CRS-000075/modules',
      );
      expect(
        ApiConstants.modulesForCourses(['CRS-000075', 'CRS-000040']),
        'https://api.example.test/api/courses/modules?courseIds=CRS-000075%2CCRS-000040',
      );
    });

    test('does not duplicate /api when base URL already includes it', () {
      ApiConstants.setBaseUrl('http://localhost:5000/api');

      expect(
        ApiConstants.adminDashboardStats,
        'http://localhost:5000/api/admin/dashboard-stats',
      );
      expect(
        ApiConstants.adminActivities,
        'http://localhost:5000/api/admin/activities',
      );
      expect(
        ApiConstants.adminStudents,
        'http://localhost:5000/api/admin/students',
      );
      expect(
        ApiConstants.adminStudentById('student-id'),
        'http://localhost:5000/api/admin/students/student-id',
      );
      expect(
        ApiConstants.modules('CRS-000075'),
        'http://localhost:5000/api/courses/CRS-000075/modules',
      );
    });
  });
}
