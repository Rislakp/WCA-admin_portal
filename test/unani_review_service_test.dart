import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:homeopathy/models/unani_review_model.dart';
import 'package:homeopathy/services/unani_review_service.dart';

void main() {
  setUp(() {
    UnaniReviewService.setAuthToken('mock_test_token');
  });

  group('UnaniReviewService Tests', () {
    test('2. Service GET /api/admin/unani/reviews', () async {
      final mockClient = MockClient((request) async {
        expect(request.url.path, endsWith('/api/admin/unani/reviews'));
        return http.Response(
          json.encode({
            'success': true,
            'reviews': [
              {
                '_id': '1',
                'name': 'Student A',
                'review': 'Great course',
                'rating': 5,
                'isActive': true,
              }
            ],
            'pagination': {'total': 1, 'page': 1, 'limit': 20, 'pages': 1},
            'activeCount': 1,
            'inactiveCount': 0,
          }),
          200,
        );
      });

      final service = UnaniReviewService(client: mockClient);
      final response = await service.getReviews();

      expect(response.reviews.length, 1);
      expect(response.reviews.first.name, 'Student A');
      expect(response.total, 1);
    });

    test('3. Service Create POST /api/admin/unani/reviews', () async {
      final mockClient = MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, endsWith('/api/admin/unani/reviews'));
        final body = json.decode(request.body);
        expect(body['name'], 'New Student');

        return http.Response(
          json.encode({
            'success': true,
            'data': {
              '_id': 'new_id',
              'name': body['name'],
              'review': body['review'],
              'rating': body['rating'],
              'isActive': true,
            },
          }),
          201,
        );
      });

      final service = UnaniReviewService(client: mockClient);
      const newReview = UnaniReview(
        id: '',
        name: 'New Student',
        review: 'Superb guidance!',
        rating: 5.0,
      );

      final created = await service.createReview(newReview);
      expect(created.id, 'new_id');
      expect(created.name, 'New Student');
    });

    test('4. Service Update PUT /api/admin/unani/reviews/:id', () async {
      final mockClient = MockClient((request) async {
        expect(request.method, 'PUT');
        expect(request.url.path, endsWith('/api/admin/unani/reviews/rev123'));

        return http.Response(
          json.encode({
            'success': true,
            'data': {
              '_id': 'rev123',
              'name': 'Updated Name',
              'review': 'Updated Review',
              'rating': 4.0,
              'isActive': true,
            },
          }),
          200,
        );
      });

      final service = UnaniReviewService(client: mockClient);
      const updateData = UnaniReview(
        id: 'rev123',
        name: 'Updated Name',
        review: 'Updated Review',
        rating: 4.0,
      );

      final updated = await service.updateReview('rev123', updateData);
      expect(updated.name, 'Updated Name');
    });

    test('5. Service Delete DELETE /api/admin/unani/reviews/:id', () async {
      final mockClient = MockClient((request) async {
        expect(request.method, 'DELETE');
        expect(request.url.path, endsWith('/api/admin/unani/reviews/rev123'));
        return http.Response(json.encode({'success': true}), 200);
      });

      final service = UnaniReviewService(client: mockClient);
      final result = await service.deleteReview('rev123');
      expect(result, isTrue);
    });

    test('6. Service Status Toggle PATCH /api/admin/unani/reviews/:id/status', () async {
      final mockClient = MockClient((request) async {
        expect(request.method, 'PATCH');
        expect(request.url.path, endsWith('/api/admin/unani/reviews/rev123/status'));
        final body = json.decode(request.body);
        expect(body['isActive'], false);
        return http.Response(json.encode({'success': true}), 200);
      });

      final service = UnaniReviewService(client: mockClient);
      final result = await service.updateReviewStatus('rev123', false);
      expect(result, isTrue);
    });
  });
}
