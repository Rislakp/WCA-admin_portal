import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/unani_test_history_model.dart';

const Color unaniPrimaryColor = Color(0xFF5F0515);

class UnaniTestCard extends StatelessWidget {
  final UnaniTestHistoryItem test;
  final VoidCallback onView;
  final VoidCallback onDelete;
  final VoidCallback onRank;
  final VoidCallback? onEdit;

  const UnaniTestCard({
    super.key,
    required this.test,
    required this.onView,
    required this.onDelete,
    required this.onRank,
    this.onEdit,
  });

  String _formatDate(DateTime? dt, String? raw) {
    if (dt != null) {
      return DateFormat('MMM dd, yyyy').format(dt);
    }
    if (raw != null && raw.isNotEmpty) {
      try {
        final parsed = DateTime.parse(raw);
        return DateFormat('MMM dd, yyyy').format(parsed);
      } catch (_) {
        return raw;
      }
    }
    return 'N/A';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final title = test.title;
    const category = 'Grand Mock Test';
    final dateString = _formatDate(test.createdAt, test.createdAtRaw);

    final badgeBg = isDark
        ? const Color(0xFF5F0515)
        : unaniPrimaryColor.withValues(alpha: 0.08);
    final badgeBorder = unaniPrimaryColor.withValues(alpha: 0.25);
    final badgeTextColor = isDark ? const Color(0xFFFCA5A5) : unaniPrimaryColor;
    final normalizedStatus = test.status.trim().toLowerCase();
    final statusIsDraft = normalizedStatus == 'draft';
    final statusIsPublished = normalizedStatus == 'published';
    final statusColor = statusIsDraft
        ? const Color(0xFFB7791F)
        : const Color(0xFF059669);

    final statusBadge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: statusColor.withValues(
          alpha: isDark ? 0.2 : 0.1,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: statusColor.withValues(alpha: 0.35)),
      ),
      child: Text(
        statusIsDraft ? 'DRAFT' : 'PUBLISHED',
        style: theme.textTheme.labelMedium?.copyWith(
          color: statusColor,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
        ),
      ),
    );

    final categoryBadge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: badgeBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: badgeBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.school_rounded, size: 15, color: badgeTextColor),
          const SizedBox(width: 6),
          Text(
            category,
            style: theme.textTheme.labelMedium?.copyWith(
              color: badgeTextColor,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );

    Widget metadataChip({
      required IconData icon,
      required String label,
      Color? backgroundColor,
      Color? foregroundColor,
      double? iconSize,
      bool prominent = false,
    }) {
      final foreground = foregroundColor ?? colorScheme.onSurfaceVariant;
      return Container(
        padding: EdgeInsets.symmetric(
          horizontal: prominent ? 12 : 10,
          vertical: 6,
        ),
        decoration: BoxDecoration(
          color: backgroundColor ?? colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(20),
          border: prominent
              ? Border.all(color: colorScheme.primary.withValues(alpha: 0.2))
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: iconSize ?? (prominent ? 15 : 14),
              color: foreground,
            ),
            SizedBox(width: prominent ? 6 : 4),
            Text(
              label,
              style:
                  (prominent
                          ? theme.textTheme.labelMedium
                          : theme.textTheme.labelSmall)
                      ?.copyWith(
                        color: foreground,
                        fontWeight: prominent
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
            ),
          ],
        ),
      );
    }

    final metadata = Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        metadataChip(
          icon: Icons.quiz_outlined,
          label: 'Total Questions: ${test.totalQuestions}',
          backgroundColor: colorScheme.primaryContainer,
          foregroundColor: colorScheme.onPrimaryContainer,
          prominent: true,
        ),
        if (test.duration > 0)
          metadataChip(
            icon: Icons.timer_outlined,
            label: '${test.duration} mins',
          ),
        if (test.marksPerQuestion > 0)
          metadataChip(
            icon: Icons.grade_outlined,
            label: '${test.marksPerQuestion} marks/Q',
          ),
        metadataChip(
          icon: Icons.people_alt_outlined,
          label: 'Attended: ${test.attended}',
        ),
        if (dateString != 'N/A')
          metadataChip(
            icon: Icons.calendar_today_outlined,
            label: dateString,
            iconSize: 13,
          ),
      ],
    );

    final detailsColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (statusIsDraft || statusIsPublished) statusBadge,
            categoryBadge,
          ],
        ),
        const SizedBox(height: 8),
        Text(
          title,
          style: theme.textTheme.titleMedium?.copyWith(
            color: colorScheme.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        metadata,
      ],
    );

    final viewButton = OutlinedButton.icon(
      onPressed: onView,
      icon: const Icon(
        Icons.visibility_outlined,
        size: 16,
        color: unaniPrimaryColor,
      ),
      label: const Text(
        'View',
        style: TextStyle(color: unaniPrimaryColor, fontWeight: FontWeight.w600),
      ),
      style: OutlinedButton.styleFrom(
        foregroundColor: unaniPrimaryColor,
        side: const BorderSide(color: unaniPrimaryColor, width: 1.2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      ),
    );
    final editButton = onEdit == null
        ? null
        : OutlinedButton.icon(
            onPressed: onEdit,
            icon: const Icon(
              Icons.edit_outlined,
              size: 16,
              color: unaniPrimaryColor,
            ),
            label: const Text(
              'Edit',
              style: TextStyle(
                color: unaniPrimaryColor,
                fontWeight: FontWeight.w600,
              ),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: unaniPrimaryColor,
              side: const BorderSide(color: unaniPrimaryColor, width: 1.2),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            ),
          );
    final deleteButton = OutlinedButton.icon(
      onPressed: onDelete,
      icon: Icon(
        Icons.delete_outline_rounded,
        size: 16,
        color: colorScheme.error,
      ),
      label: Text(
        'Delete',
        style: TextStyle(color: colorScheme.error, fontWeight: FontWeight.w600),
      ),
      style: OutlinedButton.styleFrom(
        foregroundColor: colorScheme.error,
        side: BorderSide(color: colorScheme.error, width: 1.2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      ),
    );
    final rankButton = OutlinedButton(
      onPressed: onRank,
      style: OutlinedButton.styleFrom(
        foregroundColor: unaniPrimaryColor,
        side: const BorderSide(color: unaniPrimaryColor, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      ),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.emoji_events_outlined, size: 16, color: unaniPrimaryColor),
          SizedBox(width: 6),
          Text(
            'Rank',
            style: TextStyle(
              color: unaniPrimaryColor,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );

    Widget buildActionButtons(bool isMobile) {
      if (isMobile) {
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            viewButton,
            if (editButton != null) editButton,
            rankButton,
            deleteButton,
          ],
        );
      }
      return SizedBox(
        width: 200,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.end,
              children: [viewButton, if (editButton != null) editButton],
            ),
            const SizedBox(height: 8),
            Align(alignment: Alignment.centerRight, child: deleteButton),
            const SizedBox(height: 8),
            rankButton,
          ],
        ),
      );
    }

    return Card(
      elevation: 0,
      color: colorScheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colorScheme.outlineVariant, width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isNarrow = constraints.maxWidth < 620;
            if (isNarrow) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  detailsColumn,
                  const SizedBox(height: 14),
                  buildActionButtons(true),
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: detailsColumn),
                const SizedBox(width: 20),
                buildActionButtons(false),
              ],
            );
          },
        ),
      ),
    );
  }
}
