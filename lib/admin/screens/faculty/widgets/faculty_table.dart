import 'dart:ui';
import 'package:flutter/material.dart';
import '../../../../admin/theme/admin_colors.dart';
import '../../../../responsive/extensions.dart';
import '../model/faculty_model.dart';
import '../utils/faculty_trace.dart';
import 'faculty_row.dart';
import 'faculty_mobile_card.dart';

class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
  };
}

class FacultyTable extends StatefulWidget {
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
  State<FacultyTable> createState() => _FacultyTableState();
}

class _FacultyTableState extends State<FacultyTable> {
  final ScrollController _horizontalScrollController = ScrollController();
  final ScrollController _verticalScrollController = ScrollController();

  @override
  void dispose() {
    _horizontalScrollController.dispose();
    _verticalScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.facultyList.isEmpty) {
      return _buildEmptyState(context);
    }

    final bool isMobile = context.isMobile;

    if (isMobile) {
      return ListView.builder(
        itemCount: widget.facultyList.length,
        itemBuilder: (context, index) {
          final item = widget.facultyList[index];
          return FacultyMobileCard(
            faculty: item,
            onView: () => widget.onView(item),
            onEdit: () {
              traceFacultyObject(
                '[FACULTY TRACE 002] TABLE EDIT CALLBACK',
                item,
              );
              widget.onEdit(item);
            },
            onDelete: () => widget.onDelete(item),
            onStatusTap: widget.onStatusTap != null
                ? () => widget.onStatusTap!(item)
                : null,
          );
        },
      );
    }

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = theme.cardColor;
    final headerBg = isDark
        ? theme.scaffoldBackgroundColor
        : const Color(0xFFF9FAFB);
    final borderColor = isDark
        ? (theme.dividerTheme.color ?? const Color(0xFF1E293B))
        : const Color(0xFFE2E8F0);
    final headerTextColor = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF4B5563);
    final headerStyle = TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.bold,
      color: headerTextColor,
      letterSpacing: 0.5,
    );

    return Container(
      width: double.infinity,
      height: double.infinity,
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
        child: ScrollConfiguration(
          behavior: const AppScrollBehavior(),
          child: ScrollbarTheme(
            data: ScrollbarThemeData(
              thumbColor: WidgetStateProperty.all(
                isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
              ),
              trackColor: WidgetStateProperty.all(
                isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
              ),
              trackBorderColor: WidgetStateProperty.all(Colors.transparent),
              thickness: WidgetStateProperty.all(10),
              radius: const Radius.circular(5),
              thumbVisibility: WidgetStateProperty.all(true),
              trackVisibility: WidgetStateProperty.all(true),
            ),
            child: Scrollbar(
              controller: _verticalScrollController,
              thumbVisibility: true,
              trackVisibility: true,
              scrollbarOrientation: ScrollbarOrientation.right,
              child: Scrollbar(
                controller: _horizontalScrollController,
                thumbVisibility: true,
                trackVisibility: true,
                scrollbarOrientation: ScrollbarOrientation.bottom,
                child: SingleChildScrollView(
                  controller: _verticalScrollController,
                  scrollDirection: Axis.vertical,
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: SingleChildScrollView(
                      controller: _horizontalScrollController,
                      scrollDirection: Axis.horizontal,
                      physics: const AlwaysScrollableScrollPhysics(),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minWidth: 1480),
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
                              color: isDark
                                  ? const Color(0xFF1E293B)
                                  : const Color(0xFFF1F5F9),
                              width: 1,
                            ),
                          ),
                          columns: [
                            DataColumn(
                              label: SizedBox(
                                width: 50,
                                child: Text('PROFILE', style: headerStyle),
                              ),
                            ),
                            DataColumn(
                              label: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minWidth: 180,
                                ),
                                child: Text('NAME', style: headerStyle),
                              ),
                            ),
                            DataColumn(
                              label: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minWidth: 250,
                                ),
                                child: Text('EMAIL', style: headerStyle),
                              ),
                            ),
                            DataColumn(
                              label: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minWidth: 150,
                                ),
                                child: Text('PHONE', style: headerStyle),
                              ),
                            ),
                            DataColumn(
                              label: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minWidth: 250,
                                ),
                                child: Text(
                                  'DEPARTMENT / SUBJECT',
                                  style: headerStyle,
                                ),
                              ),
                            ),
                            DataColumn(
                              label: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minWidth: 180,
                                ),
                                child: Text(
                                  'ROLE / ACCESS',
                                  style: headerStyle,
                                ),
                              ),
                            ),
                            DataColumn(
                              label: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minWidth: 120,
                                ),
                                child: Text('STATUS', style: headerStyle),
                              ),
                            ),
                            DataColumn(
                              label: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minWidth: 180,
                                ),
                                child: Text('ACTIONS', style: headerStyle),
                              ),
                            ),
                          ],
                          rows: widget.facultyList.map((faculty) {
                            return FacultyRow.buildDataRow(
                              context,
                              faculty,
                              onView: () => widget.onView(faculty),
                              onEdit: () {
                                traceFacultyObject(
                                  '[FACULTY TRACE 002] TABLE EDIT CALLBACK',
                                  faculty,
                                );
                                widget.onEdit(faculty);
                              },
                              onDelete: () => widget.onDelete(faculty),
                              onStatusTap: () {
                                if (widget.onStatusTap != null) {
                                  widget.onStatusTap!(faculty);
                                } else {
                                  widget.onView(faculty);
                                }
                              },
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark ? theme.colorScheme.surface : Colors.white;
    final borderColor = isDark
        ? (theme.dividerTheme.color ?? const Color(0xFF1E293B))
        : const Color(0xFFE2E8F0);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 60, horizontal: 24),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor, width: 1),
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
          Text(
            'No Faculty Members Found',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : const Color(0xFF111827),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Try adjusting your search query or department/status filters.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF6B7280),
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: widget.onClearFilters,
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
