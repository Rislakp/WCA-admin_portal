import 'package:flutter/material.dart';
import 'package:homeopathy/admin/screens/courses/model/course_model.dart';
import 'package:homeopathy/widgets/delete_course_dialog.dart';
import '../provider/course_provider.dart';
import 'package:homeopathy/admin/theme/admin_colors.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'edit course_dialog.dart';
import '../screens/course_details_screen.dart';



class CourseCard extends StatelessWidget {
  final CourseModel course;

  const CourseCard({
    super.key,
    required this.course,
  });

  IconData _getIconData(String key) {
    switch (key) {
      case 'menu_book': return Icons.menu_book;
      case 'auto_stories': return Icons.auto_stories;
      case 'troubleshoot': return Icons.troubleshoot;
      case 'history_edu': return Icons.history_edu;
      case 'accessibility': return Icons.accessibility;
      case 'favorite': return Icons.favorite;
      case 'biotech': return Icons.biotech;
      case 'groups': return Icons.groups;
      case 'vaccines': return Icons.vaccines;
      case 'local_hospital': return Icons.local_hospital;
      case 'content_cut': return Icons.content_cut;
      case 'gavel': return Icons.gavel;
      default: return Icons.book;
    }
  }

  Color _getStatusBg(String status) {
    switch (status.toLowerCase()) {
      case 'published': return Colors.green.withValues(alpha: 0.12);
      case 'draft': return Colors.orange.withValues(alpha: 0.12);
      case 'archived': return Colors.grey.withValues(alpha: 0.12);
      default: return Colors.orange.withValues(alpha: 0.12);
    }
  }

  Color _getStatusText(String status) {
    switch (status.toLowerCase()) {
      case 'published': return Colors.green.shade700;
      case 'draft': return Colors.orange.shade800;
      case 'archived': return Colors.grey.shade700;
      default: return Colors.orange.shade800;
    }
  }

  @override
  Widget build(BuildContext context) {
    final currencyFormat = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
    final courseBanner = course.courseBanner;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Banner (Height 140)
          Stack(
            children: [
              Container(
                height: 140,
                width: double.infinity,
                decoration: const BoxDecoration(
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(19),
                    topRight: Radius.circular(19),
                  ),
                  gradient: LinearGradient(
                    colors: [AppColors.accent, AppColors.primary],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: courseBanner != null && courseBanner.isNotEmpty
                    ? Image.network(
                        courseBanner,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => const Icon(Icons.school, color: Colors.white),
                      )
                    : const Icon(Icons.school, color: Colors.white),
              ),
              // Top Left Status Badge
              Positioned(
                top: 14,
                left: 14,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: _getStatusBg(course.status),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    course.status,
                    style: TextStyle(
                      color: _getStatusText(course.status),
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              // Top Right Icon Illustration (if banner is not set)
              if (courseBanner == null || courseBanner.isEmpty) ...[
                Positioned(
                  top: 20,
                  right: 20,
                  child: Opacity(
                    opacity: 0.15,
                    child: Icon(
                      _getIconData(course.category),
                      size: 80,
                      color: Colors.white,
                    ),
                  ),
                ),
                Positioned(
                  top: 40,
                  right: 32,
                  child: Icon(
                    _getIconData(course.category),
                    size: 40,
                    color: Colors.white,
                  ),
                ),
              ],
              // Price Badge (White Floating Badge bottom right)
              Positioned(
                bottom: 12,
                right: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.1),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Text(
                    currencyFormat.format(course.price),
                    style: const TextStyle(
                      color: AppColors.accent,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ),
              ),
            ],
          ),

          // Bottom Section
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (course.category.isNotEmpty) ...[
                    Text(
                      course.category.toUpperCase(),
                      style: const TextStyle(
                        color: AppColors.textLight,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                  ],
                  // Course Title
                  Text(
                    course.title,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  // Instructor
                  Text(
                    'Instructor: ${course.instructor}',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 14,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const Spacer(),
                  // Student Count Row
                  Row(
                    children: [
                      const Icon(Icons.people_outline, size: 16, color: AppColors.textLight),
                      const SizedBox(width: 6),
                      Text(
                        '${course.students} Enrolled Students',
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Bottom Actions Row (Equal Width Rounded Buttons)
                  Row(
                    children: [
                      // View
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => CourseDetailsScreen(courseId: course.courseId),
                              ),
                            );
                          },
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: AppColors.border),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                          ),
                          child: const Text(
                            'View',
                            style: TextStyle(fontSize: 14, color: AppColors.textSecondary, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Edit
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            final courseProvider = context.read<CourseProvider>();
                            showDialog(
                              context: context,
                              barrierDismissible: false,
                              builder: (_) => ChangeNotifierProvider.value(
                                value: courseProvider,
                                child: EditCourseDialog(course: course),
                              ),
                            );
                          },
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: AppColors.primary),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                          ),
                          child: const Text(
                            'Edit',
                            style: TextStyle(fontSize: 14, color: AppColors.primary, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Delete
                      Expanded(
                        child: ElevatedButton(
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
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red.withValues(alpha: 0.1),
                            foregroundColor: Colors.red,
                            elevation: 0,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                          ),
                          child: const Text(
                            'Delete',
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
