import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:homeopathy/admin/screens/unani/reviews/provider/unani_review_provider.dart';
import 'package:homeopathy/services/unani_review_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('UnaniReviewProvider Tests', () {
    late MockClient mockClient;
    late UnaniReviewService service;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      UnaniReviewService.setAuthToken('mock_test_token');
      mockClient = MockClient((request) async {
        if (request.method == 'GET') {
          final query = request.url.queryParameters;
          final search = query['search'] ?? '';
          final isActiveParam = query['isActive'];


          List<Map<String, dynamic>> all = [
            {
              '_id': '1',
              'name': 'Dr. Asif Mohammed',
              'subtitle': 'Kerala',
              'review': 'Great high yield mock tests',
              'rating': 5,
              'isActive': true,
            },
            {
              '_id': '2',
              'name': 'Dr. Mariyam Khan',
              'subtitle': 'Tamil Nadu',
              'review': 'Clarity in Kulliyat',
              'rating': 5,
              'isActive': false,
            }
          ];

          if (search.isNotEmpty) {
            all = all.where((r) => r['name'].toString().toLowerCase().contains(search.toLowerCase())).toList();
          }

          if (isActiveParam == 'true') {
            all = all.where((r) => r['isActive'] == true).toList();
          } else if (isActiveParam == 'false') {
            all = all.where((r) => r['isActive'] == false).toList();
          }



          return http.Response(
            json.encode({
              'success': true,
              'reviews': all,
              'pagination': {'total': all.length, 'page': 1, 'limit': 20, 'pages': 1},
              'activeCount': 1,
              'inactiveCount': 1,
            }),
            200,
          );
        }

        return http.Response(json.encode({'success': true}), 200);
      });

      service = UnaniReviewService(client: mockClient);
    });

    test('8. Search & 9. Pagination initial state & fetchReviews', () async {
      final provider = UnaniReviewProvider(service: service);
      expect(provider.isLoading, false);

      await provider.fetchReviews();

      expect(provider.reviews.length, 2);
      expect(provider.totalReviews, 2);
      expect(provider.activeCount, 1);
      expect(provider.inactiveCount, 1);
    });

    test('8. Search query filtering state update', () async {
      final provider = UnaniReviewProvider(service: service);
      await provider.fetchReviews();

      provider.setStatusFilter('Active');
      await provider.fetchReviews();
      expect(provider.statusFilter, 'Active');
      expect(provider.reviews.length, 1);
      expect(provider.reviews.first.name, 'Dr. Asif Mohammed');
    });

    test('6. Status toggle in provider', () async {
      final provider = UnaniReviewProvider(service: service);
      await provider.fetchReviews();

      final success = await provider.toggleReviewStatus('1', false);
      expect(success, isTrue);
      expect(provider.successMessage, contains('Inactive'));
    });

    test('5. Delete review in provider', () async {
      final provider = UnaniReviewProvider(service: service);
      await provider.fetchReviews();

      final success = await provider.deleteReview('1');
      expect(success, isTrue);
      expect(provider.successMessage, contains('deleted'));
    });
  });
}
