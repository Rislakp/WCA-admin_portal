import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../provider/unani_exam_provider.dart';

const Color unaniPrimaryColor = Color(0xFF5F0515);
const Color unaniDarkText = Color(0xFF111827);
const Color unaniSecondaryText = Color(0xFF4B5563);
const Color unaniBorderColor = Color(0xFFE5E7EB);
const Color unaniLightBg = Color(0xFFF9EAEB);
const Color unaniSuccessGreen = Color(0xFF10B981);
const Color unaniDangerRed = Color(0xFFEF4444);

class UnaniMcqPreview extends StatelessWidget {
  const UnaniMcqPreview({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<UnaniExamProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960),
        child: Column(
          children: [
            // Top Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                provider.title.trim().isEmpty
                                    ? '${provider.testTypeDisplayName} MCQ Preview'
                                    : provider.title,
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                  color: unaniDarkText,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF5F0515)
                                    : unaniLightBg,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: unaniPrimaryColor.withValues(
                                    alpha: 0.2,
                                  ),
                                ),
                              ),
                              child: Text(
                                provider.testTypeDisplayName,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: isDark
                                      ? const Color(0xFFFCA5A5)
                                      : unaniPrimaryColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            Text(
                              '${provider.durationMinutes} mins',
                              style: const TextStyle(
                                color: unaniSecondaryText,
                                fontSize: 15,
                              ),
                            ),
                            const Text(
                              '•',
                              style: TextStyle(color: unaniSecondaryText),
                            ),
                            Text(
                              '${provider.marksPerQuestion} mark/question',
                              style: const TextStyle(
                                color: unaniSecondaryText,
                                fontSize: 15,
                              ),
                            ),
                            if (provider.negativeMarks.abs() > 0) ...[
                              const Text(
                                '•',
                                style: TextStyle(color: unaniSecondaryText),
                              ),
                              Text(
                                '-${provider.negativeMarks.abs()} negative/wrong',
                                style: const TextStyle(
                                  color: unaniDangerRed,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                            const Text(
                              '•',
                              style: TextStyle(color: unaniSecondaryText),
                            ),
                            Text(
                              '${provider.questions.length} total questions',
                              style: const TextStyle(
                                color: unaniSecondaryText,
                                fontSize: 15,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: unaniBorderColor),

            // Questions List
            Expanded(
              child: provider.questions.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: const [
                          Icon(
                            Icons.quiz_outlined,
                            size: 64,
                            color: unaniSecondaryText,
                          ),
                          SizedBox(height: 16),
                          Text(
                            'No Unani MCQ questions found.',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: unaniDarkText,
                            ),
                          ),
                          SizedBox(height: 8),
                          Text(
                            'You can add questions manually or re-upload a file.',
                            style: TextStyle(
                              color: unaniSecondaryText,
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(20),
                      itemCount: provider.questions.length,
                      itemBuilder: (context, index) {
                        return _buildQuestionCard(
                          context,
                          index,
                          provider.questions[index],
                          provider,
                        );
                      },
                    ),
            ),

            // Bottom Action Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                border: Border(
                  top: BorderSide(color: Theme.of(context).dividerColor),
                ),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final bool isNarrow = constraints.maxWidth < 480;

                  final backBtn = OutlinedButton.icon(
                    onPressed: provider.isPublishing
                        ? null
                        : provider.previousStep,
                    icon: const Icon(Icons.arrow_back_rounded, size: 18),
                    label: const Text('Back to Details'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.onSurface,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      side: BorderSide(color: Theme.of(context).dividerColor),
                    ),
                  );

                  final publishBtn = provider.isPublishing
                      ? const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(color: unaniPrimaryColor),
                            SizedBox(width: 14),
                            Text(
                              'Publishing Exam...',
                              style: TextStyle(
                                color: unaniPrimaryColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        )
                      : ElevatedButton.icon(
                          onPressed: () async {
                            if (provider.title.trim().isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Please provide an exam title.',
                                  ),
                                  backgroundColor: unaniDangerRed,
                                ),
                              );
                              return;
                            }
                            if ((provider.testType == 'course_test' ||
                                    provider.testType == 'Course Test') &&
                                (provider.selectedCourseId == null ||
                                    provider.selectedCourseId!.trim().isEmpty)) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Please select a valid course for this Course Test before publishing.',
                                  ),
                                  backgroundColor: unaniDangerRed,
                                ),
                              );
                              return;
                            }
                            if (provider.questions.isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Add at least one question before publishing.',
                                  ),
                                  backgroundColor: unaniDangerRed,
                                ),
                              );
                              return;
                            }

                            await provider.publishMockExam();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    '${provider.testTypeDisplayName} published successfully!',
                                  ),
                                  backgroundColor: unaniSuccessGreen,
                                ),
                              );
                            }
                          },
                          icon: const Icon(
                            Icons.check_circle_outline,
                            size: 18,
                          ),
                          label: Text(
                            'Publish ${provider.testTypeDisplayName}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: unaniPrimaryColor,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 14,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        );

                  if (isNarrow) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        publishBtn,
                        const SizedBox(height: 12),
                        backBtn,
                      ],
                    );
                  }

                  return Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [backBtn, publishBtn],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuestionCard(
    BuildContext context,
    int index,
    UnaniMCQQuestion question,
    UnaniExamProvider provider,
  ) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Question Number, Marks, Delete action
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: isDark
                      ? unaniPrimaryColor.withValues(alpha: 0.2)
                      : unaniLightBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Q${index + 1}',
                  style: const TextStyle(
                    color: unaniPrimaryColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '${question.marks} ${question.marks == 1.0 ? 'Mark' : 'Marks'}',
                style: TextStyle(
                  color: theme.textTheme.bodyMedium?.color?.withValues(
                        alpha: 0.7,
                      ) ??
                      unaniSecondaryText,
                  fontSize: 15,
                ),
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 18,
                  color: unaniDangerRed,
                ),
                onPressed: () => _confirmDelete(context, provider, index),
                tooltip: 'Delete Question',
              ),
            ],
          ),
          const SizedBox(height: 12),

          if (question.imageBytes != null ||
              (question.imageUrl != null &&
                  question.imageUrl!.trim().isNotEmpty)) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: _buildQuestionImage(
                bytes: question.imageBytes,
                url: question.imageUrl,
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Question Text
          Text(
            question.question,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurface,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),

          // Options A, B, C, D
          ...question.options.asMap().entries.map((entry) {
            final int optIdx = entry.key;
            final String optText = entry.value;
            final bool isCorrect = optIdx == question.correctAnswer;

            return Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 10,
              ),
              decoration: BoxDecoration(
                color: isCorrect
                    ? (isDark
                        ? unaniPrimaryColor.withValues(alpha: 0.2)
                        : unaniLightBg)
                    : theme.cardColor,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isCorrect ? unaniPrimaryColor : theme.dividerColor,
                  width: isCorrect ? 1.5 : 1.0,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isCorrect
                          ? unaniPrimaryColor
                          : (isDark
                              ? theme.scaffoldBackgroundColor
                              : const Color(0xFFF1F5F9)),
                    ),
                    child: Text(
                      String.fromCharCode(65 + optIdx),
                      style: TextStyle(
                        color: isCorrect
                            ? Colors.white
                            : (theme.textTheme.bodyMedium?.color?.withValues(
                                    alpha: 0.8,
                                  ) ??
                                unaniSecondaryText),
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      optText.isNotEmpty ? optText : '—',
                      style: TextStyle(
                        color: isCorrect
                            ? (isDark
                                ? const Color(0xFF90CAF9)
                                : unaniPrimaryColor)
                            : theme.colorScheme.onSurface,
                        fontWeight: isCorrect
                            ? FontWeight.w600
                            : FontWeight.w400,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  if (isCorrect)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: unaniPrimaryColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.check, color: unaniPrimaryColor, size: 14),
                          SizedBox(width: 4),
                          Text(
                            'Correct Answer',
                            style: TextStyle(
                              color: unaniPrimaryColor,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            );
          }),

          // Explanation (if available)
          if (question.explanation != null &&
              question.explanation!.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: theme.scaffoldBackgroundColor,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: theme.dividerColor),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.lightbulb_outline,
                    color: Color(0xFFF59E0B),
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Explanation',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: 0.8,
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          question.explanation!,
                          style: TextStyle(
                            fontSize: 15,
                            color:
                                theme.textTheme.bodyMedium?.color ??
                                const Color(0xFF334155),
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildQuestionImage({
    Uint8List? bytes,
    String? url,
  }) {
    if (bytes != null && bytes.isNotEmpty) {
      return Image.memory(
        bytes,
        height: 220,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
      );
    }
    if (url != null && url.trim().isNotEmpty) {
      return Image.network(
        url.trim(),
        height: 220,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
      );
    }
    return const SizedBox.shrink();
  }

  void _confirmDelete(
    BuildContext context,
    UnaniExamProvider provider,
    int index,
  ) {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: Theme.of(dialogCtx).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text('Delete Question?'),
        content: Text('Are you sure you want to delete Question ${index + 1}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: Text(
              'Cancel',
              style: TextStyle(
                color: Theme.of(dialogCtx)
                        .textTheme
                        .bodyMedium
                        ?.color
                        ?.withValues(alpha: 0.7) ??
                    unaniSecondaryText,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              provider.deleteQuestion(index);
              Navigator.of(dialogCtx).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Question deleted.')),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: unaniDangerRed,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }
}
