import 'dart:core';
import 'package:homeopathy/core/constants/api_constants.dart';
import 'package:homeopathy/admin/screens/unani/subscriptions/services/unani_subscription_service.dart';

void main() {
  print('Base URL: ${ApiConstants.baseUrl}');
  // Using reflection or just copying the logic to prove it:
  print('Subscription URL: ${ApiConstants.baseUrl}/admin/unani/subscriptions');
}
