import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../provider/unani_exam_provider.dart';

const Color unaniPrimaryColor = Color(0xFF5F0515);
const Color unaniSecondaryText = Color(0xFF4B5563);

class UnaniExamStepIndicator extends StatelessWidget {
  final VoidCallback? onImportFile;

  const UnaniExamStepIndicator({super.key, this.onImportFile});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<UnaniExamProvider>();
    final currentStep = provider.currentStep;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    const List<String> steps = [
      'Upload File',
      'Exam Details',
      'MCQ Preview & Edit',
    ];

    return Container(
      width: double.infinity,
      color: Theme.of(context).cardColor,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: List.generate(steps.length, (index) {
                  final bool active = index <= currentStep;
                  final bool isCurrent = index == currentStep;

                  return Padding(
                    padding: const EdgeInsets.only(right: 28),
                    child: InkWell(
                      onTap: () {
                        if (index <= currentStep ||
                            (index == 2 && provider.questions.isNotEmpty)) {
                          provider.setStep(index);
                        }
                      },
                      borderRadius: BorderRadius.circular(20),
                      child: Row(
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: active
                                  ? unaniPrimaryColor
                                  : (isDark
                                        ? const Color(0xFF262C36)
                                        : const Color(0xFFF1F5F9)),
                              border: isCurrent
                                  ? Border.all(
                                      color: unaniPrimaryColor.withValues(
                                        alpha: 0.3,
                                      ),
                                      width: 4,
                                    )
                                  : null,
                            ),
                            child: Text(
                              '${index + 1}.',
                              style: TextStyle(
                                color: active
                                    ? Colors.white
                                    : (Theme.of(context)
                                              .textTheme
                                              .bodyMedium
                                              ?.color
                                              ?.withValues(alpha: 0.7) ??
                                          unaniSecondaryText),
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            steps[index],
                            style: TextStyle(
                              color: active
                                  ? Theme.of(context).colorScheme.onSurface
                                  : (Theme.of(context)
                                            .textTheme
                                            .bodyMedium
                                            ?.color
                                            ?.withValues(alpha: 0.7) ??
                                        unaniSecondaryText),
                              fontWeight: isCurrent
                                  ? FontWeight.w700
                                  : (active
                                        ? FontWeight.w600
                                        : FontWeight.w400),
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
          if (onImportFile != null) ...[
            const SizedBox(width: 16),
            OutlinedButton.icon(
              onPressed: provider.isParsing ? null : onImportFile,
              icon: provider.isParsing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: unaniPrimaryColor,
                      ),
                    )
                  : const Icon(Icons.upload_file_outlined, size: 18),
              label: Text(provider.isParsing ? 'Importing...' : 'Import File'),
              style: OutlinedButton.styleFrom(
                foregroundColor: unaniPrimaryColor,
                side: const BorderSide(color: unaniPrimaryColor, width: 1.5),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
