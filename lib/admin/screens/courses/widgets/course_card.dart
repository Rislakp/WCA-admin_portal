import 'package:flutter/material.dart';
import 'package:homeopathy/utils/document_viewer_utils.dart';
import 'package:homeopathy/admin/screens/courses/model/course_model.dart';
import 'package:homeopathy/widgets/delete_course_dialog.dart';
import 'package:homeopathy/widgets/course_adaptive_banner.dart';
import '../provider/course_provider.dart';
import 'package:homeopathy/admin/theme/admin_colors.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'add_edit_course_dialog.dart';
import '../screens/course_details_screen.dart';
import '../../students/students_screen.dart';

class CourseCard extends StatelessWidget {
  final CourseModel course;

  const CourseCard({super.key, required this.course});

  IconData _getIconData(String key) {
    switch (key) {
      case 'menu_book':
        return Icons.menu_book;
      case 'auto_stories':
        return Icons.auto_stories;
      case 'troubleshoot':
        return Icons.troubleshoot;
      case 'history_edu':
        return Icons.history_edu;
      case 'accessibility':
        return Icons.accessibility;
      case 'favorite':
        return Icons.favorite;
      case 'biotech':
        return Icons.biotech;
      case 'groups':
        return Icons.groups;
      case 'vaccines':
        return Icons.vaccines;
      case 'local_hospital':
        return Icons.local_hospital;
      case 'content_cut':
        return Icons.content_cut;
      case 'gavel':
        return Icons.gavel;
      default:
        return Icons.book;
    }
  }

  Color _getStatusBg(String status) {
    switch (status.toLowerCase()) {
      case 'published':
        return const Color(0xFFDCFCE7);
      case 'draft':
        return const Color(0xFFFFEDD5);
      case 'archived':
        return const Color(0xFFF1F5F9);
      default:
        return const Color(0xFFFFEDD5);
    }
  }

  Color _getStatusText(String status) {
    switch (status.toLowerCase()) {
      case 'published':
        return const Color(0xFF15803D);
      case 'draft':
        return const Color(0xFFC2410C);
      case 'archived':
        return const Color(0xFF475569);
      default:
        return const Color(0xFFC2410C);
    }
  }

  Widget _buildFallbackBanner(CourseModel course) {
    final iconData = _getIconData(
      course.image.isNotEmpty ? course.image : 'menu_book',
    );
    return Stack(
      alignment: Alignment.center,
      children: [
        Positioned(
          right: -10,
          bottom: -10,
          child: Opacity(
            opacity: 0.15,
            child: Icon(iconData, size: 100, color: Colors.white),
          ),
        ),
        Icon(iconData, size: 48, color: Colors.white),
      ],
    );
  }

  Widget _buildBannerImage(CourseModel course) {
    final Widget fallbackContainer = AspectRatio(
      aspectRatio: 4 / 3,
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Color(0xFF881337), // Rich Maroon
              Color(0xFF4C0519), // Deep Dark Maroon
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: _buildFallbackBanner(course),
      ),
    );

    final String? rawBanner =
        course.bannerUrl ?? course.thumbnail ?? course.courseBanner;
    if (rawBanner == null || rawBanner.trim().isEmpty) {
      return fallbackContainer;
    }

    final String bannerImage = resolveUrl(rawBanner.trim());
    if (bannerImage.isEmpty) {
      return fallbackContainer;
    }

    return CourseAdaptiveBanner(
      imageUrl: bannerImage,
      fallback: fallbackContainer,
      aspectRatio: 4 / 3,
      backgroundGradient: const LinearGradient(
        colors: [Color(0xFFF8FAFC), Color(0xFFF1F5F9)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      bottomBorderColor: AppColors.border.withValues(alpha: 0.8),
      loadingIndicatorColor: AppColors.primary,
    );
  }

  @override
  Widget build(BuildContext context) {
    final currencyFormat = NumberFormat.currency(
      locale: 'en_IN',
      symbol: '₹',
      decimalDigits: 0,
    );

    final displayTitle = course.title.trim().isNotEmpty
        ? course.title.trim()
        : 'demo course';
    final rawInstructor = course.instructor.trim();
    final bool showInstructor =
        rawInstructor.isNotEmpty && rawInstructor.toLowerCase() != 'unknown';
    final displayDuration = course.duration.trim().isNotEmpty
        ? course.duration.trim()
        : '~10 Months';
    final displayPrice = course.price > 0
        ? currencyFormat.format(course.price)
        : 'Free';
    final displayStatus = course.status.trim().isNotEmpty
        ? course.status.trim()
        : 'Published';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final hasBoundedHeight = constraints.hasBoundedHeight;
          final Widget topBanner = Stack(
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(19),
                  topRight: Radius.circular(19),
                ),
                child: _buildBannerImage(course),
              ),

              // Top Left Status Badge ("Published" / "Draft") with 1-click toggle
              Positioned(
                top: 12,
                left: 12,
                child: Tooltip(
                  message: 'Click to toggle Publish/Draft',
                  child: InkWell(
                    onTap: () async {
                      try {
                        final updated = await context
                            .read<CourseProvider>()
                            .toggleCourseStatus(course);
                        final isLive =
                            updated.status.toLowerCase() == 'published';
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                isLive
                                    ? 'Course "${course.title}" is now Published (visible on Student Portal)!'
                                    : 'Course "${course.title}" moved to Draft (hidden from students).',
                              ),
                              backgroundColor: isLive
                                  ? Colors.green.shade700
                                  : const Color(0xFF1E293B),
                              behavior: SnackBarBehavior.floating,
                              duration: const Duration(seconds: 2),
                            ),
                          );
                        }
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Failed to update status: $e'),
                              backgroundColor: Colors.redAccent,
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      }
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: _getStatusBg(displayStatus),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _getStatusText(
                            displayStatus,
                          ).withValues(alpha: 0.25),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _getStatusText(displayStatus),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            displayStatus,
                            style: TextStyle(
                              color: _getStatusText(displayStatus),
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.sync_rounded,
                            size: 11,
                            color: _getStatusText(displayStatus),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // Top Right Price Badge (White Floating Badge)
              Positioned(
                top: 12,
                right: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.15),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Text(
                    displayPrice,
                    style: const TextStyle(
                      color: Color(0xFF881337), // Maroon price text
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ],
          );

          final Widget detailsBody = Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              mainAxisSize: hasBoundedHeight
                  ? MainAxisSize.max
                  : MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                  if (course.category.isNotEmpty) ...[
                    Text(
                      course.category.toUpperCase(),
                      style: const TextStyle(
                        color: AppColors.textLight,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                  ],
                  // Course Title
                  Text(
                    displayTitle,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (showInstructor) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Instructor: $rawInstructor',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13.5,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const SizedBox(height: 6),
                  // Duration
                  Row(
                    children: [
                      const Icon(
                        Icons.schedule_rounded,
                        size: 14,
                        color: AppColors.textLight,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          displayDuration,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  if (hasBoundedHeight)
                    const Spacer()
                  else
                    const SizedBox(height: 12),
                  // Enrolled Student Count Row
                  MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      onTap: () async {
                        final courseProvider = context.read<CourseProvider>();
                        if (courseProvider.enrollmentCountError != null) {
                          await courseProvider.refreshEnrollmentCounts();
                          return;
                        }
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const StudentsScreen(),
                          ),
                        );
                        if (context.mounted) {
                          await courseProvider.refreshEnrollmentCounts();
                        }
                      },
                      child: Row(
                        children: [
                          const Icon(
                            Icons.people_outline_rounded,
                            size: 16,
                            color: AppColors.textLight,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                            _enrollmentCountLabel(context.watch<CourseProvider>(), course.id),
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Bottom Actions Row (View, Edit, Delete)
                  Row(
                    children: [
                      // View Button
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => CourseDetailsScreen(
                                  courseId: course.courseId,
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.visibility_outlined, size: 15),
                          label: const Text('View'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF1E293B),
                            side: const BorderSide(color: Color(0xFFCBD5E1)),
                            minimumSize: const Size(0, 44),
                            tapTargetSize: MaterialTapTargetSize.padded,
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            textStyle: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Edit Button
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            final courseProvider = context
                                .read<CourseProvider>();
                            showDialog(
                              context: context,
                              barrierDismissible: false,
                              builder: (_) => ChangeNotifierProvider.value(
                                value: courseProvider,
                                child: AddEditCourseDialog(course: course),
                              ),
                            );
                          },
                          icon: const Icon(Icons.edit_outlined, size: 15),
                          label: const Text('Edit'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primary,
                            side: const BorderSide(color: AppColors.primary),
                            minimumSize: const Size(0, 44),
                            tapTargetSize: MaterialTapTargetSize.padded,
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            textStyle: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Delete Icon Button
                      IconButton(
                        onPressed: () {
                          final courseProvider = context.read<CourseProvider>();
                          showDialog(
                            context: context,
                            builder: (_) => ChangeNotifierProvider.value(
                              value: courseProvider,
                              child: DeleteCourseDialog(course: course),
                            ),
                          );
                        },
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 18,
                          color: Colors.redAccent,
                        ),
                        tooltip: 'Delete Course',
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.red.withValues(alpha: 0.1),
                          padding: const EdgeInsets.all(10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );

          return Column(
            mainAxisSize: hasBoundedHeight ? MainAxisSize.max : MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              topBanner,
              if (hasBoundedHeight) Expanded(child: detailsBody) else detailsBody,
            ],
          );
        },
      ),
    );
  }

  String _enrollmentCountLabel(CourseProvider provider, String courseId) {
    if (provider.isLoadingEnrollmentCounts) return 'Loading enrollments…';
    if (provider.enrollmentCountError != null) {
      return 'Enrollment count unavailable · tap to retry';
    }
    final count = provider.getKnownEnrollmentCount(courseId);
    return count == null ? 'Enrollment count unavailable' : 'Enrolled Students: $count';
  }
}
