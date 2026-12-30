import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:homeopathy/admin/theme/admin_colors.dart';
import 'package:homeopathy/responsive/extensions.dart';
import '../model/student_model.dart';
import '../provider/student_provider.dart';
import '../subscription/subscription_ui_models.dart';
import 'student_row.dart';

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

class StudentTable extends StatefulWidget {
  final List<StudentModel> students;
  final Function(StudentModel)? onView;
  final Function(StudentModel) onEdit;
  final Function(StudentModel) onDelete;
  final Function(StudentModel)? onApprove;
  final Function(StudentModel)? onReject;
  final Function(StudentModel)? onStatusTap;
  final VoidCallback onClearFilters;

  const StudentTable({
    super.key,
    required this.students,
    this.onView,
    required this.onEdit,
    required this.onDelete,
    this.onApprove,
    this.onReject,
    this.onStatusTap,
    required this.onClearFilters,
  });

  @override
  State<StudentTable> createState() => _StudentTableState();
}

class _StudentTableState extends State<StudentTable> {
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
    if (widget.students.isEmpty) {
      return _buildEmptyState(context);
    }

    final studentProvider = context.watch<StudentProvider>();
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark ? theme.colorScheme.surface : Colors.white;
    final headerBg =
        isDark ? theme.scaffoldBackgroundColor : const Color(0xFFF9FAFB);
    final borderColor = isDark
        ? (theme.dividerTheme.color ?? const Color(0xFF1E293B))
        : const Color(0xFFE2E8F0);
    final headerTextColor =
        isDark ? const Color(0xFF94A3B8) : const Color(0xFF4B5563);
    final headerStyle = TextStyle(
      fontSize: 14.5,
      fontWeight: FontWeight.bold,
      color: headerTextColor,
    );

    return AnimatedBuilder(
      animation: SubscriptionUiStore.instance,
      builder: (context, _) {
        return Container(
          width: double.infinity,
          height: double.infinity,
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor, width: 1),
            boxShadow: [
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
                            constraints: const BoxConstraints(minWidth: 2150),
                            child: DataTable(
                              headingRowColor: WidgetStateProperty.all(headerBg),
                              dataRowMinHeight: 62,
                              dataRowMaxHeight: 68,
                              headingRowHeight: 54,
                              horizontalMargin: 24,
                              columnSpacing: context.responsiveValue<double>(
                                mobile: 16,
                                tablet: 22,
                                desktop: 28,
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
                                    child: Text('Profile', style: headerStyle),
                                  ),
                                ),
                                DataColumn(
                                  label: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minWidth: 160,
                                    ),
                                    child: Text('Name', style: headerStyle),
                                  ),
                                ),
                                DataColumn(
                                  label: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minWidth: 240,
                                    ),
                                    child: Text('Email', style: headerStyle),
                                  ),
                                ),
                                DataColumn(
                                  label: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minWidth: 145,
                                    ),
                                    child: Text('Phone', style: headerStyle),
                                  ),
                                ),
                                DataColumn(
                                  label: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minWidth: 130,
                                    ),
                                    child: Text(
                                      'Qualification',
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
                                      'College Name',
                                      style: headerStyle,
                                    ),
                                  ),
                                ),
                                DataColumn(
                                  label: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minWidth: 150,
                                    ),
                                    child: Text('Courses', style: headerStyle),
                                  ),
                                ),
                                DataColumn(
                                  label: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minWidth: 145,
                                    ),
                                    child: Text(
                                      'Subscription Plan',
                                      style: headerStyle,
                                    ),
                                  ),
                                ),
                                DataColumn(
                                  label: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minWidth: 120,
                                    ),
                                    child: Text(
                                      'Starting Date',
                                      style: headerStyle,
                                    ),
                                  ),
                                ),
                                DataColumn(
                                  label: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minWidth: 120,
                                    ),
                                    child: Text(
                                      'Expiry Date',
                                      style: headerStyle,
                                    ),
                                  ),
                                ),
                                DataColumn(
                                  label: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minWidth: 155,
                                    ),
                                    child: Text(
                                      'Subscription Status',
                                      style: headerStyle,
                                    ),
                                  ),
                                ),
                                DataColumn(
                                  label: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minWidth: 175,
                                    ),
                                    child: Text(
                                      'Student Approval Status',
                                      style: headerStyle,
                                    ),
                                  ),
                                ),
                                DataColumn(
                                  label: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minWidth: 180,
                                    ),
                                    child: Text('Actions', style: headerStyle),
                                  ),
                                ),
                              ],
                              rows: widget.students.map((student) {
                                final isApproving = studentProvider
                                    .isStudentApproving(student.id);
                                final isDeleting = studentProvider
                                    .isStudentDeleting(student.id);
                                return StudentRow.buildDataRow(
                                  context,
                                  student,
                                  onView: widget.onView != null
                                      ? () => widget.onView!(student)
                                      : null,
                                  onEdit: () => widget.onEdit(student),
                                  onDelete: () => widget.onDelete(student),
                                  onApprove: widget.onApprove != null
                                      ? () => widget.onApprove!(student)
                                      : null,
                                  onReject: widget.onReject != null
                                      ? () => widget.onReject!(student)
                                      : null,
                                  isApproving: isApproving,
                                  isDeleting: isDeleting,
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
      },
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark ? theme.colorScheme.surface : Colors.white;
    final borderColor = isDark
        ? (theme.dividerTheme.color ?? const Color(0xFF1E293B))
        : const Color(0xFFE2E8F0);
    final headColor =
        isDark ? const Color(0xFFF8FAFC) : const Color(0xFF111827);
    final mutedColor =
        isDark ? const Color(0xFF94A3B8) : const Color(0xFF6B7280);

    const String titleText = 'No Students Found';
    const String subtitleText =
        'Try adjusting your search query or filter settings.';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF1E293B)
                      : const Color(0xFFF9FAFB),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.people_outline_rounded,
                  size: 40,
                  color: Color(0xFF9CA3AF),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                titleText,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: headColor,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                subtitleText,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, color: mutedColor),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: widget.onClearFilters,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Text('Reset Filters'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
