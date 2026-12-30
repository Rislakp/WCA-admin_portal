import 'package:flutter/material.dart';
import 'package:homeopathy/admin/screens/courses/courses_screen.dart';
import 'package:homeopathy/admin/screens/faculty/faculty_screen.dart';
import 'package:homeopathy/admin/screens/queries/queries_screen.dart';
import 'package:homeopathy/admin/screens/students/students_screen.dart';
import 'package:homeopathy/admin/screens/subscriptions/subscriptions_screen.dart';
import 'package:homeopathy/admin/screens/test_history/test_history_screen.dart';
import 'package:homeopathy/admin/screens/live_records/live_records_screen.dart';
import 'package:provider/provider.dart';
import 'models/admin_menu_item.dart';
import 'providers/drawer_provider.dart';
import 'screens/dashboard/dashboard_screen.dart';
import 'screens/activity_history/activity_history_screen.dart';
import 'screens/grandmocktest/exams_screen.dart';
import 'widgets/common/admin_header.dart';
import 'widgets/drawer/app_drawer.dart';
import 'widgets/responsive/responsive_layout.dart';

import 'screens/unani/exams/unani_exams_screen.dart';
import 'screens/unani/test_history/unani_test_history_screen.dart';
import 'screens/unani/subscriptions/unani_subscription_screen.dart';
import 'screens/unani/rank/unani_rank_screen.dart';
import 'screens/unani/reviews/unani_reviews_screen.dart';

class AdminShellLayout extends StatelessWidget {
  const AdminShellLayout({super.key});

  @override
  Widget build(BuildContext context) {
    final drawerProvider = context.watch<DrawerProvider>();
    final selectedMenu = drawerProvider.selectedMenu;
    final isMobile = ResponsiveLayout.isMobile(context);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      drawer: isMobile
          ? Drawer(
              elevation: 4,
              backgroundColor: Theme.of(context).scaffoldBackgroundColor,
              child: const AppDrawer(isPermanent: false),
            )
          : null,
      body: Builder(
        builder: (scaffoldContext) {
          return Row(
            children: [
              // Desktop & Tablet Drawer
              if (!isMobile) const AppDrawer(isPermanent: true),

              // Main Body Screen
              Expanded(
                child: Column(
                  children: [
                    // Top AppBar Header
                    AdminHeader(
                      title: selectedMenu == AdminMenuItem.unaniRankHolders
                          ? 'Unani Rank Holders'
                          : (selectedMenu.section == AdminMenuSection.unani
                                ? 'Unani ${selectedMenu.label}'
                                : selectedMenu.label),
                      subtitle: selectedMenu == AdminMenuItem.unaniRankHolders
                          ? 'Manage rank holder profiles displayed on the Guide House & Academy Unani website and Student Portal.'
                          : (selectedMenu == AdminMenuItem.courses
                                ? 'Browse and manage your course catalog.'
                                : ''),
                      showMenuButton: isMobile,
                      onMenuPressed: () {
                        Scaffold.of(scaffoldContext).openDrawer();
                      },
                    ),

                    // Animated Active Screen Container
                    Expanded(
                      child: Container(
                        color: Theme.of(context).scaffoldBackgroundColor,
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 250),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInCubic,
                          transitionBuilder: (child, animation) {
                            return FadeTransition(
                              opacity: animation,
                              child: SlideTransition(
                                position: Tween<Offset>(
                                  begin: const Offset(0.02, 0.0),
                                  end: Offset.zero,
                                ).animate(animation),
                                child: child,
                              ),
                            );
                          },
                          child: KeyedSubtree(
                            key: ValueKey<AdminMenuItem>(selectedMenu),
                            child: _buildBodyForMenu(selectedMenu),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildBodyForMenu(AdminMenuItem menuItem) {
    switch (menuItem) {
      case AdminMenuItem.dashboard:
        return const AdminDashboardScreen();

      // Academics
      case AdminMenuItem.queries:
        return const QueriesScreen();
      case AdminMenuItem.students:
        return const StudentsScreen();
      case AdminMenuItem.faculty:
        return const FacultyScreen();
      case AdminMenuItem.courses:
        return const CourseManagementPage();
      case AdminMenuItem.liveRecords:
        return const LiveRecordsScreen();

      case AdminMenuItem.grandmocktest:
        return const GrandMockPage();
      case AdminMenuItem.testHistory:
        return const TestHistoryScreen();
      case AdminMenuItem.subscriptions:
        return const SubscriptionPlansScreen();
      case AdminMenuItem.activityHistory:
        return const ActivityHistoryScreen();

      // Unani
      case AdminMenuItem.unaniExams:
        return const UnaniExamsScreen();
      case AdminMenuItem.unaniTestHistory:
        return const UnaniTestHistoryScreen();
      case AdminMenuItem.unaniRankHolders:
        return const UnaniRankScreen();
      case AdminMenuItem.unaniReviews:
        return const UnaniReviewsScreen();
      case AdminMenuItem.unaniSubscriptions:
        return const UnaniSubscriptionPlansScreen();
    }
  }
}
