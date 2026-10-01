import 'package:flutter/material.dart';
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
import 'providers/drawer_provider.dart';
import 'providers/theme_provider.dart';
import 'theme/admin_theme.dart';

import 'screens/faculty/provider/faculty_provider.dart';
import 'screens/unani/exams/provider/unani_exam_provider.dart';
import 'screens/unani/rank/provider/unani_rank_provider.dart';
import 'screens/unani/reviews/provider/unani_review_provider.dart';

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
          );
        },
      ),
    );
  }
}
