import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../model/student_model.dart';
import 'status_chip.dart';
import 'action_buttons.dart';
import 'student_row.dart';
import 'package:provider/provider.dart';
import '../../courses/provider/course_provider.dart';

class StudentMobileCard extends StatelessWidget {
  final StudentModel student;
  final VoidCallback? onView;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;
  final bool isApproving;
  final bool isDeleting;

  const StudentMobileCard({
    super.key,
    required this.student,
    this.onView,
    required this.onEdit,
    required this.onDelete,
    this.onApprove,
    this.onReject,
    this.isApproving = false,
    this.isDeleting = false,
  });

  static void _copyToClipboard(
    BuildContext context,
    String text,
    String label,
  ) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.check_circle_outline_rounded,
              color: Colors.white,
              size: 18,
            ),
            const SizedBox(width: 8),
            Text('$label copied to clipboard'),
          ],
        ),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF1E293B),
        width: 320,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark
        ? (theme.cardTheme.color ?? theme.colorScheme.surface)
        : Colors.white;
    final borderColor = isDark
        ? (theme.dividerTheme.color ?? const Color(0xFF2E2E2E))
        : const Color(0xFFE5E7EB);
    final dividerColor = isDark
        ? (theme.dividerTheme.color ?? const Color(0xFF2E2E2E))
        : const Color(0xFFF3F4F6);
    final primaryTextColor = isDark
        ? const Color(0xFFF8FAFC)
        : const Color(0xFF111827);
    final secondaryTextColor = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF6B7280);
    final avatarColor = StudentRow.getAvatarBgColor(student.name);

    String displayCourse = student.course;
    try {
      final courseProvider = context.read<CourseProvider>();
      if (student.courseIds.isNotEmpty) {
        final names = student.courseIds.map((id) {
          final c = courseProvider.allCourses.where((c) => c.id == id).firstOrNull;
          return c != null ? c.title : id;
        }).toList();
        displayCourse = names.join(', ');
      }
    } catch (_) {}

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: borderColor),
      ),
      color: cardBg,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: avatarColor.withValues(alpha: 0.12),
                  child: Text(
                    student.avatarText,
                    style: TextStyle(
                      color: avatarColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SelectableText(
                        student.name,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: primaryTextColor,
                          fontSize: 17,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: SelectableText(
                              student.email,
                              style: TextStyle(
                                color: secondaryTextColor,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          if (student.email.trim().isNotEmpty) ...[
                            const SizedBox(width: 4),
                            Tooltip(
                              message: 'Copy Email',
                              child: InkWell(
                                onTap: () => _copyToClipboard(
                                  context,
                                  student.email,
                                  'Email',
                                ),
                                borderRadius: BorderRadius.circular(4),
                                child: Padding(
                                  padding: const EdgeInsets.all(4.0),
                                  child: Icon(
                                    Icons.copy_rounded,
                                    size: 13,
                                    color: secondaryTextColor.withValues(
                                      alpha: 0.7,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                StatusChip(status: student.status),
              ],
            ),
            Divider(height: 24, color: dividerColor),
            _buildCopyableInfoRow(context, 'Phone', student.phone),
            const SizedBox(height: 8),
            _buildInfoRow(
              context,
              'Qualification',
              (student.qualification != null &&
                      student.qualification!.trim().isNotEmpty)
                  ? student.qualification!.trim()
                  : '-',
            ),
            const SizedBox(height: 8),
            _buildInfoRow(context, 'Courses', displayCourse, isHighlight: true),
            const SizedBox(height: 8),
            _buildInfoRow(
              context,
              'Subscription',
              student.subscription,
              isBadge: true,
            ),
            Divider(height: 24, color: dividerColor),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Actions',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: secondaryTextColor,
                  ),
                ),
                ActionButtons(
                  onViewPressed: onView,
                  onEditPressed: onEdit,
                  onDeletePressed: onDelete,
                  onApprovePressed: onApprove,
                  onRejectPressed: onReject,
                  isApproving: isApproving,
                  isDeleting: isDeleting,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCopyableInfoRow(
    BuildContext context,
    String label,
    String value,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final secondaryTextColor = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF4B5563);
    final labelColor = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF6B7280);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(fontSize: 15, color: labelColor)),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SelectableText(
              value,
              style: TextStyle(color: secondaryTextColor, fontSize: 15),
            ),
            if (value.trim().isNotEmpty) ...[
              const SizedBox(width: 4),
              Tooltip(
                message: 'Copy $label',
                child: InkWell(
                  onTap: () => _copyToClipboard(context, value, label),
                  borderRadius: BorderRadius.circular(4),
                  child: Padding(
                    padding: const EdgeInsets.all(4.0),
                    child: Icon(
                      Icons.copy_rounded,
                      size: 14,
                      color: secondaryTextColor.withValues(alpha: 0.7),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildInfoRow(
    BuildContext context,
    String label,
    String value, {
    bool isHighlight = false,
    bool isBadge = false,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryTextColor = isDark
        ? const Color(0xFFF8FAFC)
        : const Color(0xFF111827);
    final secondaryTextColor = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF4B5563);
    final labelColor = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF6B7280);
    final badgeBg = isDark ? const Color(0xFF334155) : const Color(0xFFF3F4F6);
    final badgeTextColor = isDark
        ? const Color(0xFFE2E8F0)
        : const Color(0xFF374151);

    Widget valueWidget;
    if (isBadge) {
      valueWidget = Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: badgeBg,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          value,
          style: TextStyle(
            color: badgeTextColor,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
      );
    } else {
      valueWidget = Text(
        value,
        style: TextStyle(
          color: isHighlight ? primaryTextColor : secondaryTextColor,
          fontWeight: isHighlight ? FontWeight.w600 : FontWeight.normal,
          fontSize: 15,
        ),
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(fontSize: 15, color: labelColor)),
        valueWidget,
      ],
    );
  }
}
