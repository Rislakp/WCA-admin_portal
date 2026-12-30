import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:homeopathy/admin/models/admin_data_models.dart';
import 'package:homeopathy/admin/screens/students/subscription/subscription_ui_models.dart';
import 'package:homeopathy/admin/screens/students/widgets/view_student_scores_dialog.dart';
import 'package:homeopathy/admin/theme/admin_colors.dart';
import 'package:homeopathy/admin/widgets/common/admin_stat_card.dart';

/// UI-only Subscription Overview section for the Admin Dashboard.
class SubscriptionOverviewSection extends StatelessWidget {
  const SubscriptionOverviewSection({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark
        ? (theme.cardTheme.color ?? theme.colorScheme.surface)
        : AppColors.surface;
    final cardBorder = isDark
        ? (theme.dividerTheme.color ?? const Color(0xFF334155))
        : AppColors.border;

    return AnimatedBuilder(
      animation: SubscriptionUiStore.instance,
      builder: (context, _) {
        final store = SubscriptionUiStore.instance;
        final expiringStudents = store.getExpiringSoonStudents();
        final distribution = store.planDistribution;

        final summaryItems = [
          AdminStatItem(
            title: 'Active Subscriptions',
            value: '${store.activeSubscriptionsCount}',
            changePercentage: '+6.2%',
            isPositive: true,
            icon: Icons.verified_rounded,
            color: const Color(0xFF10B981),
          ),
          AdminStatItem(
            title: 'Expiring Soon',
            value: '${store.expiringSoonCount}',
            changePercentage: '7d window',
            isPositive: false,
            icon: Icons.schedule_rounded,
            color: const Color(0xFFF59E0B),
          ),
          AdminStatItem(
            title: 'Expired Subscriptions',
            value: '${store.expiredSubscriptionsCount}',
            changePercentage: 'Grace',
            isPositive: false,
            icon: Icons.event_busy_rounded,
            color: const Color(0xFFEF4444),
          ),
          AdminStatItem(
            title: 'Pending Renewals',
            value: '${store.pendingRenewalsCount}',
            changePercentage: 'Follow-up',
            isPositive: false,
            icon: Icons.autorenew_rounded,
            color: AppColors.accent,
          ),
        ];

        return Column(
          key: const ValueKey('dashboard_subscription_overview'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.workspace_premium_rounded,
                    color: AppColors.primary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Subscription Overview',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Monitor active student plans, upcoming expiries, and pending renewals.',
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark
                              ? const Color(0xFF94A3B8)
                              : AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // 4 Summary Cards
            LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                int crossAxisCount = 4;
                double childAspectRatio = 1.9;
                if (width < 580) {
                  crossAxisCount = 1;
                  childAspectRatio = width / 145;
                } else if (width < 1050) {
                  crossAxisCount = 2;
                  childAspectRatio = 2.2;
                } else if (width > 1500) {
                  childAspectRatio = 2.3;
                }

                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossAxisCount,
                    crossAxisSpacing: 14,
                    mainAxisSpacing: 14,
                    childAspectRatio: childAspectRatio,
                  ),
                  itemCount: summaryItems.length,
                  itemBuilder: (context, index) {
                    return AdminStatCard(item: summaryItems[index]);
                  },
                );
              },
            ),
            const SizedBox(height: 20),

            // Distribution Chart + Expiring Soon Students List
            LayoutBuilder(
              builder: (context, constraints) {
                final bool isWide = constraints.maxWidth >= 980;
                final chartCard = _buildDistributionCard(
                  context,
                  distribution: distribution,
                  cardBg: cardBg,
                  cardBorder: cardBorder,
                  isDark: isDark,
                );
                final expiringCard = _buildExpiringSoonListCard(
                  context,
                  expiringStudents: expiringStudents,
                  cardBg: cardBg,
                  cardBorder: cardBorder,
                  isDark: isDark,
                );

                if (isWide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 2, child: chartCard),
                      const SizedBox(width: 24),
                      Expanded(flex: 3, child: expiringCard),
                    ],
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    chartCard,
                    const SizedBox(height: 20),
                    expiringCard,
                  ],
                );
              },
            ),
          ],
        );
      },
    );
  }

  Widget _buildDistributionCard(
    BuildContext context, {
    required Map<String, int> distribution,
    required Color cardBg,
    required Color cardBorder,
    required bool isDark,
  }) {
    final total = distribution.values.fold<int>(0, (a, b) => a + b);
    final entries = [
      (
        label: 'Quarterly',
        count: distribution['Quarterly'] ?? 0,
        color: AppColors.primary,
      ),
      (
        label: 'Half Yearly',
        count: distribution['Half Yearly'] ?? 0,
        color: AppColors.accent,
      ),
      (
        label: 'Yearly',
        count: distribution['Yearly'] ?? 0,
        color: const Color(0xFF10B981),
      ),
    ];

    return Container(
      key: const ValueKey('subscription_distribution_chart'),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(AppColors.cardRadius),
        border: Border.all(color: cardBorder),
        boxShadow: isDark ? const [] : AppColors.softShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Subscription Distribution',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Breakdown across active Quarterly, Half Yearly, and Yearly plans',
            style: TextStyle(
              fontSize: 12.5,
              color: isDark ? const Color(0xFF94A3B8) : AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 190,
            child: PieChart(
              PieChartData(
                sectionsSpace: 3,
                centerSpaceRadius: 46,
                sections: entries.map((e) {
                  final pct = total > 0 ? ((e.count / total) * 100).round() : 0;
                  return PieChartSectionData(
                    value: e.count.toDouble(),
                    title: '$pct%',
                    radius: 44,
                    color: e.color,
                    titleStyle: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(height: 16),
          ...entries.map((e) {
            final ratio = total > 0 ? e.count / total : 0.0;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: e.color,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            e.label,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: isDark
                                  ? const Color(0xFFE2E8F0)
                                  : AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        '${e.count} students',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: isDark
                              ? const Color(0xFF94A3B8)
                              : AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: ratio,
                      minHeight: 6,
                      backgroundColor: const Color(0xFFF1F5F9),
                      valueColor: AlwaysStoppedAnimation<Color>(e.color),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildExpiringSoonListCard(
    BuildContext context, {
    required List<ExpiringSoonStudentItem> expiringStudents,
    required Color cardBg,
    required Color cardBorder,
    required bool isDark,
  }) {
    return Container(
      key: const ValueKey('dashboard_expiring_soon_list'),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(AppColors.cardRadius),
        border: Border.all(color: cardBorder),
        boxShadow: isDark ? const [] : AppColors.softShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Expiring Soon Students',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Students requiring timely renewal follow-up',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: isDark
                            ? const Color(0xFF94A3B8)
                            : AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              WcaStatusBadge.subscription('Expiring Soon', compact: true),
            ],
          ),
          const SizedBox(height: 14),
          if (expiringStudents.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Text('No subscriptions expiring soon.'),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowHeight: 42,
                dataRowMinHeight: 50,
                dataRowMaxHeight: 56,
                horizontalMargin: 12,
                columnSpacing: 22,
                headingRowColor: WidgetStateProperty.all(
                  isDark
                      ? const Color(0xFF0F172A)
                      : const Color(0xFFF9FAFB),
                ),
                columns: const [
                  DataColumn(
                    label: Text(
                      'Student Name',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  DataColumn(
                    label: Text(
                      'Plan',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  DataColumn(
                    label: Text(
                      'Expiry Date',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  DataColumn(
                    label: Text(
                      'Remaining Days',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  DataColumn(
                    label: Text(
                      'Action',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
                rows: expiringStudents.map((item) {
                  return DataRow(
                    cells: [
                      DataCell(
                        Text(
                          item.student.name,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                            color: isDark
                                ? const Color(0xFFF8FAFC)
                                : AppColors.textPrimary,
                          ),
                        ),
                      ),
                      DataCell(
                        Text(
                          item.plan,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      DataCell(
                        Text(
                          SubscriptionDateHelper.formatShort(item.expiryDate),
                          style: const TextStyle(fontSize: 13.5),
                        ),
                      ),
                      DataCell(
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF7ED),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${item.remainingDays} Days',
                            style: const TextStyle(
                              color: Color(0xFFC2410C),
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ),
                      DataCell(
                        TextButton.icon(
                          onPressed: () {
                            ViewStudentScoresDialog.show(
                              context,
                              item.student,
                              loadDetailsOnInit: false,
                            );
                          },
                          icon: const Icon(Icons.visibility_outlined, size: 16),
                          label: const Text('View Details'),
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.primary,
                            textStyle: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }
}
