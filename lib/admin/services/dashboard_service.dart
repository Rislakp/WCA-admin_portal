import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../core/constants/api_constants.dart';
import '../../services/auth_service.dart';

class DashboardService {
  static Future<Map<String, dynamic>> fetchDashboardStats() async {
    final token = await AdminStorage.getAdminToken();
    if (token == null || token.isEmpty) {
      throw Exception('Not authenticated. Please log in.');
    }

    final url = Uri.parse(ApiConstants.adminDashboardStats);
    final response = await http.get(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode == 200 || response.statusCode == 201) {
      final decoded = json.decode(response.body);
      if (decoded['success'] == true) {
        return decoded['data'] ?? {};
      }
      return decoded; // Fallback in case there is no nested 'data' key
    } else {
      throw Exception('Failed to fetch dashboard stats (Status ${response.statusCode})');
    }
  }

  static Future<List<dynamic>> fetchRecentActivities() async {
    final token = await AdminStorage.getAdminToken();
    if (token == null || token.isEmpty) {
      throw Exception('Not authenticated. Please log in.');
    }

    final url = Uri.parse(ApiConstants.adminActivities);
    final response = await http.get(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode == 200 || response.statusCode == 201) {
      final decoded = json.decode(response.body);
      if (decoded['success'] == true) {
        return decoded['data'] ?? [];
      }
      return decoded is List ? decoded : []; 
    } else {
      throw Exception('Failed to fetch recent activities (Status ${response.statusCode})');
    }
  }
}
