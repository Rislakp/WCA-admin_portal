import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:homeopathy/admin/screens/grandmocktest/provider/test_provider.dart';
import 'package:provider/provider.dart';

class GrandMockPage extends StatelessWidget {
  const GrandMockPage({super.key});

  // COLORS & THEME (Deep Red #5F0515 & Gold #BD851E)
  static const Color primaryBlue = Color(0xFF5F0515);
  static const Color accentRed = Color(0xFFBD851E);
  static const Color darkText = Color(0xFF111827);
  static const Color secondaryText = Color(0xFF4B5563);
  static const Color borderColor = Color(0xFFE5E7EB);
  static const Color background = Color(0xFFFFFFFF);
  static const Color lightBlue = Color(0xFFF9EAEB);
  static const Color successGreen = Color(0xFF10B981);
  static const Color dangerRed = Color(0xFFEF4444);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Consumer<GrandMockProvider>(
        builder: (context, provider, child) {
          return Column(
            children: [
              _buildTopHeader(context, provider),
              Divider(height: 1, color: Theme.of(context).dividerColor),
              _stepIndicator(context, provider.currentStep, provider),
              Divider(height: 1, color: Theme.of(context).dividerColor),
              Expanded(child: _buildStep(context, provider)),
            ],
          );
        },
      ),
    );
  }

  // ============================================================
  // BUILD STEP
  // ============================================================
  Widget _buildStep(BuildContext context, GrandMockProvider provider) {
    switch (provider.currentStep) {
      case 0:
        return _pdfStep(context, provider);
      case 1:
        return _detailsStep(context, provider);
      case 2:
        return _previewStep(context, provider);
      default:
        return const SizedBox();
    }
  }

  // ============================================================
  // TOP HEADER & TEST TYPE SELECTOR
  // ============================================================
  Widget _buildTopHeader(BuildContext context, GrandMockProvider provider) {
    return Container(
      width: double.infinity,
      color: Theme.of(context).cardColor,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Radio buttons right above "Grand Mock Test Builder" header
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildRadioOption(
                label: 'Grand Mock Test',
                value: 'grand_mock',
                groupValue: provider.testType,
                onChanged: (val) {
                  if (val != null) provider.setTestType(val);
                },
              ),
              const SizedBox(width: 28),
              _buildRadioOption(
                label: 'Course Test',
                value: 'course_test',
                groupValue: provider.testType,
                onChanged: (val) {
                  if (val != null) provider.setTestType(val);
                },
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Builder Header (dynamically updates based on active radio selection)
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                provider.testType == 'course_test'
                    ? 'Course Test Builder'
                    : 'Grand Mock Test Builder',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontWeight: FontWeight.bold,
                  fontSize: 28,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(width: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: provider.testType == 'course_test'
                      ? (Theme.of(context).brightness == Brightness.dark ? const Color(0xFF5F0515) : const Color.fromARGB(255, 223, 144, 158))
                      : primaryBlue.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: provider.testType == 'course_test'
                        ? const Color(0xFF3B82F6).withValues(alpha: 0.3)
                        : primaryBlue.withValues(alpha: 0.2),
                  ),
                ),
                child: Text(
                  provider.testTypeDisplayName,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: provider.testType == 'course_test'
                        ? (Theme.of(context).brightness == Brightness.dark ? const Color(0xFF93C5FD) : const Color(0xFF1D4ED8))
                        : (Theme.of(context).brightness == Brightness.dark ? const Color(0xFFFCA5A5) : primaryBlue),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRadioOption({
    required String label,
    required String value,
    required String groupValue,
    required ValueChanged<String?> onChanged,
  }) {
    final bool isSelected = value == groupValue;
    return Builder(
      builder: (context) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return InkWell(
          onTap: () => onChanged(value),
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected ? primaryBlue : (isDark ? const Color(0xFF64748B) : const Color(0xFF9CA3AF)),
                      width: 2,
                    ),
                  ),
                  child: isSelected
                      ? Center(
                          child: Container(
                            width: 9,
                            height: 9,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: primaryBlue,
                            ),
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: TextStyle(
                    color: isSelected
                        ? Theme.of(context).colorScheme.onSurface
                        : (Theme.of(context).textTheme.bodyMedium?.color?.withValues(alpha: 0.7) ?? secondaryText),
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ============================================================
  // STEP INDICATOR
  // ============================================================
  Widget _stepIndicator(BuildContext context, int currentStep, GrandMockProvider provider) {
    const List<String> steps = [
      'Upload File',
      'Exam Details',
      'MCQ Preview & Edit',
    ];
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: double.infinity,
      color: Theme.of(context).cardColor,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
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
                  // Allow tapping to previous completed steps or if questions exist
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
                        color: active ? primaryBlue : (isDark ? const Color(0xFF262C36) : const Color(0xFFF1F5F9)),
                        border: isCurrent
                            ? Border.all(
                                color: primaryBlue.withValues(alpha: 0.3),
                                width: 4,
                              )
                            : null,
                      ),
                      child: Text(
                        '${index + 1}.',
                        style: TextStyle(
                          color: active ? Colors.white : (Theme.of(context).textTheme.bodyMedium?.color?.withValues(alpha: 0.7) ?? secondaryText),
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
                            : (Theme.of(context).textTheme.bodyMedium?.color?.withValues(alpha: 0.7) ?? secondaryText),
                        fontWeight: isCurrent
                            ? FontWeight.w700
                            : (active ? FontWeight.w600 : FontWeight.w400),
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
    );
  }

  // ============================================================
  // STEP 1: PDF UPLOAD & EXTRACTION
  // ============================================================
  Widget _pdfStep(BuildContext context, GrandMockProvider provider) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 20),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(36),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Theme.of(context).dividerColor),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF3B181E) : lightBlue,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.picture_as_pdf_rounded,
                        size: 44,
                        color: primaryBlue,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Upload Question Paper (PDF, Image, Spreadsheet)',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Upload a PDF, Image (PNG, JPG, WEBP), or Spreadsheet (CSV, XLSX, XLS) to automatically extract MCQs.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Theme.of(context).textTheme.bodyMedium?.color?.withValues(alpha: 0.7),
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Display selected file info if available
                    if (provider.selectedPdf != null) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF262C36) : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Theme.of(context).dividerColor),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.insert_drive_file,
                              color: primaryBlue,
                              size: 28,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    provider.selectedPdf!.name,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: Theme.of(context).colorScheme.onSurface,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    '${(provider.selectedPdf!.size / 1024).toStringAsFixed(1)} KB',
                                    style: TextStyle(
                                      color: Theme.of(context).textTheme.bodyMedium?.color?.withValues(alpha: 0.7),
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: Icon(
                                Icons.close,
                                color: Theme.of(context).textTheme.bodyMedium?.color?.withValues(alpha: 0.7),
                                size: 20,
                              ),
                              onPressed: provider.isParsing
                                  ? null
                                  : provider.clearPdf,
                              tooltip: 'Remove file',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                    ],

                    // Pick File Button
                    ElevatedButton.icon(
                      onPressed: provider.isParsing
                          ? null
                          : () async {
                              try {
                                final result = await FilePicker.platform.pickFiles(
                                  type: FileType.custom,
                                  allowedExtensions: const [
                                    'pdf',
                                    'png',
                                    'jpg',
                                    'jpeg',
                                    'webp',
                                    'csv',
                                    'xlsx',
                                    'xls',
                                  ],
                                  allowMultiple: false,
                                  withData: true, // Required for Web & in-memory bytes
                                );

                                if (result == null || result.files.isEmpty) {
                                  return;
                                }

                                final file = result.files.single;

                                // Validate file size (50 MB limit)
                                const int maxSizeBytes = 50 * 1024 * 1024;
                                if (file.size > maxSizeBytes) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Selected file exceeds the 50 MB limit.',
                                        ),
                                        backgroundColor: dangerRed,
                                      ),
                                    );
                                  }
                                  return;
                                }

                                // Validate filename extension
                                const allowedExtensions = [
                                  'pdf',
                                  'png',
                                  'jpg',
                                  'jpeg',
                                  'webp',
                                  'csv',
                                  'xlsx',
                                  'xls',
                                ];
                                final ext = file.extension?.toLowerCase() ??
                                    (file.name.contains('.')
                                        ? file.name.split('.').last.toLowerCase()
                                        : '');

                                if (!allowedExtensions.contains(ext)) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Unsupported file format: .$ext. Allowed formats: PDF, Images (PNG, JPG, WEBP), Spreadsheets (CSV, XLSX, XLS).',
                                        ),
                                        backgroundColor: dangerRed,
                                      ),
                                    );
                                  }
                                  return;
                                }

                                provider.setPdf(file);
                              } catch (e) {
                                debugPrint('Error selecting file: $e');
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'File selection failed: $e',
                                      ),
                                      backgroundColor: dangerRed,
                                    ),
                                  );
                                }
                              }
                            },
                      icon: const Icon(Icons.file_upload_outlined),
                      label: Text(
                        provider.selectedPdf == null
                            ? 'Choose Question File'
                            : 'Change Question File',
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryBlue,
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
                    ),
                  ],
                ),
              ),

              // Error display if extraction previously failed
              if (provider.lastExtractionError != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFFECACA)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.error_outline,
                        color: dangerRed,
                        size: 22,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Extraction Error',
                              style: TextStyle(
                                color: dangerRed,
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              provider.lastExtractionError!,
                              style: const TextStyle(
                                color: Color(0xFF991B1B),
                                fontSize: 15,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 24),

              // Bottom Action Bar
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (provider.isParsing) ...[
                    const CircularProgressIndicator(color: primaryBlue),
                    const SizedBox(width: 16),
                    const Text(
                      'Extracting MCQs from File...',
                      style: TextStyle(
                        color: primaryBlue,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ] else ...[
                    _primaryButton(
                      text: 'Extract MCQs & Continue',
                      icon: Icons.arrow_forward_rounded,
                      onPressed: () async {
                        if (provider.selectedPdf == null) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Please select a file first.'),
                              backgroundColor: dangerRed,
                            ),
                          );
                          return;
                        }

                        try {
                          await provider.extractQuestionsFromPdf();
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Successfully extracted ${provider.questions.length} questions!',
                                ),
                                backgroundColor: successGreen,
                              ),
                            );
                            provider.nextStep();
                          }
                        } catch (e) {
                          final cleanError = e.toString().replaceFirst(
                            'Exception: ',
                            '',
                          );
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Extraction Failed: $cleanError'),
                                backgroundColor: dangerRed,
                                duration: const Duration(seconds: 5),
                              ),
                            );
                          }
                        }
                      },
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // STEP 2: EXAM DETAILS
  // ============================================================
  Widget _detailsStep(BuildContext context, GrandMockProvider provider) {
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
                      color: darkText,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: provider.testType == 'course_test'
                            ? const Color(0xFFEFF6FF)
                            : lightBlue,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: provider.testType == 'course_test'
                              ? const Color(0xFF3B82F6).withValues(alpha: 0.3)
                              : primaryBlue.withValues(alpha: 0.2),
                        ),
                      ),
                      child: Text(
                        provider.testTypeDisplayName,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: provider.testType == 'course_test'
                              ? const Color(0xFF1D4ED8)
                              : primaryBlue,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'Configure test parameters and metadata before reviewing questions.',
                style: TextStyle(color: secondaryText, fontSize: 16),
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
                      color: Colors.black.withValues(alpha: Theme.of(context).brightness == Brightness.dark ? 0.2 : 0.02),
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
                        _input(
                          label: 'Exam Title',
                          hintText: 'e.g. Materia Medica Grand Mock Exam 2026',
                          initialValue: provider.title,
                          onChanged: provider.setTitle,
                        ),
                        const SizedBox(height: 18),
                        if (isCompact) ...[
                          _input(
                            label: 'Marks per Question',
                            initialValue: provider.marksPerQuestion.toString(),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            onChanged: (val) {
                              provider.setMarks(double.tryParse(val) ?? 1.0);
                            },
                          ),
                          const SizedBox(height: 18),
                          _input(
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
                            label: 'Duration (Minutes)',
                            initialValue: provider.durationMinutes.toString(),
                            keyboardType: TextInputType.number,
                            onChanged: (val) {
                              provider.setDuration(int.tryParse(val) ?? 60);
                            },
                          ),
                          const SizedBox(height: 18),
                          _input(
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
                                  label: 'Marks per Question',
                                  initialValue: provider.marksPerQuestion
                                      .toString(),
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  onChanged: (val) {
                                    provider.setMarks(
                                      double.tryParse(val) ?? 1.0,
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: _input(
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
                                  label: 'Duration (Minutes)',
                                  initialValue: provider.durationMinutes
                                      .toString(),
                                  keyboardType: TextInputType.number,
                                  onChanged: (val) {
                                    provider.setDuration(
                                      int.tryParse(val) ?? 60,
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: _input(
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

                  final nextBtn = _primaryButton(
                    text: 'Preview & Edit MCQs',
                    icon: Icons.arrow_forward_rounded,
                    onPressed: () {
                      if (provider.title.trim().isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Please enter an exam title.'),
                            backgroundColor: dangerRed,
                          ),
                        );
                        return;
                      }
                      provider.nextStep();
                    },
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

  // ============================================================
  // STEP 3: MCQ PREVIEW & EDIT
  // ============================================================
  Widget _previewStep(BuildContext context, GrandMockProvider provider) {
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
                                  color: darkText,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: provider.testType == 'course_test'
                                    ? const Color(0xFFEFF6FF)
                                    : lightBlue,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: provider.testType == 'course_test'
                                      ? const Color(0xFF3B82F6).withValues(alpha: 0.3)
                                      : primaryBlue.withValues(alpha: 0.2),
                                ),
                              ),
                              child: Text(
                                provider.testTypeDisplayName,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: provider.testType == 'course_test'
                                      ? const Color(0xFF1D4ED8)
                                      : primaryBlue,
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
                                color: secondaryText,
                                fontSize: 15,
                              ),
                            ),
                            const Text(
                              '•',
                              style: TextStyle(color: secondaryText),
                            ),
                            Text(
                              '${provider.marksPerQuestion} mark/question',
                              style: const TextStyle(
                                color: secondaryText,
                                fontSize: 15,
                              ),
                            ),
                            if (provider.negativeMarks.abs() > 0) ...[
                              const Text(
                                '•',
                                style: TextStyle(color: secondaryText),
                              ),
                              Text(
                                '-${provider.negativeMarks.abs()} negative/wrong',
                                style: const TextStyle(
                                  color: dangerRed,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                            const Text(
                              '•',
                              style: TextStyle(color: secondaryText),
                            ),
                            Text(
                              '${provider.questions.length} total questions',
                              style: const TextStyle(
                                color: secondaryText,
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
            const Divider(height: 1, color: borderColor),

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
                            color: secondaryText,
                          ),
                          SizedBox(height: 16),
                          Text(
                            'No MCQ questions found.',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: darkText,
                            ),
                          ),
                          SizedBox(height: 8),
                          Text(
                            'You can add questions manually or re-upload a file.',
                            style: TextStyle(
                              color: secondaryText,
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
                        return _questionPreviewCard(
                          context,
                          index,
                          provider.questions[index],
                          provider,
                        );
                      },
                    ),
            ),

            // Bottom Publish Action Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                border: Border(top: BorderSide(color: Theme.of(context).dividerColor)),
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
                            CircularProgressIndicator(color: primaryBlue),
                            SizedBox(width: 14),
                            Text(
                              'Publishing Exam...',
                              style: TextStyle(
                                color: primaryBlue,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        )
                      : _primaryButton(
                          text: 'Publish ${provider.testTypeDisplayName}',
                          icon: Icons.check_circle_outline,
                          onPressed: () async {
                            if (provider.title.trim().isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Please provide an exam title.',
                                  ),
                                  backgroundColor: dangerRed,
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
                                  backgroundColor: dangerRed,
                                ),
                              );
                              return;
                            }

                            try {
                              await provider.publishMockExam();
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      '${provider.testTypeDisplayName} published successfully!',
                                    ),
                                    backgroundColor: successGreen,
                                  ),
                                );
                              }
                            } catch (e) {
                              final cleanError = e.toString().replaceFirst(
                                'Exception: ',
                                '',
                              );
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Failed to publish: $cleanError',
                                    ),
                                    backgroundColor: dangerRed,
                                  ),
                                );
                              }
                            }
                          },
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

  // ============================================================
  // QUESTION PREVIEW CARD
  // ============================================================
  Widget _questionPreviewCard(
    BuildContext context,
    int index,
    AdminMCQQuestion question,
    GrandMockProvider provider,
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
          // Header: Question Number, Marks, Edit & Delete actions
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: isDark ? primaryBlue.withValues(alpha: 0.2) : lightBlue,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Q${index + 1}',
                  style: const TextStyle(
                    color: primaryBlue,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '${question.marks} ${question.marks == 1.0 ? 'Mark' : 'Marks'}',
                style: TextStyle(
                  color: theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.7) ?? secondaryText,
                  fontSize: 15,
                ),
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 18,
                  color: dangerRed,
                ),
                onPressed: () => _confirmDelete(context, provider, index),
                tooltip: 'Delete Question',
              ),
            ],
          ),
          const SizedBox(height: 12),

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
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: isCorrect
                    ? (isDark ? primaryBlue.withValues(alpha: 0.2) : lightBlue)
                    : theme.cardColor,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isCorrect ? primaryBlue : theme.dividerColor,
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
                          ? primaryBlue
                          : (isDark
                              ? theme.scaffoldBackgroundColor
                              : const Color(0xFFF1F5F9)),
                    ),
                    child: Text(
                      String.fromCharCode(65 + optIdx),
                      style: TextStyle(
                        color: isCorrect
                            ? Colors.white
                            : (theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.8) ?? secondaryText),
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
                            ? (isDark ? const Color(0xFF90CAF9) : primaryBlue)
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
                        color: primaryBlue.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.check, color: primaryBlue, size: 14),
                          SizedBox(width: 4),
                          Text(
                            'Correct Answer',
                            style: TextStyle(
                              color: primaryBlue,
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
                            color: theme.colorScheme.onSurface.withValues(alpha: 0.8),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          question.explanation!,
                          style: TextStyle(
                            fontSize: 15,
                            color: theme.textTheme.bodyMedium?.color ?? const Color(0xFF334155),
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

  // ============================================================
  // DELETE CONFIRMATION
  // ============================================================
  void _confirmDelete(
    BuildContext context,
    GrandMockProvider provider,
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
                color: Theme.of(dialogCtx).textTheme.bodyMedium?.color?.withValues(alpha: 0.7) ?? secondaryText,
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
              backgroundColor: dangerRed,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // REUSABLE INPUT
  // ============================================================
  Widget _input({
    required String label,
    required String initialValue,
    required ValueChanged<String> onChanged,
    String? hintText,
    TextInputType? keyboardType,
  }) {
    return Builder(
      builder: (context) {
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
              borderSide: const BorderSide(color: primaryBlue, width: 1.5),
            ),
          ),
        );
      },
    );
  }

  // ============================================================
  // PRIMARY BUTTON
  // ============================================================
  Widget _primaryButton({
    required String text,
    required VoidCallback onPressed,
    IconData? icon,
  }) {
    return ElevatedButton.icon(
      onPressed: onPressed,
      icon: icon != null ? Icon(icon, size: 18) : const SizedBox.shrink(),
      label: Text(text, style: const TextStyle(fontWeight: FontWeight.w700)),
      style: ElevatedButton.styleFrom(
        backgroundColor: primaryBlue,
        foregroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}