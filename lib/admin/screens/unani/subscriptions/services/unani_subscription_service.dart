import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:homeopathy/admin/screens/unani/subscriptions/models/unani_subscription_model.dart';
import 'package:homeopathy/core/constants/api_constants.dart';
import 'package:homeopathy/services/auth_service.dart';

class UnaniSubscriptionService {
  static String get _subscriptionsUrl =>
      '${ApiConstants.baseUrl}/admin/unani/subscriptions';

  Future<Map<String, String>> _getHeaders() async {
    final token = await AuthService().getToken();

    if (token == null || token.trim().isEmpty) {
      debugPrint('UnaniSubscriptionService: Admin token missing or empty.');
    }

    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null && token.trim().isNotEmpty)
        'Authorization': 'Bearer $token',
    };
  }

  /// Fetches subscription plans via GET /api/admin/unani/subscriptions with optional status/frequency query parameters.
  Future<List<UnaniSubscriptionModel>> fetchPlans({
    String? status,
    String? frequency,
  }) async {
    final Map<String, String> queryParams = {};
    if (status != null && status.trim().isNotEmpty && status != 'All') {
      queryParams['status'] = status.trim();
    }
    if (frequency != null &&
        frequency.trim().isNotEmpty &&
        frequency != 'All') {
      queryParams['frequency'] = frequency.trim();
    }

    final baseUri = Uri.parse(_subscriptionsUrl);
    final url = Uri(
      scheme: baseUri.scheme,
      host: baseUri.host,
      port: baseUri.hasPort ? baseUri.port : null,
      path: baseUri.path,
      queryParameters: queryParams.isNotEmpty ? queryParams : null,
    );

    debugPrint('API URL (GET Subscriptions): $url');

    try {
      final headers = await _getHeaders();
      final response = await http.get(url, headers: headers);

      debugPrint('STATUS (GET Subscriptions): ${response.statusCode}');
      debugPrint('RESPONSE BODY: ${response.body}');

      if (response.statusCode == 200) {
        final Map<String, dynamic> responseData = json.decode(response.body);
        List<dynamic> list = [];

        if (responseData['data'] is List) {
          list = responseData['data'] as List<dynamic>;
        } else if (responseData['subscriptions'] is List) {
          list = responseData['subscriptions'] as List<dynamic>;
        } else if (responseData['plans'] is List) {
          list = responseData['plans'] as List<dynamic>;
        } else if (responseData is List) {
          list = responseData as List<dynamic>;
        }

        return list
            .map(
              (item) =>
                  UnaniSubscriptionModel.fromJson(item as Map<String, dynamic>),
            )
            .toList();
      } else {
        debugPrint(
          'GET /api/admin/unani/subscriptions failed with status ${response.statusCode}',
        );
        return [];
      }
    } catch (e) {
      debugPrint('UnaniSubscriptionService.fetchPlans error: $e');
      return [];
    }
  }

  /// Fetches a single subscription plan by ID via GET /api/admin/unani/subscriptions/:id
  Future<UnaniSubscriptionModel?> fetchPlanById(String id) async {
    if (id.trim().isEmpty) return null;

    final url = Uri.parse('$_subscriptionsUrl/$id');
    debugPrint('API URL (GET Subscription By ID): $url');

    try {
      final headers = await _getHeaders();
      final response = await http.get(url, headers: headers);

      debugPrint('STATUS (GET Subscription By ID): ${response.statusCode}');

      if (response.statusCode == 200) {
        final Map<String, dynamic> responseData = json.decode(response.body);
        final dynamic planJson =
            responseData['data'] ??
            responseData['subscription'] ??
            responseData;

        if (planJson is Map<String, dynamic>) {
          return UnaniSubscriptionModel.fromJson(planJson);
        }
      }
    } catch (e) {
      debugPrint('UnaniSubscriptionService.fetchPlanById error: $e');
    }
    return null;
  }

  /// Creates a new subscription plan via POST /api/admin/unani/subscriptions
  Future<UnaniSubscriptionModel> createSubscriptionPlan({
    required String title,
    required String frequency,
    required String billingSuffix,
    required num price,
    required String description,
    required bool isMostPopular,
    required String status,
    required List<String> features,
  }) async {
    final url = Uri.parse(_subscriptionsUrl);
    final headers = await _getHeaders();

    int duration = 1;
    String durationUnit = 'months';
    switch (frequency.toLowerCase().trim()) {
      case 'monthly':
        duration = 1;
        durationUnit = 'months';
        break;
      case 'quarterly':
        duration = 3;
        durationUnit = 'months';
        break;
      case 'half yearly':
        duration = 6;
        durationUnit = 'months';
        break;
      case 'yearly':
        duration = 1;
        durationUnit = 'years';
        break;
      case 'lifetime':
        duration = 99;
        durationUnit = 'years';
        break;
      default:
        duration = 1;
        durationUnit = 'months';
    }

    final Map<String, dynamic> bodyPayload = {
      'name': title,
      'description': description,
      'price': price,
      'currency': 'INR',
      'duration': duration,
      'durationUnit': durationUnit,
      'frequency': frequency,
      'billingSuffix': billingSuffix,
      'features': features,
      'isMostPopular': isMostPopular,
      'isActive': status.toLowerCase() == 'active',
    };

    debugPrint('API URL (POST Subscription): $url');
    debugPrint('HEADERS: $headers');
    debugPrint('PAYLOAD: ${json.encode(bodyPayload)}');

    try {
      final response = await http.post(
        url,
        headers: headers,
        body: json.encode(bodyPayload),
      );

      debugPrint('STATUS (POST Subscription): ${response.statusCode}');
      debugPrint('RESPONSE BODY: ${response.body}');

      Map<String, dynamic> responseData = {};
      try {
        final decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic>) responseData = decoded;
      } catch (_) {}

      if (response.statusCode == 201 || response.statusCode == 200) {
        final dynamic planJson =
            responseData['data'] ??
            responseData['subscription'] ??
            responseData['plan'] ??
            responseData;

        if (planJson is Map<String, dynamic> &&
            (planJson.containsKey('title') ||
                planJson.containsKey('_id') ||
                planJson.containsKey('id'))) {
          return UnaniSubscriptionModel.fromJson(planJson);
        }

        return UnaniSubscriptionModel(
          id:
              responseData['_id']?.toString() ??
              responseData['id']?.toString() ??
              DateTime.now().millisecondsSinceEpoch.toString(),
          planName: title,
          price: price.toDouble(),
          billingCycle: billingSuffix.isNotEmpty ? billingSuffix : frequency,
          description: description,
          features: features,
          isPopular: isMostPopular,
          isActive: status == 'Active',
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
          billingSuffix: billingSuffix,
          frequency: frequency,
        );
      } else {
        String errorMessage;
        if (responseData['errors'] is List &&
            (responseData['errors'] as List).isNotEmpty) {
          errorMessage = (responseData['errors'] as List)
              .map((e) => e.toString())
              .join('\n');
        } else if (responseData['message'] != null &&
            responseData['message'].toString().isNotEmpty) {
          errorMessage = responseData['message'].toString();
        } else if (responseData['error'] != null &&
            responseData['error'].toString().isNotEmpty) {
          errorMessage = responseData['error'].toString();
        } else {
          errorMessage =
              'Failed to create subscription plan (Status: ${response.statusCode})';
        }
        throw Exception(errorMessage);
      }
    } on Exception {
      rethrow;
    } catch (e) {
      debugPrint('UnaniSubscriptionService.createSubscriptionPlan error: $e');
      throw Exception('Unable to reach server. Please check connection.');
    }
  }

  /// Updates an existing subscription plan via PUT /api/admin/unani/subscriptions/:id
  Future<UnaniSubscriptionModel> updateSubscriptionPlan({
    required String id,
    required Map<String, dynamic> updateData,
  }) async {
    final url = Uri.parse('$_subscriptionsUrl/$id');
    final headers = await _getHeaders();

    int duration = 1;
    String durationUnit = 'months';
    final frequency = updateData['frequency']?.toString() ?? 'Monthly';
    switch (frequency.toLowerCase().trim()) {
      case 'monthly':
        duration = 1;
        durationUnit = 'months';
        break;
      case 'quarterly':
        duration = 3;
        durationUnit = 'months';
        break;
      case 'half yearly':
        duration = 6;
        durationUnit = 'months';
        break;
      case 'yearly':
        duration = 1;
        durationUnit = 'years';
        break;
      case 'lifetime':
        duration = 99;
        durationUnit = 'years';
        break;
      default:
        duration = 1;
        durationUnit = 'months';
    }

    final transformedData = {
      if (updateData.containsKey('title')) 'name': updateData['title'],
      if (updateData.containsKey('price')) 'price': updateData['price'],
      if (updateData.containsKey('description'))
        'description': updateData['description'],
      if (updateData.containsKey('frequency')) 'frequency': frequency,
      if (updateData.containsKey('billingSuffix'))
        'billingSuffix': updateData['billingSuffix'],
      if (updateData.containsKey('features'))
        'features': updateData['features'],
      if (updateData.containsKey('isMostPopular'))
        'isMostPopular': updateData['isMostPopular'],
      if (updateData.containsKey('status'))
        'isActive': updateData['status'].toString().toLowerCase() == 'active',
      'duration': duration,
      'durationUnit': durationUnit,
    };

    debugPrint('API URL (PUT Subscription): $url');
    debugPrint('PAYLOAD: ${json.encode(transformedData)}');

    try {
      final response = await http.put(
        url,
        headers: headers,
        body: json.encode(transformedData),
      );

      debugPrint('STATUS (PUT Subscription): ${response.statusCode}');
      debugPrint('RESPONSE BODY: ${response.body}');

      Map<String, dynamic> responseData = {};
      try {
        final decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic>) responseData = decoded;
      } catch (_) {}

      if (response.statusCode == 200 || response.statusCode == 201) {
        final dynamic planJson =
            responseData['data'] ??
            responseData['subscription'] ??
            responseData['plan'] ??
            responseData;

        if (planJson is Map<String, dynamic>) {
          return UnaniSubscriptionModel.fromJson(planJson);
        }
        throw Exception('Invalid plan data returned from server');
      } else {
        String errorMessage =
            responseData['message'] ??
            responseData['error'] ??
            'Failed to update subscription plan (Status: ${response.statusCode})';
        throw Exception(errorMessage);
      }
    } on Exception {
      rethrow;
    } catch (e) {
      debugPrint('UnaniSubscriptionService.updateSubscriptionPlan error: $e');
      throw Exception('Unable to connect to server. Please check connection.');
    }
  }

  /// Deletes a subscription plan via DELETE /api/admin/unani/subscriptions/:id
  Future<bool> deleteSubscriptionPlan({required String id}) async {
    final url = Uri.parse('$_subscriptionsUrl/$id');
    final headers = await _getHeaders();

    debugPrint('API URL (DELETE Subscription): $url');

    try {
      final response = await http.delete(url, headers: headers);

      debugPrint('STATUS (DELETE Subscription): ${response.statusCode}');
      debugPrint('RESPONSE BODY: ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 204) {
        return true;
      } else {
        Map<String, dynamic> responseData = {};
        try {
          final decoded = json.decode(response.body);
          if (decoded is Map<String, dynamic>) responseData = decoded;
        } catch (_) {}

        String errorMessage =
            responseData['message'] ??
            responseData['error'] ??
            'Failed to delete subscription plan (Status: ${response.statusCode})';
        throw Exception(errorMessage);
      }
    } on Exception {
      rethrow;
    } catch (e) {
      debugPrint('UnaniSubscriptionService.deleteSubscriptionPlan error: $e');
      throw Exception('Unable to connect to server. Please check connection.');
    }
  }
}
