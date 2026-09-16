import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../admin/theme/admin_colors.dart';
import '../../../responsive/extensions.dart';
import 'provider/faculty_provider.dart';
import 'model/faculty_model.dart';
import 'widgets/search_filter_bar.dart';
import 'widgets/faculty_table.dart';
import 'widgets/add_edit_faculty_dialog.dart';
import 'widgets/view_faculty_dialog.dart';
import '../students/widgets/delete_confirmation_dialog.dart';

class FacultyBody extends StatelessWidget {
  const FacultyBody({super.key});

  void _showViewFacultyDialog(BuildContext context, FacultyModel faculty) {
    ViewFacultyDialog.show(context, faculty);
  }

  void _showAddFacultyDialog(BuildContext context) async {
    final provider = context.read<FacultyProvider>();
    final FacultyModel? result = await showDialog<FacultyModel>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => ChangeNotifierProvider.value(
        value: provider,
        child: AddEditFacultyDialog(facultyProvider: provider),
      ),
    );

    if (result != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Faculty member "${result.name}" registered successfully.',
          ),
          backgroundColor: AppColors.primary,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _showEditFacultyDialog(
    BuildContext context,
    FacultyModel faculty,
  ) async {
    final provider = context.read<FacultyProvider>();
    final FacultyModel? result = await showDialog<FacultyModel>(
      context: context,
      builder: (dialogContext) => ChangeNotifierProvider.value(
        value: provider,
        child: AddEditFacultyDialog(
          faculty: faculty,
          facultyProvider: provider,
        ),
      ),
    );

    if (result != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Faculty member "${result.name}" updated successfully.',
          ),
          backgroundColor: AppColors.primary,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _showDeleteConfirmation(
    BuildContext context,
    FacultyModel faculty,
  ) async {
    final provider = context.read<FacultyProvider>();
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => DeleteConfirmationDialog(
        title: 'Delete Faculty Member?',
        studentName: faculty.name,
        onConfirm: () => provider.deleteFaculty(faculty.id),
      ),
    );

    if (confirm == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Faculty member "${faculty.name}" deleted successfully.',
          ),
          backgroundColor: const Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _showExportSnackbar(BuildContext context) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Faculty export feature coming soon'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FacultyProvider>();
    final facultyList = provider.facultyList;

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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Page Header Title & Subtitle
          Column(crossAxisAlignment: CrossAxisAlignment.start),

          // Search & Filter Bar
          FacultySearchFilterBar(
            onExportPressed: () => _showExportSnackbar(context),
            onAddFacultyPressed: () => _showAddFacultyDialog(context),
          ),
          SizedBox(height: spacing),

          if (provider.isLoading && facultyList.isNotEmpty)
            const LinearProgressIndicator(
              backgroundColor: Colors.transparent,
              valueColor: AlwaysStoppedAnimation(AppColors.primary),
              minHeight: 3,
            ),

          Expanded(child: _buildMainContent(context, provider)),
        ],
      ),
    );
  }

  Widget _buildMainContent(BuildContext context, FacultyProvider provider) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = theme.cardColor;
    final borderColor = isDark ? (theme.dividerTheme.color ?? const Color(0xFF282E39)) : const Color(0xFFE5E7EB);
    final textHeadColor = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF111827);
    final textMutedColor = isDark ? const Color(0xFF94A3B8) : const Color(0xFF6B7280);

    if (provider.isLoading && provider.facultyList.isEmpty) {
      return Center(
        child: Container(
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 36,
                height: 36,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  valueColor: AlwaysStoppedAnimation(AppColors.primary),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Loading faculty records...',
                style: TextStyle(
                  color: textMutedColor,
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (provider.errorMessage != null && provider.facultyList.isEmpty) {
      return Center(
        child: Container(
          padding: const EdgeInsets.all(32),
          constraints: const BoxConstraints(maxWidth: 450),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: const Color(0xFFEF4444).withValues(alpha: 0.3),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF7F1D1D).withValues(alpha: 0.2) : const Color(0xFFFEF2F2),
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
                'Failed to Load Faculty',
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
              ElevatedButton.icon(
                onPressed: () => provider.fetchFaculty(),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Try Again'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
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
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      child: FacultyTable(
        facultyList: provider.facultyList,
        onView: (faculty) => _showViewFacultyDialog(context, faculty),
        onEdit: (faculty) => _showEditFacultyDialog(context, faculty),
        onDelete: (faculty) => _showDeleteConfirmation(context, faculty),
        onStatusTap: (faculty) => _showViewFacultyDialog(context, faculty),
        onClearFilters: () => provider.resetFilters(),
      ),
    );
  }
}

