import 'package:flutter/material.dart';
import 'package:homeopathy/core/theme/app_colors.dart';
import 'package:homeopathy/core/theme/app_text_styles.dart';
import 'package:intl/intl.dart';
import '../models/course_model.dart';

class ViewCourseDialog extends StatelessWidget {
  final CourseModel course;

  const ViewCourseDialog({
    super.key,
    required this.course,
  });

  IconData _getIconData(String key) {
    switch (key) {
      case 'menu_book':
        return Icons.menu_book_rounded;
      case 'auto_stories':
        return Icons.auto_stories_rounded;
      case 'troubleshoot':
        return Icons.troubleshoot_rounded;
      case 'history_edu':
        return Icons.history_edu_rounded;
      case 'accessibility':
        return Icons.accessibility_rounded;
      case 'favorite':
        return Icons.favorite_rounded;
      case 'biotech':
        return Icons.biotech_rounded;
      case 'groups':
        return Icons.groups_rounded;
      case 'vaccines':
        return Icons.vaccines_rounded;
      case 'local_hospital':
        return Icons.local_hospital_rounded;
      case 'content_cut':
        return Icons.content_cut_rounded;
      case 'gavel':
        return Icons.gavel_rounded;
      default:
        return Icons.workspace_premium_rounded;
    }
  }

  Widget _buildMetaBlock(String label, String value, IconData icon, Color iconColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
        boxShadow: AppColors.softShadow,
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 20, color: iconColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label.toUpperCase(),
                  style: AppTextStyles.caption.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textMuted,
                    letterSpacing: 0.5,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: AppTextStyles.titleSmall.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currencyFormat =
        NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
    final double width = MediaQuery.of(context).size.width;
    final bool isMobile = width < 600;
    final isPublished = course.status.toLowerCase() == 'published';

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 8,
      backgroundColor: AppColors.surface,
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: isMobile ? width * 0.9 : 540,
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top Large Premium Header Banner
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppColors.primary, AppColors.primaryDark],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              padding: EdgeInsets.all(isMobile ? 16 : 22),
              child: Row(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Center(
                      child: Icon(
                        _getIconData(course.image),
                        size: 30,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          course.title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            height: 1.25,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(
                              Icons.person_outline_rounded,
                              size: 14,
                              color: Colors.white70,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                'Instructor: ${course.instructor.isNotEmpty ? course.instructor : "Dr. Renu Sharma"}',
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: Colors.white70),
                    tooltip: 'Close',
                  ),
                ],
              ),
            ),

            // Main Content Area
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(isMobile ? 16.0 : 24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Meta Info Grid (2 Columns on Desktop/Tablet, 1 Column on Mobile)
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final bool isCompact = constraints.maxWidth < 420;
                        if (isCompact) {
                          return Column(
                            children: [
                              _buildMetaBlock(
                                'Duration',
                                course.duration.isNotEmpty
                                    ? course.duration
                                    : '~10 Months',
                                Icons.schedule_rounded,
                                AppColors.primary,
                              ),
                              const SizedBox(height: 10),
                              _buildMetaBlock(
                                'Status',
                                course.status,
                                Icons.verified_outlined,
                                isPublished
                                    ? AppColors.success
                                    : AppColors.warning,
                              ),
                              const SizedBox(height: 10),
                              _buildMetaBlock(
                                'Price',
                                currencyFormat.format(course.price),
                                Icons.currency_rupee_rounded,
                                AppColors.accent,
                              ),
                              const SizedBox(height: 10),
                              _buildMetaBlock(
                                'Enrollments',
                                '${course.students} Students',
                                Icons.people_outline_rounded,
                                AppColors.primary,
                              ),
                            ],
                          );
                        }

                        return Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: _buildMetaBlock(
                                    'Duration',
                                    course.duration.isNotEmpty
                                        ? course.duration
                                        : '~10 Months',
                                    Icons.schedule_rounded,
                                    AppColors.primary,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _buildMetaBlock(
                                    'Status',
                                    course.status,
                                    Icons.verified_outlined,
                                    isPublished
                                        ? AppColors.success
                                        : AppColors.warning,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(width: 12, height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: _buildMetaBlock(
                                    'Price',
                                    currencyFormat.format(course.price),
                                    Icons.currency_rupee_rounded,
                                    AppColors.accent,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _buildMetaBlock(
                                    'Enrollments',
                                    '${course.students} Students',
                                    Icons.people_outline_rounded,
                                    AppColors.primary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        );
                      },
                    ),

                    const SizedBox(height: 20),

                    // Description Label & Box
                    Text(
                      'COURSE DESCRIPTION',
                      style: AppTextStyles.caption.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textMuted,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      constraints: const BoxConstraints(maxHeight: 140),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.scaffoldBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: SingleChildScrollView(
                        child: Text(
                          course.description.trim().isNotEmpty
                              ? course.description.trim()
                              : 'This course provides a comprehensive curriculum covering fundamental principles, clinical case taking, and practical applications in homeopathy.',
                          style: AppTextStyles.bodyMedium.copyWith(
                            fontSize: 14,
                            color: AppColors.textSecondary,
                            height: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const Divider(height: 1, color: AppColors.border),

            // Footer Close Button
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).pop(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.textOnPrimary,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text(
                  'Close',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
