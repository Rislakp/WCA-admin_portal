import 'package:flutter/material.dart';
import '../../models/admin_data_models.dart';
import '../../theme/admin_colors.dart';

class AdminDataTable extends StatelessWidget {
  final List<AdminTableRowData> rows;
  final Function(AdminTableRowData) onDelete;
  final Function(AdminTableRowData) onView;

  const AdminDataTable({
    super.key,
    required this.rows,
    required this.onDelete,
    required this.onView,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark ? theme.colorScheme.surface : AppColors.surface;
    final headerBg = isDark ? theme.scaffoldBackgroundColor : AppColors.background;
    final borderColor = isDark ? (theme.dividerTheme.color ?? const Color(0xFF1E293B)) : AppColors.border;
    final primaryTextColor = isDark ? const Color(0xFFF8FAFC) : AppColors.textPrimary;
    final secondaryTextColor = isDark ? const Color(0xFF94A3B8) : AppColors.textSecondary;
    final badgeBg = isDark ? const Color(0xFF1E293B) : AppColors.background;

    final headerStyle = TextStyle(
      fontWeight: FontWeight.bold,
      color: primaryTextColor,
    );

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(AppColors.cardRadius),
        border: Border.all(color: borderColor),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppColors.cardRadius),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: (MediaQuery.of(context).size.width - 340).clamp(750.0, double.infinity),
            ),
            child: DataTable(
              headingRowColor: WidgetStateProperty.all(headerBg),
              horizontalMargin: 20,
              columnSpacing: 28,
              dataRowMaxHeight: 64,
              border: TableBorder(
                horizontalInside: BorderSide(
                  color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                  width: 1,
                ),
              ),
              columns: [
                DataColumn(
                  label: Text(
                    'ID',
                    style: headerStyle,
                  ),
                ),
                DataColumn(
                  label: Text(
                    'RECORD / TITLE',
                    style: headerStyle,
                  ),
                ),
                DataColumn(
                  label: Text(
                    'CATEGORY',
                    style: headerStyle,
                  ),
                ),
                DataColumn(
                  label: Text(
                    'DATE',
                    style: headerStyle,
                  ),
                ),
                DataColumn(
                  label: Text(
                    'STATUS',
                    style: headerStyle,
                  ),
                ),
                DataColumn(
                  label: Text(
                    'VALUE / META',
                    style: headerStyle,
                  ),
                ),
                DataColumn(
                  label: Text(
                    'ACTIONS',
                    style: headerStyle,
                  ),
                ),
              ],
              rows: rows.map((row) {
                return DataRow(
                  cells: [
                    DataCell(
                      Text(
                        row.id,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                          color: primaryTextColor,
                        ),
                      ),
                    ),
                    DataCell(
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            row.title,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                              color: primaryTextColor,
                            ),
                          ),
                          Text(
                            row.subtitle,
                            style: TextStyle(
                              fontSize: 13,
                              color: secondaryTextColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    DataCell(
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: badgeBg,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          row.category,
                          style: TextStyle(
                            fontSize: 14,
                            color: secondaryTextColor,
                          ),
                        ),
                      ),
                    ),
                    DataCell(
                      Text(
                        row.date,
                        style: TextStyle(
                          fontSize: 14,
                          color: secondaryTextColor,
                        ),
                      ),
                    ),
                    DataCell(
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: row.statusColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          row.status,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: row.statusColor,
                          ),
                        ),
                      ),
                    ),
                    DataCell(
                      Text(
                        row.amountOrMeta,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                          color: primaryTextColor,
                        ),
                      ),
                    ),
                    DataCell(
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: Icon(
                              Icons.visibility_rounded,
                              size: 18,
                              color: secondaryTextColor,
                            ),
                            onPressed: () => onView(row),
                            tooltip: 'View Details',
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.edit_rounded,
                              size: 18,
                              color: AppColors.info,
                            ),
                            onPressed: () {},
                            tooltip: 'Edit Record',
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                              color: AppColors.danger,
                            ),
                            onPressed: () => onDelete(row),
                            tooltip: 'Delete Record',
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }
}


