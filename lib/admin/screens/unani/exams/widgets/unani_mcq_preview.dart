import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../provider/unani_exam_provider.dart';
import 'unani_structured_question_widgets.dart';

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
                                style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                  color: isDark ? Colors.white : unaniDarkText,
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
                              style: TextStyle(
                                color: isDark
                                    ? const Color(0xFF94A3B8)
                                    : unaniSecondaryText,
                                fontSize: 15,
                              ),
                            ),
                            Text(
                              '•',
                              style: TextStyle(
                                color: isDark
                                    ? const Color(0xFF94A3B8)
                                    : unaniSecondaryText,
                              ),
                            ),
                            Text(
                              '${provider.marksPerQuestion} mark/question',
                              style: TextStyle(
                                color: isDark
                                    ? const Color(0xFF94A3B8)
                                    : unaniSecondaryText,
                                fontSize: 15,
                              ),
                            ),
                            Text(
                              '•',
                              style: TextStyle(
                                color: isDark
                                    ? const Color(0xFF94A3B8)
                                    : unaniSecondaryText,
                              ),
                            ),
                            Text(
                              '-${provider.negativeMarks} negative mark',
                              style: TextStyle(
                                color: isDark
                                    ? const Color(0xFF94A3B8)
                                    : unaniSecondaryText,
                                fontSize: 15,
                              ),
                            ),
                            Text(
                              '•',
                              style: TextStyle(
                                color: isDark
                                    ? const Color(0xFF94A3B8)
                                    : unaniSecondaryText,
                              ),
                            ),
                            Text(
                              '${provider.questions.length} questions parsed',
                              style: const TextStyle(
                                color: unaniPrimaryColor,
                                fontWeight: FontWeight.w700,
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
            Divider(height: 1, color: Theme.of(context).dividerColor),

            // MCQ Question List (with blocking overlay while saving/publishing)
            Expanded(
              child: Stack(
                children: [
                  provider.questions.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.quiz_outlined,
                                size: 64,
                                color: unaniSecondaryText.withValues(alpha: 0.4),
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                'No questions available to preview.',
                                style: TextStyle(
                                  color: unaniSecondaryText,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 12),
                              ElevatedButton.icon(
                                onPressed: provider.previousStep,
                                icon: const Icon(
                                  Icons.arrow_back_rounded,
                                  size: 16,
                                ),
                                label: const Text('Go back to Upload Step'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: unaniPrimaryColor,
                                  foregroundColor: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        )
                      : AbsorbPointer(
                          absorbing: provider.isPublishing,
                          child: ListView.builder(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 16,
                      ),
                      itemCount: provider.questions.length,
                      itemBuilder: (context, index) {
                        final question = provider.questions[index];
                        return _buildQuestionCard(
                          context,
                          provider,
                          question,
                          index,
                        );
                      },
                    ),
                        ),
                  if (provider.isPublishing)
                    Positioned.fill(
                      child: Container(
                        color: Theme.of(context)
                            .scaffoldBackgroundColor
                            .withValues(alpha: 0.72),
                        alignment: Alignment.center,
                        child: Card(
                          elevation: 6,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 28,
                              vertical: 22,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CircularProgressIndicator(
                                  color: unaniPrimaryColor,
                                ),
                                SizedBox(height: 14),
                                Text(
                                  'Saving Unani Exam...',
                                  style: TextStyle(
                                    color: unaniPrimaryColor,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),

            Divider(height: 1, color: Theme.of(context).dividerColor),

            // Bottom Actions Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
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
                            SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: unaniPrimaryColor,
                              ),
                            ),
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

                            final isUpdate =
                                provider.activeExamId != null &&
                                provider.activeExamId!.isNotEmpty;
                            try {
                              await provider.publishMockExam();
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      isUpdate
                                          ? '${provider.testTypeDisplayName} updated successfully!'
                                          : '${provider.testTypeDisplayName} published successfully!',
                                    ),
                                    backgroundColor: unaniSuccessGreen,
                                  ),
                                );
                              }
                            } catch (error) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Failed to save: ${error.toString().replaceFirst('Exception: ', '')}',
                                    ),
                                    backgroundColor: unaniDangerRed,
                                  ),
                                );
                              }
                            }
                          },
                          icon: const Icon(
                            Icons.check_circle_outline,
                            size: 18,
                          ),
                          label: Text(
                            (provider.activeExamId != null &&
                                    provider.activeExamId!.isNotEmpty)
                                ? 'Update ${provider.testTypeDisplayName}'
                                : 'Publish ${provider.testTypeDisplayName}',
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

                  final saveDraftBtn = OutlinedButton.icon(
                    onPressed: provider.isPublishing
                        ? null
                        : () async {
                            if (provider.questions.isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Add at least one question before saving draft.',
                                  ),
                                  backgroundColor: unaniDangerRed,
                                ),
                              );
                              return;
                            }
                            provider.setStatus('Draft');
                            try {
                              await provider.publishMockExam();
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      '${provider.testTypeDisplayName} saved as Draft.',
                                    ),
                                    backgroundColor: unaniSuccessGreen,
                                  ),
                                );
                              }
                            } catch (error) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Failed to save draft: ${error.toString().replaceFirst('Exception: ', '')}',
                                    ),
                                    backgroundColor: unaniDangerRed,
                                  ),
                                );
                              }
                            }
                          },
                    icon: const Icon(Icons.save_outlined, size: 18),
                    label: const Text('Save Draft'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: unaniPrimaryColor,
                      side: const BorderSide(color: unaniPrimaryColor),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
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
                        const SizedBox(height: 10),
                        saveDraftBtn,
                        const SizedBox(height: 12),
                        backBtn,
                      ],
                    );
                  }

                  return SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        backBtn,
                        Wrap(
                          spacing: 12,
                          runSpacing: 10,
                          children: [
                            saveDraftBtn,
                            publishBtn,
                          ],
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
    );
  }

  Widget _buildQuestionCard(
    BuildContext context,
    UnaniExamProvider provider,
    UnaniMCQQuestion question,
    int index,
  ) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(14),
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
          // Question Header
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF5F0515)
                      : unaniPrimaryColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Q${index + 1}',
                  style: TextStyle(
                    color: isDark ? const Color(0xFFFCA5A5) : unaniPrimaryColor,
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    UnaniQuestionTypeBadge(questionType: question.questionType),
                    const SizedBox(height: 6),
                    Text(
                      question.question,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.onSurface,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.arrow_upward_rounded, size: 18),
                tooltip: 'Move Up',
                onPressed: index > 0
                    ? () => provider.moveQuestion(index, index - 1)
                    : null,
              ),
              IconButton(
                icon: const Icon(Icons.arrow_downward_rounded, size: 18),
                tooltip: 'Move Down',
                onPressed: index < provider.questions.length - 1
                    ? () => provider.moveQuestion(index, index + 1)
                    : null,
              ),
              IconButton(
                icon: const Icon(Icons.copy_outlined, size: 18),
                tooltip: 'Duplicate Question',
                onPressed: () => provider.duplicateQuestion(index),
              ),
              IconButton(
                icon: const Icon(
                  Icons.edit_outlined,
                  color: unaniPrimaryColor,
                  size: 20,
                ),
                tooltip: 'Edit Question',
                onPressed: () =>
                    _openEditDialog(context, provider, question, index),
              ),
              IconButton(
                icon: const Icon(
                  Icons.delete_outline,
                  color: unaniDangerRed,
                  size: 20,
                ),
                tooltip: 'Delete Question',
                onPressed: () => _confirmDelete(context, provider, index),
              ),
            ],
          ),

          // Optional Question Image
          if (question.imageBytes != null ||
              (question.imageUrl != null &&
                  question.imageUrl!.trim().isNotEmpty)) ...[
            const SizedBox(height: 12),
            Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: _buildQuestionImage(
                  bytes: question.imageBytes,
                  url: question.imageUrl,
                ),
              ),
            ),
          ],

          UnaniStructuredQuestionBody(
            questionType: question.questionType,
            questionData: question.questionData,
            passage: question.passage,
            tableData: question.tableData,
            imageCaption: question.imageCaption,
          ),

          const SizedBox(height: 16),

          // Options List
          ...question.options.asMap().entries.map((entry) {
            final int optIdx = entry.key;
            final String optText = entry.value;
            final bool isCorrect = optIdx == question.correctAnswer;
            final String canonicalKey = String.fromCharCode(65 + optIdx);
            final String displayLabel =
                question.optionLabels?[canonicalKey] ?? canonicalKey;
            final String? optImageUrl = question.optionImages?[canonicalKey];

            return Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
                      displayLabel,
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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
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
                        if (optImageUrl != null && optImageUrl.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: UnaniQuestionImageView(
                              url: optImageUrl,
                              maxHeight: 110,
                            ),
                          ),
                        ],
                      ],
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

  Widget _buildQuestionImage({Uint8List? bytes, String? url}) {
    return UnaniQuestionImageView(
      bytes: bytes,
      url: url,
      fit: BoxFit.contain,
      enableZoom: true,
    );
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
                color:
                    Theme.of(
                      dialogCtx,
                    ).textTheme.bodyMedium?.color?.withValues(alpha: 0.7) ??
                    unaniSecondaryText,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.of(dialogCtx).pop();
              try {
                await provider.deleteQuestion(index);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Question deleted successfully.'),
                      backgroundColor: unaniSuccessGreen,
                    ),
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Failed to delete question: $e'),
                      backgroundColor: unaniDangerRed,
                    ),
                  );
                }
              }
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

  void _openEditDialog(
    BuildContext context,
    UnaniExamProvider provider,
    UnaniMCQQuestion question,
    int index,
  ) {
    final qController = TextEditingController(text: question.question);
    final passageController = TextEditingController(text: question.passage ?? '');
    final imageCaptionController = TextEditingController(
      text: question.imageCaption ?? '',
    );
    final explController = TextEditingController(
      text: question.explanation ?? '',
    );
    final optControllers = question.options
        .take(4)
        .map((opt) => TextEditingController(text: opt))
        .toList();
    while (optControllers.length < 4) {
      optControllers.add(TextEditingController());
    }
    int selectedCorrect = question.correctAnswer.clamp(0, 3);
    String selectedType = normalizeUnaniQuestionType(question.questionType);
    final Map<String, dynamic> editedQuestionData = question.questionData != null
        ? Map<String, dynamic>.from(question.questionData!)
        : <String, dynamic>{};
    String? currentImageUrl = question.imageUrl;
    Uint8List? currentImageBytes = question.imageBytes;
    PlatformFile? pickedImage;

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final theme = Theme.of(ctx);
          return Dialog(
            backgroundColor: theme.cardColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Container(
              width: 580,
              padding: const EdgeInsets.all(22),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Edit Question ${index + 1}',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: unaniPrimaryColor,
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (currentImageBytes != null ||
                        (currentImageUrl != null &&
                            currentImageUrl!.isNotEmpty)) ...[
                      Center(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: _buildQuestionImage(
                            bytes: currentImageBytes,
                            url: currentImageUrl,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    Row(
                      children: [
                        TextButton.icon(
                          onPressed: () async {
                            final result = await FilePicker.platform.pickFiles(
                              type: FileType.custom,
                              allowedExtensions: const [
                                'png',
                                'jpg',
                                'jpeg',
                                'webp',
                              ],
                              withData: true,
                            );
                            if (result != null && result.files.isNotEmpty) {
                              setModalState(() {
                                pickedImage = result.files.single;
                                currentImageBytes = result.files.single.bytes;
                                currentImageUrl = null;
                              });
                            }
                          },
                          icon: const Icon(Icons.image_outlined, size: 16),
                          label: Text(
                            (currentImageBytes == null &&
                                    (currentImageUrl == null ||
                                        currentImageUrl!.isEmpty))
                                ? 'Add Question Image'
                                : 'Change Image',
                          ),
                        ),
                        if (currentImageBytes != null ||
                            (currentImageUrl != null &&
                                currentImageUrl!.isNotEmpty)) ...[
                          const SizedBox(width: 8),
                          TextButton.icon(
                            onPressed: () {
                              setModalState(() {
                                currentImageBytes = null;
                                currentImageUrl = null;
                                pickedImage = null;
                              });
                            },
                            icon: const Icon(
                              Icons.close,
                              size: 16,
                              color: unaniDangerRed,
                            ),
                            label: const Text(
                              'Remove Image',
                              style: TextStyle(color: unaniDangerRed),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: selectedType,
                      decoration: const InputDecoration(
                        labelText: 'Question Format',
                        isDense: true,
                      ),
                      items: unaniCanonicalQuestionTypes
                          .map(
                            (t) => DropdownMenuItem<String>(
                              value: t,
                              child: Text(unaniQuestionTypeDisplayLabel(t)),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setModalState(() => selectedType = val);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: qController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Question Statement',
                      ),
                    ),
                    const SizedBox(height: 12),
                    UnaniStructuredFieldsEditor(
                      questionType: selectedType,
                      questionData: editedQuestionData,
                      passageController: passageController,
                      imageCaptionController: imageCaptionController,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Options & Correct Answer:',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    ...optControllers.asMap().entries.map((entry) {
                      final i = entry.key;
                      final ctrl = entry.value;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            InkWell(
                              onTap: () =>
                                  setModalState(() => selectedCorrect = i),
                              child: Padding(
                                padding: const EdgeInsets.all(4.0),
                                child: Icon(
                                  selectedCorrect == i
                                      ? Icons.radio_button_checked
                                      : Icons.radio_button_off,
                                  color: selectedCorrect == i
                                      ? unaniPrimaryColor
                                      : theme.disabledColor,
                                  size: 20,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${String.fromCharCode(65 + i)}: ',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Expanded(
                              child: TextField(
                                controller: ctrl,
                                decoration: InputDecoration(
                                  hintText:
                                      'Option ${String.fromCharCode(65 + i)}',
                                  isDense: true,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                    const SizedBox(height: 12),
                    TextField(
                      controller: explController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Explanation (Optional)',
                      ),
                    ),
                    const SizedBox(height: 22),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.of(dialogCtx).pop(),
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton(
                          onPressed: () async {
                            final updatedQ = question.copyWith(
                              questionType: selectedType,
                              question: qController.text.trim(),
                              questionData: editedQuestionData.isNotEmpty
                                  ? editedQuestionData
                                  : null,
                              passage: passageController.text.trim().isNotEmpty
                                  ? passageController.text.trim()
                                  : null,
                              imageCaption:
                                  imageCaptionController.text.trim().isNotEmpty
                                  ? imageCaptionController.text.trim()
                                  : null,
                              options: optControllers
                                  .take(4)
                                  .map((c) => c.text.trim())
                                  .toList(),
                              correctAnswer: selectedCorrect,
                              explanation: explController.text.trim().isNotEmpty
                                  ? explController.text.trim()
                                  : null,
                              imageUrl: currentImageUrl,
                              imageBytes: currentImageBytes,
                              imagePath: kIsWeb ? null : pickedImage?.path,
                            );

                            Navigator.of(dialogCtx).pop();

                            try {
                              await provider.updateQuestion(index, updatedQ);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Question updated successfully!',
                                    ),
                                    backgroundColor: unaniSuccessGreen,
                                  ),
                                );
                              }
                            } catch (e) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Failed to update question: $e',
                                    ),
                                    backgroundColor: unaniDangerRed,
                                  ),
                                );
                              }
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: unaniPrimaryColor,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Save Changes'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
