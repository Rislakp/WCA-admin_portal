import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../model/student_model.dart';
import '../subscription/subscription_ui_models.dart';
import 'action_buttons.dart';
import 'package:provider/provider.dart';
import '../provider/student_provider.dart';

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

  static DataRow buildDataRow(
    BuildContext context,
    StudentModel student, {
    VoidCallback? onView,
    required VoidCallback onEdit,
    required VoidCallback onDelete,
    VoidCallback? onApprove,
    VoidCallback? onReject,
    bool isApproving = false,
    bool isDeleting = false,
  }) {
    final avatarColor = getAvatarBgColor(student.name);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primaryTextColor = isDark
        ? const Color(0xFFF8FAFC)
        : const Color(0xFF111827);
    final secondaryTextColor = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF4B5563);
    final badgeBg = isDark ? const Color(0xFF334155) : const Color(0xFFF3F4F6);
    final badgeTextColor = isDark
        ? const Color(0xFFE2E8F0)
        : const Color(0xFF374151);

    final displayCourse = context.watch<StudentProvider>().displayCoursesFor(student);
    final subUi = SubscriptionUiStore.instance.resolveForStudent(student);
    final approvalStatus = SubscriptionUiStore.studentApprovalStatus(student);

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
          SelectableText(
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
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SelectableText(
                student.email,
                style: TextStyle(color: secondaryTextColor, fontSize: 16),
              ),
              if (student.email.trim().isNotEmpty) ...[
                const SizedBox(width: 6),
                Tooltip(
                  message: 'Copy Email',
                  child: InkWell(
                    onTap: () =>
                        _copyToClipboard(context, student.email, 'Email'),
                    borderRadius: BorderRadius.circular(4),
                    child: Padding(
                      padding: const EdgeInsets.all(4.0),
                      child: Icon(
                        Icons.copy_rounded,
                        size: 15,
                        color: secondaryTextColor.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        // Phone
        DataCell(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SelectableText(
                student.phone,
                style: TextStyle(color: secondaryTextColor, fontSize: 16),
              ),
              if (student.phone.trim().isNotEmpty) ...[
                const SizedBox(width: 6),
                Tooltip(
                  message: 'Copy Phone',
                  child: InkWell(
                    onTap: () => _copyToClipboard(
                      context,
                      student.phone,
                      'Phone number',
                    ),
                    borderRadius: BorderRadius.circular(4),
                    child: Padding(
                      padding: const EdgeInsets.all(4.0),
                      child: Icon(
                        Icons.copy_rounded,
                        size: 15,
                        color: secondaryTextColor.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        // Qualification
        DataCell(
          Text(
            (student.qualification != null &&
                    student.qualification!.trim().isNotEmpty)
                ? student.qualification!.trim()
                : '—',
            style: TextStyle(color: secondaryTextColor, fontSize: 16),
          ),
        ),
        // College Name
        DataCell(
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 220),
            child: Text(
              (student.collegeName != null &&
                      student.collegeName!.trim().isNotEmpty)
                  ? student.collegeName!.trim()
                  : '—',
              style: TextStyle(color: secondaryTextColor, fontSize: 16),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        // Course
        DataCell(
          Text(
            displayCourse,
            style: TextStyle(
              color: primaryTextColor,
              fontWeight: FontWeight.w500,
              fontSize: 16,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        // Subscription Plan
        DataCell(
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: (subUi.plan == 'None' || subUi.plan == 'No Plan')
                  ? badgeBg
                  : const Color(0xFFF9EAEB),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: (subUi.plan == 'None' || subUi.plan == 'No Plan')
                    ? const Color(0xFFE5E7EB)
                    : const Color(0xFFE0B3B9),
              ),
            ),
            child: Text(
              subUi.plan,
              style: TextStyle(
                color: (subUi.plan == 'None' || subUi.plan == 'No Plan')
                    ? badgeTextColor
                    : const Color(0xFF5F0515),
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        // Starting Date
        DataCell(
          Text(
            SubscriptionDateHelper.formatShort(subUi.startDate),
            style: TextStyle(color: secondaryTextColor, fontSize: 14.5),
          ),
        ),
        // Expiry Date
        DataCell(
          subUi.expiryDate != null && subUi.isExpiryDerived
              ? Tooltip(
                  message:
                      subUi.expiryDerivedTooltip ??
                      'Estimated expiry date from plan duration',
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        SubscriptionDateHelper.formatShort(subUi.expiryDate),
                        style: TextStyle(
                          color: secondaryTextColor,
                          fontSize: 14.5,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.info_outline,
                        size: 13.5,
                        color: secondaryTextColor.withAlpha(180),
                      ),
                    ],
                  ),
                )
              : Text(
                  SubscriptionDateHelper.formatShort(subUi.expiryDate),
                  style: TextStyle(color: secondaryTextColor, fontSize: 14.5),
                ),
        ),
        // Subscription Status (independent from student approval)
        DataCell(
          WcaStatusBadge.subscription(subUi.subscriptionStatus),
        ),
        // Student Approval Status
        DataCell(
          WcaStatusBadge.approval(approvalStatus),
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
            isDeleting: isDeleting,
          ),
        ),
      ],
    );
  }
}
