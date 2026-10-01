import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/admin/screens/unani/rank/models/unani_rank_holder_model.dart';
import 'package:homeopathy/core/constants/api_constants.dart';

void main() {
  group('UnaniRankHolderModel Tests', () {
    test('fromJson correctly parses complete rank holder json', () {
      final json = {
        '_id': '650000000000000000000001',
        'name': 'Dr. Fatima Begum',
        'examName': 'AIAPGET',
        'rankLabel': 'AIR 07',
        'year': 2025,
        'category': 'AIAPGET',
        'score': 380,
        'percentage': 95,
        'profileImage': 'https://example.com/fatima.jpg',
        'description': 'Top ranker in Unani PG exam',
        'displayOrder': 1,
        'isActive': true,
        'courseId': 'unani',
      };

      final model = UnaniRankHolderModel.fromJson(json);

      expect(model.id, '650000000000000000000001');
      expect(model.name, 'Dr. Fatima Begum');
      expect(model.examName, 'AIAPGET');
      expect(model.rankLabel, 'AIR 07');
      expect(model.year, 2025);
      expect(model.category, 'AIAPGET');
      expect(model.score, 380.0);
      expect(model.percentage, 95.0);
      expect(model.profileImage, 'https://example.com/fatima.jpg');
      expect(model.description, 'Top ranker in Unani PG exam');
      expect(model.displayOrder, 1);
      expect(model.isActive, true);
      expect(model.courseId, 'unani');
    });

    test('toJson produces valid request body without examId', () {
      const model = UnaniRankHolderModel(
        id: '123',
        name: 'Dr. Mohammed Adil',
        examName: 'AIAPGET',
        rankLabel: 'AIR 14',
        year: 2025,
        category: 'AIAPGET',
        score: 365,
        percentage: 91.25,
        displayOrder: 2,
        isActive: true,
      );

      final json = model.toJson();

      expect(json['name'], 'Dr. Mohammed Adil');
      expect(json['examName'], 'AIAPGET');
      expect(json['rankLabel'], 'AIR 14');
      expect(json['year'], 2025);
      expect(json['category'], 'AIAPGET');
      expect(json['score'], 365.0);
      expect(json['percentage'], 91.25);
      expect(json['displayOrder'], 2);
      expect(json['isActive'], true);
      expect(json['courseId'], 'unani');
      expect(json.containsKey('examId'), isFalse);
      expect(json.containsKey('unaniExamId'), isFalse);
    });

    test('ApiConstants endpoints resolve correctly', () {
      expect(ApiConstants.adminUnaniRanks, contains('/api/admin/unani/ranks'));
      expect(ApiConstants.adminUnaniRankById('123'), contains('/api/admin/unani/ranks/123'));
      expect(ApiConstants.adminUnaniRankStatus('123'), contains('/api/admin/unani/ranks/123/status'));
      expect(ApiConstants.publicUnaniRanks, contains('/api/unani/ranks'));
    });
  });
}
