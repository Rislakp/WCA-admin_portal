import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../core/constants/api_constants.dart';
import '../../services/auth_service.dart';
import '../../utils/perf_logger.dart';

class DashboardService {
  static Map<String, dynamic>? _cachedStats;
  static DateTime? _lastStatsFetch;
  static List<dynamic>? _cachedActivities;
  static DateTime? _lastActivitiesFetch;
  static const Duration _cacheTtl = Duration(seconds: 60);

  /// Clears in-memory dashboard cache
  static void clearCache() {
    _cachedStats = null;
    _lastStatsFetch = null;
    _cachedActivities = null;
    _lastActivitiesFetch = null;
  }

  static Future<Map<String, dynamic>> fetchDashboardStats({bool forceRefresh = false}) async {
    if (!forceRefresh &&
        _cachedStats != null &&
        _lastStatsFetch != null &&
        DateTime.now().difference(_lastStatsFetch!) < _cacheTtl) {
      return _cachedStats!;
    }

    final token = await AdminStorage.getAdminToken();
    if (token == null || token.isEmpty) {
      return _cachedStats ?? {};
    }

    final url = Uri.parse(ApiConstants.adminDashboardStats);
    final stopwatch = Stopwatch()..start();

    try {
      final response = await http.get(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 10));

      stopwatch.stop();
      PerfLogger.logApi('GET', url.toString(), stopwatch.elapsed, statusCode: response.statusCode);

      if (response.statusCode == 200 || response.statusCode == 201) {
        final decoded = json.decode(response.body);
        Map<String, dynamic> data = {};
        if (decoded is Map<String, dynamic>) {
          if (decoded['success'] == true && decoded['data'] is Map<String, dynamic>) {
            data = decoded['data'] as Map<String, dynamic>;
          } else {
            data = decoded;
          }
        }
        _cachedStats = data;
        _lastStatsFetch = DateTime.now();
        return data;
      }
    } catch (e) {
      debugPrint('[DashboardService] fetchDashboardStats error: $e');
    }

    return _cachedStats ?? {};
  }

  static Future<List<dynamic>> fetchRecentActivities({bool forceRefresh = false}) async {
    if (!forceRefresh &&
        _cachedActivities != null &&
        _lastActivitiesFetch != null &&
        DateTime.now().difference(_lastActivitiesFetch!) < _cacheTtl) {
      return _cachedActivities!;
    }

    final token = await AdminStorage.getAdminToken();
    if (token == null || token.isEmpty) {
      return _cachedActivities ?? [];
    }

    final url = Uri.parse(ApiConstants.adminActivities);
    final stopwatch = Stopwatch()..start();

    try {
      final response = await http.get(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 10));

      stopwatch.stop();
      PerfLogger.logApi('GET', url.toString(), stopwatch.elapsed, statusCode: response.statusCode);

      if (response.statusCode == 200 || response.statusCode == 201) {
        final decoded = json.decode(response.body);
        List<dynamic> list = [];
        if (decoded is Map<String, dynamic>) {
          if (decoded['success'] == true && decoded['data'] is List) {
            list = decoded['data'] as List;
          } else if (decoded['activities'] is List) {
            list = decoded['activities'] as List;
          }
        } else if (decoded is List) {
          list = decoded;
        }
        _cachedActivities = list;
        _lastActivitiesFetch = DateTime.now();
        return list;
      }
    } catch (e) {
      debugPrint('[DashboardService] fetchRecentActivities error: $e');
    }

    return _cachedActivities ?? [];
  }
}
