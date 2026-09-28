import 'package:flutter/material.dart';
import '../../theme/admin_colors.dart';

class AdminPagination extends StatelessWidget {
  final int currentPage;
  final int totalPages;
  final int totalRows;
  final int rowsPerPage;
  final ValueChanged<int> onPageChanged;
  final ValueChanged<int> onRowsPerPageChanged;

  const AdminPagination({
    super.key,
    required this.currentPage,
    required this.totalPages,
    required this.totalRows,
    required this.rowsPerPage,
    required this.onPageChanged,
    required this.onRowsPerPageChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark ? (theme.cardTheme.color ?? theme.colorScheme.surface) : AppColors.surface;
    final borderColor = isDark ? (theme.dividerTheme.color ?? const Color(0xFF2E2E2E)) : AppColors.border;
    final secondaryTextColor = isDark ? const Color(0xFF94A3B8) : AppColors.textSecondary;
    final primaryTextColor = isDark ? const Color(0xFFF8FAFC) : AppColors.textPrimary;
    final badgeBg = isDark ? const Color(0xFF1E3A5F) : AppColors.primaryLight;
    final badgeTextColor = isDark ? const Color(0xFF90CAF9) : AppColors.primaryDark;

    final startRow = totalRows == 0 ? 0 : (currentPage - 1) * rowsPerPage + 1;
    final endRow = (currentPage * rowsPerPage).clamp(0, totalRows);
    final isMobile = MediaQuery.of(context).size.width < 600;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(AppColors.cardRadius),
        border: Border.all(color: borderColor),
      ),
      child: isMobile
          ? Column(
              children: [
                Text(
                  'Showing $startRow-$endRow of $totalRows entries',
                  style: TextStyle(color: secondaryTextColor, fontSize: 14),
                ),
                const SizedBox(height: 10),
                _buildPageButtons(badgeBg, badgeTextColor),
              ],
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Text(
                      'Rows per page: ',
                      style: TextStyle(color: secondaryTextColor, fontSize: 14),
                    ),
                    DropdownButtonHideUnderline(
                      child: DropdownButton<int>(
                        value: [10, 20, 50, 100].contains(rowsPerPage) ? rowsPerPage : 20,
                        dropdownColor: isDark ? theme.scaffoldBackgroundColor : Colors.white,
                        items: [10, 20, 50, 100].map((int value) {
                          return DropdownMenuItem<int>(
                            value: value,
                            child: Text('$value', style: TextStyle(fontSize: 14, color: primaryTextColor)),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) onRowsPerPageChanged(val);
                        },
                      ),
                    ),
                    const SizedBox(width: 16),
                    Text(
                      'Showing $startRow to $endRow of $totalRows entries',
                      style: TextStyle(color: secondaryTextColor, fontSize: 14),
                    ),
                  ],
                ),
                _buildPageButtons(badgeBg, badgeTextColor),
              ],
            ),
    );
  }

  Widget _buildPageButtons(Color badgeBg, Color badgeTextColor) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: const Icon(Icons.chevron_left_rounded, size: 20),
          onPressed: currentPage > 1 ? () => onPageChanged(currentPage - 1) : null,
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: badgeBg,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            'Page $currentPage of $totalPages',
            style: TextStyle(
              color: badgeTextColor,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.chevron_right_rounded, size: 20),
          onPressed: currentPage < totalPages ? () => onPageChanged(currentPage + 1) : null,
        ),
      ],
    );
  }
}


