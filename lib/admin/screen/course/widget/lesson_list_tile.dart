import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:homeopathy/services/course_api_service.dart';
import '../../../models/course_management_model.dart';
import '../../../providers/course_management_provider.dart';
import 'package:homeopathy/admin/screens/courses/course_view/widgets/unified_lesson_action_modal.dart';

class LessonListTile extends StatelessWidget {
  final String moduleId;
  final LessonDetailModel lesson;

  const LessonListTile({
    super.key,
    required this.moduleId,
    required this.lesson,
  });

  IconData _getIconData(LessonType type) {
    switch (type) {
      case LessonType.video:
        return Icons.play_circle_outline_rounded;
      case LessonType.live:
        return Icons.sensors_rounded;
      case LessonType.file:
        return Icons.picture_as_pdf_outlined;
    }
  }

  Color _getIconColor(LessonType type) {
    switch (type) {
      case LessonType.video:
        return Colors.teal;
      case LessonType.live:
        return const Color(0xFFEF4444);
      case LessonType.file:
        return const Color(0xFF3B82F6);
    }
  }

  Color _getStatusBg(String status) {
    switch (status.toLowerCase()) {
      case 'published':
        return const Color(0xFFD1FAE5);
      case 'draft':
        return const Color(0xFFFEF3C7);
      default:
        return const Color(0xFFF3F4F6);
    }
  }

  Color _getStatusText(String status) {
    switch (status.toLowerCase()) {
      case 'published':
        return const Color(0xFF065F46);
      case 'draft':
        return const Color(0xFF92400E);
      default:
        return const Color(0xFF374151);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.read<CourseManagementNotifier>();

    return Container(
      key: ValueKey(lesson.id),
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFF1F5F9)),
      ),
      child: Row(
        children: [
          Container(
            width: 3,
            height: 32,
            decoration: BoxDecoration(
              color: _getIconColor(lesson.type).withOpacity(0.3),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 12),
          Icon(
            _getIconData(lesson.type),
            color: _getIconColor(lesson.type),
            size: 20,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  lesson.title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  lesson.subtitle,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: _getStatusBg(lesson.status),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              lesson.status,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: _getStatusText(lesson.status),
              ),
            ),
          ),
          const SizedBox(width: 12),
          UnifiedLessonActionModal.buildActionButtons(
            context: context,
            isLocked: lesson.isLocked,
            onToggleLock: () {
              provider.toggleLock(moduleId, lesson.id);
            },
            onView: () {
              UnifiedLessonActionModal.showViewModal(
                context: context,
                title: lesson.title,
                type: lesson.type.name.toUpperCase(),
                duration: lesson.subtitle,
                status: lesson.status,
                isLocked: lesson.isLocked,
                onEditPressed: () {
                  UnifiedLessonActionModal.showEditModal(
                    context: context,
                    currentTitle: lesson.title,
                    currentType: lesson.type.name.toUpperCase(),
                    currentStatus: lesson.status,
                    onSave: (newTitle, newType, newStatus) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Lesson "$newTitle" updated successfully.'),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    },
                  );
                },
                onDeletePressed: () {
                  UnifiedLessonActionModal.showDeleteConfirmation(
                    context: context,
                    title: lesson.title,
                    onConfirmDelete: () async {
                      try {
                        final courseId = provider.selectedCourseData?.id ?? '';
                        bool success = true;
                        if (courseId.isNotEmpty) {
                          success = await CourseApiService().deleteLesson(
                            courseId: courseId,
                            moduleId: moduleId,
                            lessonId: lesson.id,
                          );
                        }
                        if (success) {
                          provider.deleteLesson(moduleId, lesson.id);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Lesson deleted successfully.'),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          }
                        }
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Failed to delete lesson: $e'),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      }
                    },
                  );
                },
              );
            },
            onEdit: () {
              UnifiedLessonActionModal.showEditModal(
                context: context,
                currentTitle: lesson.title,
                currentType: lesson.type.name.toUpperCase(),
                currentStatus: lesson.status,
                onSave: (newTitle, newType, newStatus) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Lesson "$newTitle" updated successfully.'),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                },
              );
            },
            onDelete: () {
              UnifiedLessonActionModal.showDeleteConfirmation(
                context: context,
                title: lesson.title,
                onConfirmDelete: () async {
                  try {
                    final courseId = provider.selectedCourseData?.id ?? '';
                    bool success = true;
                    if (courseId.isNotEmpty) {
                      success = await CourseApiService().deleteLesson(
                        courseId: courseId,
                        moduleId: moduleId,
                        lessonId: lesson.id,
                      );
                    }
                    if (success) {
                      provider.deleteLesson(moduleId, lesson.id);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Lesson deleted successfully.'),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      }
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Failed to delete lesson: $e'),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    }
                  }
                },
              );
            },
          ),
        ],
      ),
    );
  }
}

