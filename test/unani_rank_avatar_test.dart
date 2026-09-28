import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/admin/screens/unani/test_history/models/unani_rank_model.dart';
import 'package:homeopathy/admin/screens/unani/test_history/models/unani_rank_data_model.dart';

void main() {
  group('Unani Rank Avatar & Profile Image Tests', () {
    test('UnaniRankingStudent parses profileImage from various backend keys', () {
      final json1 = {
        'studentId': 'student_123',
        'name': 'Dr. Tariq',
        'score': 85.5,
        'rank': 1,
        'profileImage': 'https://res.cloudinary.com/demo/image/upload/sample.jpg',
      };
      final student1 = UnaniRankingStudent.fromJson(json1, 1);
      expect(student1.profileImage, 'https://res.cloudinary.com/demo/image/upload/sample.jpg');
      expect(student1.studentName, 'Dr. Tariq');
      expect(student1.rank, 1);
      expect(student1.score, 85.5);

      final json2 = {
        'studentId': 'student_456',
        'studentName': 'Dr. Fatima',
        'score': 78.0,
        'rank': 2,
        'avatar': 'https://res.cloudinary.com/demo/image/upload/fatima.png',
      };
      final student2 = UnaniRankingStudent.fromJson(json2, 2);
      expect(student2.profileImage, 'https://res.cloudinary.com/demo/image/upload/fatima.png');
      expect(student2.studentName, 'Dr. Fatima');

      final json3 = {
        'studentId': 'student_789',
        'name': 'Dr. Ahmed',
        'score': 70.0,
        'rank': 3,
      };
      final student3 = UnaniRankingStudent.fromJson(json3, 3);
      expect(student3.profileImage, isNull);
    });

    test('UnaniRankingStudent copyWith updates or clears profileImage cleanly', () {
      final student = UnaniRankingStudent(
        rank: 1,
        studentId: 'st_1',
        studentName: 'Dr. Zaid',
        score: 90,
        correct: 90,
        wrong: 10,
        unanswered: 0,
        percentage: 90,
        timeTakenSeconds: 3600,
        profileImage: 'https://cdn.example.com/initial.jpg',
      );

      final updated = student.copyWith(profileImage: 'https://cdn.example.com/new.jpg');
      expect(updated.profileImage, 'https://cdn.example.com/new.jpg');
      expect(updated.studentName, 'Dr. Zaid');

      final cleared = updated.copyWith(clearProfileImage: true);
      expect(cleared.profileImage, isNull);
      expect(cleared.studentName, 'Dr. Zaid');
    });

    test('UnaniStudentRankModel serialization includes profileImage', () {
      final model = UnaniStudentRankModel(
        studentId: 'stud_001',
        studentName: 'Hakeem Imran',
        score: 95.0,
        totalMarks: 100.0,
        profileImage: 'https://res.cloudinary.com/wca/imran.jpg',
      );

      final json = model.toJson();
      expect(json['profileImage'], 'https://res.cloudinary.com/wca/imran.jpg');

      final parsed = UnaniStudentRankModel.fromJson(json);
      expect(parsed.profileImage, 'https://res.cloudinary.com/wca/imran.jpg');
      expect(parsed.studentName, 'Hakeem Imran');
    });
  });
}
