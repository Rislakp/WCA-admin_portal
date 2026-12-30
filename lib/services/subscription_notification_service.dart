import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:homeopathy/core/constants/api_constants.dart';
import 'package:homeopathy/services/auth_service.dart';

class AdminSubscriptionNotification {
  final String id;
  final String type;
  final String reminderBucket;
  final String title;
  final String message;
  final String studentId;
  final String studentName;
  final String studentEmail;
  final String courseName;
  final String planName;
  final DateTime? expiresAt;
  final int? daysExpired;
  final bool isRead;
  final DateTime? createdAt;

  const AdminSubscriptionNotification({
    required this.id,
    required this.type,
    required this.reminderBucket,
    required this.title,
    required this.message,
    required this.studentId,
    required this.studentName,
    required this.studentEmail,
    required this.courseName,
    required this.planName,
    this.expiresAt,
    this.daysExpired,
    required this.isRead,
    this.createdAt,
  });

  static const Set<String> allowedTypes = {
    '7 Days Remaining',
    '3 Days Remaining',
    '1 Day Remaining',
    'Subscription Expired',
  };

  static String bucketFromType(String type) {
    switch (type.trim()) {
      case '7 Days Remaining':
        return '7_days_remaining';
      case '3 Days Remaining':
        return '3_days_remaining';
      case '1 Day Remaining':
        return '1_day_remaining';
      case 'Subscription Expired':
        return 'expired';
      default:
        return '';
    }
  }

  factory AdminSubscriptionNotification.fromJson(Map<String, dynamic> json) {
    final rawStudent = json['studentId'];
    final studentMap = rawStudent is Map ? rawStudent : null;
    final rawSub = json['subscriptionId'];
    final subMap = rawSub is Map ? rawSub : null;
    final meta = json['metadata'] is Map ? json['metadata'] as Map : const {};

    final type = (json['type'] ?? '').toString().trim();
    final bucket = (json['reminderBucket'] ?? '').toString().trim().isNotEmpty
        ? json['reminderBucket'].toString().trim()
        : bucketFromType(type);

    final studentId = studentMap != null
        ? (studentMap['_id'] ?? studentMap['id'] ?? '').toString().trim()
        : (rawStudent ?? '').toString().trim();

    final studentName = (json['studentName'] ??
            studentMap?['name'] ??
            meta['studentName'] ??
            'Unknown Student')
        .toString()
        .trim();

    final studentEmail = (json['studentEmail'] ??
            studentMap?['email'] ??
            meta['studentEmail'] ??
            '')
        .toString()
        .trim();

    final courseName = (json['courseName'] ??
            meta['courseName'] ??
            studentMap?['course'] ??
            studentMap?['preferredCourse'] ??
            '')
        .toString()
        .trim();

    final planName = (json['planName'] ??
            subMap?['plan'] ??
            meta['plan'] ??
            meta['planName'] ??
            '')
        .toString()
        .trim();

    final expiresRaw = json['expiredAt'] ??
        json['expiresAt'] ??
        subMap?['expiryDate'] ??
        meta['expiryDate'] ??
        meta['expiresAt'];

    final daysExpiredRaw = json['daysExpired'];
    final daysExpired = daysExpiredRaw != null
        ? int.tryParse(daysExpiredRaw.toString())
        : null;

    return AdminSubscriptionNotification(
      id: (json['_id'] ?? json['id'] ?? '').toString().trim(),
      type: type,
      reminderBucket: bucket,
      title: (json['title'] ?? type).toString().trim(),
      message: (json['message'] ?? '').toString().trim(),
      studentId: studentId,
      studentName: studentName.isEmpty ? 'Unknown Student' : studentName,
      studentEmail: studentEmail,
      courseName: courseName,
      planName: planName,
      expiresAt: expiresRaw != null ? DateTime.tryParse(expiresRaw.toString()) : null,
      daysExpired: daysExpired,
      isRead: json['isRead'] == true,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
    );
  }
}

class ExpiredStudentSummary {
  final String studentId;
  final String studentName;
  final String studentEmail;
  final String courseName;
  final String planName;
  final DateTime? expiresAt;
  final int? daysExpired;

  const ExpiredStudentSummary({
    required this.studentId,
    required this.studentName,
    required this.studentEmail,
    required this.courseName,
    required this.planName,
    this.expiresAt,
    this.daysExpired,
  });

  factory ExpiredStudentSummary.fromJson(Map<String, dynamic> json) {
    final expiresRaw = json['expiredAt'] ?? json['expiresAt'];
    final daysRaw = json['daysExpired'];
    final name = (json['studentName'] ?? 'Unknown Student').toString().trim();
    return ExpiredStudentSummary(
      studentId: (json['studentId'] ?? '').toString().trim(),
      studentName: name.isEmpty ? 'Unknown Student' : name,
      studentEmail: (json['studentEmail'] ?? '').toString().trim(),
      courseName: (json['courseName'] ?? '').toString().trim(),
      planName: (json['planName'] ?? '').toString().trim(),
      expiresAt: expiresRaw != null ? DateTime.tryParse(expiresRaw.toString()) : null,
      daysExpired: daysRaw != null ? int.tryParse(daysRaw.toString()) : null,
    );
  }
}

class AdminNotificationFeedResult {
  final List<AdminSubscriptionNotification> items;
  final List<ExpiredStudentSummary> expiredStudents;
  final int totalCount;
  final int unreadCount;
  final int page;
  final int limit;

  const AdminNotificationFeedResult({
    required this.items,
    this.expiredStudents = const [],
    required this.totalCount,
    required this.unreadCount,
    required this.page,
    required this.limit,
  });
}

class SubscriptionNotificationService {
  final http.Client? _httpClient;
  final Future<String?> Function()? _tokenProvider;

  SubscriptionNotificationService({
    http.Client? client,
    Future<String?> Function()? tokenProvider,
  })  : _httpClient = client,
        _tokenProvider = tokenProvider;

  Future<Map<String, String>> _getHeaders() async {
    String? token;
    if (_tokenProvider != null) {
      token = await _tokenProvider();
    } else {
      token = await AuthService().getAdminToken();
      token ??= await AuthService().getToken();
    }
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null && token.trim().isNotEmpty)
        'Authorization': 'Bearer ${token.trim()}',
    };
  }

  Future<http.Response> _get(Uri url, Map<String, String> headers) {
    final c = _httpClient;
    return c != null ? c.get(url, headers: headers) : http.get(url, headers: headers);
  }

  Future<http.Response> _patch(Uri url, Map<String, String> headers, {Object? body}) {
    final c = _httpClient;
    return c != null
        ? c.patch(url, headers: headers, body: body)
        : http.patch(url, headers: headers, body: body);
  }

  Future<http.Response> _post(Uri url, Map<String, String> headers, {Object? body}) {
    final c = _httpClient;
    return c != null
        ? c.post(url, headers: headers, body: body)
        : http.post(url, headers: headers, body: body);
  }

  Future<AdminNotificationFeedResult> fetchNotifications({
    String? bucket,
    String? readStatus,
    int page = 1,
    int limit = 50,
  }) async {
    final queryParams = <String, String>{
      'page': '$page',
      'limit': '$limit',
    };
    if (bucket != null && bucket.trim().isNotEmpty && bucket != 'all') {
      queryParams['bucket'] = bucket.trim();
    }
    if (bucket == null || bucket == 'all' || bucket == 'expired') {
      queryParams['includeExpiredRoster'] = 'true';
    }
    if (readStatus != null && readStatus.trim().isNotEmpty && readStatus != 'all') {
      queryParams['readStatus'] = readStatus.trim();
    }

    final baseUri = Uri.parse(ApiConstants.adminNotifications);
    final uri = baseUri.replace(queryParameters: queryParams);
    final headers = await _getHeaders();
    final response = await _get(uri, headers).timeout(const Duration(seconds: 20));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Failed to load notifications (${response.statusCode}).');
    }

    final decoded = json.decode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw Exception('Invalid notifications response.');
    }

    final rawList = decoded['data'] is List ? decoded['data'] as List : const [];
    final items = rawList
        .whereType<Map>()
        .map((m) => AdminSubscriptionNotification.fromJson(Map<String, dynamic>.from(m)))
        .where((n) => AdminSubscriptionNotification.allowedTypes.contains(n.type))
        .toList();

    final rawExpired = decoded['expiredStudents'] is List
        ? decoded['expiredStudents'] as List
        : const [];
    final expiredStudents = rawExpired
        .whereType<Map>()
        .map((m) => ExpiredStudentSummary.fromJson(Map<String, dynamic>.from(m)))
        .toList();

    final totalCount = int.tryParse((decoded['totalCount'] ?? decoded['count'] ?? items.length).toString()) ?? items.length;
    final unreadCount = int.tryParse((decoded['unreadCount'] ?? 0).toString()) ?? 0;

    return AdminNotificationFeedResult(
      items: items,
      expiredStudents: expiredStudents,
      totalCount: totalCount,
      unreadCount: unreadCount,
      page: page,
      limit: limit,
    );
  }

  Future<void> markRead(String notificationId) async {
    final uri = Uri.parse(ApiConstants.adminNotificationRead(notificationId));
    final headers = await _getHeaders();
    final response = await _patch(uri, headers).timeout(const Duration(seconds: 15));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Failed to mark notification as read.');
    }
  }

  Future<void> markAllRead({String? bucket}) async {
    final baseUri = Uri.parse(ApiConstants.adminNotificationsReadAll);
    final uri = (bucket != null && bucket.trim().isNotEmpty && bucket != 'all')
        ? baseUri.replace(queryParameters: {'bucket': bucket.trim()})
        : baseUri;
    final headers = await _getHeaders();
    final response = await _patch(uri, headers).timeout(const Duration(seconds: 15));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Failed to mark all notifications as read.');
    }
  }

  Future<void> sendReminder(
    String studentId, {
    String? bucket,
    String? type,
  }) async {
    final uri = Uri.parse(ApiConstants.sendSubscriptionReminder(studentId));
    final headers = await _getHeaders();
    final payload = <String, dynamic>{};
    if (bucket != null && bucket.trim().isNotEmpty) {
      payload['bucket'] = bucket.trim();
    } else if (type != null && type.trim().isNotEmpty) {
      payload['type'] = type.trim();
    }
    final response = await _post(
      uri,
      headers,
      body: json.encode(payload),
    ).timeout(const Duration(seconds: 20));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Failed to send subscription reminder.');
    }
  }

  Future<void> renewSubscription(
    String studentId, {
    required String plan,
  }) async {
    final uri = Uri.parse(ApiConstants.renewStudentSubscription(studentId));
    final headers = await _getHeaders();
    final response = await _post(
      uri,
      headers,
      body: json.encode({'plan': plan}),
    ).timeout(const Duration(seconds: 20));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Failed to renew subscription.');
    }
  }
}
