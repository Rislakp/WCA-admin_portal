import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:homeopathy/admin/providers/drawer_provider.dart';
import 'package:homeopathy/admin/screens/dashboard/dashboard_screen.dart';
import 'package:homeopathy/admin/screens/dashboard/widgets/subscription_overview_section.dart';
import 'package:homeopathy/admin/service/dashboard_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final tempDir = await Directory.systemTemp.createTemp('wca_dashboard_test');
    Hive.init(tempDir.path);
  });

  setUp(() {
    DashboardService.clearCache();
    SharedPreferences.setMockInitialValues({
      'admin_token': 'test-admin-token',
      'token': 'test-admin-token',
    });
  });

  group('AdminDashboardScreen layout without Subscription sections', () {
    for (final entry in <String, Size>{
      'mobile_390x844': const Size(390, 844),
      'tablet_768x1024': const Size(768, 1024),
      'desktop_1280x900': const Size(1280, 900),
    }.entries) {
      testWidgets(
        'omits Subscription Overview and Subscription Distribution without overflow on ${entry.key}',
        (tester) async {
          tester.view.physicalSize = entry.value;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() => tester.view.resetPhysicalSize());

          final mockClient = MockClient((request) async {
            if (request.url.path.endsWith('/dashboard-stats')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    'totalEnrolledStudents': 124,
                    'activeMedicalCourses': 8,
                    'growth': {
                      'totalEnrolledStudents': '+12%',
                      'activeMedicalCourses': '+4%',
                    },
                  },
                }),
                200,
                headers: {'content-type': 'application/json'},
              );
            }
            if (request.url.path.endsWith('/activities')) {
              return http.Response(
                jsonEncode({'success': true, 'data': []}),
                200,
                headers: {'content-type': 'application/json'},
              );
            }
            return http.Response('Not Found', 404);
          });

          await http.runWithClient(() async {
            await tester.pumpWidget(
              ChangeNotifierProvider<DrawerProvider>(
                create: (_) => DrawerProvider(),
                child: const MaterialApp(
                  home: Scaffold(body: AdminDashboardScreen()),
                ),
              ),
            );
            await tester.pumpAndSettle();

            // Existing Dashboard sections remain intact
            expect(find.text('Welcome back, Admin 👋'), findsOneWidget);
            expect(find.text('Total Enrolled Students'), findsOneWidget);
            expect(find.text('124'), findsOneWidget);
            expect(find.text('Active Medical Courses'), findsOneWidget);
            expect(find.text('8'), findsOneWidget);
            expect(find.text('Recent Platform Activities'), findsOneWidget);
            expect(find.text('Quick Administrative Actions'), findsOneWidget);

            // Subscription Overview and Subscription Distribution are removed
            expect(find.byType(SubscriptionOverviewSection), findsNothing);
            expect(find.text('Subscription Overview'), findsNothing);
            expect(find.text('Subscription Distribution'), findsNothing);
            expect(find.text('Active Subscriptions'), findsNothing);
            expect(find.text('Expired Subscriptions'), findsNothing);
            expect(find.text('Pending Renewals'), findsNothing);
            expect(find.text('Expiring Soon Students'), findsNothing);

            expect(tester.takeException(), isNull);
          }, () => mockClient);
        },
      );
    }
  });
}
