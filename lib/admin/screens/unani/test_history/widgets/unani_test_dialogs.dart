import 'package:flutter/material.dart';
import 'package:homeopathy/admin/widgets/common/app_shimmer.dart';
import 'package:intl/intl.dart';
import '../../../../service/unani_exam_service.dart';
import '../models/unani_test_detail_model.dart';
import '../models/unani_test_history_model.dart';

const Color unaniPrimaryColor = Color(0xFF5F0515);
const Color unaniAccentGold = Color(0xFFBD851E);
const Color unaniDangerRed = Color(0xFFEF4444);

/// Confirmation Dialog displayed before deleting a Unani Test entry.
class UnaniDeleteTestDialog extends StatelessWidget {
  final UnaniTestHistoryItem test;
  final VoidCallback onDeleteConfirmed;

  const UnaniDeleteTestDialog({
    super.key,
    required this.test,
    required this.onDeleteConfirmed,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final String title = test.title;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      backgroundColor: colorScheme.surface,
      surfaceTintColor: Colors.transparent,
      child: Container(
        width: 420,
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: colorScheme.error.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.warning_amber_rounded,
                    color: colorScheme.error,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Confirm Delete',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              'Are you sure you want to delete the Unani Grand Mock Test "$title"? This action cannot be undone.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    side: BorderSide(color: colorScheme.outlineVariant),
                  ),
                  child: Text(
                    'Cancel',
                    style: TextStyle(
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).pop(true);
                    onDeleteConfirmed();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: unaniDangerRed,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    elevation: 0,
                  ),
                  child: const Text(
                    'Delete',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// View Dialog displaying detailed info and questions for a selected Unani Test.
class UnaniViewTestDialog extends StatefulWidget {
  final UnaniTestHistoryItem test;
  final VoidCallback? onEdit;

  const UnaniViewTestDialog({super.key, required this.test, this.onEdit});

  @override
  State<UnaniViewTestDialog> createState() => _UnaniViewTestDialogState();
}

class _UnaniViewTestDialogState extends State<UnaniViewTestDialog> {
  final UnaniExamService _service = UnaniExamService();
  bool _isLoading = true;
  String? _errorMessage;
  UnaniTestDetailModel? _detail;

  @override
  void initState() {
    super.initState();
    _loadTestDetails();
  }

  Future<void> _loadTestDetails() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final detail = await _service.getUnaniExamHistoryById(widget.test.id);
      if (mounted) {
        setState(() {
          _detail = detail;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  String _formatDate(DateTime? dt, String? raw) {
    if (dt != null) {
      return DateFormat('MMM dd, yyyy - hh:mm a').format(dt);
    }
    if (raw != null && raw.isNotEmpty) {
      try {
        final parsed = DateTime.parse(raw);
        return DateFormat('MMM dd, yyyy - hh:mm a').format(parsed);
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

    final testItem = widget.test;
    final detail = _detail;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      backgroundColor: colorScheme.surface,
      surfaceTintColor: Colors.transparent,
      child: Container(
        width: 620,
        constraints: const BoxConstraints(maxHeight: 720),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Title Bar
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF5F0515)
                        : unaniPrimaryColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.assignment_outlined,
                    color: unaniPrimaryColor,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (detail != null && detail.title.trim().isNotEmpty)
                            ? detail.title
                            : testItem.title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: colorScheme.onSurface,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'ID: ${testItem.id}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(height: 1),
            const SizedBox(height: 16),

            // Content Area
            Expanded(
              child: _isLoading
                  ? const AdminCardListShimmer(itemCount: 4)
                  : _errorMessage != null
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.error_outline_rounded,
                            size: 40,
                            color: colorScheme.error,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Unable to load test details.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: colorScheme.error,
                            ),
                          ),
                          if (_errorMessage != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              _errorMessage!,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          ElevatedButton.icon(
                            onPressed: _loadTestDetails,
                            icon: const Icon(Icons.refresh, size: 16),
                            label: const Text('Retry'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: unaniPrimaryColor,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    )
                  : SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Metadata Grid
                          Wrap(
                            spacing: 16,
                            runSpacing: 16,
                            children: [
                              _buildInfoTile(
                                theme,
                                'Exam Type',
                                'Grand Mock Test',
                                Icons.school_rounded,
                              ),
                              _buildInfoTile(
                                theme,
                                'Course ID',
                                'unani',
                                Icons.category_outlined,
                              ),
                              _buildInfoTile(
                                theme,
                                'Total Questions',
                                '${detail?.totalQuestions ?? testItem.totalQuestions}',
                                Icons.quiz_outlined,
                              ),
                              _buildInfoTile(
                                theme,
                                'Duration',
                                '${detail?.duration ?? testItem.duration} mins',
                                Icons.timer_outlined,
                              ),
                              _buildInfoTile(
                                theme,
                                'Marks / Question',
                                '${detail?.marksPerQuestion ?? testItem.marksPerQuestion} marks',
                                Icons.grade_outlined,
                              ),
                              _buildInfoTile(
                                theme,
                                'Students Attended',
                                '${testItem.attended}',
                                Icons.people_alt_outlined,
                              ),
                              _buildInfoTile(
                                theme,
                                'Date Created',
                                _formatDate(
                                  testItem.createdAt,
                                  testItem.createdAtRaw,
                                ),
                                Icons.calendar_today_outlined,
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),

                          // Questions List (if available)
                          if (detail != null &&
                              detail.questions.isNotEmpty) ...[
                            Text(
                              'Questions (${detail.questions.length})',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: unaniPrimaryColor,
                              ),
                            ),
                            const SizedBox(height: 12),
                            ListView.separated(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: detail.questions.length,
                              separatorBuilder: (context, index) =>
                                  const SizedBox(height: 12),
                              itemBuilder: (context, index) {
                                final q = detail.questions[index];
                                return Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: colorScheme.surfaceContainerLowest,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: colorScheme.outlineVariant,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      // Question Image (Rendered ABOVE question text)
                                      if (q.imageUrl != null &&
                                          q.imageUrl!.trim().isNotEmpty) ...[
                                        Container(
                                          constraints: const BoxConstraints(
                                            maxHeight: 220,
                                          ),
                                          width: double.infinity,
                                          margin: const EdgeInsets.only(
                                            bottom: 10,
                                          ),
                                          decoration: BoxDecoration(
                                            color: colorScheme
                                                .surfaceContainerHighest
                                                .withValues(alpha: 0.35),
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                            border: Border.all(
                                              color: colorScheme.outlineVariant,
                                            ),
                                          ),
                                          child: ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                            child: Image.network(
                                              q.imageUrl!.trim(),
                                              fit: BoxFit.contain,
                                              loadingBuilder:
                                                  (
                                                    context,
                                                    child,
                                                    loadingProgress,
                                                  ) {
                                                    if (loadingProgress ==
                                                        null) {
                                                      return child;
                                                    }
                                                    return Container(
                                                      height: 140,
                                                      alignment:
                                                          Alignment.center,
                                                      child:
                                                          const CircularProgressIndicator(
                                                            strokeWidth: 2,
                                                            color:
                                                                unaniPrimaryColor,
                                                          ),
                                                    );
                                                  },
                                              errorBuilder: (context, error, stackTrace) {
                                                return Container(
                                                  height: 80,
                                                  alignment: Alignment.center,
                                                  padding: const EdgeInsets.all(
                                                    8,
                                                  ),
                                                  child: Row(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .center,
                                                    children: [
                                                      Icon(
                                                        Icons
                                                            .broken_image_outlined,
                                                        size: 20,
                                                        color: colorScheme
                                                            .onSurfaceVariant,
                                                      ),
                                                      const SizedBox(width: 8),
                                                      Text(
                                                        'Unable to load question image',
                                                        style: TextStyle(
                                                          fontSize: 12,
                                                          color: colorScheme
                                                              .onSurfaceVariant,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                );
                                              },
                                            ),
                                          ),
                                        ),
                                      ],
                                      Text(
                                        'Q${index + 1}. ${q.questionText}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                      if (q.options.isNotEmpty) ...[
                                        const SizedBox(height: 8),
                                        ...q.options.map((opt) {
                                          return Padding(
                                            padding: const EdgeInsets.only(
                                              left: 12,
                                              bottom: 4,
                                            ),
                                            child: Text(
                                              '• ${opt.displayText}',
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                color: colorScheme
                                                    .onSurfaceVariant,
                                              ),
                                            ),
                                          );
                                        }),
                                      ],
                                      if (q.correctAnswer != null) ...[
                                        const SizedBox(height: 6),
                                        Text(
                                          'Correct Answer: ${q.correctAnswer}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.green,
                                          ),
                                        ),
                                      ],
                                      if (q.explanation != null &&
                                          q.explanation!.trim().isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          'Explanation: ${q.explanation}',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontStyle: FontStyle.italic,
                                            color: colorScheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                );
                              },
                            ),
                          ],
                        ],
                      ),
                    ),
            ),

            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (widget.onEdit != null) ...[
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onEdit!();
                    },
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('Edit Test'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: unaniPrimaryColor,
                      side: const BorderSide(color: unaniPrimaryColor),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: unaniPrimaryColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                  ),
                  child: const Text(
                    'Close',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoTile(
    ThemeData theme,
    String label,
    String value,
    IconData icon,
  ) {
    final colorScheme = theme.colorScheme;
    return SizedBox(
      width: 250,
      child: Row(
        children: [
          Icon(icon, size: 18, color: unaniPrimaryColor),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
