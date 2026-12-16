import 'package:flutter/material.dart';
import '../../../theme/admin_colors.dart';
import '../models/activity_log_model.dart';

class ActivityVisualStyle {
  final IconData icon;
  final Color color;
  final String badgeLabel;

  const ActivityVisualStyle({
    required this.icon,
    required this.color,
    required this.badgeLabel,
  });
}

ActivityVisualStyle resolveActivityStyle(ActivityLogModel entry) {
  final cat = entry.category.toLowerCase().trim();
  final action = entry.actionType.toLowerCase().trim();

  if (cat == 'login' ||
      cat == 'auth' ||
      action.contains('login') ||
      action.contains('logout')) {
    return const ActivityVisualStyle(
      icon: Icons.login_rounded,
      color: Color(0xFF8B1538),
      badgeLabel: 'Session',
    );
  }
  if (entry.isExamEvent) {
    return switch (entry.examActivityKind) {
      ExamActivityKind.courseTest => const ActivityVisualStyle(
        icon: Icons.quiz_rounded,
        color: Color(0xFF2563EB),
        badgeLabel: 'Course Test',
      ),
      ExamActivityKind.grandMock => const ActivityVisualStyle(
        icon: Icons.military_tech_rounded,
        color: Color(0xFF7C3AED),
        badgeLabel: 'Grand Mock Test',
      ),
      ExamActivityKind.unknown => const ActivityVisualStyle(
        icon: Icons.assignment_turned_in_rounded,
        color: Color(0xFF6D28D9),
        badgeLabel: 'Exam',
      ),
    };
  }
  if (action == 'video_watched' || action.contains('video')) {
    return const ActivityVisualStyle(
      icon: Icons.play_circle_outline_rounded,
      color: Color(0xFF0284C7),
      badgeLabel: 'Video Watched',
    );
  }
  if (action == 'pdf_viewed' || action.contains('pdf')) {
    return const ActivityVisualStyle(
      icon: Icons.picture_as_pdf_rounded,
      color: Color(0xFFD97706),
      badgeLabel: 'PDF Viewed',
    );
  }
  if (action == 'lesson_completed' || action == 'content_item_completed') {
    return const ActivityVisualStyle(
      icon: Icons.check_circle_outline_rounded,
      color: Color(0xFF15803D),
      badgeLabel: 'Lesson Completed',
    );
  }
  if (action == 'course_viewed') {
    return const ActivityVisualStyle(
      icon: Icons.menu_book_rounded,
      color: Color(0xFF0D9488),
      badgeLabel: 'Course Viewed',
    );
  }
  if (action == 'lesson_progressed' ||
      action == 'content_item_progressed' ||
      action == 'course_progress_updated') {
    return const ActivityVisualStyle(
      icon: Icons.trending_up_rounded,
      color: Color(0xFF0D9488),
      badgeLabel: 'Course Progress',
    );
  }
  if (cat == 'lesson_view' || action.contains('lesson')) {
    return const ActivityVisualStyle(
      icon: Icons.menu_book_rounded,
      color: Color(0xFF0D9488),
      badgeLabel: 'Lesson View',
    );
  }
  if (cat == 'course' || action.contains('course')) {
    return const ActivityVisualStyle(
      icon: Icons.library_books_rounded,
      color: AppColors.primary,
      badgeLabel: 'Course',
    );
  }
  if (cat == 'student' || action.contains('student')) {
    return const ActivityVisualStyle(
      icon: Icons.person_outline_rounded,
      color: AppColors.success,
      badgeLabel: 'Student',
    );
  }
  if (cat == 'faculty' || action.contains('faculty')) {
    return const ActivityVisualStyle(
      icon: Icons.badge_outlined,
      color: AppColors.accent,
      badgeLabel: 'Faculty',
    );
  }
  if (cat == 'subscription' ||
      cat == 'payment' ||
      action.contains('subscription')) {
    return const ActivityVisualStyle(
      icon: Icons.card_membership_rounded,
      color: AppColors.warning,
      badgeLabel: 'Subscription',
    );
  }

  return const ActivityVisualStyle(
    icon: Icons.history_rounded,
    color: AppColors.primary,
    badgeLabel: 'Activity',
  );
}

class ActivityLogCard extends StatelessWidget {
  final ActivityLogModel entry;
  final VoidCallback? onInspectStudent;

  const ActivityLogCard({
    super.key,
    required this.entry,
    this.onInspectStudent,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final style = resolveActivityStyle(entry);
    final cardBg = isDark
        ? (theme.cardTheme.color ?? theme.colorScheme.surface)
        : AppColors.surface;
    final borderCol = isDark
        ? (theme.dividerTheme.color ?? const Color(0xFF334155))
        : AppColors.border;
    final primaryText = isDark
        ? const Color(0xFFF8FAFC)
        : AppColors.textPrimary;
    final secondaryText = isDark
        ? const Color(0xFFCBD5E1)
        : AppColors.textSecondary;
    final mutedText = isDark ? const Color(0xFF94A3B8) : AppColors.textMuted;

    final metaChips = _extractMetadataChips(entry);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderCol),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 680;
          final timestampBlock = Column(
            crossAxisAlignment: isNarrow
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.end,
            children: [
              Text(
                entry.hasTimestamp ? entry.relativeTime() : 'Time unavailable',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF8B1538),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                entry.hasTimestamp
                    ? entry.formattedISTDateTime
                    : 'Timestamp unavailable',
                style: TextStyle(fontSize: 12, color: mutedText),
              ),
            ],
          );

          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: style.color.withValues(alpha: isDark ? 0.22 : 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(style.icon, color: style.color, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          entry.title,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: primaryText,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: style.color.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            style.badgeLabel,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: style.color,
                            ),
                          ),
                        ),
                        if (entry.adminOperationLabel != null)
                          _buildOperationBadge(entry.adminOperationLabel!),
                        InkWell(
                          onTap: entry.isStudent ? onInspectStudent : null,
                          borderRadius: BorderRadius.circular(999),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF1E293B)
                                  : const Color(0xFFF3F4F6),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              entry.actorEmail.isNotEmpty
                                  ? '${entry.actorName} (${entry.actorEmail})'
                                  : entry.actorName,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color:
                                    (entry.isStudent &&
                                        onInspectStudent != null)
                                    ? const Color(0xFF8B1538)
                                    : secondaryText,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      entry.description,
                      style: TextStyle(
                        fontSize: 14,
                        color: secondaryText,
                        height: 1.35,
                      ),
                    ),
                    if (metaChips.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: metaChips.map((chip) {
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF0F172A)
                                  : const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: borderCol),
                            ),
                            child: Text(
                              chip,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: mutedText,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                    if (isNarrow) ...[
                      const SizedBox(height: 10),
                      timestampBlock,
                    ],
                  ],
                ),
              ),
              if (!isNarrow) ...[const SizedBox(width: 16), timestampBlock],
            ],
          );
        },
      ),
    );
  }

  Widget _buildOperationBadge(String label) {
    final color = switch (label) {
      'Deleted' => const Color(0xFFDC2626),
      'Edited' => const Color(0xFFD97706),
      'Published' => const Color(0xFF15803D),
      _ => const Color(0xFF0284C7),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  List<String> _extractMetadataChips(ActivityLogModel entry) {
    final chips = <String>[];
    final m = entry.metadata;
    final courseName =
        (m['courseTitle'] ?? m['courseName'])?.toString().trim() ?? '';
    final moduleTitle =
        (m['moduleTitle'] ?? m['moduleName'])?.toString().trim() ?? '';
    final lessonTitle = m['lessonTitle']?.toString().trim() ?? '';
    final itemTitle =
        (m['itemTitle'] ?? m['contentTitle'])?.toString().trim() ?? '';
    final examTitle = m['examTitle']?.toString().trim() ?? '';
    final deletedTitle = m['deletedTitle']?.toString().trim() ?? '';
    final deletedType = m['deletedType']?.toString().trim() ?? '';
    final updatedFieldsRaw = m['updatedFields'];
    final updatedFields = updatedFieldsRaw is List
        ? updatedFieldsRaw
            .map((e) => e?.toString().trim() ?? '')
            .where((e) => e.isNotEmpty)
            .toList()
        : const <String>[];
    final score = m['score'];
    final totalMarks = m['totalMarks'];
    final percentage = m['percentage'];
    final attemptNumber = m['attemptNumber'];
    final watchedPercent = m['watchedPercent'];
    final ipAddress = (m['ipAddress'] ?? m['ip'])?.toString().trim() ?? '';
    final userAgent = (m['userAgent'] ?? m['device'])?.toString().trim() ?? '';

    if (courseName.isNotEmpty) chips.add('Course: $courseName');
    if (moduleTitle.isNotEmpty) chips.add('Module: $moduleTitle');
    if (lessonTitle.isNotEmpty) chips.add('Lesson: $lessonTitle');
    if (itemTitle.isNotEmpty && itemTitle != lessonTitle) {
      chips.add('Item: $itemTitle');
    }
    if (examTitle.isNotEmpty) chips.add('Exam: $examTitle');
    if (deletedTitle.isNotEmpty) {
      chips.add(
        deletedType.isNotEmpty
            ? 'Deleted ($deletedType): $deletedTitle'
            : 'Deleted: $deletedTitle',
      );
    } else if (deletedType.isNotEmpty) {
      chips.add('Deleted Type: $deletedType');
    }
    if (updatedFields.isNotEmpty) {
      chips.add('Updated Fields: ${updatedFields.join(', ')}');
    }
    if (score != null && totalMarks != null) {
      chips.add('Score: $score / $totalMarks');
    } else if (percentage != null) {
      chips.add('Percentage: $percentage%');
    }
    if (attemptNumber != null) chips.add('Attempt #$attemptNumber');
    if (watchedPercent != null) chips.add('Watched: $watchedPercent%');
    if (ipAddress.isNotEmpty && ipAddress.toLowerCase() != 'null') {
      chips.add('IP: $ipAddress');
    }
    if (userAgent.isNotEmpty && userAgent.toLowerCase() != 'null') {
      final compactUa = userAgent.length > 42
          ? '${userAgent.substring(0, 42)}...'
          : userAgent;
      chips.add('Device: $compactUa');
    }
    return chips;
  }
}
