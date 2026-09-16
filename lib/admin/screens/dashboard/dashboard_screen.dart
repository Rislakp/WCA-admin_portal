import 'package:flutter/material.dart';
import '../../models/admin_data_models.dart';
import '../../models/admin_menu_item.dart';
import '../../theme/admin_colors.dart';
import '../../widgets/common/admin_breadcrumbs.dart';
import '../../widgets/common/admin_stat_card.dart';

class AdminDashboardScreen extends StatelessWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final double screenWidth = MediaQuery.of(context).size.width;
    final bool isMobile = screenWidth < 768;

    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 16 : 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AdminBreadcrumbs(menuItem: AdminMenuItem.dashboard),

          // Welcome Banner
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(isMobile ? 18 : 24),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF5F0515), Color(0xFFBD851E)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(AppColors.cardRadius),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF5F0515).withValues(alpha: 0.25),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Welcome back, Admin 👋',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: isMobile ? 18 : 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Here is what is happening across White Coat Academy today.',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.9),
                          fontSize: isMobile ? 12 : 14,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!isMobile) ...[
                  const SizedBox(width: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.school_rounded,
                      color: Colors.white,
                      size: 36,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Overview Stat Cards
          LayoutBuilder(
            builder: (context, constraints) {
              final double width = constraints.maxWidth;
              int crossAxisCount = 4;
              double childAspectRatio = 2.0;

              if (width < 580) {
                crossAxisCount = 1;
                childAspectRatio = width < 380 ? 2.4 : 2.8;
              } else if (width < 900) {
                crossAxisCount = 2;
                childAspectRatio = 1.9;
              } else if (width < 1200) {
                crossAxisCount = 2;
                childAspectRatio = 2.2;
              } else {
                crossAxisCount = 4;
                childAspectRatio = width > 1600 ? 2.3 : 1.9;
              }

              final stats = [
                const AdminStatItem(
                  title: 'Total Enrolled Students',
                  value: '14,250',
                  changePercentage: '+18.5%',
                  isPositive: true,
                  icon: Icons.people_alt_rounded,
                  color: Color(0xFF10B981),
                ),
                const AdminStatItem(
                  title: 'Active Medical Courses',
                  value: '184',
                  changePercentage: '+6.2%',
                  isPositive: true,
                  icon: Icons.menu_book_rounded,
                  color: Color(0xFF3B82F6),
                ),
                const AdminStatItem(
                  title: 'Monthly Revenue',
                  value: '\$84,920',
                  changePercentage: '+24.1%',
                  isPositive: true,
                  icon: Icons.attach_money_rounded,
                  color: Color(0xFF8B5CF6),
                ),
                const AdminStatItem(
                  title: 'Live Webinars Completed',
                  value: '312',
                  changePercentage: '-1.4%',
                  isPositive: false,
                  icon: Icons.video_camera_front_rounded,
                  color: Color(0xFFF59E0B),
                ),
              ];

              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: crossAxisCount,
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 14,
                  childAspectRatio: childAspectRatio,
                ),
                itemCount: stats.length,
                itemBuilder: (context, index) {
                  return AdminStatCard(item: stats[index]);
                },
              );
            },
          ),
          const SizedBox(height: 24),

          // Recent Activity & Quick Action Grid
          LayoutBuilder(
            builder: (context, constraints) {
              final bool isWide = constraints.maxWidth >= 1000;
              final theme = Theme.of(context);
              final isDark = theme.brightness == Brightness.dark;
              final cardBg = isDark
                  ? (theme.cardTheme.color ?? theme.colorScheme.surface)
                  : AppColors.surface;
              final cardBorder = isDark
                  ? (theme.dividerTheme.color ?? const Color(0xFF334155))
                  : AppColors.border;

              final activitiesCard = Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(AppColors.cardRadius),
                  border: Border.all(color: cardBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Recent Platform Activities',
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        TextButton(
                          onPressed: () {},
                          child: const Text('View All'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _buildActivityTile(
                      context,
                      'New student registration',
                      'Dr. Aris Thorne joined Materia Medica 101',
                      '5 mins ago',
                      Icons.person_add_rounded,
                      AppColors.primary,
                    ),
                    _buildActivityTile(
                      context,
                      'Webinar live session',
                      'Live case study session started by Prof. Smith',
                      '24 mins ago',
                      Icons.live_tv_rounded,
                      AppColors.info,
                    ),
                    _buildActivityTile(
                      context,
                      'Payment received',
                      'Course fee \$450 processed for Homeopathy Fundamentals',
                      '1 hour ago',
                      Icons.payments_rounded,
                      AppColors.warning,
                    ),
                    _buildActivityTile(
                      context,
                      'Exam published',
                      'Final Pathology Mock Exam published by Admin',
                      '3 hours ago',
                      Icons.assignment_turned_in_rounded,
                      AppColors.primaryDark,
                    ),
                  ],
                ),
              );

              final quickActionsCard = Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(AppColors.cardRadius),
                  border: Border.all(color: cardBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Quick Administrative Actions',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 16),
                    _buildQuickActionButton(
                      context,
                      'Add New Student',
                      Icons.person_add_alt_1_rounded,
                      onTap: () {
                        Navigator.pushNamed(context, '/students');
                      },
                    ),
                    _buildQuickActionButton(
                      context,
                      'Schedule Live Class',
                      Icons.video_call_rounded,
                      onTap: () {
                        Navigator.pushNamed(context, '/courses');
                      },
                    ),
                  ],
                ),
              );

              if (isWide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: activitiesCard),
                    const SizedBox(width: 24),
                    Expanded(flex: 2, child: quickActionsCard),
                  ],
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  activitiesCard,
                  const SizedBox(height: 20),
                  quickActionsCard,
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildActivityTile(
    BuildContext context,
    String title,
    String desc,
    String time,
    IconData icon,
    Color color,
  ) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primaryTextColor = isDark ? const Color(0xFFF8FAFC) : AppColors.textPrimary;
    final secondaryTextColor = isDark ? const Color(0xFF94A3B8) : AppColors.textSecondary;
    final mutedTextColor = isDark ? const Color(0xFF64748B) : AppColors.textMuted;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: isDark ? 0.2 : 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: primaryTextColor,
                  ),
                ),
                Text(
                  desc,
                  style: TextStyle(
                    fontSize: 14,
                    color: secondaryTextColor,
                  ),
                ),
              ],
            ),
          ),
          Text(
            time,
            style: TextStyle(fontSize: 13, color: mutedTextColor),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionButton(
    BuildContext context,
    String label,
    IconData icon, {
    VoidCallback? onTap,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primaryTextColor = isDark ? const Color(0xFFF8FAFC) : AppColors.textPrimary;
    final borderColor = isDark ? (theme.dividerTheme.color ?? const Color(0xFF334155)) : AppColors.border;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: OutlinedButton.icon(
        onPressed: onTap ??
            () {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text('Action: $label triggered.')));
            },
        icon: Icon(icon, size: 18, color: isDark ? const Color(0xFFFB7185) : AppColors.primary),
        label: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            label,
            style: TextStyle(
              color: primaryTextColor,
              fontSize: 15,
            ),
          ),
        ),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(double.infinity, 44),
          side: BorderSide(color: borderColor),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
    );
  }
}

