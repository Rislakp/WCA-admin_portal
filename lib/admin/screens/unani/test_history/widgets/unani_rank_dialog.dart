import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:homeopathy/admin/widgets/common/app_shimmer.dart';
import 'package:intl/intl.dart';
import '../../../../service/unani_exam_service.dart';
import '../models/unani_rank_model.dart';
import '../models/unani_test_history_model.dart';

const Color unaniPrimaryColor = Color(0xFF5F0515);
const Color unaniAccentGold = Color(0xFFBD851E);
const Color unaniDarkText = Color(0xFF111827);
const Color unaniSecondaryText = Color(0xFF4B5563);

class UnaniRankDialog extends StatefulWidget {
  final UnaniTestHistoryItem test;

  const UnaniRankDialog({super.key, required this.test});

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

  void _updateStudentImageLocally(String studentId, String? newUrl) {
    if (_rankResponse == null) return;
    final rankings = _rankResponse!.rankings;
    final idx = rankings.indexWhere((s) => s.studentId == studentId);
    if (idx != -1) {
      setState(() {
        final updatedList = List<UnaniRankingStudent>.from(rankings);
        updatedList[idx] = updatedList[idx].copyWith(
          profileImage: newUrl,
          clearProfileImage: newUrl == null || newUrl.trim().isEmpty,
        );
        _rankResponse = UnaniExamRankResponse(
          success: _rankResponse!.success,
          exam: _rankResponse!.exam,
          rankings: updatedList,
        );
      });
    }
  }

  /// Opens the View Screen (Section 7) showing student profile, avatar, rank, and score
  void _showStudentProfileModal(
    BuildContext context,
    UnaniRankingStudent student,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final hasImage =
        student.profileImage != null && student.profileImage!.trim().isNotEmpty;

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        child: Container(
          width: MediaQuery.of(context).size.width < 480
              ? MediaQuery.of(context).size.width * 0.9
              : 440,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Student Profile',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colorScheme.onSurface,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    icon: const Icon(Icons.close_rounded, size: 20),
                    tooltip: 'Close',
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Circular Student Image
              Center(
                child: Container(
                  width: 90,
                  height: 90,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: unaniPrimaryColor, width: 2.5),
                    boxShadow: [
                      BoxShadow(
                        color: unaniPrimaryColor.withValues(alpha: 0.15),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ClipOval(
                    child: hasImage
                        ? Image.network(
                            student.profileImage!.trim(),
                            width: 90,
                            height: 90,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) =>
                                _buildDefaultAvatar(context, size: 44),
                            loadingBuilder: (context, child, progress) {
                              if (progress == null) return child;
                              return const Center(
                                child: SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: unaniPrimaryColor,
                                  ),
                                ),
                              );
                            },
                          )
                        : _buildDefaultAvatar(context, size: 44),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              Text(
                student.studentName,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
                textAlign: TextAlign.center,
              ),
              if (student.studentId.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    'Student ID: ${student.studentId}',
                    style: TextStyle(
                      fontSize: 12,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              const SizedBox(height: 18),

              // Stats Box
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
                child: Column(
                  children: [
                    _buildProfileInfoRow(
                      'Rank:',
                      '#${student.rank}',
                      isHighlight: true,
                    ),
                    const Divider(height: 16),
                    _buildProfileInfoRow(
                      'Score:',
                      '${student.score}',
                      isHighlight: true,
                    ),
                    const Divider(height: 16),
                    _buildProfileInfoRow(
                      'Percentage:',
                      student.formattedPercentage,
                    ),
                    const Divider(height: 16),
                    _buildProfileInfoRow(
                      'C / W / U:',
                      '${student.correct} / ${student.wrong} / ${student.unanswered}',
                    ),
                    const Divider(height: 16),
                    _buildProfileInfoRow(
                      'Time Taken:',
                      student.formattedTimeTaken,
                    ),
                    if (student.submittedAt != null ||
                        (student.submittedAtRaw != null &&
                            student.submittedAtRaw!.isNotEmpty)) ...[
                      const Divider(height: 16),
                      _buildProfileInfoRow(
                        'Submitted At:',
                        _formatDateTime(
                          student.submittedAt,
                          student.submittedAtRaw,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 20),

              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      _showEditStudentImageModal(context, student);
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: unaniPrimaryColor,
                      side: const BorderSide(color: unaniPrimaryColor),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(hasImage ? 'Change Image' : 'Upload Image'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: unaniPrimaryColor,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text('Close'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProfileInfoRow(
    String label,
    String value, {
    bool isHighlight = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isHighlight ? FontWeight.w700 : FontWeight.w500,
            color: isHighlight ? unaniPrimaryColor : unaniSecondaryText,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isHighlight ? FontWeight.w800 : FontWeight.w600,
            color: isHighlight ? unaniPrimaryColor : null,
          ),
        ),
      ],
    );
  }

  /// Opens the Edit Screen / Modal (Section 8) containing:
  /// Student Image, [ current image / default avatar ], [ Change Image / Upload Image ], [ Save ], [ Cancel ]
  void _showEditStudentImageModal(
    BuildContext context,
    UnaniRankingStudent student,
  ) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => _EditStudentImageModal(
        student: student,
        examId: widget.test.id,
        service: _service,
        onImageSaved: (newUrl) {
          _updateStudentImageLocally(student.studentId, newUrl);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Row(
                  children: [
                    const Icon(
                      Icons.check_circle_outline,
                      color: Colors.white,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Profile image updated for ${student.studentName}!',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                backgroundColor: const Color(0xFF15803D),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
        },
      ),
    );
  }

  /// Delete student image confirmation (Section 6 & 9)
  Future<void> _confirmDeleteImage(UnaniRankingStudent student) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.red, size: 24),
            SizedBox(width: 8),
            Text('Remove Student Image?'),
          ],
        ),
        content: Text(
          'Remove this student\'s image for ${student.studentName}?\nThis will revert their avatar to the default placeholder. Student rank and scores will remain completely intact.',
          style: const TextStyle(fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text('Remove Image'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final success = await _service.deleteStudentProfileImage(
        student.studentId,
        examId: widget.test.id,
      );

      if (success && mounted) {
        _updateStudentImageLocally(student.studentId, null);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Profile image removed for ${student.studentName}'),
            backgroundColor: Colors.black87,
            behavior: SnackBarBehavior.floating,
          ),
        );
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to remove profile image. Please try again.'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Delete error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Widget _buildDefaultAvatar(BuildContext context, {double size = 20}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      color: isDark
          ? const Color(0xFF374151)
          : unaniPrimaryColor.withValues(alpha: 0.1),
      child: Center(
        child: Icon(
          Icons.person_rounded,
          size: size,
          color: isDark ? const Color(0xFFD1D5DB) : unaniPrimaryColor,
        ),
      ),
    );
  }

  Widget _buildStudentAvatarCell(
    BuildContext context,
    UnaniRankingStudent student,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    final hasImage =
        student.profileImage != null && student.profileImage!.trim().isNotEmpty;

    return Row(
      children: [
        // Circular Avatar with edit badge
        Stack(
          clipBehavior: Clip.none,
          children: [
            InkWell(
              onTap: () => _showStudentProfileModal(context, student),
              borderRadius: BorderRadius.circular(20),
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: unaniPrimaryColor.withValues(alpha: 0.3),
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 3,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                child: ClipOval(
                  child: hasImage
                      ? Image.network(
                          student.profileImage!.trim(),
                          fit: BoxFit.cover,
                          width: 38,
                          height: 38,
                          errorBuilder: (context, error, stackTrace) =>
                              _buildDefaultAvatar(context),
                          loadingBuilder: (context, child, progress) {
                            if (progress == null) return child;
                            return Container(
                              color: unaniPrimaryColor.withValues(alpha: 0.08),
                              child: const Center(
                                child: SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 1.5,
                                    color: unaniPrimaryColor,
                                  ),
                                ),
                              ),
                            );
                          },
                        )
                      : _buildDefaultAvatar(context),
                ),
              ),
            ),

            // Camera / Edit overlay badge
            Positioned(
              right: -3,
              bottom: -3,
              child: Tooltip(
                message: hasImage ? 'Edit photo' : 'Upload photo',
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => _showEditStudentImageModal(context, student),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        color: unaniPrimaryColor,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.5),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.2),
                            blurRadius: 2,
                          ),
                        ],
                      ),
                      child: Icon(
                        hasImage
                            ? Icons.edit_rounded
                            : Icons.camera_alt_rounded,
                        size: 9,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(width: 10),

        // Student Name & ID
        Expanded(
          child: InkWell(
            onTap: () => _showStudentProfileModal(context, student),
            borderRadius: BorderRadius.circular(4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  student.studentName,
                  style: TextStyle(
                    fontWeight: student.rank <= 3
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
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
        ),
      ],
    );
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

    final examTitle = _rankResponse?.exam?.title ?? widget.test.title;
    final totalQuestions =
        _rankResponse?.exam?.totalQuestions ?? widget.test.totalQuestions;
    final duration = _rankResponse?.exam?.duration ?? widget.test.duration;
    final rankings = _rankResponse?.rankings ?? [];

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      backgroundColor: colorScheme.surface,
      surfaceTintColor: Colors.transparent,
      child: Container(
        width: MediaQuery.of(context).size.width < 1100
            ? MediaQuery.of(context).size.width * 0.95
            : 1050,
        height: MediaQuery.of(context).size.height * 0.85,
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Row
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF5F0515)
                        : unaniPrimaryColor.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.emoji_events_rounded,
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
                  ? const AdminTableShimmer(
                      columns: ['Rank', 'Student', 'Score', 'Time'],
                      rowCount: 5,
                      avatarColumn: false,
                      actionsColumn: false,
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
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(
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
                                        : unaniPrimaryColor.withValues(
                                            alpha: 0.06,
                                          ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 12,
                                    ),
                                    child: Row(
                                      children: [
                                        SizedBox(
                                          width: 55,
                                          child: Text(
                                            'Rank',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 12.5,
                                              color: isDark
                                                  ? Colors.white
                                                  : unaniPrimaryColor,
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          flex: 3,
                                          child: Text(
                                            'Student',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 12.5,
                                              color: isDark
                                                  ? Colors.white
                                                  : unaniPrimaryColor,
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          flex: 1,
                                          child: Text(
                                            'Score',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 12.5,
                                              color: isDark
                                                  ? Colors.white
                                                  : unaniPrimaryColor,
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
                                              color: isDark
                                                  ? Colors.white
                                                  : unaniPrimaryColor,
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          flex: 1,
                                          child: Text(
                                            'Percentage',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 12.5,
                                              color: isDark
                                                  ? Colors.white
                                                  : unaniPrimaryColor,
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
                                              color: isDark
                                                  ? Colors.white
                                                  : unaniPrimaryColor,
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          flex: 2,
                                          child: Text(
                                            'Submitted',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 12.5,
                                              color: isDark
                                                  ? Colors.white
                                                  : unaniPrimaryColor,
                                            ),
                                          ),
                                        ),
                                        SizedBox(
                                          width: 140,
                                          child: Text(
                                            'Actions',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 12.5,
                                              color: isDark
                                                  ? Colors.white
                                                  : unaniPrimaryColor,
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
                                        final hasImage =
                                            student.profileImage != null &&
                                            student.profileImage!
                                                .trim()
                                                .isNotEmpty;

                                        return Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 16,
                                            vertical: 10,
                                          ),
                                          child: Row(
                                            children: [
                                              // Rank badge
                                              SizedBox(
                                                width: 55,
                                                child: Row(
                                                  children: [
                                                    _buildRankBadge(rank),
                                                  ],
                                                ),
                                              ),

                                              // Student Avatar + Name & ID
                                              Expanded(
                                                flex: 3,
                                                child: _buildStudentAvatarCell(
                                                  context,
                                                  student,
                                                ),
                                              ),

                                              // Score
                                              Expanded(
                                                flex: 1,
                                                child: Text(
                                                  '${student.score}',
                                                  textAlign: TextAlign.center,
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 13.5,
                                                    color:
                                                        colorScheme.onSurface,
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
                                                    color: colorScheme
                                                        .onSurfaceVariant,
                                                  ),
                                                ),
                                              ),

                                              // Percentage
                                              Expanded(
                                                flex: 1,
                                                child: Text(
                                                  student.formattedPercentage,
                                                  textAlign: TextAlign.center,
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 13,
                                                    color: rank <= 3
                                                        ? unaniPrimaryColor
                                                        : colorScheme
                                                              .onSurfaceVariant,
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
                                                    color: colorScheme
                                                        .onSurfaceVariant,
                                                  ),
                                                ),
                                              ),

                                              // Submitted At
                                              Expanded(
                                                flex: 2,
                                                child: Text(
                                                  _formatDateTime(
                                                    student.submittedAt,
                                                    student.submittedAtRaw,
                                                  ),
                                                  textAlign: TextAlign.center,
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    color: colorScheme
                                                        .onSurfaceVariant,
                                                  ),
                                                ),
                                              ),

                                              // Actions Column: [View], [Edit], [Delete Image]
                                              SizedBox(
                                                width: 140,
                                                child: Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  children: [
                                                    // View Profile button
                                                    Tooltip(
                                                      message:
                                                          'View Student Profile',
                                                      child: InkWell(
                                                        onTap: () =>
                                                            _showStudentProfileModal(
                                                              context,
                                                              student,
                                                            ),
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              6,
                                                            ),
                                                        child: Container(
                                                          padding:
                                                              const EdgeInsets.symmetric(
                                                                horizontal: 7,
                                                                vertical: 5,
                                                              ),
                                                          decoration: BoxDecoration(
                                                            border: Border.all(
                                                              color:
                                                                  unaniPrimaryColor
                                                                      .withValues(
                                                                        alpha:
                                                                            0.5,
                                                                      ),
                                                            ),
                                                            borderRadius:
                                                                BorderRadius.circular(
                                                                  6,
                                                                ),
                                                          ),
                                                          child: const Row(
                                                            mainAxisSize:
                                                                MainAxisSize
                                                                    .min,
                                                            children: [
                                                              Icon(
                                                                Icons
                                                                    .visibility_outlined,
                                                                size: 13,
                                                                color:
                                                                    unaniPrimaryColor,
                                                              ),
                                                              SizedBox(
                                                                width: 4,
                                                              ),
                                                              Text(
                                                                'View',
                                                                style: TextStyle(
                                                                  fontSize: 11,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w600,
                                                                  color:
                                                                      unaniPrimaryColor,
                                                                ),
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 6),

                                                    // Edit Image button
                                                    Tooltip(
                                                      message: hasImage
                                                          ? 'Change Image'
                                                          : 'Upload Image',
                                                      child: InkWell(
                                                        onTap: () =>
                                                            _showEditStudentImageModal(
                                                              context,
                                                              student,
                                                            ),
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              6,
                                                            ),
                                                        child: Container(
                                                          padding:
                                                              const EdgeInsets.all(
                                                                5,
                                                              ),
                                                          decoration: BoxDecoration(
                                                            border: Border.all(
                                                              color: colorScheme
                                                                  .outlineVariant,
                                                            ),
                                                            borderRadius:
                                                                BorderRadius.circular(
                                                                  6,
                                                                ),
                                                          ),
                                                          child: Icon(
                                                            hasImage
                                                                ? Icons
                                                                      .edit_outlined
                                                                : Icons
                                                                      .add_a_photo_outlined,
                                                            size: 14,
                                                            color: colorScheme
                                                                .onSurfaceVariant,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 4),

                                                    // Delete Image button
                                                    if (hasImage)
                                                      Tooltip(
                                                        message: 'Remove Image',
                                                        child: InkWell(
                                                          onTap: () =>
                                                              _confirmDeleteImage(
                                                                student,
                                                              ),
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                6,
                                                              ),
                                                          child: Container(
                                                            padding:
                                                                const EdgeInsets.all(
                                                                  5,
                                                                ),
                                                            decoration: BoxDecoration(
                                                              border: Border.all(
                                                                color: Colors
                                                                    .red
                                                                    .shade200,
                                                              ),
                                                              borderRadius:
                                                                  BorderRadius.circular(
                                                                    6,
                                                                  ),
                                                            ),
                                                            child: Icon(
                                                              Icons
                                                                  .delete_outline_rounded,
                                                              size: 14,
                                                              color: Colors
                                                                  .red
                                                                  .shade600,
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                  ],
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
                child: const Text(
                  'Done',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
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
        ? (isDark
              ? const Color(0xFF5F0515)
              : unaniPrimaryColor.withValues(alpha: 0.1))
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

/// Edit Screen / Modal (Section 8)
///
/// Contains:
/// Student Image
/// [ current image / default avatar ]
/// [ Change Image / Upload Image ]
/// [ Save ]
/// [ Cancel ]
class _EditStudentImageModal extends StatefulWidget {
  final UnaniRankingStudent student;
  final String examId;
  final UnaniExamService service;
  final ValueChanged<String?> onImageSaved;

  const _EditStudentImageModal({
    required this.student,
    required this.examId,
    required this.service,
    required this.onImageSaved,
  });

  @override
  State<_EditStudentImageModal> createState() => _EditStudentImageModalState();
}

class _EditStudentImageModalState extends State<_EditStudentImageModal> {
  Uint8List? _selectedBytes;
  String? _selectedFileName;
  int? _selectedFileSize;
  bool _isUploading = false;
  String? _errorMessage;

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Future<void> _pickImage() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['jpg', 'jpeg', 'png', 'webp'],
        withData: true,
      );

      if (result == null || result.files.isEmpty) return;

      final file = result.files.first;
      final ext = (file.extension ?? '').toLowerCase();

      if (!['jpg', 'jpeg', 'png', 'webp'].contains(ext)) {
        setState(() {
          _errorMessage = 'Invalid format. Allowed: JPG, JPEG, PNG, WEBP';
        });
        return;
      }

      if (file.size > 5 * 1024 * 1024) {
        setState(() {
          _errorMessage = 'File too large. Maximum allowed size is 5 MB.';
        });
        return;
      }

      if (file.bytes == null || file.bytes!.isEmpty) {
        setState(() {
          _errorMessage =
              'Could not read image file bytes. Please try another file.';
        });
        return;
      }

      setState(() {
        _selectedBytes = file.bytes;
        _selectedFileName = file.name;
        _selectedFileSize = file.size;
        _errorMessage = null;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Error selecting file: $e';
      });
    }
  }

  Future<void> _handleSave() async {
    if (_selectedBytes == null || _selectedFileName == null) {
      setState(() {
        _errorMessage = 'Please select an image before saving.';
      });
      return;
    }

    setState(() {
      _isUploading = true;
      _errorMessage = null;
    });

    try {
      // Step 1: Upload binary using existing generic upload API (Cloudinary / POST /api/upload/question-image)
      final secureUrl = await widget.service.uploadStudentProfileImageBytes(
        studentId: widget.student.studentId,
        bytes: _selectedBytes!,
        fileName: _selectedFileName!,
      );

      // Step 2: Save secure_url using existing Unani Rank Image update API (PUT /api/unani-exams/:examId/rank-image)
      final success = await widget.service.updateStudentProfileImage(
        studentId: widget.student.studentId,
        imageUrl: secureUrl,
        examId: widget.examId,
      );

      if (!success) {
        throw Exception('Failed to save image URL on backend database.');
      }

      if (mounted) {
        widget.onImageSaved(secureUrl);
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isUploading = false;
          _errorMessage = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final hasExistingImage =
        widget.student.profileImage != null &&
        widget.student.profileImage!.trim().isNotEmpty;
    final hasNewSelected = _selectedBytes != null;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      backgroundColor: colorScheme.surface,
      surfaceTintColor: Colors.transparent,
      child: Container(
        width: MediaQuery.of(context).size.width < 480
            ? MediaQuery.of(context).size.width * 0.9
            : 440,
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Modal Title
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Edit Student Image',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.student.studentName,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: unaniPrimaryColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                if (!_isUploading)
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, size: 20),
                    tooltip: 'Cancel',
                  ),
              ],
            ),
            const SizedBox(height: 20),

            // Section Label: "Student Image"
            Text(
              'Student Image',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),

            // Image Preview: [ current image ] or [ Default Avatar ] or [ new selected preview ]
            Center(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 110,
                    height: 110,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: unaniPrimaryColor, width: 2.5),
                      boxShadow: [
                        BoxShadow(
                          color: unaniPrimaryColor.withValues(alpha: 0.15),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: ClipOval(
                      child: hasNewSelected
                          ? Image.memory(
                              _selectedBytes!,
                              width: 110,
                              height: 110,
                              fit: BoxFit.cover,
                            )
                          : hasExistingImage
                          ? Image.network(
                              widget.student.profileImage!.trim(),
                              width: 110,
                              height: 110,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) =>
                                  _buildPlaceholder(isDark),
                            )
                          : _buildPlaceholder(isDark),
                    ),
                  ),
                  if (_isUploading)
                    Container(
                      width: 110,
                      height: 110,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.4),
                        shape: BoxShape.circle,
                      ),
                      child: const Center(
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 3,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // File Info Pill if selected
            if (hasNewSelected)
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.image_outlined,
                        size: 14,
                        color: unaniSecondaryText,
                      ),
                      const SizedBox(width: 6),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 180),
                        child: Text(
                          _selectedFileName ?? '',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '•  ${_formatSize(_selectedFileSize ?? 0)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: unaniSecondaryText,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            const SizedBox(height: 12),

            // [ Change Image ] / [ Upload Image ] Button
            Center(
              child: OutlinedButton.icon(
                onPressed: _isUploading ? null : _pickImage,
                icon: Icon(
                  (hasExistingImage || hasNewSelected)
                      ? Icons.cached_rounded
                      : Icons.file_upload_outlined,
                  size: 16,
                  color: unaniPrimaryColor,
                ),
                label: Text(
                  (hasExistingImage || hasNewSelected)
                      ? 'Change Image'
                      : 'Upload Image',
                  style: const TextStyle(
                    color: unaniPrimaryColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: unaniPrimaryColor),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),

            if (_errorMessage != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      color: Colors.red,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: TextStyle(
                          color: Colors.red.shade800,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 24),

            // Actions: [ Cancel ], [ Save ]
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: _isUploading
                      ? null
                      : () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  onPressed: (_isUploading || !hasNewSelected)
                      ? null
                      : _handleSave,
                  icon: _isUploading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.check_rounded, size: 18),
                  label: Text(_isUploading ? 'Saving...' : 'Save'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: unaniPrimaryColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlaceholder(bool isDark) {
    return Container(
      color: isDark
          ? const Color(0xFF374151)
          : unaniPrimaryColor.withValues(alpha: 0.1),
      child: Center(
        child: Icon(
          Icons.person_rounded,
          size: 48,
          color: isDark ? const Color(0xFFD1D5DB) : unaniPrimaryColor,
        ),
      ),
    );
  }
}
