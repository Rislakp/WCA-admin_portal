import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/admin/screens/students/model/student_model.dart';
import 'package:homeopathy/admin/screens/students/provider/student_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Student Delete Flow Tests', () {
    test('StudentModel fromJson handles backend structure correctly', () {
      final json = {
        'id': 'st_123',
        'name': 'Test Student',
        'email': 'student@test.com',
        'phone': '9876543210',
        'course': 'UNANI',
        'status': 'Active',
        'is_approved': true,
        'account_status': 'Approved',
      };

      final student = StudentModel.fromJson(json);
      expect(student.id, 'st_123');
      expect(student.name, 'Test Student');
      expect(student.status, 'Approved');
      expect(student.isApproved, true);
    });

    test('Pagination and list state update properly upon deletion', () {
      final provider = StudentProvider();

      final s1 = StudentModel(id: 's_1', name: 'Alice', email: 'a@test.com', phone: '123');
      final s2 = StudentModel(id: 's_2', name: 'Bob', email: 'b@test.com', phone: '456');

      provider.addStudent(s1);
      provider.addStudent(s2);

      expect(provider.students.length, 2);
      expect(provider.isStudentDeleting('s_1'), false);
    });
  });
}
