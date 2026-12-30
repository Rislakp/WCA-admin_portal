import 'package:flutter/material.dart';
import 'package:homeopathy/admin/theme/admin_colors.dart';
import 'package:homeopathy/admin/widgets/common/app_shimmer.dart';
import '../courses/provider/course_provider.dart';
import 'package:provider/provider.dart';
import 'package:homeopathy/responsive/extensions.dart';
import 'provider/student_provider.dart';
import 'model/student_model.dart';
import 'subscription/subscription_ui_models.dart';
import 'widgets/search_filter_bar.dart';
import 'widgets/student_table.dart';
import 'widgets/add_edit_student_dialog.dart';
import 'widgets/delete_confirmation_dialog.dart';
import 'widgets/view_student_scores_dialog.dart';
import '../../widgets/common/admin_pagination.dart';

class StudentBody extends StatelessWidget {
  const StudentBody({super.key});

  CourseProvider? _courseProviderIfAvailable(BuildContext context) {
    try {
      return context.read<CourseProvider>();
    } catch (_) {
      return null;
    }
  }

  /// Opens the View Scores modal dialog for the selected student.
  void _viewStudentScores(BuildContext context, StudentModel student) {
    ViewStudentScoresDialog.show(
      context,
      student,
      studentProvider: context.read<StudentProvider>(),
    );
  }

  void _showAddStudentDialog(BuildContext context) async {
    final studentProvider = context.read<StudentProvider>();
    final StudentModel? result = await showDialog<StudentModel>(
      context: context,
      barrierDismissible: false, // prevent accidental close during API call
      builder: (dialogContext) => ChangeNotifierProvider.value(
        value: studentProvider,
        child: AddEditStudentDialog(studentProvider: studentProvider),
      ),
    );

    // The dialog handles the API call and list refresh internally.
    // We only need to show a confirmation SnackBar on success.
    if (result != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Student "${result.name}" registered successfully.'),
          backgroundColor: AppColors.adminBlue,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _showEditStudentDialog(
    BuildContext context,
    StudentModel student,
  ) async {
    final provider = context.read<StudentProvider>();
    final courseProvider = _courseProviderIfAvailable(context);
    final StudentModel? result = await showDialog<StudentModel>(
      context: context,
      builder: (dialogContext) => ChangeNotifierProvider.value(
        value: provider,
        child: AddEditStudentDialog(
          student: student,
          studentProvider: provider,
        ),
      ),
    );

    if (result != null && context.mounted) {
      try {
        await provider.editStudent(result);
        if (!context.mounted) return;
        await courseProvider?.refreshEnrollmentCounts();
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Student "${result.name}" updated successfully.'),
            backgroundColor: AppColors.primary,
            behavior: SnackBarBehavior.floating,
          ),
        );
      } catch (error) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update student: ${error.toString().replaceAll('Exception: ', '')}'),
            backgroundColor: const Color(0xFFEF4444),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _showDeleteConfirmation(
    BuildContext context,
    StudentModel student,
  ) async {
    final provider = context.read<StudentProvider>();
    final courseProvider = _courseProviderIfAvailable(context);
    final bool? confirm = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => DeleteConfirmationDialog(
        studentName: student.name,
        onConfirm: () => provider.deleteStudent(student.id),
      ),
    );

    if (confirm == true && context.mounted) {
      await courseProvider?.refreshEnrollmentCounts();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Student "${student.name}" deleted successfully.'),
          backgroundColor: const Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _approveStudent(BuildContext context, StudentModel student) async {
    final provider = context.read<StudentProvider>();
    final courseProvider = _courseProviderIfAvailable(context);
    try {
      await provider.approveStudent(student);
      if (context.mounted) {
        await courseProvider?.refreshEnrollmentCounts();
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(
                  Icons.check_circle_rounded,
                  color: Colors.white,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Student "${student.name}" account approved successfully!',
                  ),
                ),
              ],
            ),
            backgroundColor: const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Failed to approve student: ${e.toString().replaceAll('Exception: ', '')}',
            ),
            backgroundColor: const Color(0xFFEF4444),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _rejectStudent(BuildContext context, StudentModel student) async {
    final provider = context.read<StudentProvider>();
    final courseProvider = _courseProviderIfAvailable(context);
    await provider.rejectStudent(student);
    if (context.mounted) {
      await courseProvider?.refreshEnrollmentCounts();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Student "${student.name}" status set to Rejected.'),
          backgroundColor: const Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<StudentProvider>();
    final students = provider.filteredDisplayStudents;

    final double padding = context.responsiveValue<double>(
      mobile: 16.0,
      tablet: 20.0,
      desktop: 24.0,
    );

    final double spacing = context.responsiveValue<double>(
      mobile: 16.0,
      tablet: 20.0,
      desktop: 24.0,
    );

    return Padding(
      padding: EdgeInsets.all(padding),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final bool useScrollableFallback = constraints.maxHeight < 520;
          final filterBar = SearchFilterBar(
            onExportPressed: () =>
                context.read<StudentProvider>().exportStudentsData(context),
            onAddStudentPressed: () => _showAddStudentDialog(context),
          );
          final loadingBar = (provider.isLoading && students.isNotEmpty)
              ? LinearProgressIndicator(
                  backgroundColor: Colors.transparent,
                  valueColor: AlwaysStoppedAnimation(AppColors.adminBlue),
                  minHeight: 3,
                )
              : null;
          final bool showPagination =
              provider.filteredDisplayStudents.isNotEmpty ||
              provider.effectiveTotalStudents > 0;
          final paginationWidget = showPagination
              ? AdminPagination(
                  currentPage: provider.effectiveCurrentPage,
                  totalPages: provider.effectiveTotalPages,
                  totalRows: provider.effectiveTotalStudents,
                  rowsPerPage: provider.pageSize,
                  onPageChanged: (page) => provider.setPage(page),
                  onRowsPerPageChanged: (size) => provider.setPageSize(size),
                )
              : null;

          if (useScrollableFallback) {
            return SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  filterBar,
                  SizedBox(height: spacing),
                  ?loadingBar,
                  SizedBox(
                    height: 280,
                    child: _buildMainContent(context, provider),
                  ),
                  if (paginationWidget != null) ...[
                    const SizedBox(height: 14),
                    paginationWidget,
                  ],
                ],
              ),
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              filterBar,
              SizedBox(height: spacing),
              ?loadingBar,
              Expanded(child: _buildMainContent(context, provider)),
              if (paginationWidget != null) ...[
                const SizedBox(height: 14),
                paginationWidget,
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildMainContent(BuildContext context, StudentProvider provider) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark
        ? (theme.cardTheme.color ?? theme.colorScheme.surface)
        : Colors.white;
    final textMutedColor = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF6B7280);
    final textHeadColor = isDark
        ? const Color(0xFFF8FAFC)
        : const Color(0xFF111827);

    if (provider.isLoading &&
        provider.students.isEmpty &&
        !provider.showSampleSubscriptionData) {
      return const AdminTableShimmer(
        columns: [
          'Profile',
          'Name',
          'Email',
          'Phone',
          'Qualification',
          'College Name',
          'Courses',
          'Subscription Plan',
          'Starting Date',
          'Expiry Date',
          'Subscription Status',
          'Student Approval Status',
          'Actions',
        ],
        rowCount: 8,
      );
    }

    if (provider.errorMessage != null &&
        provider.students.isEmpty &&
        !provider.showSampleSubscriptionData) {
      return Center(
        child: Container(
          padding: const EdgeInsets.all(32),
          constraints: const BoxConstraints(maxWidth: 480),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.3)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF7F1D1D).withValues(alpha: 0.2)
                      : const Color(0xFFFEF2F2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.error_outline_rounded,
                  size: 40,
                  color: Color(0xFFEF4444),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Failed to Load Students',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: textHeadColor,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                provider.errorMessage!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, color: textMutedColor),
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  ElevatedButton.icon(
                    onPressed: () => provider.refresh(),
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Try Again'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.adminBlue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      elevation: 0,
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => provider.setSampleSubscriptionPreview(true),
                    icon: const Icon(Icons.preview_outlined, size: 18),
                    label: const Text('Preview Sample Records'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      side: const BorderSide(color: AppColors.primaryBorder),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return AnimatedBuilder(
      animation: SubscriptionUiStore.instance,
      builder: (context, _) {
        return StudentTable(
          students: provider.filteredDisplayStudents,
          onView: (student) => _viewStudentScores(context, student),
          onEdit: (student) => _showEditStudentDialog(context, student),
          onDelete: (student) => _showDeleteConfirmation(context, student),
          onApprove: (student) => _approveStudent(context, student),
          onReject: (student) => _rejectStudent(context, student),
          onClearFilters: () => provider.resetFilters(),
        );
      },
    );
  }
}
