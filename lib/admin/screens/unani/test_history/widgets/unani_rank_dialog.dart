import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../services/unani_exam_service.dart';
import '../models/unani_rank_model.dart';
import '../models/unani_test_history_model.dart';

const Color unaniPrimaryColor = Color(0xFF5F0515);
const Color unaniAccentGold = Color(0xFFBD851E);
const Color unaniDarkText = Color(0xFF111827);
const Color unaniSecondaryText = Color(0xFF4B5563);

class UnaniRankDialog extends StatefulWidget {
  final UnaniTestHistoryItem test;

  const UnaniRankDialog({
    super.key,
    required this.test,
  });

  @override
  State<UnaniRankDialog> createState() => _UnaniRankDialogState();
}

class _UnaniRankDialogState extends State<UnaniRankDialog> {
  final UnaniExamService _service = UnaniExamService();
  bool _isLoading = true;
  String? _errorMessage;
  UnaniExamRankResponse? _rankResponse;

  @override
  void initState() {
    super.initState();
    _fetchRankings();
  }

  Future<void> _fetchRankings() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final response = await _service.getUnaniExamRank(widget.test.id);
      if (mounted) {
        setState(() {
          _rankResponse = response;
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

  String _formatDateTime(DateTime? dt, String? raw) {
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

    final rankings = _rankResponse?.rankings ?? [];
    final examSummary = _rankResponse?.exam;
    final String examTitle = (examSummary != null && examSummary.title.trim().isNotEmpty)
        ? examSummary.title
        : widget.test.title;
    final int totalQuestions = examSummary?.totalQuestions ?? widget.test.totalQuestions;
    final int duration = examSummary?.duration ?? widget.test.duration;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      backgroundColor: colorScheme.surface,
      surfaceTintColor: Colors.transparent,
      child: Container(
        width: 850,
        constraints: const BoxConstraints(maxHeight: 760),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header Row
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF5F0515)
                        : unaniPrimaryColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.emoji_events_outlined,
                    color: unaniPrimaryColor,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Unani Test Rank & Leaderboard',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        examTitle,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: unaniPrimaryColor,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                  tooltip: 'Close',
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(height: 1),
            const SizedBox(height: 16),

            // Summary Stats Cards Row
            Row(
              children: [
                Expanded(
                  child: _buildStatCard(
                    context,
                    label: 'Students Attended',
                    value: _isLoading ? '...' : '${rankings.length}',
                    icon: Icons.people_alt_outlined,
                    isHighlight: true,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildStatCard(
                    context,
                    label: 'Total Questions',
                    value: '$totalQuestions',
                    icon: Icons.quiz_outlined,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildStatCard(
                    context,
                    label: 'Duration',
                    value: '$duration mins',
                    icon: Icons.timer_outlined,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Ranking Table or Loading / Error
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: unaniPrimaryColor,
                          ),
                          SizedBox(height: 16),
                          Text('Loading Unani rankings...'),
                        ],
                      ),
                    )
                  : _errorMessage != null
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.error_outline_rounded,
                                size: 44,
                                color: colorScheme.error,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                _errorMessage!,
                                textAlign: TextAlign.center,
                                style: TextStyle(color: colorScheme.error),
                              ),
                              const SizedBox(height: 14),
                              ElevatedButton.icon(
                                onPressed: _fetchRankings,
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
                      : Container(
                          decoration: BoxDecoration(
                            color: colorScheme.surfaceContainerLowest,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: colorScheme.outlineVariant),
                          ),
                          child: rankings.isEmpty
                              ? Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.people_outline,
                                        size: 44,
                                        color: unaniSecondaryText,
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        'No student attempts recorded yet',
                                        style: theme.textTheme.titleMedium?.copyWith(
                                          color: colorScheme.onSurface,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Student scores will appear here once students submit this test.',
                                        style: theme.textTheme.bodySmall?.copyWith(
                                          color: colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              : ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Column(
                                    children: [
                                      // Table Header Row
                                      Container(
                                        color: isDark
                                            ? const Color(0xFF262C36)
                                            : unaniPrimaryColor.withValues(alpha: 0.06),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 12,
                                        ),
                                        child: Row(
                                          children: [
                                            SizedBox(
                                              width: 60,
                                              child: Text(
                                                'Rank',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 12.5,
                                                  color: isDark ? Colors.white : unaniPrimaryColor,
                                                ),
                                              ),
                                            ),
                                            Expanded(
                                              flex: 3,
                                              child: Text(
                                                'Student (ID)',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 12.5,
                                                  color: isDark ? Colors.white : unaniPrimaryColor,
                                                ),
                                              ),
                                            ),
                                            Expanded(
                                              flex: 2,
                                              child: Text(
                                                'Score',
                                                textAlign: TextAlign.center,
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 12.5,
                                                  color: isDark ? Colors.white : unaniPrimaryColor,
                                                ),
                                              ),
                                            ),
                                            Expanded(
                                              flex: 2,
                                              child: Text(
                                                'C / W / U',
                                                textAlign: TextAlign.center,
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 12.5,
                                                  color: isDark ? Colors.white : unaniPrimaryColor,
                                                ),
                                              ),
                                            ),
                                            Expanded(
                                              flex: 2,
                                              child: Text(
                                                'Percentage',
                                                textAlign: TextAlign.center,
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 12.5,
                                                  color: isDark ? Colors.white : unaniPrimaryColor,
                                                ),
                                              ),
                                            ),
                                            Expanded(
                                              flex: 2,
                                              child: Text(
                                                'Time Taken',
                                                textAlign: TextAlign.center,
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 12.5,
                                                  color: isDark ? Colors.white : unaniPrimaryColor,
                                                ),
                                              ),
                                            ),
                                            Expanded(
                                              flex: 2,
                                              child: Text(
                                                'Submitted',
                                                textAlign: TextAlign.right,
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 12.5,
                                                  color: isDark ? Colors.white : unaniPrimaryColor,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const Divider(height: 1),

                                      // Scrollable Ranking Rows
                                      Expanded(
                                        child: ListView.separated(
                                          itemCount: rankings.length,
                                          separatorBuilder: (context, index) =>
                                              const Divider(height: 1),
                                          itemBuilder: (context, index) {
                                            final student = rankings[index];
                                            final rank = student.rank;

                                            return Padding(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 16,
                                                vertical: 12,
                                              ),
                                              child: Row(
                                                children: [
                                                  // Rank badge
                                                  SizedBox(
                                                    width: 60,
                                                    child: Row(
                                                      children: [
                                                        _buildRankBadge(rank),
                                                      ],
                                                    ),
                                                  ),

                                                  // Student Name & ID
                                                  Expanded(
                                                    flex: 3,
                                                    child: Column(
                                                      crossAxisAlignment: CrossAxisAlignment.start,
                                                      children: [
                                                        Text(
                                                          student.studentName,
                                                          style: TextStyle(
                                                            fontWeight: rank <= 3
                                                                ? FontWeight.w700
                                                                : FontWeight.w600,
                                                            fontSize: 13.5,
                                                            color: colorScheme.onSurface,
                                                          ),
                                                          overflow: TextOverflow.ellipsis,
                                                        ),
                                                        if (student.studentId.isNotEmpty)
                                                          Text(
                                                            student.studentId,
                                                            style: TextStyle(
                                                              fontSize: 11,
                                                              color: colorScheme.onSurfaceVariant,
                                                            ),
                                                          ),
                                                      ],
                                                    ),
                                                  ),

                                                  // Score
                                                  Expanded(
                                                    flex: 2,
                                                    child: Text(
                                                      '${student.score}',
                                                      textAlign: TextAlign.center,
                                                      style: TextStyle(
                                                        fontWeight: FontWeight.w700,
                                                        fontSize: 13.5,
                                                        color: colorScheme.onSurface,
                                                      ),
                                                    ),
                                                  ),

                                                  // Correct / Wrong / Unanswered
                                                  Expanded(
                                                    flex: 2,
                                                    child: Text(
                                                      '${student.correct} / ${student.wrong} / ${student.unanswered}',
                                                      textAlign: TextAlign.center,
                                                      style: TextStyle(
                                                        fontWeight: FontWeight.w500,
                                                        fontSize: 12,
                                                        color: colorScheme.onSurfaceVariant,
                                                      ),
                                                    ),
                                                  ),

                                                  // Percentage
                                                  Expanded(
                                                    flex: 2,
                                                    child: Text(
                                                      student.formattedPercentage,
                                                      textAlign: TextAlign.center,
                                                      style: TextStyle(
                                                        fontWeight: FontWeight.w700,
                                                        fontSize: 13,
                                                        color: rank <= 3
                                                            ? unaniPrimaryColor
                                                            : colorScheme.onSurfaceVariant,
                                                      ),
                                                    ),
                                                  ),

                                                  // Time Taken
                                                  Expanded(
                                                    flex: 2,
                                                    child: Text(
                                                      student.formattedTimeTaken,
                                                      textAlign: TextAlign.center,
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        color: colorScheme.onSurfaceVariant,
                                                      ),
                                                    ),
                                                  ),

                                                  // Submitted At
                                                  Expanded(
                                                    flex: 2,
                                                    child: Text(
                                                      _formatDateTime(student.submittedAt, student.submittedAtRaw),
                                                      textAlign: TextAlign.right,
                                                      style: TextStyle(
                                                        fontSize: 11,
                                                        color: colorScheme.onSurfaceVariant,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            );
                                          },
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                        ),
            ),

            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerRight,
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).pop(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: unaniPrimaryColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Text('Done', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(
    BuildContext context, {
    required String label,
    required String value,
    required IconData icon,
    bool isHighlight = false,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final bg = isHighlight
        ? (isDark ? const Color(0xFF5F0515) : unaniPrimaryColor.withValues(alpha: 0.1))
        : theme.colorScheme.surfaceContainerHighest;

    final textColor = isHighlight
        ? (isDark ? const Color(0xFFFCA5A5) : unaniPrimaryColor)
        : theme.colorScheme.onSurface;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isHighlight
              ? unaniPrimaryColor.withValues(alpha: 0.3)
              : theme.dividerColor,
        ),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            size: 20,
            color: isHighlight ? textColor : unaniSecondaryText,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: isHighlight
                        ? textColor.withValues(alpha: 0.8)
                        : unaniSecondaryText,
                    fontWeight: FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: textColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRankBadge(int rank) {
    Color bg;
    Color fg;
    String label = '$rank';

    if (rank == 1) {
      bg = const Color(0xFFFEF3C7);
      fg = const Color(0xFFD97706);
      label = '1 🏆';
    } else if (rank == 2) {
      bg = const Color(0xFFF1F5F9);
      fg = const Color(0xFF475569);
      label = '2 🥈';
    } else if (rank == 3) {
      bg = const Color(0xFFFFEDD5);
      fg = const Color(0xFFC2410C);
      label = '3 🥉';
    } else {
      bg = Colors.transparent;
      fg = unaniSecondaryText;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontWeight: FontWeight.w800,
          fontSize: 12.5,
          color: fg,
        ),
      ),
    );
  }
}
