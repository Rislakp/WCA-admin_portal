import 'package:flutter/material.dart';
import '../model/student_model.dart';
import 'status_chip.dart';
import 'action_buttons.dart';
import 'student_row.dart';
import 'view_student_scores_dialog.dart';

class StudentMobileCard extends StatelessWidget {
  final StudentModel student;
  final VoidCallback onView;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;
  final bool isApproving;

  const StudentMobileCard({
    super.key,
    required this.student,
    required this.onView,
    required this.onEdit,
    required this.onDelete,
    this.onApprove,
    this.onReject,
    this.isApproving = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark ? (theme.cardTheme.color ?? theme.colorScheme.surface) : Colors.white;
    final borderColor = isDark ? (theme.dividerTheme.color ?? const Color(0xFF2E2E2E)) : const Color(0xFFE5E7EB);
    final dividerColor = isDark ? (theme.dividerTheme.color ?? const Color(0xFF2E2E2E)) : const Color(0xFFF3F4F6);
    final primaryTextColor = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF111827);
    final secondaryTextColor = isDark ? const Color(0xFF94A3B8) : const Color(0xFF6B7280);
    final avatarColor = StudentRow.getAvatarBgColor(student.name);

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
                      Text(
                        student.name,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: primaryTextColor,
                          fontSize: 17,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        student.email,
                        style: TextStyle(
                          color: secondaryTextColor,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
                StatusChip(status: student.status),
              ],
            ),
            Divider(height: 24, color: dividerColor),
            _buildInfoRow(context, 'Phone', student.phone),
            const SizedBox(height: 8),
            _buildInfoRow(context, 'Course', student.course, isHighlight: true),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Score',
                  style: TextStyle(
                    fontSize: 15,
                    color: secondaryTextColor,
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => ViewStudentScoresDialog.show(context, student),
                  icon: const Icon(Icons.visibility_outlined, size: 14, color: Color(0xFF3B82F6)),
                  label: const Text(
                    'View Scores',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF3B82F6),
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    side: const BorderSide(color: Color(0xFF3B82F6)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                    minimumSize: const Size(60, 28),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _buildInfoRow(context, 'Subscription', student.subscription, isBadge: true),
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
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(BuildContext context, String label, String value, {bool isHighlight = false, bool isBadge = false}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryTextColor = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF111827);
    final secondaryTextColor = isDark ? const Color(0xFF94A3B8) : const Color(0xFF4B5563);
    final labelColor = isDark ? const Color(0xFF94A3B8) : const Color(0xFF6B7280);
    final badgeBg = isDark ? const Color(0xFF334155) : const Color(0xFFF3F4F6);
    final badgeTextColor = isDark ? const Color(0xFFE2E8F0) : const Color(0xFF374151);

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
        Text(
          label,
          style: TextStyle(
            fontSize: 15,
            color: labelColor,
          ),
        ),
        valueWidget,
      ],
    );
  }
}

