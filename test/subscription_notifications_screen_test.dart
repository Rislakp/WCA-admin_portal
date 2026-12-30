import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/admin/screens/notifications/notification_screen.dart';
import 'package:homeopathy/services/subscription_notification_service.dart';

class _FakeSubscriptionNotificationService
    extends SubscriptionNotificationService {
  List<AdminSubscriptionNotification> store = [
    AdminSubscriptionNotification(
      id: 'n1',
      type: '7 Days Remaining',
      reminderBucket: '7_days_remaining',
      title: 'Expiring in 7 days',
      message: 'Aarav subscription expires in 7 days',
      studentId: 's1',
      studentName: 'Aarav Sharma',
      studentEmail: 'aarav@example.com',
      courseName: 'BHMS Batch',
      planName: 'Quarterly',
      expiresAt: DateTime.utc(2027, 1, 5),
      isRead: false,
      createdAt: DateTime.utc(2026, 12, 29),
    ),
    AdminSubscriptionNotification(
      id: 'n2',
      type: 'Subscription Expired',
      reminderBucket: 'expired',
      title: 'Subscription Expired',
      message: 'Meera subscription has expired',
      studentId: 's2',
      studentName: 'Meera Khan',
      studentEmail: 'meera@example.com',
      courseName: 'AIAPGET',
      planName: 'Yearly',
      expiresAt: DateTime.utc(2026, 12, 28),
      daysExpired: 5,
      isRead: true,
      createdAt: DateTime.utc(2026, 12, 28),
    ),
  ];

  final List<ExpiredStudentSummary> expiredRoster = [
    ExpiredStudentSummary(
      studentId: 's2',
      studentName: 'Meera Khan',
      studentEmail: 'meera@example.com',
      courseName: 'AIAPGET',
      planName: 'Yearly',
      expiresAt: DateTime.utc(2026, 12, 28),
      daysExpired: 5,
    ),
  ];

  String? lastBucket;
  String? lastReadStatus;
  int sendReminderCalls = 0;

  @override
  Future<AdminNotificationFeedResult> fetchNotifications({
    String? bucket,
    String? readStatus,
    int page = 1,
    int limit = 50,
  }) async {
    lastBucket = bucket;
    lastReadStatus = readStatus;

    final bucketFiltered = (bucket == null || bucket == 'all')
        ? store
        : store.where((n) => n.reminderBucket == bucket).toList();

    final filtered = bucketFiltered.where((n) {
      if (readStatus == 'unread') return !n.isRead;
      if (readStatus == 'read') return n.isRead;
      return true;
    }).toList();

    final unreadCount = bucketFiltered.where((n) => !n.isRead).length;
    final showRoster = bucket == null || bucket == 'all' || bucket == 'expired';
    return AdminNotificationFeedResult(
      items: filtered,
      expiredStudents: showRoster ? expiredRoster : const [],
      totalCount: filtered.length,
      unreadCount: unreadCount,
      page: page,
      limit: limit,
    );
  }

  @override
  Future<void> markRead(String notificationId) async {
    store = store.map((n) {
      if (n.id != notificationId) return n;
      return AdminSubscriptionNotification(
        id: n.id,
        type: n.type,
        reminderBucket: n.reminderBucket,
        title: n.title,
        message: n.message,
        studentId: n.studentId,
        studentName: n.studentName,
        studentEmail: n.studentEmail,
        courseName: n.courseName,
        planName: n.planName,
        expiresAt: n.expiresAt,
        isRead: true,
        createdAt: n.createdAt,
      );
    }).toList();
  }

  @override
  Future<void> markAllRead({String? bucket}) async {
    store = store.map((n) {
      return AdminSubscriptionNotification(
        id: n.id,
        type: n.type,
        reminderBucket: n.reminderBucket,
        title: n.title,
        message: n.message,
        studentId: n.studentId,
        studentName: n.studentName,
        studentEmail: n.studentEmail,
        courseName: n.courseName,
        planName: n.planName,
        expiresAt: n.expiresAt,
        isRead: true,
        createdAt: n.createdAt,
      );
    }).toList();
  }

  @override
  Future<void> sendReminder(
    String studentId, {
    String? bucket,
    String? type,
  }) async {
    sendReminderCalls++;
    store.insert(
      0,
      AdminSubscriptionNotification(
        id: 'n_new_$sendReminderCalls',
        type: type ?? '7 Days Remaining',
        reminderBucket: bucket ?? '7_days_remaining',
        title: 'Reminder Sent',
        message: 'Manual reminder sent',
        studentId: studentId,
        studentName: 'Aarav Sharma',
        studentEmail: 'aarav@example.com',
        courseName: 'BHMS Batch',
        planName: 'Quarterly',
        isRead: false,
        createdAt: DateTime.utc(2026, 12, 30),
      ),
    );
  }
}

void main() {
  testWidgets(
      'NotificationScreen renders expiry chips, student details, and re-syncs counts after Mark Read, Send Reminder, and Mark All Read',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final service = _FakeSubscriptionNotificationService();

    await tester.pumpWidget(
      MaterialApp(
        home: NotificationScreen(service: service),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Unread (1)'), findsOneWidget);
    expect(find.text('Showing 2 of 2'), findsOneWidget);
    expect(find.text('Expired Students (1)'), findsOneWidget);
    expect(find.text('Meera Khan (meera@example.com)'), findsOneWidget);
    expect(find.textContaining('Expired 5 days ago'), findsWidgets);
    expect(find.text('Student: Aarav Sharma (aarav@example.com)'), findsOneWidget);
    expect(find.text('Student: Meera Khan (meera@example.com)'), findsOneWidget);

    // Filter chips present
    expect(find.text('7 Days Remaining'), findsWidgets);
    expect(find.text('3 Days Remaining'), findsOneWidget);
    expect(find.text('1 Day Remaining'), findsOneWidget);
    expect(find.text('Subscription Expired'), findsWidgets);

    // Mark Read re-syncs Unread count to 0
    await tester.tap(find.text('Mark Read'));
    await tester.pumpAndSettle();
    expect(find.text('Unread (0)'), findsOneWidget);

    // Send Reminder creates a new unread reminder and re-syncs Unread (1)
    await tester.tap(find.text('Send Reminder').last);
    await tester.pumpAndSettle();
    expect(service.sendReminderCalls, 1);
    expect(find.text('Unread (1)'), findsOneWidget);
    expect(find.text('Showing 3 of 3'), findsOneWidget);

    // Mark All Read re-syncs Unread (0)
    await tester.tap(find.text('Mark All Read'));
    await tester.pumpAndSettle();
    expect(find.text('Unread (0)'), findsOneWidget);

    // Filter by Subscription Expired bucket
    await tester.tap(find.widgetWithText(ChoiceChip, 'Subscription Expired'));
    await tester.pumpAndSettle();
    expect(service.lastBucket, 'expired');
    expect(find.text('Showing 2 of 2'), findsOneWidget);
  });
}
