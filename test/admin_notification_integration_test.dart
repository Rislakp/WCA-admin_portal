import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeopathy/admin/providers/admin_notification_provider.dart';
import 'package:homeopathy/admin/screens/notifications/notification_screen.dart';
import 'package:homeopathy/admin/widgets/common/admin_header.dart';
import 'package:homeopathy/models/admin_notification_model.dart';
import 'package:homeopathy/services/admin_notification_service.dart';
import 'package:homeopathy/services/student_api_service.dart'
    show UnauthorizedException;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

const _jsonHeaders = {'content-type': 'application/json; charset=utf-8'};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AdminNotification model & AdminNotificationService', () {
    test(
      'AdminNotification.supportedTypes contains strictly the 4 expiry states and fromJson hydrates details',
      () {
        expect(AdminNotification.supportedTypes, const [
          '7 Days Remaining',
          '3 Days Remaining',
          '1 Day Remaining',
          'Subscription Expired',
        ]);

        final notif = AdminNotification.fromJson({
          '_id': 'n-100',
          'type': 'Subscription Expired',
          'reminderBucket': 'expired',
          'studentId': {
            '_id': 'stu-42',
            'name': 'Dr. Ananya',
            'email': 'ananya@wca.edu',
          },
          'courseName': 'KPSC Foundation',
          'planName': 'Quarterly',
          'expiresAt': '2026-12-25T09:00:00.000Z',
          'expiredAt': '2026-12-25T09:00:00.000Z',
          'daysExpired': 5,
          'subscriptionId': 'sub-9',
          'title': 'Subscription Expired',
          'message': 'Plan expired',
          'isRead': false,
          'fcmStatus': 'not_configured',
          'metadata': {'remainingDays': 0, 'manual': false},
          'createdAt': '2026-12-29T09:00:00.000Z',
        });

        expect(notif.id, 'n-100');
        expect(notif.type, 'Subscription Expired');
        expect(notif.reminderBucket, 'expired');
        expect(notif.studentId, 'stu-42');
        expect(notif.studentName, 'Dr. Ananya');
        expect(notif.studentEmail, 'ananya@wca.edu');
        expect(notif.courseName, 'KPSC Foundation');
        expect(notif.planName, 'Quarterly');
        expect(notif.daysExpired, 5);
        expect(notif.expiredAgoLabel, 'Expired 5 days ago');
        expect(notif.subscriptionId, 'sub-9');
        expect(notif.isRead, isFalse);
        expect(notif.canSendReminder, isTrue);
      },
    );

    test(
      'service sends correct query params, parses expiredStudents roster & totalCount, and filters excluded types',
      () async {
        final requests =
            <({String method, Uri url, String body, String? auth})>[];

        final client = MockClient((req) async {
          requests.add((
            method: req.method,
            url: req.url,
            body: req.body,
            auth: req.headers['Authorization'],
          ));

          if (req.method == 'GET' &&
              req.url.path.endsWith('/admin/notifications')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'count': 1,
                'totalCount': 1,
                'unreadCount': 1,
                'expiredCount': 1,
                'data': [
                  {
                    '_id': 'n-1',
                    'type': '3 Days Remaining',
                    'reminderBucket': '3_days_remaining',
                    'studentId': 'stu-1',
                    'studentName': 'Rahul P',
                    'studentEmail': 'rahul@wca.edu',
                    'courseName': 'KPSC',
                    'planName': 'Quarterly',
                    'title': '3 Days Remaining',
                    'message': 'Renew soon',
                    'isRead': false,
                    'createdAt': '2026-12-29T10:00:00.000Z',
                  },
                  {
                    '_id': 'n-excluded',
                    'type': 'Subscription Renewed Successfully',
                    'studentId': 'stu-2',
                    'title': 'Renewed',
                    'message': 'Should be filtered out client-side too',
                    'isRead': false,
                  },
                ],
                'expiredStudents': [
                  {
                    'studentId': 'stu-exp-1',
                    'studentName': 'Arjun M',
                    'studentEmail': 'arjun@wca.edu',
                    'courseName': 'AIAPGET',
                    'planName': 'Yearly',
                    'daysExpired': 3,
                  },
                ],
              }),
              200,
              headers: _jsonHeaders,
            );
          }

          if (req.method == 'PATCH' &&
              req.url.path.endsWith('/admin/notifications/n-1/read')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'unreadCount': 0,
                'data': {
                  '_id': 'n-1',
                  'type': '3 Days Remaining',
                  'studentId': 'stu-1',
                  'title': '3 Days Remaining',
                  'message': 'Renew soon',
                  'isRead': true,
                  'readAt': '2026-12-29T10:05:00.000Z',
                },
              }),
              200,
              headers: _jsonHeaders,
            );
          }

          if (req.method == 'PATCH' &&
              req.url.path.endsWith('/admin/notifications/read-all')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'modifiedCount': 4,
                'unreadCount': 0,
              }),
              200,
              headers: _jsonHeaders,
            );
          }

          if (req.method == 'POST' &&
              req.url.path.endsWith(
                '/admin/subscriptions/stu-1/send-reminder',
              )) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  '_id': 'n-new',
                  'type': '1 Day Remaining',
                  'studentId': 'stu-1',
                  'studentName': 'Rahul P',
                  'studentEmail': 'rahul@wca.edu',
                  'title': 'Subscription Reminder: 1 Day Remaining',
                  'message': 'Urgent reminder',
                  'isRead': false,
                  'reminderSent': true,
                  'createdAt': '2026-12-29T10:10:00.000Z',
                },
              }),
              201,
              headers: _jsonHeaders,
            );
          }

          return http.Response('{}', 404, headers: _jsonHeaders);
        });

        final service = AdminNotificationService(
          client: client,
          tokenProvider: () async => 'admin-jwt-123',
        );

        final page = await service.fetchNotifications(
          type: '3 Days Remaining',
          isRead: false,
          includeExpiredRoster: true,
          page: 2,
          limit: 25,
        );
        expect(page.totalCount, 1);
        expect(page.unreadCount, 1);
        expect(page.notifications.length, 1);
        expect(page.expiredCount, 1);
        expect(page.expiredStudents.first.studentName, 'Arjun M');
        expect(
          page.expiredStudents.first.expiredAgoLabel,
          'Expired 3 days ago',
        );
        expect(requests.last.auth, 'Bearer admin-jwt-123');
        expect(requests.last.url.queryParameters['type'], '3 Days Remaining');
        expect(requests.last.url.queryParameters['bucket'], '3_days_remaining');
        expect(requests.last.url.queryParameters['isRead'], 'false');
        expect(requests.last.url.queryParameters['readStatus'], 'unread');
        expect(
          requests.last.url.queryParameters['includeExpiredRoster'],
          'true',
        );
        expect(requests.last.url.queryParameters['limit'], '25');
        expect(requests.last.url.queryParameters['page'], '2');

        final marked = await service.markNotificationRead('n-1');
        expect(marked.isRead, isTrue);
        expect(requests.last.method, 'PATCH');
        expect(
          requests.last.url.path,
          endsWith('/admin/notifications/n-1/read'),
        );

        final modified = await service.markAllNotificationsRead();
        expect(modified, 4);
        expect(requests.last.method, 'PATCH');
        expect(
          requests.last.url.path,
          endsWith('/admin/notifications/read-all'),
        );

        final sent = await service.sendReminder(
          studentId: 'stu-1',
          type: '1 Day Remaining',
          message: 'Urgent reminder',
        );
        expect(sent?.id, 'n-new');
        expect(sent?.reminderSent, isTrue);
        expect(requests.last.method, 'POST');
        expect(
          requests.last.url.path,
          endsWith('/admin/subscriptions/stu-1/send-reminder'),
        );
        final bodyMap = jsonDecode(requests.last.body) as Map<String, dynamic>;
        expect(bodyMap['type'], '1 Day Remaining');
        expect(bodyMap['message'], 'Urgent reminder');
      },
    );

    test('throws UnauthorizedException on 401', () async {
      final client = MockClient(
        (_) async => http.Response('{"message":"Unauthorized"}', 401),
      );
      final service = AdminNotificationService(
        client: client,
        tokenProvider: () async => 'expired',
      );

      expect(
        () => service.fetchNotifications(),
        throwsA(isA<UnauthorizedException>()),
      );
    });
  });

  group('AdminHeader bell badge + NotificationScreen expiry-only UI & roster', () {
    testWidgets(
      'shows 4 expiry chips + status chips, Expired Students roster even without notification rows, hydrated student details, and re-syncs counts after Mark Read, Send Reminder, Mark All Read',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 960);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final List<Map<String, dynamic>> serverRecords = [
          {
            '_id': 'n-7d',
            'type': '7 Days Remaining',
            'reminderBucket': '7_days_remaining',
            'studentId': 'stu-7d',
            'studentName': 'Kavya Nair',
            'studentEmail': 'kavya@wca.edu',
            'courseName': 'KPSC Batch 1',
            'planName': 'Quarterly',
            'title': 'Subscription Reminder: 7 Days Remaining',
            'message': 'Quarterly plan expires in 7 days.',
            'isRead': false,
            'createdAt': '2026-12-29T08:00:00.000Z',
          },
          {
            '_id': 'n-1d',
            'type': '1 Day Remaining',
            'reminderBucket': '1_day_remaining',
            'studentId': 'stu-1d',
            'studentName': 'Meera Krishnan',
            'studentEmail': 'meera@wca.edu',
            'courseName': 'AIAPGET',
            'planName': 'Half Yearly',
            'title': 'Subscription Reminder: 1 Day Remaining',
            'message': 'Expires tomorrow.',
            'isRead': false,
            'createdAt': '2026-12-29T09:00:00.000Z',
          },
          {
            '_id': 'n-exp',
            'type': 'Subscription Expired',
            'reminderBucket': 'expired',
            'studentId': 'stu-exp',
            'studentName': 'Arjun M',
            'studentEmail': 'arjun@wca.edu',
            'courseName': 'Organon Pro',
            'planName': 'Yearly',
            'daysExpired': 4,
            'title': 'Subscription Expired',
            'message': 'Subscription has expired.',
            'isRead': true,
            'createdAt': '2026-12-28T10:00:00.000Z',
          },
        ];

        final List<Map<String, dynamic>> expiredRoster = [
          {
            'studentId': 'stu-exp',
            'studentName': 'Arjun M',
            'studentEmail': 'arjun@wca.edu',
            'courseName': 'Organon Pro',
            'planName': 'Yearly',
            'daysExpired': 4,
          },
          {
            'studentId': 'stu-roster-only',
            'studentName': 'Ravi RosterOnly',
            'studentEmail': 'ravi@wca.edu',
            'courseName': 'Repertory',
            'planName': 'Quarterly',
            'daysExpired': 1,
          },
        ];

        final List<String> fetchedTypes = [];
        int sendReminderCalls = 0;
        AdminNotification? jumpedNotification;

        final client = MockClient((req) async {
          if (req.method == 'GET' &&
              req.url.path.endsWith('/admin/notifications')) {
            final typeParam = req.url.queryParameters['type'];
            final isReadParam = req.url.queryParameters['isRead'];
            if (typeParam != null) fetchedTypes.add(typeParam);

            var filtered = List<Map<String, dynamic>>.from(serverRecords);
            if (typeParam != null && typeParam.isNotEmpty) {
              filtered = filtered.where((e) => e['type'] == typeParam).toList();
            }
            if (isReadParam != null) {
              final wantRead = isReadParam == 'true';
              filtered = filtered
                  .where((e) => (e['isRead'] == true) == wantRead)
                  .toList();
            }
            final unread = isReadParam == 'true'
                ? 0
                : filtered.where((e) => e['isRead'] != true).length;
            final showRoster =
                typeParam == null ||
                typeParam.isEmpty ||
                typeParam == 'Subscription Expired';

            return http.Response(
              jsonEncode({
                'success': true,
                'count': filtered.length,
                'totalCount': filtered.length,
                'unreadCount': unread,
                'expiredCount': showRoster ? expiredRoster.length : 0,
                'expiredStudents': showRoster ? expiredRoster : [],
                'data': filtered,
              }),
              200,
              headers: _jsonHeaders,
            );
          }

          if (req.method == 'PATCH' && req.url.path.endsWith('/read')) {
            final id = req.url.pathSegments[req.url.pathSegments.length - 2];
            for (final rec in serverRecords) {
              if (rec['_id'] == id) {
                rec['isRead'] = true;
              }
            }
            final updated = serverRecords.firstWhere((e) => e['_id'] == id);
            final unread = serverRecords
                .where((e) => e['isRead'] != true)
                .length;
            return http.Response(
              jsonEncode({
                'success': true,
                'unreadCount': unread,
                'data': updated,
              }),
              200,
              headers: _jsonHeaders,
            );
          }

          if (req.method == 'PATCH' && req.url.path.endsWith('/read-all')) {
            int count = 0;
            for (final rec in serverRecords) {
              if (rec['isRead'] != true) {
                rec['isRead'] = true;
                count++;
              }
            }
            return http.Response(
              jsonEncode({
                'success': true,
                'modifiedCount': count,
                'unreadCount': 0,
              }),
              200,
              headers: _jsonHeaders,
            );
          }

          if (req.method == 'POST' && req.url.path.endsWith('/send-reminder')) {
            sendReminderCalls++;
            final decoded = jsonDecode(req.body) as Map<String, dynamic>;
            final created = {
              '_id': 'n-rem-$sendReminderCalls',
              'type': decoded['type'] ?? 'Subscription Expired',
              'studentId': 'stu-roster-only',
              'studentName': 'Ravi RosterOnly',
              'studentEmail': 'ravi@wca.edu',
              'courseName': 'Repertory',
              'planName': 'Quarterly',
              'daysExpired': 1,
              'title':
                  'Subscription Reminder: ${decoded['type'] ?? 'Subscription Expired'}',
              'message': 'Manual reminder sent.',
              'isRead': false,
              'createdAt': '2026-12-30T11:00:00.000Z',
            };
            serverRecords.insert(0, created);
            return http.Response(
              jsonEncode({'success': true, 'data': created}),
              201,
              headers: _jsonHeaders,
            );
          }

          return http.Response('{}', 404, headers: _jsonHeaders);
        });

        final provider = AdminNotificationProvider(
          service: AdminNotificationService(
            client: client,
            tokenProvider: () async => 'admin-jwt',
          ),
        );

        await tester.pumpWidget(
          ChangeNotifierProvider<AdminNotificationProvider>.value(
            value: provider,
            child: MaterialApp(
              home: Scaffold(
                body: Column(
                  children: [
                    const AdminHeader(title: 'Dashboard', subtitle: 'Overview'),
                    Expanded(
                      child: NotificationScreen(
                        onOpenStudentSubscription: (ctx, notif) async {
                          jumpedNotification = notif;
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Strictly 4 expiry chips + status chips; excluded renewal chip absent
        expect(find.widgetWithText(ChoiceChip, 'All'), findsOneWidget);
        expect(
          find.widgetWithText(ChoiceChip, '7 Days Remaining'),
          findsOneWidget,
        );
        expect(
          find.widgetWithText(ChoiceChip, '3 Days Remaining'),
          findsOneWidget,
        );
        expect(
          find.widgetWithText(ChoiceChip, '1 Day Remaining'),
          findsOneWidget,
        );
        expect(
          find.widgetWithText(ChoiceChip, 'Subscription Expired'),
          findsOneWidget,
        );
        expect(find.text('Subscription Renewed Successfully'), findsNothing);
        expect(find.widgetWithText(ChoiceChip, 'All Status'), findsOneWidget);
        expect(find.widgetWithText(ChoiceChip, 'Unread'), findsOneWidget);
        expect(find.widgetWithText(ChoiceChip, 'Read'), findsOneWidget);

        // Header Unread (2) + bell badge 2 + totalCount 3
        expect(find.text('2'), findsOneWidget);
        expect(find.text('Unread (2)'), findsOneWidget);
        expect(find.text('3 notifications'), findsOneWidget);

        // Hydrated student/plan/course & Expired N day(s) ago
        expect(
          find.text('Student: Kavya Nair (kavya@wca.edu)'),
          findsOneWidget,
        );
        expect(find.text('Plan: Quarterly'), findsWidgets);
        expect(find.text('Course: KPSC Batch 1'), findsOneWidget);
        expect(find.text('Expired 4 days ago'), findsWidgets);

        // Compact Expired Students roster section visible on All view (includes zero-sweeper student)
        expect(
          find.byKey(const ValueKey('expired_students_roster_section')),
          findsOneWidget,
        );
        expect(find.text('Expired Students (2)'), findsOneWidget);
        expect(
          find.text('Student: Ravi RosterOnly (ravi@wca.edu)'),
          findsOneWidget,
        );
        expect(find.text('Expired 1 day ago'), findsOneWidget);

        // One-click Subscription / Renew from Expired Students roster
        final rosterRow = find.byKey(
          const ValueKey('expired_roster_row_stu-roster-only'),
        );
        await tester.tap(
          find.descendant(
            of: rosterRow,
            matching: find.text('Subscription / Renew'),
          ),
        );
        await tester.pumpAndSettle();
        expect(jumpedNotification?.studentId, 'stu-roster-only');

        // Send Reminder from Expired Students roster -> backend re-syncs unread count to 3!
        await tester.tap(
          find.descendant(of: rosterRow, matching: find.text('Send Reminder')),
        );
        await tester.pumpAndSettle();
        expect(sendReminderCalls, 1);
        expect(find.text('Unread (3)'), findsOneWidget);
        expect(find.text('3'), findsOneWidget);
        expect(provider.isReminderSentForStudent('stu-roster-only'), isTrue);
        await provider.loadNotifications(showLoading: true);
        await tester.pumpAndSettle();
        expect(provider.isReminderSentForStudent('stu-roster-only'), isTrue);

        // Dismiss feedback SnackBar & scroll Mark Read into view cleanly
        ScaffoldMessenger.of(
          tester.element(find.byType(NotificationScreen)),
        ).clearSnackBars();
        await tester.pumpAndSettle();

        final firstMarkRead = find.text('Mark Read').first;
        await tester.ensureVisible(firstMarkRead);
        await tester.pumpAndSettle();
        await tester.tap(firstMarkRead);
        await tester.pumpAndSettle();
        expect(find.text('Unread (2)'), findsOneWidget);
        expect(find.text('2'), findsOneWidget);

        // Filter by 1 Day Remaining -> roster hidden, scoped unread count = 1
        await tester.tap(find.widgetWithText(ChoiceChip, '1 Day Remaining'));
        await tester.pumpAndSettle();
        expect(fetchedTypes, contains('1 Day Remaining'));
        expect(
          find.byKey(const ValueKey('expired_students_roster_section')),
          findsNothing,
        );
        expect(find.text('Unread (1)'), findsOneWidget);
        expect(provider.globalUnreadCount, 2);
        expect(find.textContaining('Meera Krishnan'), findsOneWidget);
        expect(find.textContaining('Kavya Nair'), findsNothing);

        // Switch to Subscription Expired -> roster shown even when notification rows are empty
        serverRecords.removeWhere((r) => r['type'] == 'Subscription Expired');
        await tester.tap(
          find.widgetWithText(ChoiceChip, 'Subscription Expired'),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('expired_students_roster_section')),
          findsOneWidget,
        );
        expect(find.text('Expired Students (2)'), findsOneWidget);
        expect(
          find.text('Student: Ravi RosterOnly (ravi@wca.edu)'),
          findsOneWidget,
        );

        // Switch back to All, then Mark All Read -> re-syncs to Unread (0)
        await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Mark All Read'));
        await tester.pumpAndSettle();
        expect(provider.unreadCount, 0);
        expect(find.text('Unread (0)'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'keeps the bell count global across filters and loads pages past the first 50',
      (tester) async {
        final requestedPages = <String>[];
        final client = MockClient((req) async {
          if (req.method != 'GET' ||
              !req.url.path.endsWith('/admin/notifications')) {
            return http.Response('{}', 404, headers: _jsonHeaders);
          }
          requestedPages.add(req.url.queryParameters['page'] ?? '');
          final isRead = req.url.queryParameters['isRead'] == 'true';
          final item = {
            '_id': 'n-page-${req.url.queryParameters['page']}',
            'type': '1 Day Remaining',
            'reminderBucket': '1_day_remaining',
            'studentId': 'stu-page',
            'studentName': 'Page Student',
            'title': 'Page notification',
            'message': 'Page payload',
            'isRead': isRead,
          };
          return http.Response(
            jsonEncode({
              'count': 101,
              'totalCount': 101,
              'unreadCount': isRead ? 0 : 6,
              'data': [item],
              'expiredStudents': [],
            }),
            200,
            headers: _jsonHeaders,
          );
        });
        final provider = AdminNotificationProvider(
          service: AdminNotificationService(
            client: client,
            tokenProvider: () async => 'admin-jwt',
          ),
        );

        await tester.pumpWidget(
          ChangeNotifierProvider<AdminNotificationProvider>.value(
            value: provider,
            child: const MaterialApp(
              home: Scaffold(
                body: Column(
                  children: [
                    AdminHeader(title: 'Dashboard', subtitle: 'Overview'),
                    Expanded(child: NotificationScreen()),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('6'), findsOneWidget);
        expect(find.text('Page 1 of 3'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('notification_page_next')));
        await tester.pumpAndSettle();
        expect(provider.page, 2);
        expect(requestedPages, contains('2'));
        expect(find.text('6'), findsOneWidget);

        await tester.tap(find.widgetWithText(ChoiceChip, 'Read'));
        await tester.pumpAndSettle();
        expect(provider.unreadCount, 0);
        expect(provider.globalUnreadCount, 6);
        expect(find.text('6'), findsOneWidget);

        await tester.tap(find.widgetWithText(ChoiceChip, '1 Day Remaining'));
        await tester.pumpAndSettle();
        expect(provider.globalUnreadCount, 6);
        expect(find.text('6'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'shows API error state with Retry rather than mock data when fetch fails',
      (tester) async {
        final client = MockClient(
          (_) async => http.Response('{"message":"Server error"}', 500),
        );
        final provider = AdminNotificationProvider(
          service: AdminNotificationService(
            client: client,
            tokenProvider: () async => 'admin-jwt',
          ),
        );

        await tester.pumpWidget(
          ChangeNotifierProvider<AdminNotificationProvider>.value(
            value: provider,
            child: const MaterialApp(home: NotificationScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Failed to load notifications'), findsOneWidget);
        expect(find.text('Server error'), findsOneWidget);
        expect(find.text('Retry'), findsOneWidget);
        expect(find.text('Dr. Kavya Nair'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
