import 'package:flutter/material.dart';
import '../model/student_model.dart';
import 'status_chip.dart';
import 'action_buttons.dart';
import 'view_student_scores_dialog.dart';

class StudentRow {
  static Color getAvatarBgColor(String name) {
    final hash = name.hashCode;
    final colors = [
      const Color(0xFF3B82F6), // Blue
      const Color(0xFF10B981), // Emerald
      const Color(0xFF8B5CF6), // Purple
      const Color(0xFFF59E0B), // Amber
      const Color(0xFFEC4899), // Pink
      const Color(0xFF06B6D4), // Cyan
    ];
    return colors[hash.abs() % colors.length];
  }

  static DataRow buildDataRow(
    BuildContext context,
    StudentModel student, {
    required VoidCallback onView,
    required VoidCallback onEdit,
    required VoidCallback onDelete,
    VoidCallback? onApprove,
    VoidCallback? onReject,
    bool isApproving = false,
  }) {
    final avatarColor = getAvatarBgColor(student.name);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primaryTextColor = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF111827);
    final secondaryTextColor = isDark ? const Color(0xFF94A3B8) : const Color(0xFF4B5563);
    final badgeBg = isDark ? const Color(0xFF334155) : const Color(0xFFF3F4F6);
    final badgeTextColor = isDark ? const Color(0xFFE2E8F0) : const Color(0xFF374151);

    return DataRow(
      cells: [
        // Profile Avatar
        DataCell(
          CircleAvatar(
            radius: 18,
            backgroundColor: avatarColor.withValues(alpha: 0.12),
            child: Text(
              student.avatarText,
              style: TextStyle(
                color: avatarColor,
                fontWeight: FontWeight.bold,
                fontSize: 15,
              ),
            ),
          ),
        ),
        // Name
        DataCell(
          Text(
            student.name,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: primaryTextColor,
              fontSize: 16,
            ),
          ),
        ),
        // Email
        DataCell(
          Text(
            student.email,
            style: TextStyle(
              color: secondaryTextColor,
              fontSize: 16,
            ),
          ),
        ),
        // Phone
        DataCell(
          Text(
            student.phone,
            style: TextStyle(
              color: secondaryTextColor,
              fontSize: 16,
            ),
          ),
        ),
        // Course
        DataCell(
          Text(
            student.course,
            style: TextStyle(
              color: primaryTextColor,
              fontWeight: FontWeight.w500,
              fontSize: 16,
            ),
          ),
        ),
        // Score
        DataCell(
          OutlinedButton.icon(
            onPressed: () => ViewStudentScoresDialog.show(context, student),
            icon: const Icon(
              Icons.visibility_outlined,
              size: 14,
              color: Color(0xFF3B82F6),
            ),
            label: const Text(
              'View',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Color(0xFF3B82F6),
              ),
            ),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              side: const BorderSide(color: Color(0xFF3B82F6), width: 1),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(6),
              ),
              backgroundColor: const Color(0xFF3B82F6).withValues(alpha: 0.04),
              minimumSize: const Size(64, 30),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ),
        // Subscription
        DataCell(
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              student.subscription,
              style: TextStyle(
                color: badgeTextColor,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
        // Status
        DataCell(
          StatusChip(status: student.status),
        ),
        // Actions
        DataCell(
          ActionButtons(
            onViewPressed: onView,
            onEditPressed: onEdit,
            onDeletePressed: onDelete,
            onApprovePressed: onApprove,
            onRejectPressed: onReject,
            isApproving: isApproving,
          ),
        ),
      ],
    );
  }
}

