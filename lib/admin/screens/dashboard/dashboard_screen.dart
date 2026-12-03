import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/admin_data_models.dart';
import '../../models/admin_menu_item.dart';
import '../../providers/drawer_provider.dart';
import '../../theme/admin_colors.dart';
import '../../widgets/common/admin_breadcrumbs.dart';
import '../../widgets/common/admin_stat_card.dart';
import '../../widgets/common/shimmer_loading_widgets.dart';
import '../../widgets/common/app_shimmer.dart';
import '../../service/dashboard_service.dart';
import '../activity_history/models/activity_log_model.dart';
import '../activity_history/widgets/activity_log_card.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  bool isLoading = true;
  String? _errorMessage;
  Map<String, dynamic>? statsData;
  List<dynamic> activities = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData({bool force = false}) async {
    setState(() {
      isLoading = true;
      _errorMessage = null;
    });
    try {
      final results = await Future.wait([
        DashboardService.fetchDashboardStats(forceRefresh: force),
        DashboardService.fetchRecentActivities(forceRefresh: force),
      ]);
      if (mounted) {
        setState(() {
          statsData = results[0] as Map<String, dynamic>;
          activities = results[1] as List<dynamic>;
          _errorMessage = null;
          isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceFirst('Exception: ', '');
          isLoading = false;
        });
      }
    }
  }

  void _openFullHistory() {
    try {
      context.read<DrawerProvider>().selectMenu(AdminMenuItem.activityHistory);
    } catch (_) {
      Navigator.pushNamed(context, '/admin/history');
    }
  }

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
          if (_errorMessage != null) ...[
            const SizedBox(height: 12),
            _buildErrorBanner(),
          ],
          const SizedBox(height: 16),

          // Welcome Banner
          if (isLoading)
            _buildWelcomeShimmer(isMobile)
          else
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(isMobile ? 14 : 24),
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
                      width: 64,
                      height: 64,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Image.asset(
                        'assets/images/WCA_LOGO.jpg',
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            color: Colors.white.withValues(alpha: 0.2),
                            child: const Center(
                              child: Icon(
                                Icons.school_rounded,
                                color: Colors.white,
                                size: 36,
                              ),
                            ),
                          );
                        },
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
                childAspectRatio = width / 160;
              } else if (width < 900) {
                crossAxisCount = 2;
                childAspectRatio = 2.4;
              } else if (width < 1200) {
                crossAxisCount = 2;
                childAspectRatio = 2.8;
              } else {
                crossAxisCount = 2;
                childAspectRatio = width > 1600 ? 3.2 : 2.5;
              }

              if (isLoading) {
                return ShimmerStatGrid(
                  crossAxisCount: crossAxisCount,
                  childAspectRatio: childAspectRatio,
                  itemCount: 2,
                );
              }

              final stats = [
                AdminStatItem(
                  title: 'Total Enrolled Students',
                  value: statsData?['totalEnrolledStudents']?.toString() ?? '0',
                  changePercentage:
                      statsData?['growth']?['totalEnrolledStudents'] ?? '0%',
                  isPositive:
                      (statsData?['growth']?['totalEnrolledStudents'] ?? '')
                          .toString()
                          .startsWith('+'),
                  icon: Icons.people_alt_rounded,
                  color: const Color(0xFF10B981),
                ),
                AdminStatItem(
                  title: 'Active Medical Courses',
                  value: statsData?['activeMedicalCourses']?.toString() ?? '0',
                  changePercentage:
                      statsData?['growth']?['activeMedicalCourses'] ?? '0%',
                  isPositive:
                      (statsData?['growth']?['activeMedicalCourses'] ?? '')
                          .toString()
                          .startsWith('+'),
                  icon: Icons.menu_book_rounded,
                  color: const Color(0xFF3B82F6),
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
              final bool isMobileCard = constraints.maxWidth < 600;
              final theme = Theme.of(context);
              final isDark = theme.brightness == Brightness.dark;
              final cardBg = isDark
                  ? (theme.cardTheme.color ?? theme.colorScheme.surface)
                  : AppColors.surface;
              final cardBorder = isDark
                  ? (theme.dividerTheme.color ?? const Color(0xFF334155))
                  : AppColors.border;

              final activitiesCard = Container(
                padding: EdgeInsets.all(isMobileCard ? 16 : 20),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(AppColors.cardRadius),
                  border: Border.all(color: cardBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        Text(
                          'Recent Platform Activities',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: _openFullHistory,
                          icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                          label: const Text('View All History'),
                          style: TextButton.styleFrom(
                            foregroundColor: const Color(0xFF8B1538),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (isLoading)
                      _buildActivityShimmer()
                    else if (activities.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(16.0),
                        child: Text('No recent activities found.'),
                      )
                    else
                      ...activities
                          .whereType<Map>()
                          .map((raw) => ActivityLogModel.fromJson(Map<String, dynamic>.from(raw)))
                          .take(5)
                          .map((entry) {
                            final style = resolveActivityStyle(entry);
                            return _buildActivityTile(
                              context,
                              entry.title,
                              entry.description,
                              entry.actorName,
                              entry.relativeTime(),
                              entry.formattedISTDateTime,
                              style.icon,
                              style.color,
                            );
                          }),
                  ],
                ),
              );

              final quickActionsCard = Container(
                padding: EdgeInsets.all(isMobileCard ? 16 : 20),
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
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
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

  Widget _buildWelcomeShimmer(bool isMobile) {
    return AppShimmer(
      child: Container(
        width: double.infinity,
        height: isMobile ? 106 : 112,
        padding: EdgeInsets.all(isMobile ? 14 : 24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(AppColors.cardRadius),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AppShimmer.box(width: isMobile ? 180 : 240, height: 20),
            const SizedBox(height: 12),
            AppShimmer.box(width: isMobile ? 220 : 380, height: 14),
          ],
        ),
      ),
    );
  }

  Widget _buildActivityShimmer() {
    return AppShimmer(
      child: Column(
        children: List.generate(
          3,
          (index) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                AppShimmer.circle(size: 38),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppShimmer.text(width: 160, height: 13),
                      const SizedBox(height: 8),
                      AppShimmer.text(height: 11),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                AppShimmer.text(width: 54, height: 10),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActivityTile(
    BuildContext context,
    String title,
    String desc,
    String actorName,
    String relativeTime,
    String formattedIst,
    IconData icon,
    Color color,
  ) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primaryTextColor = isDark
        ? const Color(0xFFF8FAFC)
        : AppColors.textPrimary;
    final secondaryTextColor = isDark
        ? const Color(0xFF94A3B8)
        : AppColors.textSecondary;
    final mutedTextColor = isDark
        ? const Color(0xFF64748B)
        : AppColors.textMuted;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 400;
        final timeWidget = Column(
          crossAxisAlignment:
              isNarrow ? CrossAxisAlignment.start : CrossAxisAlignment.end,
          children: [
            Text(
              relativeTime,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Color(0xFF8B1538),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              formattedIst,
              style: TextStyle(fontSize: 11.5, color: mutedTextColor),
            ),
          ],
        );

        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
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
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: primaryTextColor,
                          ),
                        ),
                        if (actorName.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF1E293B)
                                  : const Color(0xFFF3F4F6),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              actorName,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: secondaryTextColor,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      desc,
                      style: TextStyle(fontSize: 14, color: secondaryTextColor),
                    ),
                    if (isNarrow) ...[
                      const SizedBox(height: 6),
                      timeWidget,
                    ],
                  ],
                ),
              ),
              if (!isNarrow) ...[
                const SizedBox(width: 12),
                timeWidget,
              ],
            ],
          ),
        );
      },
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
    final primaryTextColor = isDark
        ? const Color(0xFFF8FAFC)
        : AppColors.textPrimary;
    final borderColor = isDark
        ? (theme.dividerTheme.color ?? const Color(0xFF334155))
        : AppColors.border;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: OutlinedButton.icon(
        onPressed:
            onTap ??
            () {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Action: $label triggered.')),
              );
            },
        icon: Icon(
          icon,
          size: 18,
          color: isDark ? const Color(0xFFFB7185) : AppColors.primary,
        ),
        label: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            label,
            style: TextStyle(color: primaryTextColor, fontSize: 15),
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

  Widget _buildErrorBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(AppColors.cardRadius),
        border: Border.all(color: const Color(0xFFF87171)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.cloud_off_rounded,
            color: Color(0xFFDC2626),
            size: 22,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Dashboard service issue',
                  style: TextStyle(
                    color: Color(0xFF991B1B),
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                Text(
                  _errorMessage ??
                      'Unable to fetch dashboard metrics. Please retry.',
                  style: const TextStyle(
                    color: Color(0xFFB91C1C),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          TextButton.icon(
            onPressed: () => _loadData(force: true),
            icon: const Icon(
              Icons.refresh_rounded,
              size: 16,
              color: Color(0xFF991B1B),
            ),
            label: const Text(
              'Retry',
              style: TextStyle(
                color: Color(0xFF991B1B),
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              backgroundColor: Colors.white,
              side: const BorderSide(color: Color(0xFFFCA5A5)),
            ),
          ),
        ],
      ),
    );
  }
}
