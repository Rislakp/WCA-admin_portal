import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../provider/unani_exam_provider.dart';

const Color unaniPrimaryColor = Color(0xFF5F0515);
const Color unaniDarkText = Color(0xFF111827);
const Color unaniSecondaryText = Color(0xFF4B5563);
const Color unaniLightBg = Color(0xFFF9EAEB);
const Color unaniDangerRed = Color(0xFFEF4444);

class UnaniExamDetails extends StatelessWidget {
  const UnaniExamDetails({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<UnaniExamProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 10),
              Row(
                children: [
                  const Text(
                    'Test Details',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: unaniDarkText,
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
                        color: unaniPrimaryColor.withValues(alpha: 0.2),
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
              const SizedBox(height: 6),
              const Text(
                'Configure test parameters and metadata before reviewing questions.',
                style: TextStyle(color: unaniSecondaryText, fontSize: 16),
              ),
              const SizedBox(height: 24),

              // Step 2 Container
              Container(
                padding: EdgeInsets.all(
                  MediaQuery.of(context).size.width < 600 ? 18 : 28,
                ),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Theme.of(context).dividerColor),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: isDark ? 0.2 : 0.02,
                      ),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final bool isCompact = constraints.maxWidth < 450;
                    return Column(
                      children: [
                        if (provider.testType == 'course_test' ||
                            provider.testType == 'Course Test') ...[
                          _UnaniCourseAndModuleDropdowns(provider: provider),
                          const SizedBox(height: 18),
                        ],
                        _input(
                          context,
                          label: 'Exam Title',
                          hintText: 'e.g. Kulliyat & Mizaj Grand Mock Exam 2026',
                          initialValue: provider.title,
                          onChanged: provider.setTitle,
                        ),
                        const SizedBox(height: 18),
                        if (isCompact) ...[
                          _input(
                            context,
                            label: 'Marks per Question',
                            initialValue: provider.marksPerQuestion.toString(),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            onChanged: (val) {
                              provider.setMarks(double.tryParse(val) ?? 4.0);
                            },
                          ),
                          const SizedBox(height: 18),
                          _input(
                            context,
                            label: 'Negative Mark',
                            initialValue: provider.negativeMarks.toString(),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            onChanged: (val) {
                              provider.setNegativeMarks(
                                double.tryParse(val)?.abs() ?? 0.0,
                              );
                            },
                          ),
                          const SizedBox(height: 18),
                          _input(
                            context,
                            label: 'Duration (Minutes)',
                            initialValue: provider.durationMinutes.toString(),
                            keyboardType: TextInputType.number,
                            onChanged: (val) {
                              provider.setDuration(int.tryParse(val) ?? 180);
                            },
                          ),
                          const SizedBox(height: 18),
                          _input(
                            context,
                            label: 'Total Questions Count',
                            initialValue: provider.questions.isNotEmpty
                                ? provider.questions.length.toString()
                                : provider.numberOfQuestions.toString(),
                            keyboardType: TextInputType.number,
                            onChanged: (val) {
                              provider.setQuestionCount(
                                int.tryParse(val) ?? provider.questions.length,
                              );
                            },
                          ),
                        ] else ...[
                          Row(
                            children: [
                              Expanded(
                                child: _input(
                                  context,
                                  label: 'Marks per Question',
                                  initialValue: provider.marksPerQuestion
                                      .toString(),
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  onChanged: (val) {
                                    provider.setMarks(
                                      double.tryParse(val) ?? 4.0,
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: _input(
                                  context,
                                  label: 'Negative Mark',
                                  initialValue: provider.negativeMarks
                                      .toString(),
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  onChanged: (val) {
                                    provider.setNegativeMarks(
                                      double.tryParse(val)?.abs() ?? 0.0,
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          Row(
                            children: [
                              Expanded(
                                child: _input(
                                  context,
                                  label: 'Duration (Minutes)',
                                  initialValue: provider.durationMinutes
                                      .toString(),
                                  keyboardType: TextInputType.number,
                                  onChanged: (val) {
                                    provider.setDuration(
                                      int.tryParse(val) ?? 180,
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: _input(
                                  context,
                                  label: 'Total Questions Count',
                                  initialValue: provider.questions.isNotEmpty
                                      ? provider.questions.length.toString()
                                      : provider.numberOfQuestions.toString(),
                                  keyboardType: TextInputType.number,
                                  onChanged: (val) {
                                    provider.setQuestionCount(
                                      int.tryParse(val) ??
                                          provider.questions.length,
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ),

              const SizedBox(height: 24),

              LayoutBuilder(
                builder: (context, constraints) {
                  final bool isNarrow = constraints.maxWidth < 450;
                  final backBtn = OutlinedButton.icon(
                    onPressed: provider.previousStep,
                    icon: const Icon(Icons.arrow_back_rounded, size: 18),
                    label: const Text('Back to File Upload'),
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

                  final nextBtn = ElevatedButton.icon(
                    onPressed: () {
                      if (provider.title.trim().isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Please enter an exam title.'),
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
                              'Please select a course for this Course Test.',
                            ),
                            backgroundColor: unaniDangerRed,
                          ),
                        );
                        return;
                      }
                      provider.nextStep();
                    },
                    icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                    label: const Text(
                      'Preview & Edit MCQs',
                      style: TextStyle(fontWeight: FontWeight.w700),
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
                      children: [nextBtn, const SizedBox(height: 12), backBtn],
                    );
                  }

                  return Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [backBtn, nextBtn],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _input(
    BuildContext context, {
    required String label,
    required String initialValue,
    required ValueChanged<String> onChanged,
    String? hintText,
    TextInputType? keyboardType,
  }) {
    final theme = Theme.of(context);
    return TextFormField(
      initialValue: initialValue,
      keyboardType: keyboardType,
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        hintText: hintText,
        filled: true,
        fillColor: theme.cardColor,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: theme.dividerColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: theme.dividerColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: unaniPrimaryColor, width: 1.5),
        ),
      ),
    );
  }
}

class _UnaniCourseAndModuleDropdowns extends StatelessWidget {
  final UnaniExamProvider provider;

  const _UnaniCourseAndModuleDropdowns({required this.provider});

  InputDecoration _dropdownDecoration(
    BuildContext context,
    String label,
    String hint,
  ) {
    final theme = Theme.of(context);
    return InputDecoration(
      labelText: label,
      hintText: hint,
      filled: true,
      fillColor: theme.cardColor,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: theme.dividerColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: theme.dividerColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: unaniPrimaryColor, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 450;

        final courseDropdown = DropdownButtonFormField<String>(
          initialValue: provider.selectedCourseId,
          isExpanded: true,
          decoration: _dropdownDecoration(
            context,
            'Select Unani Course',
            'Select a Course',
          ),
          items: provider.unaniCourses.map((course) {
            return DropdownMenuItem<String>(
              value: course['id'],
              child: Text(
                course['title']!,
                overflow: TextOverflow.ellipsis,
              ),
            );
          }).toList(),
          onChanged: (val) {
            provider.setSelectedCourseId(val);
          },
        );

        final moduleDropdown = DropdownButtonFormField<String>(
          initialValue: provider.selectedModuleId,
          isExpanded: true,
          decoration: _dropdownDecoration(
            context,
            'Select Unani Module',
            provider.selectedCourseId == null
                ? 'Select Course first'
                : 'Select a Module',
          ),
          items: provider.availableModules.map((module) {
            return DropdownMenuItem<String>(
              value: module['id'],
              child: Text(
                module['title']!,
                overflow: TextOverflow.ellipsis,
              ),
            );
          }).toList(),
          onChanged: provider.selectedCourseId == null
              ? null
              : (val) {
                  provider.setSelectedModuleId(val);
                },
        );

        if (isCompact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              courseDropdown,
              const SizedBox(height: 18),
              moduleDropdown,
            ],
          );
        }

        return Row(
          children: [
            Expanded(child: courseDropdown),
            const SizedBox(width: 16),
            Expanded(child: moduleDropdown),
          ],
        );
      },
    );
  }
}
