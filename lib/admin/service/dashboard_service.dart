import 'dart:async';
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

  static const Duration _timeout = Duration(seconds: 20);

  static Future<String?> _resolveToken() async {
    final adminToken = await AdminStorage.getAdminToken();
    if (adminToken != null && adminToken.trim().isNotEmpty) {
      return adminToken.trim();
    }
    final generalToken = await AuthService().getToken();
    if (generalToken != null && generalToken.trim().isNotEmpty) {
      return generalToken.trim();
    }
    return null;
  }

  static Future<Map<String, dynamic>> fetchDashboardStats({
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh &&
        _cachedStats != null &&
        _lastStatsFetch != null &&
        DateTime.now().difference(_lastStatsFetch!) < _cacheTtl) {
      return _cachedStats!;
    }

    final token = await _resolveToken();
    if (token == null || token.isEmpty) {
      throw Exception('Admin authentication required. Please log in.');
    }

    final url = Uri.parse(ApiConstants.adminDashboardStats);
    final stopwatch = Stopwatch()..start();

    try {
      final response = await http
          .get(
            url,
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(_timeout);

      stopwatch.stop();
      PerfLogger.logApi(
        'GET',
        url.toString(),
        stopwatch.elapsed,
        statusCode: response.statusCode,
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final decoded = json.decode(response.body);
        Map<String, dynamic> data = {};
        if (decoded is Map<String, dynamic>) {
          if (decoded['success'] == true &&
              decoded['data'] is Map<String, dynamic>) {
            data = decoded['data'] as Map<String, dynamic>;
          } else {
            data = decoded;
          }
        }
        _cachedStats = data;
        _lastStatsFetch = DateTime.now();
        return data;
      } else if (response.statusCode == 401) {
        throw Exception(
          'Session expired or unauthorized. Please log in again.',
        );
      } else if (response.statusCode == 403) {
        throw Exception('Access forbidden (403). Admin permissions required.');
      } else if (response.statusCode == 502) {
        throw Exception(
          'Backend service is temporarily unavailable (502 Bad Gateway). The server may be restarting. Please retry in a moment.',
        );
      } else if (response.statusCode == 503) {
        throw Exception(
          'Backend service is temporarily unavailable (503 Service Unavailable). Please retry shortly.',
        );
      } else if (response.statusCode == 504) {
        throw Exception(
          'Gateway timeout (504). The server took too long to respond. Please retry.',
        );
      } else {
        String msg =
            'Failed to fetch dashboard stats (Status: ${response.statusCode}).';
        try {
          final decoded = json.decode(response.body);
          if (decoded is Map && decoded['message'] != null) {
            msg = decoded['message'].toString();
          }
        } catch (_) {}
        throw Exception(msg);
      }
    } on TimeoutException {
      throw Exception(
        'The server is taking too long to respond. The backend may be starting up — please wait a moment and retry.',
      );
    } catch (e) {
      debugPrint('[DashboardService] fetchDashboardStats error: $e');
      rethrow;
    }
  }

  static Future<List<dynamic>> fetchRecentActivities({
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh &&
        _cachedActivities != null &&
        _lastActivitiesFetch != null &&
        DateTime.now().difference(_lastActivitiesFetch!) < _cacheTtl) {
      return _cachedActivities!;
    }

    final token = await _resolveToken();
    if (token == null || token.isEmpty) {
      throw Exception('Admin authentication required. Please log in.');
    }

    final url = Uri.parse(ApiConstants.adminActivities);
    final stopwatch = Stopwatch()..start();

    try {
      final response = await http
          .get(
            url,
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(_timeout);

      stopwatch.stop();
      PerfLogger.logApi(
        'GET',
        url.toString(),
        stopwatch.elapsed,
        statusCode: response.statusCode,
      );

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
      } else if (response.statusCode == 401) {
        throw Exception(
          'Session expired or unauthorized. Please log in again.',
        );
      } else if (response.statusCode == 403) {
        throw Exception('Access forbidden (403). Admin permissions required.');
      } else if (response.statusCode == 502) {
        throw Exception(
          'Backend service is temporarily unavailable (502 Bad Gateway). Please retry in a moment.',
        );
      } else if (response.statusCode == 503) {
        throw Exception(
          'Backend service is temporarily unavailable (503 Service Unavailable). Please retry shortly.',
        );
      } else if (response.statusCode == 504) {
        throw Exception('Gateway timeout (504). Please retry.');
      } else {
        String msg =
            'Failed to fetch recent activities (Status: ${response.statusCode}).';
        try {
          final decoded = json.decode(response.body);
          if (decoded is Map && decoded['message'] != null) {
            msg = decoded['message'].toString();
          }
        } catch (_) {}
        throw Exception(msg);
      }
    } on TimeoutException {
      throw Exception(
        'The server is taking too long to respond. Please wait a moment and retry.',
      );
    } catch (e) {
      debugPrint('[DashboardService] fetchRecentActivities error: $e');
      rethrow;
    }
  }
}
