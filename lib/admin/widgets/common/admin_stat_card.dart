import 'package:flutter/material.dart';
import '../../models/admin_data_models.dart';
import '../../theme/admin_colors.dart';


class AdminStatCard extends StatelessWidget {
  final AdminStatItem item;

  const AdminStatCard({
    super.key,
    required this.item,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final cardBg = isDark
        ? (theme.cardTheme.color ?? theme.colorScheme.surface)
        : AppColors.cardBackground;
    final cardBorder = isDark
        ? (theme.dividerTheme.color ?? const Color(0xFF1E293B))
        : AppColors.border;

    final titleColor = isDark
        ? (theme.textTheme.bodyMedium?.color ?? const Color(0xFF94A3B8))
        : AppColors.textSecondary;
    final valueColor = isDark
        ? (theme.textTheme.titleLarge?.color ?? const Color(0xFFF8FAFC))
        : AppColors.textPrimary;

    final badgeBg = item.isPositive
        ? (isDark ? const Color(0xFF064E3B).withValues(alpha: 0.4) : AppColors.successBg)
        : (isDark ? const Color(0xFF7F1D1D).withValues(alpha: 0.4) : AppColors.dangerBg);
    final badgeColor = item.isPositive
        ? (isDark ? const Color(0xFF34D399) : AppColors.success)
        : (isDark ? const Color(0xFFF87171) : AppColors.danger);

    return Container(
      padding: const EdgeInsets.all(18),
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
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: item.color.withValues(alpha: isDark ? 0.2 : 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  item.icon,
                  color: item.color,
                  size: 22,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      item.isPositive ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                      size: 12,
                      color: badgeColor,
                    ),
                    const SizedBox(width: 2),
                    Text(
                      item.changePercentage,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: badgeColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            item.title,
            style: theme.textTheme.bodyMedium?.copyWith(
                  color: titleColor,
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
          ),
          const SizedBox(height: 6),
          Text(
            item.value,
            style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                  fontSize: 26,
                  color: valueColor,
                ),
          ),
        ],
      ),
    );
  }
}


