import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:homeopathy/core/constants/api_constants.dart';
import 'package:homeopathy/models/admin_notification_model.dart';
import 'package:homeopathy/services/auth_service.dart';
import 'package:homeopathy/services/student_api_service.dart'
    show UnauthorizedException;

/// HTTP client service for Admin Subscription Notification endpoints:
/// - `GET /api/admin/notifications`
/// - `PATCH /api/admin/notifications/:id/read`
/// - `PATCH /api/admin/notifications/read-all`
/// - `POST /api/admin/subscriptions/:studentId/send-reminder`
class AdminNotificationService {
  AdminNotificationService({
    http.Client? client,
    this.tokenProvider,
  }) : _injectedClient = client;

  final http.Client? _injectedClient;
  final Future<String?> Function()? tokenProvider;

  Future<http.Response> _get(Uri uri, Map<String, String> headers) {
    return _injectedClient != null
        ? _injectedClient.get(uri, headers: headers)
        : http.get(uri, headers: headers);
  }

  Future<http.Response> _patch(
    Uri uri,
    Map<String, String> headers, {
    String? body,
  }) {
    return _injectedClient != null
        ? _injectedClient.patch(uri, headers: headers, body: body)
        : http.patch(uri, headers: headers, body: body);
  }

  Future<http.Response> _post(
    Uri uri,
    Map<String, String> headers, {
    String? body,
  }) {
    return _injectedClient != null
        ? _injectedClient.post(uri, headers: headers, body: body)
        : http.post(uri, headers: headers, body: body);
  }

  Future<Map<String, String>> _getHeaders() async {
    final token = tokenProvider != null
        ? await tokenProvider!()
        : await AuthService().getAdminToken();
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null && token.trim().isNotEmpty)
        'Authorization': 'Bearer ${token.trim()}',
    };
  }

  Future<void> _handleUnauthorized() async {
    if (tokenProvider == null) {
      try {
        await AuthService().logout();
      } catch (_) {}
    }
    throw const UnauthorizedException('Session expired. Please log in again.');
  }

  String _extractErrorMessage(http.Response response, String fallback) {
    try {
      final decoded = json.decode(response.body);
      if (decoded is Map) {
        final msg = (decoded['message'] ?? decoded['error'] ?? '').toString().trim();
        if (msg.isNotEmpty) return msg;
      }
    } catch (_) {}
    return '$fallback (Status: ${response.statusCode})';
  }

  /// Fetches admin notifications from `GET /api/admin/notifications`,
  /// optionally filtering by exact notification [type]/[bucket], [isRead],
  /// [includeExpiredRoster], and [limit].
  Future<AdminNotificationsResponse> fetchNotifications({
    String? type,
    String? bucket,
    bool? isRead,
    bool includeExpiredRoster = false,
    int page = 1,
    int limit = 50,
  }) async {
    final Map<String, String> queryParams = {
      'page': page.clamp(1, 1000000).toString(),
      'limit': limit.clamp(1, 100).toString(),
    };
    if (type != null && type.trim().isNotEmpty && type.trim() != 'All') {
      queryParams['type'] = type.trim();
      final mappedBucket = AdminNotification.reminderBucketFromType(type);
      if (mappedBucket != null) {
        queryParams['bucket'] = mappedBucket;
      }
    } else if (bucket != null &&
        bucket.trim().isNotEmpty &&
        bucket.trim().toLowerCase() != 'all') {
      queryParams['bucket'] = bucket.trim();
    }
    if (isRead != null) {
      queryParams['isRead'] = isRead ? 'true' : 'false';
      queryParams['readStatus'] = isRead ? 'read' : 'unread';
    }
    if (includeExpiredRoster) {
      queryParams['includeExpiredRoster'] = 'true';
    }

    final baseUri = Uri.parse(ApiConstants.adminNotifications);
    final uri = baseUri.replace(queryParameters: queryParams);
    final headers = await _getHeaders();

    final response =
        await _get(uri, headers).timeout(const Duration(seconds: 20));
    debugPrint(
      '[AdminNotificationService] GET $uri -> ${response.statusCode}',
    );

    if (response.statusCode == 200) {
      final decoded = json.decode(response.body);
      if (decoded is Map<String, dynamic>) {
        final rawList = decoded['data'] ?? decoded['notifications'] ?? const [];
        final items = rawList is List
            ? rawList
                .whereType<Map>()
                .map(
                  (e) => AdminNotification.fromJson(
                    Map<String, dynamic>.from(e),
                  ),
                )
                .where((n) =>
                    n.type.isEmpty ||
                    AdminNotification.isAllowedExpiryType(n.type))
                .toList()
            : <AdminNotification>[];

        final rawRoster = decoded['expiredStudents'];
        final roster = rawRoster is List
            ? rawRoster
                .whereType<Map>()
                .map(
                  (e) => ExpiredStudentItem.fromJson(
                    Map<String, dynamic>.from(e),
                  ),
                )
                .toList()
            : <ExpiredStudentItem>[];

        final unreadCount = decoded['unreadCount'] is num
            ? (decoded['unreadCount'] as num).toInt()
            : items.where((n) => !n.isRead).length;
        final count = decoded['count'] is num
            ? (decoded['count'] as num).toInt()
            : items.length;
        final pagination = decoded['pagination'] is Map
            ? Map<String, dynamic>.from(decoded['pagination'] as Map)
            : const <String, dynamic>{};
        final totalCount = decoded['totalCount'] is num
            ? (decoded['totalCount'] as num).toInt()
            : pagination['total'] is num
                ? (pagination['total'] as num).toInt()
                : count;
        final expiredCount = decoded['expiredCount'] is num
            ? (decoded['expiredCount'] as num).toInt()
            : roster.length;

        return AdminNotificationsResponse(
          notifications: items,
          count: count,
          totalCount: totalCount,
          unreadCount: unreadCount,
          expiredStudents: roster,
          expiredCount: expiredCount,
          page: page,
          limit: limit,
        );
      }
      return AdminNotificationsResponse(
        notifications: [],
        count: 0,
        totalCount: 0,
        unreadCount: 0,
        page: page,
        limit: limit,
      );
    }

    if (response.statusCode == 401) {
      await _handleUnauthorized();
    }
    throw Exception(
      _extractErrorMessage(response, 'Failed to load admin notifications'),
    );
  }

  /// Marks a single notification as read via `PATCH /api/admin/notifications/:id/read`.
  Future<AdminNotification> markNotificationRead(String notificationId) async {
    final cleanId = notificationId.trim();
    if (cleanId.isEmpty) {
      throw Exception('Notification ID is required.');
    }

    final uri = Uri.parse(ApiConstants.adminNotificationRead(cleanId));
    final headers = await _getHeaders();
    final response =
        await _patch(uri, headers).timeout(const Duration(seconds: 15));
    debugPrint(
      '[AdminNotificationService] PATCH $uri -> ${response.statusCode}',
    );

    if (response.statusCode == 200) {
      final decoded = json.decode(response.body);
      if (decoded is Map<String, dynamic>) {
        final data = decoded['data'] is Map
            ? Map<String, dynamic>.from(decoded['data'] as Map)
            : decoded;
        return AdminNotification.fromJson(data);
      }
      return AdminNotification(
        id: cleanId,
        type: '',
        studentId: '',
        title: 'Notification',
        message: '',
        isRead: true,
        readAt: DateTime.now(),
      );
    }

    if (response.statusCode == 401) {
      await _handleUnauthorized();
    }
    throw Exception(
      _extractErrorMessage(response, 'Failed to mark notification as read'),
    );
  }

  /// Marks all unread notifications as read via `PATCH /api/admin/notifications/read-all`.
  Future<int> markAllNotificationsRead() async {
    final uri = Uri.parse(ApiConstants.adminNotificationsReadAll);
    final headers = await _getHeaders();
    final response =
        await _patch(uri, headers).timeout(const Duration(seconds: 15));
    debugPrint(
      '[AdminNotificationService] PATCH $uri -> ${response.statusCode}',
    );

    if (response.statusCode == 200) {
      final decoded = json.decode(response.body);
      if (decoded is Map<String, dynamic> && decoded['modifiedCount'] is num) {
        return (decoded['modifiedCount'] as num).toInt();
      }
      return 0;
    }

    if (response.statusCode == 401) {
      await _handleUnauthorized();
    }
    throw Exception(
      _extractErrorMessage(response, 'Failed to mark all notifications as read'),
    );
  }

  /// Triggers an expiry reminder notification for [studentId] via
  /// `POST /api/admin/subscriptions/:studentId/send-reminder`.
  Future<AdminNotification?> sendReminder({
    required String studentId,
    String? type,
    String? message,
  }) async {
    final cleanStudentId = studentId.trim();
    if (cleanStudentId.isEmpty) {
      throw Exception('Student ID is required to send a reminder.');
    }

    final uri =
        Uri.parse(ApiConstants.adminSubscriptionSendReminder(cleanStudentId));
    final headers = await _getHeaders();
    final payload = <String, dynamic>{
      if (type != null && type.trim().isNotEmpty) 'type': type.trim(),
      if (message != null && message.trim().isNotEmpty)
        'message': message.trim(),
    };

    final response = await _post(
      uri,
      headers,
      body: json.encode(payload),
    ).timeout(const Duration(seconds: 20));
    debugPrint(
      '[AdminNotificationService] POST $uri -> ${response.statusCode}',
    );

    if (response.statusCode == 200 || response.statusCode == 201) {
      final decoded = json.decode(response.body);
      if (decoded is Map<String, dynamic>) {
        final rawData = decoded['data'] ?? decoded['notification'];
        if (rawData is Map) {
          final nestedNotification = rawData['notification'];
          final notificationData = nestedNotification is Map
              ? Map<String, dynamic>.from(nestedNotification)
              : Map<String, dynamic>.from(rawData);
          if (decoded['reminderSent'] == true ||
              rawData['reminderSent'] == true) {
            notificationData['reminderSent'] = true;
          }
          return AdminNotification.fromJson(
            notificationData,
          );
        }
      }
      return null;
    }

    if (response.statusCode == 401) {
      await _handleUnauthorized();
    }
    throw Exception(
      _extractErrorMessage(response, 'Failed to send subscription reminder'),
    );
  }
}
