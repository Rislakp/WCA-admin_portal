/// Model representing an admin subscription expiry notification from
/// `GET /api/admin/notifications` and related notification endpoints.
class AdminNotification {
  static const List<String> supportedTypes = [
    '7 Days Remaining',
    '3 Days Remaining',
    '1 Day Remaining',
    'Subscription Expired',
  ];

  static const Map<String, String> bucketForType = {
    '7 Days Remaining': '7_days_remaining',
    '3 Days Remaining': '3_days_remaining',
    '1 Day Remaining': '1_day_remaining',
    'Subscription Expired': 'expired',
  };

  static String? reminderBucketFromType(String type) =>
      bucketForType[type.trim()];

  static bool isAllowedExpiryType(String type) {
    final norm = type.trim().toLowerCase();
    return supportedTypes.any((t) => t.toLowerCase() == norm) ||
        bucketForType.values.contains(norm);
  }

  static String formatExpiredAgoLabel(
    int? daysExpired, {
    bool isExpired = true,
  }) {
    if (!isExpired && daysExpired == null) return '';
    final d = daysExpired ?? 0;
    if (d <= 0) return 'Expired today';
    return d == 1 ? 'Expired 1 day ago' : 'Expired $d days ago';
  }

  final String id;
  final String type;
  final String? reminderBucket;
  final String studentId;
  final String studentName;
  final String studentEmail;
  final String courseName;
  final String planName;
  final DateTime? expiresAt;
  final DateTime? expiredAt;
  final int? daysExpired;
  final String? subscriptionId;
  final String title;
  final String message;
  final bool isRead;
  final DateTime? readAt;
  final bool reminderSent;
  final String fcmStatus;
  final Map<String, dynamic> metadata;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const AdminNotification({
    required this.id,
    required this.type,
    this.reminderBucket,
    required this.studentId,
    this.studentName = 'Student',
    this.studentEmail = '',
    this.courseName = '',
    this.planName = '',
    this.expiresAt,
    this.expiredAt,
    this.daysExpired,
    this.subscriptionId,
    required this.title,
    required this.message,
    this.isRead = false,
    this.readAt,
    this.reminderSent = false,
    this.fcmStatus = 'not_configured',
    this.metadata = const {},
    this.createdAt,
    this.updatedAt,
  });

  bool get isReminder =>
      type == '7 Days Remaining' ||
      type == '3 Days Remaining' ||
      type == '1 Day Remaining';

  bool get isExpired =>
      type == 'Subscription Expired' || reminderBucket == 'expired';

  bool get canSendReminder =>
      studentId.trim().isNotEmpty && (isReminder || isExpired);

  DateTime? get displayDate => createdAt ?? updatedAt ?? readAt;

  String? get expiredAgoLabel {
    if (!isExpired && daysExpired == null && expiredAt == null) return null;
    final int? effectiveDays =
        daysExpired ??
        (expiredAt != null
            ? DateTime.now().difference(expiredAt!).inDays.clamp(0, 99999)
            : null);
    if (effectiveDays == null && !isExpired) return null;
    return formatExpiredAgoLabel(effectiveDays, isExpired: isExpired);
  }

  int? get remainingDays {
    final raw = metadata['remainingDays'] ?? metadata['daysRemaining'];
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    final parsed = int.tryParse(raw?.toString() ?? '');
    if (parsed != null) return parsed;
    if (type == '7 Days Remaining') return 7;
    if (type == '3 Days Remaining') return 3;
    if (type == '1 Day Remaining') return 1;
    if (type == 'Subscription Expired') return 0;
    return null;
  }

  static DateTime? _parseDate(dynamic raw) {
    if (raw == null) return null;
    if (raw is DateTime) return raw;
    final str = raw.toString().trim();
    if (str.isEmpty || str.toLowerCase() == 'null') return null;
    return DateTime.tryParse(str);
  }

  static int? _parseInt(dynamic raw) {
    if (raw == null) return null;
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    return int.tryParse(raw.toString().trim());
  }

  factory AdminNotification.fromJson(Map<String, dynamic> json) {
    final dynamic rawStudent = json['studentId'] ?? json['student'];
    String parsedStudentId = '';
    String parsedStudentName = (json['studentName'] ?? '').toString().trim();
    String parsedStudentEmail = (json['studentEmail'] ?? '').toString().trim();
    String parsedCourseName = (json['courseName'] ?? '').toString().trim();

    if (rawStudent is Map) {
      final studentMap = Map<String, dynamic>.from(rawStudent);
      parsedStudentId = (studentMap['_id'] ?? studentMap['id'] ?? '')
          .toString()
          .trim();
      if (parsedStudentName.isEmpty) {
        parsedStudentName = (studentMap['name'] ?? studentMap['fullName'] ?? '')
            .toString()
            .trim();
      }
      if (parsedStudentEmail.isEmpty) {
        parsedStudentEmail = (studentMap['email'] ?? '').toString().trim();
      }
      if (parsedCourseName.isEmpty) {
        parsedCourseName =
            (studentMap['courseName'] ?? studentMap['course'] ?? '')
                .toString()
                .trim();
      }
    } else if (rawStudent != null) {
      parsedStudentId = rawStudent.toString().trim();
    }

    final Map<String, dynamic> meta = json['metadata'] is Map
        ? Map<String, dynamic>.from(json['metadata'] as Map)
        : const {};

    if (parsedStudentName.isEmpty) {
      parsedStudentName = (meta['studentName'] ?? '').toString().trim();
    }
    if (parsedStudentEmail.isEmpty) {
      parsedStudentEmail = (meta['studentEmail'] ?? '').toString().trim();
    }
    if (parsedStudentName.isEmpty) {
      parsedStudentName = 'Student';
    }
    if (parsedCourseName.isEmpty) {
      parsedCourseName = (meta['courseName'] ?? meta['course'] ?? '')
          .toString()
          .trim();
    }

    final String parsedPlanName =
        (json['planName'] ??
                json['plan'] ??
                meta['planName'] ??
                meta['plan'] ??
                '')
            .toString()
            .trim();

    final DateTime? parsedExpiresAt = _parseDate(
      json['expiresAt'] ??
          json['expiryDate'] ??
          meta['expiresAt'] ??
          meta['expiryDate'],
    );
    final DateTime? parsedExpiredAt = _parseDate(
      json['expiredAt'] ?? meta['expiredAt'],
    );
    final int? parsedDaysExpired = _parseInt(
      json['daysExpired'] ?? meta['daysExpired'],
    );

    final String parsedType = (json['type'] ?? '').toString().trim();
    final String? parsedBucket =
        (json['reminderBucket'] ??
                meta['reminderBucket'] ??
                reminderBucketFromType(parsedType))
            ?.toString()
            .trim();

    final dynamic rawSub = json['subscriptionId'];
    final String? parsedSubId = rawSub is Map
        ? (rawSub['_id'] ?? rawSub['id'])?.toString().trim()
        : rawSub?.toString().trim();

    return AdminNotification(
      id: (json['_id'] ?? json['id'] ?? '').toString().trim(),
      type: parsedType,
      reminderBucket: (parsedBucket != null && parsedBucket.isNotEmpty)
          ? parsedBucket
          : null,
      studentId: parsedStudentId,
      studentName: parsedStudentName,
      studentEmail: parsedStudentEmail,
      courseName: parsedCourseName,
      planName: parsedPlanName,
      expiresAt: parsedExpiresAt,
      expiredAt: parsedExpiredAt,
      daysExpired: parsedDaysExpired,
      subscriptionId: (parsedSubId != null && parsedSubId.isNotEmpty)
          ? parsedSubId
          : null,
      title: (json['title'] ?? 'Subscription Notification').toString().trim(),
      message: (json['message'] ?? '').toString().trim(),
      isRead:
          json['isRead'] == true ||
          json['is_read'] == true ||
          json['read'] == true,
      readAt: _parseDate(json['readAt'] ?? json['read_at']),
      reminderSent:
          json['reminderSent'] == true ||
          json['manualReminderSent'] == true ||
          json['reminderSentAt'] != null ||
          json['lastReminderSentAt'] != null ||
          meta['reminderSent'] == true ||
          meta['manualReminderSent'] == true ||
          meta['reminderSentAt'] != null ||
          meta['lastReminderSentAt'] != null,
      fcmStatus: (json['fcmStatus'] ?? 'not_configured').toString().trim(),
      metadata: meta,
      createdAt: _parseDate(
        json['createdAt'] ?? json['created_at'] ?? json['date'],
      ),
      updatedAt: _parseDate(json['updatedAt'] ?? json['updated_at']),
    );
  }

  AdminNotification copyWith({
    String? id,
    String? type,
    String? reminderBucket,
    String? studentId,
    String? studentName,
    String? studentEmail,
    String? courseName,
    String? planName,
    DateTime? expiresAt,
    DateTime? expiredAt,
    int? daysExpired,
    String? subscriptionId,
    String? title,
    String? message,
    bool? isRead,
    DateTime? readAt,
    bool? reminderSent,
    String? fcmStatus,
    Map<String, dynamic>? metadata,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return AdminNotification(
      id: id ?? this.id,
      type: type ?? this.type,
      reminderBucket: reminderBucket ?? this.reminderBucket,
      studentId: studentId ?? this.studentId,
      studentName: studentName ?? this.studentName,
      studentEmail: studentEmail ?? this.studentEmail,
      courseName: courseName ?? this.courseName,
      planName: planName ?? this.planName,
      expiresAt: expiresAt ?? this.expiresAt,
      expiredAt: expiredAt ?? this.expiredAt,
      daysExpired: daysExpired ?? this.daysExpired,
      subscriptionId: subscriptionId ?? this.subscriptionId,
      title: title ?? this.title,
      message: message ?? this.message,
      isRead: isRead ?? this.isRead,
      readAt: readAt ?? this.readAt,
      reminderSent: reminderSent ?? this.reminderSent,
      fcmStatus: fcmStatus ?? this.fcmStatus,
      metadata: metadata ?? this.metadata,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      '_id': id,
      'type': type,
      if (reminderBucket != null) 'reminderBucket': reminderBucket,
      'studentId': studentId,
      'studentName': studentName,
      'studentEmail': studentEmail,
      if (courseName.isNotEmpty) 'courseName': courseName,
      if (planName.isNotEmpty) 'planName': planName,
      if (expiresAt != null) 'expiresAt': expiresAt!.toIso8601String(),
      if (expiredAt != null) 'expiredAt': expiredAt!.toIso8601String(),
      if (daysExpired != null) 'daysExpired': daysExpired,
      if (subscriptionId != null) 'subscriptionId': subscriptionId,
      'title': title,
      'message': message,
      'isRead': isRead,
      if (readAt != null) 'readAt': readAt!.toIso8601String(),
      'reminderSent': reminderSent,
      'fcmStatus': fcmStatus,
      'metadata': metadata,
      if (createdAt != null) 'createdAt': createdAt!.toIso8601String(),
      if (updatedAt != null) 'updatedAt': updatedAt!.toIso8601String(),
    };
  }
}

/// Hydrated expired-student roster item returned alongside expiry notifications.
class ExpiredStudentItem {
  final String studentId;
  final String studentName;
  final String studentEmail;
  final String courseName;
  final String planName;
  final DateTime? expiresAt;
  final DateTime? expiredAt;
  final int daysExpired;
  final String? subscriptionId;
  final bool reminderSent;

  const ExpiredStudentItem({
    required this.studentId,
    required this.studentName,
    this.studentEmail = '',
    this.courseName = '',
    this.planName = '',
    this.expiresAt,
    this.expiredAt,
    this.daysExpired = 0,
    this.subscriptionId,
    this.reminderSent = false,
  });

  String get expiredAgoLabel =>
      AdminNotification.formatExpiredAgoLabel(daysExpired, isExpired: true);

  factory ExpiredStudentItem.fromJson(Map<String, dynamic> json) {
    final rawStudent = json['studentId'] ?? json['student'];
    String sid = '';
    String name = (json['studentName'] ?? '').toString().trim();
    String email = (json['studentEmail'] ?? '').toString().trim();
    String course = (json['courseName'] ?? '').toString().trim();

    if (rawStudent is Map) {
      final m = Map<String, dynamic>.from(rawStudent);
      sid = (m['_id'] ?? m['id'] ?? '').toString().trim();
      if (name.isEmpty) name = (m['name'] ?? '').toString().trim();
      if (email.isEmpty) email = (m['email'] ?? '').toString().trim();
      if (course.isEmpty) course = (m['course'] ?? '').toString().trim();
    } else if (rawStudent != null) {
      sid = rawStudent.toString().trim();
    }

    return ExpiredStudentItem(
      studentId: sid,
      studentName: name.isNotEmpty ? name : 'Student',
      studentEmail: email,
      courseName: course,
      planName: (json['planName'] ?? json['plan'] ?? '').toString().trim(),
      expiresAt: AdminNotification._parseDate(
        json['expiresAt'] ?? json['expiryDate'],
      ),
      expiredAt: AdminNotification._parseDate(
        json['expiredAt'] ?? json['expiresAt'],
      ),
      daysExpired: AdminNotification._parseInt(json['daysExpired']) ?? 0,
      subscriptionId: json['subscriptionId']?.toString().trim(),
      reminderSent:
          json['reminderSent'] == true ||
          json['reminder_sent'] == true ||
          json['manualReminderSent'] == true ||
          json['reminderSentAt'] != null ||
          json['lastReminderSentAt'] != null,
    );
  }
}

/// Paginated/filtered response payload returned by `GET /api/admin/notifications`.
class AdminNotificationsResponse {
  final List<AdminNotification> notifications;
  final int count;
  final int totalCount;
  final int unreadCount;
  final List<ExpiredStudentItem> expiredStudents;
  final int expiredCount;
  final int page;
  final int limit;

  const AdminNotificationsResponse({
    required this.notifications,
    required this.count,
    int? totalCount,
    required this.unreadCount,
    this.expiredStudents = const [],
    this.expiredCount = 0,
    this.page = 1,
    this.limit = 50,
  }) : totalCount = totalCount ?? count;
}
