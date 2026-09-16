import 'package:flutter/material.dart';
import '../../../../admin/theme/admin_colors.dart';
import '../../../../responsive/extensions.dart';
import '../model/faculty_model.dart';
import 'faculty_row.dart';
import 'faculty_mobile_card.dart';

class FacultyTable extends StatelessWidget {
  final List<FacultyModel> facultyList;
  final Function(FacultyModel) onView;
  final Function(FacultyModel) onEdit;
  final Function(FacultyModel) onDelete;
  final Function(FacultyModel)? onStatusTap;
  final VoidCallback onClearFilters;

  const FacultyTable({
    super.key,
    required this.facultyList,
    required this.onView,
    required this.onEdit,
    required this.onDelete,
    this.onStatusTap,
    required this.onClearFilters,
  });

  @override
  Widget build(BuildContext context) {
    if (facultyList.isEmpty) {
      return _buildEmptyState();
    }

    final bool isMobile = context.isMobile;

    if (isMobile) {
      return ListView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: facultyList.length,
        itemBuilder: (context, index) {
          final item = facultyList[index];
          return FacultyMobileCard(
            faculty: item,
            onView: () => onView(item),
            onEdit: () => onEdit(item),
            onDelete: () => onDelete(item),
            onStatusTap: onStatusTap != null ? () => onStatusTap!(item) : null,
          );
        },
      );
    }

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = theme.cardColor;
    final headerBg = isDark ? theme.scaffoldBackgroundColor : const Color(0xFFF9FAFB);
    final borderColor = isDark ? (theme.dividerTheme.color ?? const Color(0xFF1E293B)) : const Color(0xFFE2E8F0);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor, width: 1),
        boxShadow: isDark
            ? const []
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.02),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            headingRowColor: WidgetStateProperty.all(headerBg),
            dataRowMinHeight: 60,
            dataRowMaxHeight: 64,
            headingRowHeight: 52,
            horizontalMargin: 20,
            columnSpacing: context.responsiveValue<double>(
              mobile: 12,
              tablet: 18,
              desktop: 24,
            ),
            dividerThickness: 1,
            border: TableBorder(
              horizontalInside: BorderSide(
                color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                width: 1,
              ),
            ),
            columns: const [
              DataColumn(label: Text('PROFILE', style: _headerStyle)),
              DataColumn(label: Text('NAME', style: _headerStyle)),
              DataColumn(label: Text('EMAIL', style: _headerStyle)),
              DataColumn(label: Text('PHONE', style: _headerStyle)),
              DataColumn(label: Text('DEPARTMENT / SUBJECT', style: _headerStyle)),
              DataColumn(label: Text('ROLE / ACCESS', style: _headerStyle)),
              DataColumn(label: Text('STATUS', style: _headerStyle)),
              DataColumn(label: Text('ACTIONS', style: _headerStyle)),
            ],
            rows: facultyList.map((faculty) {
              return FacultyRow.buildDataRow(
                context,
                faculty,
                onView: () => onView(faculty),
                onEdit: () => onEdit(faculty),
                onDelete: () => onDelete(faculty),
                onStatusTap: () {
                  if (onStatusTap != null) {
                    onStatusTap!(faculty);
                  } else {
                    onView(faculty);
                  }
                },
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  static const TextStyle _headerStyle = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.bold,
    color: Color(0xFF4B5563),
    letterSpacing: 0.5,
  );

  Widget _buildEmptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 60, horizontal: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: Color(0xFFF9FAFB),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.badge_outlined,
              size: 40,
              color: Color(0xFF9CA3AF),
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'No Faculty Members Found',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Color(0xFF111827),
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Try adjusting your search query or department/status filters.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              color: Color(0xFF6B7280),
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: onClearFilters,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text('Reset Filters'),
          ),
        ],
      ),
    );
  }
}

