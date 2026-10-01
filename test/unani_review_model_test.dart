import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/models/unani_review_model.dart';

void main() {
  group('UnaniReview Model Tests', () {
    test('1. Model parsing from full valid JSON', () {
      final json = {
        '_id': 'rev123',
        'name': 'Dr. Asif Mohammed',
        'subtitle': 'AIAPGET Ranker · Kerala',
        'review': 'The high-yield mock tests and daily discussion classes were the turning point.',
        'rating': 5.0,
        'profileImage': 'https://example.com/avatar.jpg',
        'displayOrder': 1,
        'isActive': true,
        'courseId': 'course456',
        'createdAt': '2026-01-15T10:00:00.000Z',
        'updatedAt': '2026-01-16T12:00:00.000Z',
      };

      final review = UnaniReview.fromJson(json);

      expect(review.id, 'rev123');
      expect(review.name, 'Dr. Asif Mohammed');
      expect(review.subtitle, 'AIAPGET Ranker · Kerala');
      expect(review.review, contains('high-yield mock tests'));
      expect(review.rating, 5.0);
      expect(review.profileImage, 'https://example.com/avatar.jpg');
      expect(review.displayOrder, 1);
      expect(review.isActive, isTrue);
      expect(review.courseId, 'course456');
      expect(review.createdAt, isNotNull);
    });

    test('1b. Safe handling of null/missing fields and old schemas', () {
      final json = {
        'id': 'rev456',
        'studentName': 'Dr. Mariyam Khan',
        'designation': 'PSC Selected · Tamil Nadu',
        'reviewText': 'Guide House provided structure and clarity.',
        'rating': '4.5',
        'order': '2',
        'status': 'inactive',
        'profileImage': null,
      };

      final review = UnaniReview.fromJson(json);

      expect(review.id, 'rev456');
      expect(review.name, 'Dr. Mariyam Khan');
      expect(review.subtitle, 'PSC Selected · Tamil Nadu');
      expect(review.review, 'Guide House provided structure and clarity.');
      expect(review.rating, 4.5);
      expect(review.displayOrder, 2);
      expect(review.isActive, isFalse);
      expect(review.profileImage, isNull);
    });

    test('1c. Serialization to JSON', () {
      const review = UnaniReview(
        id: 'rev789',
        name: 'Dr. John Doe',
        subtitle: 'Unani Scholar',
        review: 'Excellent portal!',
        rating: 5.0,
        displayOrder: 3,
        isActive: true,
      );

      final json = review.toJson();

      expect(json['id'], 'rev789');
      expect(json['name'], 'Dr. John Doe');
      expect(json['subtitle'], 'Unani Scholar');
      expect(json['rating'], 5.0);
      expect(json['displayOrder'], 3);
      expect(json['isActive'], isTrue);
    });
  });
}
