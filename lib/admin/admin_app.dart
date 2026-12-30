import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:universal_html/html.dart' as html;
import 'package:homeopathy/admin/admin_shell_layout.dart';
import 'package:homeopathy/admin/providers/video_provider.dart';
import 'package:homeopathy/admin/providers/course_management_provider.dart';
import 'package:homeopathy/admin/providers/live_class_provider.dart';
import 'package:homeopathy/admin/providers/subscription_plan_provider.dart';
import 'package:homeopathy/admin/screens/unani/subscriptions/provider/unani_subscription_provider.dart';
import 'package:homeopathy/admin/screens/auth/login/screen/admin_login_screen.dart';
import 'package:homeopathy/admin/screens/auth/provider/auth_provider.dart';
import 'package:homeopathy/admin/screens/grandmocktest/provider/test_provider.dart';
import 'package:homeopathy/admin/screens/test_history/provider/test_history_provider.dart';
import 'package:homeopathy/widgets/guard/role_guard.dart';
import 'package:provider/provider.dart';

import 'models/admin_menu_item.dart';
import 'providers/admin_data_provider.dart';
import 'providers/admin_notification_provider.dart';
import 'providers/drawer_provider.dart';
import 'providers/theme_provider.dart';
import 'theme/admin_theme.dart';

import 'screens/faculty/provider/faculty_provider.dart';
import 'screens/unani/exams/provider/unani_exam_provider.dart';
import 'screens/unani/rank/provider/unani_rank_provider.dart';
import 'screens/unani/reviews/provider/unani_review_provider.dart';
import 'screens/activity_history/provider/activity_history_provider.dart';
import 'screens/courses/widgets/word_preview_screen.dart';

class WhiteCoatAdminPortal extends StatelessWidget {
  const WhiteCoatAdminPortal({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => DrawerProvider()),
        ChangeNotifierProvider(create: (_) => AdminDataProvider()),
        ChangeNotifierProvider(create: (_) => CourseManagementNotifier()),
        ChangeNotifierProvider(create: (_) => VideoProvider()),
        ChangeNotifierProvider(create: (_) => LiveClassProvider()),
        ChangeNotifierProvider(create: (_) => SubscriptionPlanProvider()),
        ChangeNotifierProvider(create: (_) => UnaniSubscriptionProvider()),
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => GrandMockProvider()),
        ChangeNotifierProvider(create: (_) => TestHistoryProvider()),
        ChangeNotifierProvider(create: (_) => FacultyProvider()),
        ChangeNotifierProvider(create: (_) => UnaniExamProvider()),
        ChangeNotifierProvider(create: (_) => UnaniRankProvider()),
        ChangeNotifierProvider(create: (_) => UnaniReviewProvider()),
        ChangeNotifierProvider(create: (_) => ActivityHistoryProvider()),
        ChangeNotifierProvider(create: (_) => AdminNotificationProvider()),
      ],

      child: Consumer<ThemeProvider>(
        builder: (context, themeProvider, _) {
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            title: 'White Coat Academy - Admin Portal',
            theme: AdminTheme.lightTheme,
            darkTheme: AdminTheme.darkTheme,
            themeMode: themeProvider.themeMode,
            initialRoute: '/',
            routes: {
              '/': (context) => const RoleGuard(
                requiredRole: 'admin',
                fallback: AdminLoginScreen(),
                child: AdminShellLayout(),
              ),
              '/login': (context) => const AdminLoginScreen(),
              '/admin/login': (context) => const AdminLoginScreen(),
              '/admin/dashboard': (context) => const RoleGuard(
                requiredRole: 'admin',
                fallback: AdminLoginScreen(),
                child: AdminShellLayout(),
              ),
              '/admin/history': (context) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  context.read<DrawerProvider>().selectMenu(
                    AdminMenuItem.activityHistory,
                  );
                });
                return const RoleGuard(
                  requiredRole: 'admin',
                  fallback: AdminLoginScreen(),
                  child: AdminShellLayout(),
                );
              },
              '/students': (context) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  context.read<DrawerProvider>().selectMenu(
                    AdminMenuItem.students,
                  );
                });
                return const RoleGuard(
                  requiredRole: 'admin',
                  fallback: AdminLoginScreen(),
                  child: AdminShellLayout(),
                );
              },
              '/courses': (context) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  context.read<DrawerProvider>().selectMenu(
                    AdminMenuItem.courses,
                  );
                });
                return const RoleGuard(
                  requiredRole: 'admin',
                  fallback: AdminLoginScreen(),
                  child: AdminShellLayout(),
                );
              },
              '/live-records': (context) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  context.read<DrawerProvider>().selectMenu(
                    AdminMenuItem.liveRecords,
                  );
                });
                return const RoleGuard(
                  requiredRole: 'admin',
                  fallback: AdminLoginScreen(),
                  child: AdminShellLayout(),
                );
              },
              '/unani/exams': (context) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  context.read<DrawerProvider>().selectMenu(
                    AdminMenuItem.unaniExams,
                  );
                });
                return const RoleGuard(
                  requiredRole: 'admin',
                  fallback: AdminLoginScreen(),
                  child: AdminShellLayout(),
                );
              },
              '/unani/test-history': (context) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  context.read<DrawerProvider>().selectMenu(
                    AdminMenuItem.unaniTestHistory,
                  );
                });
                return const RoleGuard(
                  requiredRole: 'admin',
                  fallback: AdminLoginScreen(),
                  child: AdminShellLayout(),
                );
              },
              '/unani/rank-holders': (context) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  context.read<DrawerProvider>().selectMenu(
                    AdminMenuItem.unaniRankHolders,
                  );
                });
                return const RoleGuard(
                  requiredRole: 'admin',
                  fallback: AdminLoginScreen(),
                  child: AdminShellLayout(),
                );
              },
              '/unani/reviews': (context) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  context.read<DrawerProvider>().selectMenu(
                    AdminMenuItem.unaniReviews,
                  );
                });
                return const RoleGuard(
                  requiredRole: 'admin',
                  fallback: AdminLoginScreen(),
                  child: AdminShellLayout(),
                );
              },
            },
            onGenerateRoute: (settings) {
              final uri = Uri.tryParse(settings.name ?? '');
              final path = uri?.path ?? settings.name;
              if (path == '/word-preview' || path == '/document-preview') {
                final Map<String, String> params =
                    Map<String, String>.from(uri?.queryParameters ?? {});
                if (kIsWeb && (params['url'] == null || params['url']!.isEmpty)) {
                  try {
                    final stored = html.window.localStorage['active_word_preview'];
                    if (stored != null && stored.isNotEmpty) {
                      final decoded = jsonDecode(stored);
                      if (decoded is Map) {
                        decoded.forEach((k, v) => params[k.toString()] = v.toString());
                      }
                    }
                  } catch (_) {}
                }
                return MaterialPageRoute(
                  settings: settings,
                  builder: (context) => RoleGuard(
                    requiredRole: 'admin',
                    fallback: const AdminLoginScreen(),
                    child: WordPreviewScreen(
                      url: params['url'] ?? '',
                      title: params['title'] ?? 'Word Document',
                      fileName: params['fileName'] ?? '',
                      mimeType: params['mimeType'] ?? '',
                      downloadUrl: params['downloadUrl'] ?? '',
                      isLegacyDoc: params['isLegacyDoc'] == 'true',
                      s3Key: params['s3Key'],
                      courseId: params['courseId'],
                    ),
                  ),
                );
              }
              return null;
            },
          );
        },
      ),
    );
  }
}
