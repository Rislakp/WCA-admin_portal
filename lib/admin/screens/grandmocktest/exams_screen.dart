import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:homeopathy/admin/screens/grandmocktest/provider/test_provider.dart';
import 'package:homeopathy/admin/screens/grandmocktest/widgets/structured_mcq_widgets.dart';
import 'package:homeopathy/models/course_model.dart';
import 'package:homeopathy/models/exam_detail_model.dart';
import 'package:homeopathy/services/course_api_service.dart';
import 'package:homeopathy/services/exam_api_service.dart';
import 'package:provider/provider.dart';

// Top-level theme color constants
const Color primaryBlue = Color(0xFF5F0515);
const Color accentRed = Color(0xFFBD851E);
const Color darkText = Color(0xFF111827);
const Color secondaryText = Color(0xFF4B5563);
const Color borderColor = Color(0xFFE5E7EB);
const Color background = Color(0xFFFFFFFF);
const Color lightBlue = Color(0xFFF9EAEB);
const Color successGreen = Color(0xFF10B981);
const Color dangerRed = Color(0xFFEF4444);

class GrandMockPage extends StatefulWidget {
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

  static Widget buildQuestionImageWidget({
    Uint8List? bytes,
    String? url,
    String? path,
    double? height,
    double width = double.infinity,
    BoxFit fit = BoxFit.cover,
  }) {
    return StructuredQuestionImage(
      bytes: bytes,
      url: url,
      path: path,
      height: height,
      width: width,
      fit: fit,
    );
  }

  @override
  State<GrandMockPage> createState() => _GrandMockPageState();
}

class _GrandMockPageState extends State<GrandMockPage> {
  final GlobalKey<_ManualQuestionBuilderState> _manualBuilderKey = GlobalKey();

  Future<void> _importStandaloneFile(
    BuildContext context,
    GrandMockProvider provider,
  ) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ExamApiService.allowedExtractionExtensions,
        withData: true,
      );
      if (result == null || result.files.isEmpty || !mounted) return;
      final file = result.files.single;
      final byteLength = file.bytes?.length ?? file.size;
      if (byteLength > ExamApiService.maxExtractionUploadBytes) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Selected file exceeds the 15 MB upload limit.'),
              backgroundColor: GrandMockPage.dangerRed,
            ),
          );
        }
        return;
      }
      final ext = ExamApiService.extractExtension(file);
      if (!ExamApiService.allowedExtractionExtensions.contains(ext)) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Unsupported file format: .$ext. Allowed formats: PDF, DOCX, Images (PNG, JPG, WEBP), Spreadsheets (CSV, XLSX, XLS), Text (.txt).',
              ),
              backgroundColor: GrandMockPage.dangerRed,
            ),
          );
        }
        return;
      }
      provider.setPdf(file);
      await provider.extractQuestionsFromPdf();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Successfully extracted ${provider.questions.length} question(s)!',
            ),
            backgroundColor: GrandMockPage.successGreen,
          ),
        );
        provider.setStep(0);
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Import failed: ${error.toString().replaceFirst('Exception: ', '')}',
            ),
            backgroundColor: GrandMockPage.dangerRed,
          ),
        );
      }
    }
  }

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
              _stepIndicator(
                context,
                provider.currentStep,
                provider,
                onImportFile: () {
                  if (_manualBuilderKey.currentState != null) {
                    _manualBuilderKey.currentState!.importFile();
                  } else {
                    _importStandaloneFile(context, provider);
                  }
                },
              ),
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
          Wrap(
            spacing: 28,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _buildRadioOption(
                label: 'Grand Mock Test',
                value: 'grand_mock',
                groupValue: provider.testType,
                onChanged: (val) {
                  if (val != null) provider.setTestType(val);
                },
              ),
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
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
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
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? const Color(0xFF5F0515)
                      : primaryBlue.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: primaryBlue.withValues(alpha: 0.2)),
                ),
                child: Text(
                  provider.testTypeDisplayName,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).brightness == Brightness.dark
                        ? const Color(0xFFFCA5A5)
                        : primaryBlue,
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
                      color: isSelected
                          ? primaryBlue
                          : (isDark
                                ? const Color(0xFF64748B)
                                : const Color(0xFF9CA3AF)),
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
                        : (Theme.of(context).textTheme.bodyMedium?.color
                                  ?.withValues(alpha: 0.7) ??
                              secondaryText),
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
  Widget _stepIndicator(
    BuildContext context,
    int currentStep,
    GrandMockProvider provider, {
    VoidCallback? onImportFile,
  }) {
    const List<String> steps = [
      'Upload File',
      'Exam Details',
      'MCQ Preview & Edit',
    ];
    final isDark = Theme.of(context).brightness == Brightness.dark;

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
                        // Allow navigating across steps whenever questions exist or moving back
                        if (index <= currentStep ||
                            provider.questions.isNotEmpty) {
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
                                  ? GrandMockPage.primaryBlue
                                  : (isDark
                                        ? const Color(0xFF262C36)
                                        : const Color(0xFFF1F5F9)),
                              border: isCurrent
                                  ? Border.all(
                                      color: GrandMockPage.primaryBlue
                                          .withValues(alpha: 0.3),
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
                                          GrandMockPage.secondaryText),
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
                                        GrandMockPage.secondaryText),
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
                        color: GrandMockPage.primaryBlue,
                      ),
                    )
                  : const Icon(Icons.upload_file_outlined, size: 18),
              label: Text(provider.isParsing ? 'Importing...' : 'Import File'),
              style: OutlinedButton.styleFrom(
                foregroundColor: GrandMockPage.primaryBlue,
                side: const BorderSide(
                  color: GrandMockPage.primaryBlue,
                  width: 1.5,
                ),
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

  // ============================================================
  // STEP 1: PDF UPLOAD & EXTRACTION
  // ============================================================
  Widget _pdfStep(BuildContext context, GrandMockProvider provider) {
    return _ManualQuestionBuilder(
      key: _manualBuilderKey,
      provider: provider,
      onContinue: provider.nextStep,
    );
  }

  // Kept as the file-only import surface for the manual builder's import action.
  // ============================================================
  // FILE UPLOAD & EXTRACTION
  // ============================================================
  // ignore: unused_element
  Widget _fileUploadStep(BuildContext context, GrandMockProvider provider) {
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
                      color: Colors.black.withValues(
                        alpha: isDark ? 0.2 : 0.03,
                      ),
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
                      'Upload Question Paper (PDF, DOCX, Image, Spreadsheet, Text)',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Upload a PDF, DOCX, Image (PNG, JPG, WEBP), Spreadsheet (CSV, XLSX, XLS), or Text (.txt) up to 15 MB to automatically extract MCQs.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Theme.of(
                          context,
                        ).textTheme.bodyMedium?.color?.withValues(alpha: 0.7),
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
                          color: isDark
                              ? const Color(0xFF262C36)
                              : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Theme.of(context).dividerColor,
                          ),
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
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onSurface,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    '${(provider.selectedPdf!.size / 1024).toStringAsFixed(1)} KB',
                                    style: TextStyle(
                                      color: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.color
                                          ?.withValues(alpha: 0.7),
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: Icon(
                                Icons.close,
                                color: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.color
                                    ?.withValues(alpha: 0.7),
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
                                  allowedExtensions:
                                      ExamApiService.allowedExtractionExtensions,
                                  allowMultiple: false,
                                  withData:
                                      true, // Required for Web & in-memory bytes
                                );

                                if (result == null || result.files.isEmpty) {
                                  return;
                                }

                                final file = result.files.single;

                                // Validate file size (15 MB limit)
                                final byteLength =
                                    file.bytes?.length ?? file.size;
                                if (byteLength >
                                    ExamApiService.maxExtractionUploadBytes) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Selected file exceeds the 15 MB upload limit.',
                                        ),
                                        backgroundColor: dangerRed,
                                      ),
                                    );
                                  }
                                  return;
                                }

                                // Validate filename extension
                                final ext = ExamApiService.extractExtension(
                                  file,
                                );

                                if (!ExamApiService.allowedExtractionExtensions
                                    .contains(ext)) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Unsupported file format: .$ext. Allowed formats: PDF, DOCX, Images (PNG, JPG, WEBP), Spreadsheets (CSV, XLSX, XLS), Text (.txt).',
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
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? const Color(0xFF5F0515)
                          : lightBlue,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: primaryBlue.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Text(
                      provider.testTypeDisplayName,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Theme.of(context).brightness == Brightness.dark
                            ? const Color(0xFFFCA5A5)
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
                      color: Colors.black.withValues(
                        alpha: Theme.of(context).brightness == Brightness.dark
                            ? 0.2
                            : 0.02,
                      ),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final bool isCompact = constraints.maxWidth < 450;
                    final statusField = DropdownButtonFormField<String>(
                      initialValue: provider.status == 'Draft'
                          ? 'Draft'
                          : 'Published',
                      items: const [
                        DropdownMenuItem(value: 'Draft', child: Text('Draft')),
                        DropdownMenuItem(
                          value: 'Published',
                          child: Text('Published'),
                        ),
                      ],
                      onChanged: provider.isPublishing
                          ? null
                          : (value) {
                              if (value != null) provider.setStatus(value);
                            },
                      decoration: InputDecoration(
                        labelText: 'Status',
                        filled: true,
                        fillColor: Theme.of(context).cardColor,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                            color: Theme.of(context).dividerColor,
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                            color: Theme.of(context).dividerColor,
                          ),
                        ),
                        focusedBorder: const OutlineInputBorder(
                          borderRadius: BorderRadius.all(Radius.circular(12)),
                          borderSide: BorderSide(
                            color: primaryBlue,
                            width: 1.5,
                          ),
                        ),
                      ),
                    );
                    return Column(
                      children: [
                        if (provider.testType == 'course_test') ...[
                          _CourseAndModuleDropdowns(provider: provider),
                          const SizedBox(height: 18),
                        ],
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
                          const SizedBox(height: 18),
                          statusField,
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
                              const SizedBox(width: 16),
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
                            ],
                          ),
                          const SizedBox(height: 18),
                          Row(
                            children: [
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
                              const SizedBox(width: 16),
                              Expanded(child: statusField),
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
                      if ((provider.testType == 'course_test' ||
                              provider.testType == 'Course Test') &&
                          provider.selectedCourseIds.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Please select a course for this Course Test.',
                            ),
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

                  return SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      runSpacing: 12,
                      children: [backBtn, nextBtn],
                    ),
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
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    Theme.of(context).brightness ==
                                        Brightness.dark
                                    ? const Color(0xFF5F0515)
                                    : lightBlue,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: primaryBlue.withValues(alpha: 0.2),
                                ),
                              ),
                              child: Text(
                                provider.testTypeDisplayName,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color:
                                      Theme.of(context).brightness ==
                                          Brightness.dark
                                      ? const Color(0xFFFCA5A5)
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

            if (provider.extractionSummary != null ||
                provider.pendingReviewCount > 0)
              _buildExtractionBanner(context, provider),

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

                  final saveStatus = provider.status;
                  final saveType = provider.testTypeDisplayName;
                  final publishBtn = provider.isPublishing
                      ? const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(color: primaryBlue),
                            SizedBox(width: 14),
                            Text(
                              'Saving Exam...',
                              style: TextStyle(
                                color: primaryBlue,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        )
                      : _primaryButton(
                          text: saveStatus == 'Draft'
                              ? 'Save Draft'
                              : 'Publish $saveType',
                          icon: saveStatus == 'Draft'
                              ? Icons.save_outlined
                              : Icons.check_circle_outline,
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
                            if ((provider.testType == 'course_test' ||
                                    provider.testType == 'Course Test') &&
                                provider.selectedCourseIds.isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Please select a valid course for this Course Test before publishing.',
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
                            final blockingIssues = provider
                                .getBlockingPublishIssues();
                            if (blockingIssues.isNotEmpty) {
                              await showDialog<void>(
                                context: context,
                                builder: (dialogCtx) => AlertDialog(
                                  title: const Text(
                                    'Review Required Before Publishing',
                                  ),
                                  content: SizedBox(
                                    width: 520,
                                    child: SingleChildScrollView(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${blockingIssues.length} question(s) must be validated and explicitly approved before saving/publishing:',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const SizedBox(height: 10),
                                          for (final issue in blockingIssues)
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                bottom: 6,
                                              ),
                                              child: Text(
                                                '• $issue',
                                                style: const TextStyle(
                                                  fontSize: 13.5,
                                                  color: dangerRed,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  actions: [
                                    ElevatedButton(
                                      onPressed: () =>
                                          Navigator.of(dialogCtx).pop(),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: primaryBlue,
                                        foregroundColor: Colors.white,
                                      ),
                                      child: const Text('Review Questions'),
                                    ),
                                  ],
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
                                      saveStatus == 'Draft'
                                          ? '$saveType saved as Draft.'
                                          : '$saveType published successfully!',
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

                  return SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      runSpacing: 12,
                      children: [backBtn, publishBtn],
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

  Widget _buildExtractionBanner(
    BuildContext context,
    GrandMockProvider provider,
  ) {
    final summary = provider.extractionSummary;
    final pendingCount = provider.pendingReviewCount;
    final hasPending = pendingCount > 0;
    final docType = summary?['documentType']?.toString() ?? 'paper';
    final totalPages = summary?['totalPages'] ?? 1;
    final ignoredNoise = summary?['ignoredNoiseBlocks'] ?? 0;
    final rawBreakdown = summary?['questionTypesBreakdown'];
    final String detectedFormatsText = rawBreakdown is Map && rawBreakdown.isNotEmpty
        ? rawBreakdown.entries
              .map(
                (e) =>
                    '${questionTypeDisplayLabel(e.key.toString())} (${e.value})',
              )
              .join(', ')
        : '';

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(20, 12, 20, 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: hasPending
            ? const Color(0xFFFFFBEB)
            : const Color(0xFFECFDF5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: hasPending
              ? const Color(0xFFF59E0B)
              : const Color(0xFF10B981),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                hasPending
                    ? Icons.warning_amber_rounded
                    : Icons.check_circle_outline_rounded,
                size: 18,
                color: hasPending
                    ? const Color(0xFFB45309)
                    : const Color(0xFF047857),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  summary != null
                      ? 'Extracted ${provider.questions.length} question(s) from $docType ($totalPages page(s), $ignoredNoise noise section(s) ignored)${hasPending ? ' • $pendingCount flagged for review' : ''}'
                      : '$pendingCount question(s) need review before publishing',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: hasPending
                        ? const Color(0xFF92400E)
                        : const Color(0xFF065F46),
                  ),
                ),
              ),
            ],
          ),
          if (detectedFormatsText.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Auto-detected formats: $detectedFormatsText',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: hasPending
                    ? const Color(0xFF92400E)
                    : const Color(0xFF065F46),
              ),
            ),
          ],
          if (provider.extractionWarnings.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              provider.extractionWarnings.join(' '),
              style: const TextStyle(fontSize: 12, color: Color(0xFF92400E)),
            ),
          ],
        ],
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
    final errors = question.validationErrors;
    final bool needsAttention =
        question.needsReview || !question.approved || errors.isNotEmpty;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: needsAttention
              ? const Color(0xFFF59E0B)
              : theme.dividerColor,
          width: needsAttention ? 1.5 : 1.0,
        ),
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
          // Header: Question Number, Type, Review & Metadata Badges, Edit & Delete actions
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? primaryBlue.withValues(alpha: 0.2)
                            : lightBlue,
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
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: theme.scaffoldBackgroundColor,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: theme.dividerColor),
                      ),
                      child: Text(
                        questionTypeDisplayLabel(question.questionType),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      '${question.marks} ${question.marks == 1.0 ? 'Mark' : 'Marks'}',
                      style: TextStyle(
                        color:
                            theme.textTheme.bodyMedium?.color?.withValues(
                              alpha: 0.7,
                            ) ??
                            secondaryText,
                        fontSize: 14,
                      ),
                    ),
                    if (question.questionNumber != null)
                      _metaBadge('Paper Q#${question.questionNumber}'),
                    if (question.sourceQuestionId != null &&
                        question.sourceQuestionId!.trim().isNotEmpty)
                      _metaBadge('ID: ${question.sourceQuestionId}'),
                    if (question.topic != null &&
                        question.topic!.trim().isNotEmpty)
                      _metaBadge('Topic: ${question.topic}'),
                    if (question.subject != null &&
                        question.subject!.trim().isNotEmpty)
                      _metaBadge(question.subject!),
                    if (question.chapter != null &&
                        question.chapter!.trim().isNotEmpty)
                      _metaBadge('Ch: ${question.chapter}'),
                    if (question.extractionConfidence != null)
                      _metaBadge(
                        'Confidence: ${(question.extractionConfidence! * 100).clamp(0, 100).round()}%',
                      ),
                    if (question.approvalInvalidated)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEE2E2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'Re-Review Required (Edited)',
                          style: TextStyle(
                            color: dangerRed,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      )
                    else if (question.needsReview || errors.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          question.reviewReasons.isNotEmpty
                              ? 'Needs Review: ${question.reviewReasons.join(', ')}'
                              : 'Needs Review: ${errors.join(', ')}',
                          style: const TextStyle(
                            color: Color(0xFFB45309),
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      )
                    else if (!question.approved)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFEDD5),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'Pending Approval',
                          style: TextStyle(
                            color: Color(0xFF9A3412),
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      )
                    else ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFD1FAE5),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'Approved',
                          style: TextStyle(
                            color: Color(0xFF065F46),
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      if (question.hasServerRecordedApproval)
                        _metaBadge(
                          'Verified by ${question.reviewedBy}',
                        )
                      else if (question.isTrackedExtracted)
                        _metaBadge('Pending Server Review'),
                    ],
                  ],
                ),
              ),
              IconButton(
                icon: Icon(
                  question.approved
                      ? Icons.verified_rounded
                      : Icons.verified_outlined,
                  size: 18,
                  color: question.approved
                      ? const Color(0xFF059669)
                      : secondaryText,
                ),
                onPressed: () async {
                  if (!question.approved && !question.isReadyToApprove) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Fix before approving Q${index + 1}: ${errors.join(', ')}',
                        ),
                        backgroundColor: dangerRed,
                      ),
                    );
                    _showEditQuestionDialog(
                      context,
                      index,
                      question,
                      provider,
                    );
                    return;
                  }
                  try {
                    await provider.submitQuestionReview(index);
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            e.toString().replaceFirst('Exception: ', ''),
                          ),
                          backgroundColor: dangerRed,
                        ),
                      );
                    }
                  }
                },
                tooltip: question.approved
                    ? 'Approved (click to unapprove)'
                    : 'Approve Question',
              ),
              IconButton(
                icon: const Icon(
                  Icons.edit_outlined,
                  size: 18,
                  color: primaryBlue,
                ),
                onPressed: () =>
                    _showEditQuestionDialog(context, index, question, provider),
                tooltip: 'Edit Question',
              ),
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

          if (question.approvalInvalidated ||
              question.reviewReasons.isNotEmpty ||
              question.uncertainFields.isNotEmpty ||
              errors.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFCD34D)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (question.approvalInvalidated)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 2),
                      child: Text(
                        'Re-review required: substantive question content was modified after previous approval.',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: dangerRed,
                        ),
                      ),
                    ),
                  if (question.reviewReasons.isNotEmpty)
                    Text(
                      'Review Reasons: ${question.reviewReasons.join(', ')}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF92400E),
                      ),
                    ),
                  if (question.uncertainFields.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        'Uncertain Fields: ${question.uncertainFields.join(', ')}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFFB45309),
                        ),
                      ),
                    ),
                  if (errors.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        'Required Fixes: ${errors.join(', ')}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: dangerRed,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),

          if (question.imageBytes != null ||
              (question.imageUrl != null &&
                  question.imageUrl!.trim().isNotEmpty) ||
              (!kIsWeb &&
                  question.imagePath != null &&
                  question.imagePath!.trim().isNotEmpty)) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Container(
                height: 220,
                width: double.infinity,
                color: Colors.white,
                alignment: Alignment.center,
                child: GrandMockPage.buildQuestionImageWidget(
                  bytes: question.imageBytes,
                  url: question.imageUrl,
                  height: 220,
                  width: double.infinity,
                  fit: BoxFit.contain,
                ),
              ),
            ),
              child: GrandMockPage.buildQuestionImageWidget(
                bytes: question.imageBytes,
                url: question.imageUrl,
                path: question.imagePath,
                height: 220,
                width: double.infinity,
                fit: BoxFit.contain,
              ),
            ),
            if (question.imageCaption != null &&
                question.imageCaption!.trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                question.imageCaption!,
                style: TextStyle(
                  fontSize: 13,
                  fontStyle: FontStyle.italic,
                  color: secondaryText,
                ),
              ),
            ],
            const SizedBox(height: 16),
          ] else if (question.imageCaption != null &&
              question.imageCaption!.trim().isNotEmpty) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1F242D) : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: borderColor),
              ),
              child: Text(
                'Image Caption: ${question.imageCaption!.trim()}',
                style: TextStyle(
                  fontSize: 13,
                  fontStyle: FontStyle.italic,
                  color: secondaryText,
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],

          // Question Text
          Text(
            question.question.trim().isNotEmpty
                ? question.question
                : '(Missing question text — click Edit Question)',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: question.question.trim().isNotEmpty
                  ? theme.colorScheme.onSurface
                  : dangerRed,
              height: 1.4,
            ),
          ),
          StructuredQuestionContent(
            questionType: question.questionType,
            questionData: question.questionData,
            passage: question.passage,
            tableData: question.tableData,
            optionImages: question.optionImages,
            accentColor: primaryBlue,
            borderColor: borderColor,
          ),
          const SizedBox(height: 16),

          // Options A, B, C, D (tappable to set correct answer without auto-approving)
          ...question.options.asMap().entries.map((entry) {
            final int optIdx = entry.key;
            final String optText = entry.value;
            final bool isCorrect =
                question.correctAnswer != null &&
                optIdx == question.correctAnswer;

            return InkWell(
              onTap: () => provider.selectQuestionAnswer(index, optIdx),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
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
                        question.displayLabelAt(optIdx),
                        style: TextStyle(
                          color: isCorrect
                              ? Colors.white
                              : (theme.textTheme.bodyMedium?.color?.withValues(
                                      alpha: 0.8,
                                    ) ??
                                    secondaryText),
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        optText.isNotEmpty ? optText : '— (Missing option)',
                        style: TextStyle(
                          color: optText.isEmpty
                              ? dangerRed
                              : isCorrect
                              ? (isDark
                                    ? const Color(0xFF90CAF9)
                                    : primaryBlue)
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

  Widget _metaBadge(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: Color(0xFF475569),
        ),
      ),
    );
  }

  Future<void> _showEditQuestionDialog(
    BuildContext context,
    int index,
    AdminMCQQuestion question,
    GrandMockProvider provider,
  ) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => _EditQuestionDialog(
        index: index,
        question: question,
        onSave: (updated) => provider.updateQuestion(index, updated),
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
                color:
                    Theme.of(
                      dialogCtx,
                    ).textTheme.bodyMedium?.color?.withValues(alpha: 0.7) ??
                    secondaryText,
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

class _ManualQuestionBuilder extends StatefulWidget {
  final GrandMockProvider provider;
  final VoidCallback onContinue;

  const _ManualQuestionBuilder({
    super.key,
    required this.provider,
    required this.onContinue,
  });

  @override
  State<_ManualQuestionBuilder> createState() => _ManualQuestionBuilderState();
}

class _ManualQuestionBuilderState extends State<_ManualQuestionBuilder> {
  final List<_ManualQuestionDraft> _drafts = [];
  final ScrollController _editorScrollController = ScrollController();
  bool _isImporting = false;
  late int _syncedQuestionsRevision;

  GrandMockProvider get provider => widget.provider;

  @override
  void initState() {
    super.initState();
    _syncedQuestionsRevision = provider.questionsRevision;
    provider.addListener(_handleProviderChanged);
    if (provider.questions.isNotEmpty) {
      _drafts.addAll(provider.questions.map(_ManualQuestionDraft.fromQuestion));
    } else {
      _drafts.add(_ManualQuestionDraft());
    }
  }

  void _handleProviderChanged() {
    if (!mounted) return;
    if (provider.questionsRevision == _syncedQuestionsRevision) return;
    _syncedQuestionsRevision = provider.questionsRevision;
    for (final draft in _drafts) {
      draft.dispose();
    }
    setState(() {
      _drafts.clear();
      if (provider.questions.isNotEmpty) {
        _drafts.addAll(provider.questions.map(_ManualQuestionDraft.fromQuestion));
      } else {
        _drafts.add(_ManualQuestionDraft());
      }
    });
  }

  @override
  void dispose() {
    provider.removeListener(_handleProviderChanged);
    _editorScrollController.dispose();
    for (final draft in _drafts) {
      draft.dispose();
    }
    super.dispose();
  }

  void _addQuestion() {
    setState(() => _drafts.add(_ManualQuestionDraft()));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_editorScrollController.hasClients) {
        _editorScrollController.animateTo(
          _editorScrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _removeQuestion(int index) {
    if (_drafts.length == 1) {
      _drafts.first.clear();
      setState(() {});
      return;
    }
    final removed = _drafts.removeAt(index);
    removed.dispose();
    setState(() {});
  }

  Future<void> importFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ExamApiService.allowedExtractionExtensions,
        withData: true,
      );
      if (result == null || result.files.isEmpty || !mounted) return;
      final file = result.files.single;
      final byteLength = file.bytes?.length ?? file.size;
      if (byteLength > ExamApiService.maxExtractionUploadBytes) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Selected file exceeds the 15 MB upload limit.'),
              backgroundColor: GrandMockPage.dangerRed,
            ),
          );
        }
        return;
      }
      final ext = ExamApiService.extractExtension(file);
      if (!ExamApiService.allowedExtractionExtensions.contains(ext)) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Unsupported file format: .$ext. Allowed formats: PDF, DOCX, Images (PNG, JPG, WEBP), Spreadsheets (CSV, XLSX, XLS), Text (.txt).',
              ),
              backgroundColor: GrandMockPage.dangerRed,
            ),
          );
        }
        return;
      }

      provider.setPdf(file);
      setState(() => _isImporting = true);
      await provider.extractQuestionsFromPdf();
      if (!mounted) return;
      for (final draft in _drafts) {
        draft.dispose();
      }
      setState(() {
        _syncedQuestionsRevision = provider.questionsRevision;
        _drafts
          ..clear()
          ..addAll(provider.questions.map(_ManualQuestionDraft.fromQuestion));
      });
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Successfully extracted ${provider.questions.length} question(s)!',
            ),
            backgroundColor: GrandMockPage.successGreen,
          ),
        );
        provider.setStep(0);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Import failed: ${error.toString().replaceFirst('Exception: ', '')}',
            ),
            backgroundColor: GrandMockPage.dangerRed,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isImporting = false);
    }
  }

  Future<void> _parseAndContinue() async {
    if (_isImporting) return;
    final questions = <AdminMCQQuestion>[];
    for (var index = 0; index < _drafts.length; index++) {
      final draft = _drafts[index];
      final questionText = draft.questionController.text.trim();
      final options = draft.optionControllers
          .map((controller) => controller.text.trim())
          .toList();
      final isCompletelyBlank =
          questionText.isEmpty &&
          options.every((option) => option.isEmpty) &&
          draft.correctAnswer == null &&
          draft.image == null &&
          draft.imageBytes == null &&
          (draft.imageUrl == null || draft.imageUrl!.trim().isEmpty) &&
          draft.attachments.isEmpty &&
          draft.optionImages.isEmpty &&
          !draft.hasTable;
      if (_drafts.length == 1 && isCompletelyBlank) {
        if (provider.questions.isNotEmpty) {
          widget.onContinue();
          return;
        }
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Please add or import at least one question before continuing.',
            ),
            backgroundColor: GrandMockPage.dangerRed,
          ),
        );
        return;
      }

      questions.add(
        draft.toAdminMcq(
          marks: provider.marksPerQuestion,
          imageUrl: draft.imageUrl,
          imageBytes: draft.image?.bytes ?? draft.imageBytes,
          imagePath: kIsWeb ? null : (draft.image?.path ?? draft.imagePath),
        ),
      );
    }
    if (questions.isEmpty) return;
    provider.questions
      ..clear()
      ..addAll(questions);
    provider.setQuestionCount(questions.length);
    widget.onContinue();
  }

  void _clearAll() {
    for (final draft in _drafts) {
      draft.dispose();
    }
    setState(() {
      _drafts
        ..clear()
        ..add(_ManualQuestionDraft());
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Expanded(child: _buildEditor(context)),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          decoration: BoxDecoration(
            color: theme.cardColor,
            border: Border(top: BorderSide(color: theme.dividerColor)),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final clear = OutlinedButton.icon(
                onPressed: _clearAll,
                icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                label: const Text('Clear All'),
              );
              final continueButton = ElevatedButton.icon(
                onPressed: _isImporting ? null : _parseAndContinue,
                icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                label: const Text('Continue'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: GrandMockPage.primaryBlue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 14,
                  ),
                ),
              );
              if (constraints.maxWidth < 500) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [continueButton, const SizedBox(height: 10), clear],
                );
              }
              return SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 12,
                  children: [clear, continueButton],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // Builds only the question cards on screen (a long test has hundreds of text
  // fields). Each card is its own widget, so typing or changing one question
  // never rebuilds the others.
  Widget _buildEditor(BuildContext context) {
    return ListView.builder(
      controller: _editorScrollController,
      padding: const EdgeInsets.fromLTRB(24, 22, 24, 24),
      itemCount: _drafts.length + 1,
      itemBuilder: (context, index) {
        if (index == _drafts.length) {
          return OutlinedButton.icon(
            onPressed: _addQuestion,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add Another Question'),
            style: OutlinedButton.styleFrom(
              foregroundColor: GrandMockPage.primaryBlue,
              side: const BorderSide(color: GrandMockPage.primaryBlue),
              padding: const EdgeInsets.symmetric(vertical: 13),
            ),
          );
        }
        final draft = _drafts[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: _ManualQuestionCard(
            key: ObjectKey(draft),
            draft: draft,
            number: index + 1,
            onRemove: () => _removeQuestion(index),
          ),
        );
      },
    );
  }
}

/// One question in the manual builder. Text lives in the draft's controllers,
/// so typing needs no rebuild at all; other edits rebuild only this card.
class _ManualQuestionCard extends StatefulWidget {
  final _ManualQuestionDraft draft;
  final int number;
  final VoidCallback onRemove;

  const _ManualQuestionCard({
    super.key,
    required this.draft,
    required this.number,
    required this.onRemove,
  });

  @override
  State<_ManualQuestionCard> createState() => _ManualQuestionCardState();
}

class _ManualQuestionCardState extends State<_ManualQuestionCard> {
  _ManualQuestionDraft get draft => widget.draft;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bool needsAttention = draft.needsReview || draft.correctAnswer == null;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: needsAttention
              ? const Color(0xFFF59E0B)
              : theme.dividerColor,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                'Q${widget.number}',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: GrandMockPage.primaryBlue,
                ),
              ),
              const Spacer(),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Text(
                      'Q${index + 1}',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: GrandMockPage.primaryBlue,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: GrandMockPage.primaryBlue.withValues(
                          alpha: 0.08,
                        ),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        questionTypeDisplayLabel(draft.questionType),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: GrandMockPage.primaryBlue,
                        ),
                      ),
                    ),
                    if (needsAttention)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          draft.correctAnswer == null
                              ? 'Select Answer'
                              : 'Needs Review',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFB45309),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                onPressed: widget.onRemove,
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: GrandMockPage.dangerRed,
                ),
                tooltip: 'Delete question',
              ),
            ],
          ),
          if (draft.image != null ||
              draft.imageBytes != null ||
              (draft.imageUrl != null && draft.imageUrl!.isNotEmpty)) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Container(
                height: 120,
                width: double.infinity,
                color: Colors.white,
                alignment: Alignment.center,
                child: GrandMockPage.buildQuestionImageWidget(
                  bytes: draft.image?.bytes ?? draft.imageBytes,
                  url: draft.imageUrl,
                  path: !kIsWeb ? draft.image?.path : null,
                  height: 120,
                  width: double.infinity,
                  fit: BoxFit.contain,
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _pickImage,
          const SizedBox(height: 8),
          draft.buildStructuredFormBody(context, () => setState(() {})),
          const SizedBox(height: 12),
          draft.buildOptionsEditor(context, () => setState(() {})),
          const SizedBox(height: 8),
          draft.buildExplanationField(context, () => setState(() {})),
          const SizedBox(height: 4),
          draft.buildAdditionalDetailsSection(context, () => setState(() {})),
        ],
      ),
    );
  }
}

class _SubStatementDraftRow {
  String label;
  final TextEditingController controller;

  _SubStatementDraftRow({
    required this.label,
    required String text,
  }) : controller = TextEditingController(text: text);

  void dispose() => controller.dispose();
}

class _ManualQuestionDraft {
  String questionType;
  final String originalQuestionType;
  final TextEditingController questionController;
  final List<TextEditingController> optionControllers;
  final List<bool> activeOptions;
  Map<String, String>? optionLabels;
  String? optionLabelStyle;
  final TextEditingController statement1Controller;
  final TextEditingController statement2Controller;
  final TextEditingController assertionController;
  final TextEditingController reasonController;
  final TextEditingController mainStatementController;
  final TextEditingController statementsListController;
  final List<_SubStatementDraftRow> subStatementRows;
  final TextEditingController passageController;
  final TextEditingController patientMetaController;
  final String _initialPatientMetaText;
  final TextEditingController imageCaptionController;
  final TextEditingController explanationController;
  final TextEditingController sourceQuestionIdController;
  final TextEditingController subjectController;
  final TextEditingController chapterController;
  final TextEditingController topicController;
  int? correctAnswer;
  PlatformFile? image;
  String? imageUrl;
  Uint8List? imageBytes;
  String? imagePath;
  bool imageRemoved;
  Map<String, dynamic>? originalQuestionData;
  dynamic originalTableData;
  bool _tableDirty;
  bool _tableWasListShape;
  bool _tableIsMatchListShape;
  List<String> _tableHeaders;
  List<Map<String, String>> _tableMatchRowMeta;
  List<List<TextEditingController>> _tableRowControllers;
  Map<String, Map<String, dynamic>> optionImages;
  final List<TextEditingController> optionImageCaptionControllers;
  List<Map<String, dynamic>> attachments;
  final List<TextEditingController> attachmentCaptionControllers;
  final AdminMCQQuestion? sourceQuestion;
  int? questionNumber;
  bool isFromReviewOrEdit;
  bool wasApproved;
  bool needsReview;
  List<String> reviewReasons;
  List<String> uncertainFields;
  double? extractionConfidence;
  List<int> pageNumbers;

  _ManualQuestionDraft({
    this.questionType = 'standard_mcq',
    String? originalQuestionType,
    String question = '',
    List<String>? options,
    this.optionLabels,
    this.optionLabelStyle,
    this.correctAnswer,
    this.imageUrl,
    this.imageBytes,
    this.imagePath,
    String statement1 = '',
    String statement2 = '',
    String assertion = '',
    String reason = '',
    String mainStatement = '',
    String statementsListText = '',
    List<Map<String, String>>? initialSubStatements,
    String passage = '',
    String patientMeta = '',
    String imageCaption = '',
    String explanation = '',
    String sourceQuestionId = '',
    String subject = '',
    String chapter = '',
    String topic = '',
    this.originalQuestionData,
    dynamic tableData,
    Map<String, dynamic>? optionImages,
    List<dynamic>? initialAttachments,
    this.sourceQuestion,
    this.questionNumber,
    this.isFromReviewOrEdit = false,
    this.wasApproved = true,
    this.needsReview = false,
    this.reviewReasons = const [],
    this.uncertainFields = const [],
    this.extractionConfidence,
    this.pageNumbers = const [1],
  }) : imageRemoved = false,
       originalQuestionType = originalQuestionType ?? questionType,
       originalTableData = cloneTableData(tableData),
       _tableDirty = false,
       _tableWasListShape = false,
       _tableIsMatchListShape = false,
       _tableHeaders = [],
       _tableMatchRowMeta = [],
       _tableRowControllers = [],
       optionImages = _copyNormalizedOptionImages(optionImages),
       optionImageCaptionControllers = List.generate(4, (i) {
         final key = String.fromCharCode(65 + i);
         final normalized = _copyNormalizedOptionImages(optionImages);
         return TextEditingController(
           text: normalized[key]?['caption']?.toString() ?? '',
         );
       }),
       attachments = normalizeAttachmentsList(
         initialAttachments ?? originalQuestionData?['attachments'],
       ).map((e) => Map<String, dynamic>.from(e)).toList(),
       attachmentCaptionControllers = normalizeAttachmentsList(
         initialAttachments ?? originalQuestionData?['attachments'],
       )
           .map(
             (e) => TextEditingController(
               text: e['caption']?.toString() ?? '',
             ),
           )
           .toList(),
       questionController = TextEditingController(text: question),
       optionControllers = List.generate(
         4,
         (i) => TextEditingController(
           text: (options != null && i < options.length) ? options[i] : '',
         ),
       ),
       activeOptions = _initActiveOptions(options),
       statement1Controller = TextEditingController(text: statement1),
       statement2Controller = TextEditingController(text: statement2),
       assertionController = TextEditingController(text: assertion),
       reasonController = TextEditingController(text: reason),
       mainStatementController = TextEditingController(text: mainStatement),
       statementsListController = TextEditingController(
         text: statementsListText,
       ),
       subStatementRows = _initSubStatementRows(
         initialSubStatements,
         statementsListText,
       ),
       passageController = TextEditingController(text: passage),
       patientMetaController = TextEditingController(text: patientMeta),
       _initialPatientMetaText = patientMeta.trim(),
       imageCaptionController = TextEditingController(text: imageCaption),
       explanationController = TextEditingController(text: explanation),
       sourceQuestionIdController = TextEditingController(
         text: sourceQuestionId,
       ),
       subjectController = TextEditingController(text: subject),
       chapterController = TextEditingController(text: chapter),
       topicController = TextEditingController(text: topic) {
    _initTableFromRaw(originalTableData);
  }

  static List<bool> _initActiveOptions(List<String>? options) {
    if (options == null || options.every((o) => o.trim().isEmpty)) {
      return List<bool>.filled(4, true);
    }
    return List<bool>.generate(
      4,
      (i) => i < options.length && options[i].trim().isNotEmpty,
    );
  }

  static String _romanNumeralFor(int index) {
    const romans = [
      'I',
      'II',
      'III',
      'IV',
      'V',
      'VI',
      'VII',
      'VIII',
      'IX',
      'X',
    ];
    if (index >= 0 && index < romans.length) return romans[index];
    return '${index + 1}';
  }

  static List<_SubStatementDraftRow> _initSubStatementRows(
    List<Map<String, String>>? initialSubStatements,
    String statementsListText,
  ) {
    if (initialSubStatements != null && initialSubStatements.isNotEmpty) {
      return initialSubStatements
          .asMap()
          .entries
          .map(
            (e) => _SubStatementDraftRow(
              label: (e.value['label'] ?? '').trim().isNotEmpty
                  ? e.value['label']!.trim()
                  : _romanNumeralFor(e.key),
              text: e.value['text'] ?? '',
            ),
          )
          .toList();
    }
    final parsed = _parseSubStatementLines(statementsListText);
    if (parsed.isNotEmpty) {
      return parsed
          .asMap()
          .entries
          .map(
            (e) => _SubStatementDraftRow(
              label: (e.value['label'] ?? '').trim().isNotEmpty
                  ? e.value['label']!.trim()
                  : _romanNumeralFor(e.key),
              text: e.value['text'] ?? '',
            ),
          )
          .toList();
    }
    return [
      _SubStatementDraftRow(label: 'I', text: ''),
      _SubStatementDraftRow(label: 'II', text: ''),
    ];
  }

  String optionDisplayLabel(int optionIndex) {
    if (optionIndex < 0 || optionIndex >= 4) return '${optionIndex + 1}';
    final key = String.fromCharCode(65 + optionIndex);
    final label = optionLabels?[key];
    if (label != null && label.trim().isNotEmpty) return label.trim();
    return key;
  }

  void addSubStatementRow(VoidCallback refresh) {
    subStatementRows.add(
      _SubStatementDraftRow(
        label: _romanNumeralFor(subStatementRows.length),
        text: '',
      ),
    );
    refresh();
  }

  void removeSubStatementRow(int index, VoidCallback refresh) {
    if (index < 0 || index >= subStatementRows.length) return;
    if (subStatementRows.length <= 1) {
      subStatementRows[0].controller.clear();
    } else {
      subStatementRows[index].dispose();
      subStatementRows.removeAt(index);
    }
    refresh();
  }

  void removeOptionSlot(int optionIndex, VoidCallback refresh) {
    if (optionIndex < 0 || optionIndex >= 4) return;
    if (activeOptions.where((a) => a).length <= 1) return;
    final letter = String.fromCharCode(65 + optionIndex);
    activeOptions[optionIndex] = false;
    optionControllers[optionIndex].clear();
    optionImages.remove(letter);
    if (optionIndex < optionImageCaptionControllers.length) {
      optionImageCaptionControllers[optionIndex].clear();
    }
    if (correctAnswer == optionIndex) {
      correctAnswer = null;
    }
    refresh();
  }

  void addOptionSlot(VoidCallback refresh) {
    final firstInactive = activeOptions.indexWhere((a) => !a);
    if (firstInactive == -1) return;
    activeOptions[firstInactive] = true;
    refresh();
  }

  bool get hasTable => _tableRowControllers.isNotEmpty;

  void _disposeTableControllers() {
    for (final row in _tableRowControllers) {
      for (final ctrl in row) {
        ctrl.dispose();
      }
    }
    _tableRowControllers = [];
    _tableHeaders = [];
    _tableMatchRowMeta = [];
  }

  void _initTableFromRaw(dynamic raw) {
    _disposeTableControllers();
    if (raw == null) return;

    if (raw is List) {
      _tableWasListShape = true;
      _tableIsMatchListShape = false;
      final normalized = NormalizedTableView.fromRaw(raw);
      if (normalized != null) {
        _tableHeaders = List<String>.from(normalized.headers);
        _tableRowControllers = normalized.rows
            .map(
              (r) => r.map((cell) => TextEditingController(text: cell)).toList(),
            )
            .toList();
      }
      return;
    }

    if (raw is Map) {
      _tableWasListShape = false;
      final rawRows = raw['rows'] ?? raw['data'];
      if (rawRows is List &&
          rawRows.isNotEmpty &&
          rawRows.every(
            (r) => r is Map && (r.containsKey('left') || r.containsKey('right')),
          )) {
        _tableIsMatchListShape = true;
        final rawHeaders = raw['headers'] ?? raw['columns'];
        _tableHeaders = rawHeaders is List && rawHeaders.length >= 2
            ? [
                rawHeaders[0]?.toString().trim().isNotEmpty == true
                    ? rawHeaders[0].toString().trim()
                    : 'List I',
                rawHeaders[1]?.toString().trim().isNotEmpty == true
                    ? rawHeaders[1].toString().trim()
                    : 'List II',
              ]
            : ['List I', 'List II'];
        for (final r in rawRows) {
          final m = r as Map;
          _tableMatchRowMeta.add({
            'label': m['label']?.toString().trim() ?? '',
            'rightLabel': m['rightLabel']?.toString().trim() ?? '',
          });
          _tableRowControllers.add([
            TextEditingController(text: m['left']?.toString() ?? ''),
            TextEditingController(text: m['right']?.toString() ?? ''),
          ]);
        }
        return;
      }

      final normalized = NormalizedTableView.fromRaw(raw);
      if (normalized != null) {
        _tableIsMatchListShape = false;
        _tableHeaders = List<String>.from(normalized.headers);
        _tableRowControllers = normalized.rows
            .map(
              (r) => r.map((cell) => TextEditingController(text: cell)).toList(),
            )
            .toList();
      }
    }
  }

  void addTableRow() {
    _tableDirty = true;
    if (_tableHeaders.isEmpty) {
      _tableHeaders = ['List I', 'List II'];
      _tableIsMatchListShape = true;
    }
    if (_tableIsMatchListShape) {
      const leftLetters = ['A', 'B', 'C', 'D', 'E', 'F'];
      const rightRomans = ['I', 'II', 'III', 'IV', 'V', 'VI'];
      final idx = _tableRowControllers.length;
      _tableMatchRowMeta.add({
        'label': idx < leftLetters.length ? leftLetters[idx] : '${idx + 1}',
        'rightLabel': idx < rightRomans.length ? rightRomans[idx] : '${idx + 1}',
      });
    }
    _tableRowControllers.add(
      List.generate(_tableHeaders.length, (_) => TextEditingController()),
    );
  }

  void removeTableRow(int rowIdx) {
    if (rowIdx < 0 || rowIdx >= _tableRowControllers.length) return;
    _tableDirty = true;
    for (final c in _tableRowControllers[rowIdx]) {
      c.dispose();
    }
    _tableRowControllers.removeAt(rowIdx);
    if (rowIdx < _tableMatchRowMeta.length) {
      _tableMatchRowMeta.removeAt(rowIdx);
    }
  }

  dynamic buildTableData() {
    if (!_tableDirty) {
      return cloneTableData(originalTableData);
    }
    if (_tableRowControllers.isEmpty) {
      return null;
    }
    if (_tableWasListShape) {
      if (originalTableData is List &&
          (originalTableData as List).isNotEmpty &&
          (originalTableData as List).every((e) => e is Map)) {
        return _tableRowControllers.map((row) {
          final map = <String, dynamic>{};
          for (var c = 0; c < _tableHeaders.length; c++) {
            map[_tableHeaders[c]] = c < row.length ? row[c].text.trim() : '';
          }
          return map;
        }).toList();
      }
      return _tableRowControllers
          .map((row) => row.map((c) => c.text.trim()).toList())
          .toList();
    }
    if (_tableIsMatchListShape) {
      final rows = <Map<String, dynamic>>[];
      for (var i = 0; i < _tableRowControllers.length; i++) {
        final meta = i < _tableMatchRowMeta.length
            ? _tableMatchRowMeta[i]
            : const <String, String>{};
        rows.add({
          if ((meta['label'] ?? '').isNotEmpty) 'label': meta['label'],
          'left': _tableRowControllers[i].isNotEmpty
              ? _tableRowControllers[i][0].text.trim()
              : '',
          if ((meta['rightLabel'] ?? '').isNotEmpty)
            'rightLabel': meta['rightLabel'],
          'right': _tableRowControllers[i].length > 1
              ? _tableRowControllers[i][1].text.trim()
              : '',
        });
      }
      return {'headers': _tableHeaders, 'rows': rows};
    }
    return {
      'headers': _tableHeaders,
      'rows': _tableRowControllers
          .map((row) => row.map((c) => c.text.trim()).toList())
          .toList(),
    };
  }

  static Map<String, Map<String, dynamic>> _copyNormalizedOptionImages(
    dynamic raw,
  ) {
    final normalized = normalizeOptionImagesMap(raw);
    if (normalized == null) return <String, Map<String, dynamic>>{};
    final out = <String, Map<String, dynamic>>{};
    normalized.forEach((k, v) {
      if (v is Map) out[k] = Map<String, dynamic>.from(v);
    });
    return out;
  }

  factory _ManualQuestionDraft.fromQuestion(AdminMCQQuestion question) {
    final data = question.questionData ?? const <String, dynamic>{};
    final dynamic rawList = data['statements'] ?? data['subStatements'];
    final List<Map<String, String>> structuredSubStatements = [];
    String formattedList = '';
    if (rawList is List) {
      for (var i = 0; i < rawList.length; i++) {
        final item = rawList[i];
        if (item is Map) {
          final label = (item['label']?.toString().trim() ?? '').isNotEmpty
              ? item['label'].toString().trim()
              : _romanNumeralFor(i);
          final txt = item['text']?.toString().trim() ?? '';
          if (txt.isNotEmpty) {
            structuredSubStatements.add({'label': label, 'text': txt});
          }
        } else {
          final txt = item.toString().trim();
          if (txt.isNotEmpty) {
            structuredSubStatements.add({
              'label': _romanNumeralFor(i),
              'text': txt,
            });
          }
        }
      }
      formattedList = structuredSubStatements
          .map((e) => '${e['label']}. ${e['text']}')
          .join('\n');
    }

    final cap =
        (question.imageCaption ??
                data['imageCaption']?.toString() ??
                data['image_caption']?.toString() ??
                '')
            .trim();

    return _ManualQuestionDraft(
      questionType: question.questionType,
      originalQuestionType: question.questionType,
      question: question.question,
      options: question.options,
      optionLabels: question.optionLabels != null
          ? Map<String, String>.from(question.optionLabels!)
          : null,
      optionLabelStyle: question.optionLabelStyle,
      correctAnswer: question.correctAnswer,
      imageUrl: question.imageUrl,
      imageBytes: question.imageBytes,
      imagePath: question.imagePath,
      statement1: data['statement1']?.toString() ?? '',
      statement2: data['statement2']?.toString() ?? '',
      assertion: data['assertion']?.toString() ?? '',
      reason: data['reason']?.toString() ?? '',
      mainStatement: data['mainStatement']?.toString() ?? '',
      statementsListText: formattedList,
      initialSubStatements: structuredSubStatements,
      passage: question.passage ?? data['caseDescription']?.toString() ?? '',
      patientMeta: data['patientMeta']?.toString() ?? '',
      imageCaption: cap,
      explanation: question.explanation ?? '',
      sourceQuestionId: question.sourceQuestionId ?? '',
      subject: question.subject ?? '',
      chapter: question.chapter ?? '',
      topic: question.topic ?? '',
      originalQuestionData: question.questionData != null
          ? Map<String, dynamic>.from(question.questionData!)
          : null,
      tableData: question.tableData,
      optionImages: question.optionImages != null
          ? Map<String, dynamic>.from(question.optionImages!)
          : null,
      initialAttachments: data['attachments'] is List
          ? List<dynamic>.from(data['attachments'] as List)
          : null,
      sourceQuestion: question,
      questionNumber: question.questionNumber,
      isFromReviewOrEdit: true,
      wasApproved: question.approved,
      needsReview: question.needsReview,
      reviewReasons: List<String>.from(question.reviewReasons),
      uncertainFields: List<String>.from(question.uncertainFields),
      extractionConfidence: question.extractionConfidence,
      pageNumbers: List<int>.from(question.pageNumbers),
    );
  }

  List<Map<String, dynamic>> _buildCleanedAttachments() {
    final out = <Map<String, dynamic>>[];
    for (var i = 0; i < attachments.length; i++) {
      final entry = Map<String, dynamic>.from(attachments[i]);
      final cap = i < attachmentCaptionControllers.length
          ? attachmentCaptionControllers[i].text.trim()
          : (entry['caption']?.toString().trim() ?? '');
      entry['caption'] = cap;
      if (mediaEntryHasSource(entry)) {
        out.add(entry);
      }
    }
    return out;
  }

  Map<String, dynamic>? _buildCleanedOptionImages() {
    final out = <String, dynamic>{};
    for (var i = 0; i < 4; i++) {
      final letter = String.fromCharCode(65 + i);
      final raw = optionImages[letter];
      if (raw == null) continue;
      final entry = Map<String, dynamic>.from(raw);
      entry['caption'] = i < optionImageCaptionControllers.length
          ? optionImageCaptionControllers[i].text.trim()
          : '';
      if (mediaEntryHasSource(entry)) {
        out[letter] = entry;
      }
    }
    return out.isEmpty ? null : out;
  }

  Map<String, dynamic>? buildQuestionData() {
    final Map<String, dynamic> base = originalQuestionData != null
        ? Map<String, dynamic>.from(originalQuestionData!)
        : <String, dynamic>{};
    final cap = imageCaptionController.text.trim();
    if (cap.isNotEmpty) {
      base['imageCaption'] = cap;
    } else {
      base.remove('imageCaption');
      base.remove('image_caption');
    }

    final cleanedAttachments = _buildCleanedAttachments();
    if (cleanedAttachments.isNotEmpty) {
      base['attachments'] = cleanedAttachments;
    } else {
      base.remove('attachments');
    }

    switch (questionType) {
      case 'two_statement':
        base['statement1Label'] =
            (base['statement1Label']?.toString().trim().isNotEmpty == true)
            ? base['statement1Label'].toString().trim()
            : 'Statement I';
        base['statement1'] = statement1Controller.text.trim();
        base['statement2Label'] =
            (base['statement2Label']?.toString().trim().isNotEmpty == true)
            ? base['statement2Label'].toString().trim()
            : 'Statement II';
        base['statement2'] = statement2Controller.text.trim();
        return base;
      case 'assertion_reason':
        base['assertionLabel'] =
            (base['assertionLabel']?.toString().trim().isNotEmpty == true)
            ? base['assertionLabel'].toString().trim()
            : 'Assertion (A)';
        base['assertion'] = assertionController.text.trim();
        base['reasonLabel'] =
            (base['reasonLabel']?.toString().trim().isNotEmpty == true)
            ? base['reasonLabel'].toString().trim()
            : 'Reason (R)';
        base['reason'] = reasonController.text.trim();
        return base;
      case 'multiple_statement':
        base['statements'] = _buildSubStatementMaps();
        return base;
      case 'statement_assumption':
      case 'statement_conclusion':
      case 'statement_argument':
        base['mainStatement'] = mainStatementController.text.trim();
        base['subStatementKind'] = questionType.replaceFirst('statement_', '');
        base['subStatements'] = _buildSubStatementMaps();
        return base;
      case 'clinical_case':
        final caseText = passageController.text.trim();
        if (caseText.isNotEmpty) {
          base['caseDescription'] = caseText;
        } else {
          base.remove('caseDescription');
        }
        final pMeta = patientMetaController.text.trim();
        if (pMeta != _initialPatientMetaText) {
          if (pMeta.isNotEmpty) {
            base['patientMeta'] = pMeta;
          } else {
            base.remove('patientMeta');
          }
        }
        return base.isNotEmpty ? base : null;
      case 'image_based':
      case 'standard_mcq':
      default:
        return base.isNotEmpty ? base : null;
    }
  }

  List<Map<String, String>> _buildSubStatementMaps() {
    final items = <Map<String, String>>[];
    for (var i = 0; i < subStatementRows.length; i++) {
      final text = subStatementRows[i].controller.text.trim();
      if (text.isEmpty) continue;
      final label = subStatementRows[i].label.trim().isNotEmpty
          ? subStatementRows[i].label.trim()
          : _romanNumeralFor(items.length);
      items.add({'label': label, 'text': text});
    }
    if (items.isNotEmpty) return items;
    return _parseSubStatementLines(statementsListController.text);
  }

  static List<Map<String, String>> _parseSubStatementLines(String raw) {
    final lines = raw
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    final items = <Map<String, String>>[];
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final match = RegExp(
        r'^(X|IX|VIII|VII|VI|IV|V|III|II|I|[A-Za-z]|\d+)[\.\)]\s*(.+)$',
      ).firstMatch(line);
      if (match != null) {
        items.add({
          'label': match.group(1)!.trim(),
          'text': match.group(2)!.trim(),
        });
      } else {
        items.add({'label': '${i + 1}', 'text': line});
      }
    }
    return items;
  }

  AdminMCQQuestion toAdminMcq({
    required double marks,
    String? imageUrl,
    Uint8List? imageBytes,
    String? imagePath,
    List<int>? pageNumbers,
    bool fromEditDialog = false,
  }) {
    final qText = questionController.text.trim();
    final opts = List.generate(
      4,
      (i) => (i < activeOptions.length &&
              activeOptions[i] &&
              i < optionControllers.length)
          ? optionControllers[i].text.trim()
          : '',
    );
    final cap = imageCaptionController.text.trim();
    final expl = explanationController.text.trim();
    final pass = passageController.text.trim();
    final qId = sourceQuestionIdController.text.trim();
    final subj = subjectController.text.trim();
    final chap = chapterController.text.trim();
    final top = topicController.text.trim();
    final missingAns =
        correctAnswer == null || correctAnswer! < 0 || correctAnswer! >= 4;
    final incompleteOpts = opts.any((o) => o.isEmpty);

    const dynamicReasons = {
      'missing_question_text',
      'incomplete_options',
      'missing_correct_answer',
    };
    final nextReasons = reviewReasons
        .where((r) => !dynamicReasons.contains(r))
        .where((r) => missingAns || r != 'ambiguous_correct_answer')
        .toList();
    if (qText.isEmpty && !nextReasons.contains('missing_question_text')) {
      nextReasons.add('missing_question_text');
    }
    if (incompleteOpts && !nextReasons.contains('incomplete_options')) {
      nextReasons.add('incomplete_options');
    }
    if (missingAns && !nextReasons.contains('missing_correct_answer')) {
      nextReasons.add('missing_correct_answer');
    }

    final nextUncertain = uncertainFields
        .where((f) => missingAns || f != 'correctOption')
        .toList();

    final String? finalImageUrl = imageRemoved ? null : (imageUrl ?? this.imageUrl);
    final Uint8List? finalImageBytes = imageRemoved
        ? null
        : (imageBytes ?? this.imageBytes);
    final String? finalImagePath = imageRemoved ? null : (imagePath ?? this.imagePath);
    final Map<String, dynamic>? finalOptionImages = _buildCleanedOptionImages();

    final candidate = AdminMCQQuestion(
      id: sourceQuestion?.id,
      question: qText,
      questionType: questionType,
      questionData: buildQuestionData(),
      passage: pass.isNotEmpty ? pass : null,
      tableData: buildTableData(),
      options: opts,
      optionLabels: optionLabels != null
          ? Map<String, String>.from(optionLabels!)
          : null,
      optionLabelStyle: optionLabelStyle,
      correctAnswer: missingAns ? null : correctAnswer,
      marks: marks,
      explanation: expl.isNotEmpty ? expl : null,
      imageUrl: finalImageUrl,
      imageCaption: cap.isNotEmpty ? cap : null,
      optionImages: finalOptionImages,
      imageBytes: finalImageBytes,
      imagePath: finalImagePath,
      sourceQuestionId: qId.isNotEmpty ? qId : null,
      questionNumber: questionNumber,
      subject: subj.isNotEmpty ? subj : null,
      chapter: chap.isNotEmpty ? chap : null,
      topic: top.isNotEmpty ? top : null,
      pageNumbers: pageNumbers ?? this.pageNumbers,
      isExtracted: sourceQuestion?.isTrackedExtracted ?? false,
      extractionSessionId: sourceQuestion?.extractionSessionId,
      extractedQuestionId: sourceQuestion?.extractedQuestionId,
      reviewedBy: sourceQuestion?.reviewedBy,
      reviewedAt: sourceQuestion?.reviewedAt,
      approvalInvalidated: sourceQuestion?.approvalInvalidated ?? false,
      needsReview: false,
      reviewReasons: nextReasons,
      uncertainFields: nextUncertain,
      extractionConfidence: extractionConfidence,
      approved: false,
    );

    final hasValidationErrors = candidate.validationErrors.isNotEmpty;
    final bool formatChanged = questionType != originalQuestionType;
    final bool substantiveChanged =
        sourceQuestion != null &&
        candidate.hasSubstantiveChangesComparedTo(sourceQuestion!);
    final bool formatChangeRequiresReview =
        formatChanged &&
        (isFromReviewOrEdit ||
            fromEditDialog ||
            (sourceQuestion?.isTrackedExtracted ?? false));
    final bool nextNeedsReview =
        nextReasons.isNotEmpty ||
        hasValidationErrors ||
        formatChangeRequiresReview ||
        (needsReview && !wasApproved);

    final bool wasPreviouslyApproved =
        wasApproved ||
        (sourceQuestion?.hasServerRecordedApproval ?? false) ||
        (sourceQuestion?.approvalInvalidated ?? false);
    final bool invalidatedByEdit =
        (sourceQuestion?.isTrackedExtracted ?? false) &&
        (substantiveChanged || formatChanged) &&
        wasPreviouslyApproved;

    final bool nextApproved;
    if (nextNeedsReview ||
        hasValidationErrors ||
        invalidatedByEdit ||
        formatChangeRequiresReview) {
      nextApproved = false;
    } else if (fromEditDialog) {
      // Editing uncertain/unapproved question never auto-approves; unchanged
      // approved question without substantive change retains prior approval.
      nextApproved =
          !substantiveChanged && wasApproved && !nextNeedsReview;
    } else if (isFromReviewOrEdit) {
      nextApproved =
          !substantiveChanged && wasApproved && !nextNeedsReview;
    } else {
      // Brand new manual question in Step 0 builder
      nextApproved = !nextNeedsReview && !hasValidationErrors;
    }

    return candidate.copyWith(
      needsReview: nextNeedsReview,
      approved: nextApproved,
      clearServerReview: !nextApproved || invalidatedByEdit,
      approvalInvalidated: invalidatedByEdit || candidate.approvalInvalidated,
    );
  }

  Future<PlatformFile?> _pickValidatedImageFile(BuildContext context) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['png', 'jpg', 'jpeg', 'webp', 'gif'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) return null;
    final picked = result.files.single;
    final byteLength = picked.bytes?.length ?? picked.size;
    if (byteLength > ExamApiService.maxExtractionUploadBytes) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Selected image exceeds the 15 MB upload limit.'),
            backgroundColor: dangerRed,
          ),
        );
      }
      return null;
    }
    return picked;
  }

  Map<String, dynamic> _pickedFileToMediaEntry(
    PlatformFile picked, {
    required String caption,
  }) {
    return <String, dynamic>{
      'caption': caption,
      if (picked.bytes != null && picked.bytes!.isNotEmpty) '_bytes': picked.bytes!,
      if (!kIsWeb && picked.path != null && picked.path!.trim().isNotEmpty)
        '_localPath': picked.path!.trim(),
      if (picked.name.trim().isNotEmpty) '_fileName': picked.name.trim(),
    };
  }

  Future<void> pickImage(BuildContext context, VoidCallback refresh) async {
    final picked = await _pickValidatedImageFile(context);
    if (picked == null) return;
    image = picked;
    imageBytes = picked.bytes;
    imageUrl = null;
    imagePath = kIsWeb ? null : picked.path;
    imageRemoved = false;
    // Caption controller text is intentionally preserved across image replacement.
    refresh();
  }

  void removeImage(VoidCallback refresh) {
    image = null;
    imageBytes = null;
    imageUrl = null;
    imagePath = null;
    imageRemoved = true;
    refresh();
  }

  Future<void> pickAttachment(
    BuildContext context,
    VoidCallback refresh, {
    int? replaceIndex,
  }) async {
    final picked = await _pickValidatedImageFile(context);
    if (picked == null) return;
    if (replaceIndex != null &&
        replaceIndex >= 0 &&
        replaceIndex < attachments.length) {
      final preservedCaption =
          replaceIndex < attachmentCaptionControllers.length
          ? attachmentCaptionControllers[replaceIndex].text.trim()
          : (attachments[replaceIndex]['caption']?.toString().trim() ?? '');
      attachments[replaceIndex] = _pickedFileToMediaEntry(
        picked,
        caption: preservedCaption,
      );
    } else {
      attachments.add(_pickedFileToMediaEntry(picked, caption: ''));
      attachmentCaptionControllers.add(TextEditingController());
    }
    refresh();
  }

  void removeAttachment(int index, VoidCallback refresh) {
    if (index < 0 || index >= attachments.length) return;
    attachments.removeAt(index);
    if (index < attachmentCaptionControllers.length) {
      attachmentCaptionControllers.removeAt(index).dispose();
    }
    refresh();
  }

  Future<void> pickOptionImage(
    BuildContext context,
    int optionIndex,
    VoidCallback refresh,
  ) async {
    if (optionIndex < 0 || optionIndex >= 4) return;
    final picked = await _pickValidatedImageFile(context);
    if (picked == null) return;
    final letter = String.fromCharCode(65 + optionIndex);
    final preservedCaption = optionIndex < optionImageCaptionControllers.length
        ? optionImageCaptionControllers[optionIndex].text.trim()
        : '';
    optionImages[letter] = _pickedFileToMediaEntry(
      picked,
      caption: preservedCaption,
    );
    refresh();
  }

  void removeOptionImage(int optionIndex, VoidCallback refresh) {
    if (optionIndex < 0 || optionIndex >= 4) return;
    final letter = String.fromCharCode(65 + optionIndex);
    optionImages.remove(letter);
    if (optionIndex < optionImageCaptionControllers.length) {
      optionImageCaptionControllers[optionIndex].clear();
    }
    refresh();
  }

  Widget buildImageEditorSection(BuildContext context, VoidCallback refresh) {
    final hasImage =
        image != null ||
        (imageBytes != null && imageBytes!.isNotEmpty) ||
        (imageUrl != null && imageUrl!.trim().isNotEmpty) ||
        (!kIsWeb && imagePath != null && imagePath!.trim().isNotEmpty);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasImage) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: GrandMockPage.buildQuestionImageWidget(
              bytes: image?.bytes ?? imageBytes,
              url: imageUrl,
              path: !kIsWeb ? (image?.path ?? imagePath) : null,
              height: 160,
              width: double.infinity,
              fit: BoxFit.contain,
            ),
          ),
          const SizedBox(height: 8),
        ] else if (questionType == 'image_based') ...[
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFBEB),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFF59E0B)),
            ),
            child: const Text(
              'Image / Diagram MCQ requires an image before approval or publishing.',
              style: TextStyle(fontSize: 12.5, color: Color(0xFFB45309)),
            ),
          ),
          const SizedBox(height: 8),
        ],
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            TextButton.icon(
              onPressed: () => pickImage(context, refresh),
              icon: const Icon(Icons.image_outlined, size: 17),
              label: Text(hasImage ? 'Replace Image' : 'Add Question Image'),
            ),
            if (hasImage)
              TextButton.icon(
                onPressed: () => removeImage(refresh),
                icon: const Icon(
                  Icons.delete_outline,
                  size: 17,
                  color: dangerRed,
                ),
                label: const Text(
                  'Remove Image',
                  style: TextStyle(color: dangerRed),
                ),
              ),
          ],
        ),
        if (hasImage ||
            questionType == 'image_based' ||
            imageCaptionController.text.isNotEmpty) ...[
          const SizedBox(height: 6),
          TextField(
            controller: draft.questionController,
            minLines: 3,
            maxLines: null,
            keyboardType: TextInputType.multiline,
            controller: imageCaptionController,
            onChanged: (_) => refresh(),
            decoration: const InputDecoration(
              labelText: 'Question',
              hintText: 'Enter the question title or body',
            ),
          ),
          const SizedBox(height: 12),
          RadioGroup<int>(
            groupValue: draft.correctAnswer,
            onChanged: (value) =>
                setState(() => draft.correctAnswer = value ?? 0),
            child: Column(
              children: draft.optionControllers.asMap().entries.map((entry) {
                final optionIndex = entry.key;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Radio<int>(
                        value: optionIndex,
                        activeColor: GrandMockPage.primaryBlue,
                      ),
                      Text(
                        String.fromCharCode(65 + optionIndex),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: entry.value,
                          decoration: InputDecoration(
                            hintText:
                                'Option ${String.fromCharCode(65 + optionIndex)}',
                          ),
                        ),
                      ),
                      if (draft.optionControllers.length > 2)
                        IconButton(
                          onPressed: () {
                            final controller = draft.optionControllers.removeAt(
                              optionIndex,
                            );
                            controller.dispose();
                            if (draft.correctAnswer >=
                                draft.optionControllers.length) {
                              draft.correctAnswer = 0;
                            }
                            setState(() {});
                          },
                          icon: const Icon(Icons.close, size: 18),
                          tooltip: 'Remove option',
                        ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
              labelText: 'Image Caption (optional)',
            ),
          ),
        ],
      ],
    );
  }

  Widget buildTableEditor(BuildContext context, VoidCallback refresh) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              const Text(
                'Table / Match List Data',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: primaryBlue,
                ),
              ),
              TextButton.icon(
                onPressed: () {
                  addTableRow();
                  refresh();
                },
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Add Row'),
              ),
            ],
          ),
          if (_tableRowControllers.isEmpty)
            const Text(
              'No table rows attached. Click "Add Row" to add Match List / table entries.',
              style: TextStyle(fontSize: 12, color: secondaryText),
            )
          else
            for (var rIdx = 0; rIdx < _tableRowControllers.length; rIdx++) ...[
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (
                    var cIdx = 0;
                    cIdx < _tableRowControllers[rIdx].length;
                    cIdx++
                  ) ...[
                    if (cIdx > 0) const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _tableRowControllers[rIdx][cIdx],
                        onChanged: (_) => _tableDirty = true,
                        decoration: InputDecoration(
                          labelText: cIdx < _tableHeaders.length
                              ? (_tableIsMatchListShape &&
                                        rIdx < _tableMatchRowMeta.length
                                    ? '${_tableHeaders[cIdx]} (${cIdx == 0 ? (_tableMatchRowMeta[rIdx]['label'] ?? '') : (_tableMatchRowMeta[rIdx]['rightLabel'] ?? '')})'
                                    : _tableHeaders[cIdx])
                              : 'Col ${cIdx + 1}',
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                  IconButton(
                    onPressed: () {
                      removeTableRow(rIdx);
                      refresh();
                    },
                    icon: const Icon(Icons.close, size: 18, color: dangerRed),
                    tooltip: 'Remove table row',
                  ),
                ],
              ),
            ],
        ],
      ),
    );
  }

  Widget buildAttachmentsEditor(BuildContext context, VoidCallback refresh) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              const Text(
                'Attachments (Clinical Case / Diagrams)',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: primaryBlue,
                ),
              ),
              TextButton.icon(
                onPressed: () => pickAttachment(context, refresh),
                icon: const Icon(Icons.add_photo_alternate_outlined, size: 16),
                label: const Text('Add Attachment'),
              ),
            ],
          ),
          if (attachments.isEmpty)
            const Text(
              'No attachments added.',
              style: TextStyle(fontSize: 12, color: secondaryText),
            )
          else
            for (var i = 0; i < attachments.length; i++) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: GrandMockPage.buildQuestionImageWidget(
                        bytes: extractMediaBytes(attachments[i]),
                        url: extractMediaUrl(attachments[i]),
                        path: extractMediaLocalPath(attachments[i]),
                        height: 110,
                        fit: BoxFit.contain,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        TextButton.icon(
                          onPressed: () => pickAttachment(
                            context,
                            refresh,
                            replaceIndex: i,
                          ),
                          icon: const Icon(Icons.swap_horiz, size: 15),
                          label: Text('Replace Attachment ${i + 1}'),
                        ),
                        TextButton.icon(
                          onPressed: () => removeAttachment(i, refresh),
                          icon: const Icon(
                            Icons.delete_outline,
                            size: 15,
                            color: dangerRed,
                          ),
                          label: const Text(
                            'Remove',
                            style: TextStyle(color: dangerRed),
                          ),
                        ),
                      ],
                    ),
                    if (i < attachmentCaptionControllers.length)
                      TextField(
                        controller: attachmentCaptionControllers[i],
                        onChanged: (_) => refresh(),
                        decoration: InputDecoration(
                          labelText: 'Attachment ${i + 1} Caption (optional)',
                          isDense: true,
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

  Widget _buildSubStatementsEditor(
    BuildContext context,
    VoidCallback refresh, {
    required String addButtonLabel,
    required String itemLabelPrefix,
  }) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < subStatementRows.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  margin: const EdgeInsets.only(top: 10),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: primaryBlue.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    subStatementRows[i].label,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: primaryBlue,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: subStatementRows[i].controller,
                    maxLines: 2,
                    minLines: 1,
                    onChanged: (_) => refresh(),
                    decoration: InputDecoration(
                      labelText: '$itemLabelPrefix ${subStatementRows[i].label}',
                      isDense: true,
                    ),
                  ),
                ),
                if (subStatementRows.length > 1)
                  IconButton(
                    onPressed: () => removeSubStatementRow(i, refresh),
                    icon: const Icon(
                      Icons.close,
                      size: 18,
                      color: dangerRed,
                    ),
                    tooltip: 'Remove $itemLabelPrefix',
                  ),
              ],
            ),
          ],
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => addSubStatementRow(refresh),
              icon: const Icon(Icons.add, size: 16),
              label: Text(addButtonLabel),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickImage() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['png', 'jpg', 'jpeg', 'webp'],
      withData: true,
  Widget buildStructuredFormBody(BuildContext context, VoidCallback refresh) {
    final String subItemLabel;
    final String addSubLabel;
    switch (questionType) {
      case 'statement_assumption':
        subItemLabel = 'Assumption';
        addSubLabel = 'Add Assumption';
        break;
      case 'statement_conclusion':
        subItemLabel = 'Conclusion';
        addSubLabel = 'Add Conclusion';
        break;
      case 'statement_argument':
        subItemLabel = 'Argument';
        addSubLabel = 'Add Argument';
        break;
      default:
        subItemLabel = 'Statement';
        addSubLabel = 'Add Statement';
    }

    final bool hasPrimaryImage =
        image != null ||
        (imageBytes != null && imageBytes!.isNotEmpty) ||
        (imageUrl != null && imageUrl!.trim().isNotEmpty) ||
        (!kIsWeb && imagePath != null && imagePath!.trim().isNotEmpty);

    final questionTextField = TextField(
      controller: questionController,
      maxLines: 3,
      minLines: 2,
      onChanged: (_) => refresh(),
      decoration: const InputDecoration(
        labelText: 'Question',
        hintText: 'Enter the question title or body',
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          initialValue: questionType,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Question Format'),
          items: kSupportedQuestionTypes
              .map(
                (t) => DropdownMenuItem<String>(
                  value: t,
                  child: Text(questionTypeDisplayLabel(t)),
                ),
              )
              .toList(),
          onChanged: (val) {
            if (val != null) {
              questionType = val;
              refresh();
            }
          },
        ),
        const SizedBox(height: 10),
        if (questionType == 'standard_mcq') ...[
          buildImageEditorSection(context, refresh),
          const SizedBox(height: 8),
          questionTextField,
        ] else if (questionType == 'two_statement') ...[
          questionTextField,
          const SizedBox(height: 10),
          TextField(
            controller: statement1Controller,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Statement I'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: statement2Controller,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Statement II'),
          ),
          if (hasPrimaryImage) ...[
            const SizedBox(height: 8),
            buildImageEditorSection(context, refresh),
          ],
        ] else if (questionType == 'assertion_reason') ...[
          questionTextField,
          const SizedBox(height: 10),
          TextField(
            controller: assertionController,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Assertion (A)'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: reasonController,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Reason (R)'),
          ),
          if (hasPrimaryImage) ...[
            const SizedBox(height: 8),
            buildImageEditorSection(context, refresh),
          ],
        ] else if (questionType == 'statement_assumption' ||
            questionType == 'statement_conclusion' ||
            questionType == 'statement_argument') ...[
          questionTextField,
          const SizedBox(height: 10),
          TextField(
            controller: mainStatementController,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Main Statement'),
          ),
          _buildSubStatementsEditor(
            context,
            refresh,
            addButtonLabel: addSubLabel,
            itemLabelPrefix: subItemLabel,
          ),
          if (hasPrimaryImage) ...[
            const SizedBox(height: 8),
            buildImageEditorSection(context, refresh),
          ],
        ] else if (questionType == 'multiple_statement') ...[
          questionTextField,
          _buildSubStatementsEditor(
            context,
            refresh,
            addButtonLabel: addSubLabel,
            itemLabelPrefix: subItemLabel,
          ),
          if (hasPrimaryImage) ...[
            const SizedBox(height: 8),
            buildImageEditorSection(context, refresh),
          ],
        ] else if (questionType == 'clinical_case') ...[
          TextField(
            controller: passageController,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Case Description',
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: patientMetaController,
            decoration: const InputDecoration(
              labelText: 'Patient Meta (optional)',
            ),
          ),
          buildAttachmentsEditor(context, refresh),
          const SizedBox(height: 10),
          questionTextField,
          if (hasPrimaryImage) ...[
            const SizedBox(height: 8),
            buildImageEditorSection(context, refresh),
          ],
        ] else if (questionType == 'image_based') ...[
          buildImageEditorSection(context, refresh),
          buildAttachmentsEditor(context, refresh),
          const SizedBox(height: 10),
          questionTextField,
        ],
        if (attachments.isNotEmpty &&
            questionType != 'clinical_case' &&
            questionType != 'image_based')
          buildAttachmentsEditor(context, refresh),
      ],
    );
  }

  Widget buildExplanationField(BuildContext context, VoidCallback refresh) {
    return TextField(
      controller: explanationController,
      maxLines: 2,
      onChanged: (_) => refresh(),
      decoration: const InputDecoration(
        labelText: 'Explanation (optional)',
      ),
    );
  }

  Widget buildAdditionalDetailsSection(
    BuildContext context,
    VoidCallback refresh,
  ) {
    return Material(
      type: MaterialType.transparency,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(top: 6, bottom: 4),
        initiallyExpanded: false,
        title: const Text(
          'Additional Details & Metadata',
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final isNarrow = constraints.maxWidth < 520;
              final fieldWidth = isNarrow
                  ? constraints.maxWidth
                  : (constraints.maxWidth - 8) / 2;
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  SizedBox(
                    width: fieldWidth,
                    child: TextField(
                      controller: sourceQuestionIdController,
                      decoration: const InputDecoration(
                        labelText: 'Source Q-ID (optional)',
                      ),
                    ),
                  ),
                  SizedBox(
                    width: fieldWidth,
                    child: TextField(
                      controller: topicController,
                      decoration: const InputDecoration(
                        labelText: 'Topic (optional)',
                      ),
                    ),
                  ),
                  SizedBox(
                    width: fieldWidth,
                    child: TextField(
                      controller: subjectController,
                      decoration: const InputDecoration(
                        labelText: 'Subject (optional)',
                      ),
                    ),
                  ),
                  SizedBox(
                    width: fieldWidth,
                    child: TextField(
                      controller: chapterController,
                      decoration: const InputDecoration(
                        labelText: 'Chapter (optional)',
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          buildTableEditor(context, refresh),
        ],
      ),
      ),
    );
  }

  Widget buildOptionsEditor(BuildContext context, VoidCallback refresh) {
    final activeCount = activeOptions.where((a) => a).length;
    final hasInactive = activeOptions.any((a) => !a);
    return RadioGroup<int?>(
      groupValue: correctAnswer,
      onChanged: (value) {
        correctAnswer = value;
        if (value != null) {
          reviewReasons = reviewReasons
              .where(
                (r) =>
                    r != 'missing_correct_answer' &&
                    r != 'ambiguous_correct_answer',
              )
              .toList();
          uncertainFields = uncertainFields
              .where((f) => f != 'correctOption')
              .toList();
        }
        refresh();
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var optionIndex = 0;
              optionIndex < optionControllers.length;
              optionIndex++)
            if (optionIndex < activeOptions.length && activeOptions[optionIndex])
              Builder(
                builder: (context) {
                  final letter = String.fromCharCode(65 + optionIndex);
                  final displayLabel = optionDisplayLabel(optionIndex);
                  final optImg = optionImages[letter];
                  final hasOptImage =
                      optImg != null && mediaEntryHasSource(optImg);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Radio<int?>(
                              value: optionIndex,
                              activeColor: GrandMockPage.primaryBlue,
                            ),
                            Text(
                              displayLabel,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: optionControllers[optionIndex],
                                onChanged: (_) => refresh(),
                                decoration: InputDecoration(
                                  hintText: 'Option $displayLabel',
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            IconButton(
                              onPressed: () =>
                                  pickOptionImage(context, optionIndex, refresh),
                              padding: const EdgeInsets.all(4),
                              constraints: const BoxConstraints(
                                minWidth: 32,
                                minHeight: 32,
                              ),
                              icon: Icon(
                                hasOptImage
                                    ? Icons.image
                                    : Icons.add_photo_alternate_outlined,
                                size: 18,
                                color: GrandMockPage.primaryBlue,
                              ),
                              tooltip: hasOptImage
                                  ? 'Replace Option $displayLabel Image'
                                  : 'Add Option $displayLabel Image',
                            ),
                            if (hasOptImage)
                              IconButton(
                                onPressed: () =>
                                    removeOptionImage(optionIndex, refresh),
                                padding: const EdgeInsets.all(4),
                                constraints: const BoxConstraints(
                                  minWidth: 32,
                                  minHeight: 32,
                                ),
                                icon: const Icon(
                                  Icons.hide_image_outlined,
                                  size: 18,
                                  color: dangerRed,
                                ),
                                tooltip: 'Remove Option $displayLabel Image',
                              ),
                            if (activeCount > 1)
                              IconButton(
                                onPressed: () =>
                                    removeOptionSlot(optionIndex, refresh),
                                padding: const EdgeInsets.all(4),
                                constraints: const BoxConstraints(
                                  minWidth: 32,
                                  minHeight: 32,
                                ),
                                icon: const Icon(
                                  Icons.delete_outline,
                                  size: 18,
                                  color: dangerRed,
                                ),
                                tooltip: 'Remove Option $displayLabel',
                              ),
                          ],
                        ),
                        if (hasOptImage)
                          Padding(
                            padding: const EdgeInsets.only(left: 48, top: 6),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: GrandMockPage.buildQuestionImageWidget(
                                    bytes: extractMediaBytes(optImg),
                                    url: extractMediaUrl(optImg),
                                    path: extractMediaLocalPath(optImg),
                                    width: 150,
                                    height: 90,
                                    fit: BoxFit.contain,
                                  ),
                                ),
                                if (optionIndex <
                                    optionImageCaptionControllers.length)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 6),
                                    child: TextField(
                                      controller:
                                          optionImageCaptionControllers[optionIndex],
                                      onChanged: (_) => refresh(),
                                      decoration: InputDecoration(
                                        labelText:
                                            'Option $displayLabel Image Caption (optional)',
                                        isDense: true,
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
          if (hasInactive)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => addOptionSlot(refresh),
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Add Option'),
              ),
            ),
        ],
      ),
    );
  }

  void clear() {
    questionType = 'standard_mcq';
    questionController.clear();
    for (final controller in optionControllers) {
      controller.clear();
    }
    optionLabels = null;
    optionLabelStyle = null;
    for (var i = 0; i < activeOptions.length; i++) {
      activeOptions[i] = true;
    }
    statement1Controller.clear();
    statement2Controller.clear();
    assertionController.clear();
    reasonController.clear();
    mainStatementController.clear();
    statementsListController.clear();
    for (final row in subStatementRows) {
      row.dispose();
    }
    subStatementRows
      ..clear()
      ..addAll([
        _SubStatementDraftRow(label: 'I', text: ''),
        _SubStatementDraftRow(label: 'II', text: ''),
      ]);
    passageController.clear();
    patientMetaController.clear();
    imageCaptionController.clear();
    explanationController.clear();
    sourceQuestionIdController.clear();
    subjectController.clear();
    chapterController.clear();
    topicController.clear();
    correctAnswer = null;
    image = null;
    imageUrl = null;
    imageBytes = null;
    imagePath = null;
    imageRemoved = false;
    originalQuestionData = null;
    originalTableData = null;
    _tableDirty = false;
    _disposeTableControllers();
    optionImages.clear();
    for (final c in optionImageCaptionControllers) {
      c.clear();
    }
    attachments.clear();
    for (final c in attachmentCaptionControllers) {
      c.dispose();
    }
    attachmentCaptionControllers.clear();
    questionNumber = null;
    isFromReviewOrEdit = false;
    wasApproved = true;
    needsReview = false;
    reviewReasons = const [];
    uncertainFields = const [];
    extractionConfidence = null;
    pageNumbers = const [1];
  }

  void dispose() {
    questionController.dispose();
    for (final controller in optionControllers) {
      controller.dispose();
    }
    for (final controller in optionImageCaptionControllers) {
      controller.dispose();
    }
    for (final controller in attachmentCaptionControllers) {
      controller.dispose();
    }
    for (final row in subStatementRows) {
      row.dispose();
    }
    _disposeTableControllers();
    statement1Controller.dispose();
    statement2Controller.dispose();
    assertionController.dispose();
    reasonController.dispose();
    mainStatementController.dispose();
    statementsListController.dispose();
    passageController.dispose();
    patientMetaController.dispose();
    imageCaptionController.dispose();
    explanationController.dispose();
    sourceQuestionIdController.dispose();
    subjectController.dispose();
    chapterController.dispose();
    topicController.dispose();
  }
}

class _EditQuestionDialog extends StatefulWidget {
  final int index;
  final AdminMCQQuestion question;
  final ValueChanged<AdminMCQQuestion> onSave;

  const _EditQuestionDialog({
    required this.index,
    required this.question,
    required this.onSave,
  });

  @override
  State<_EditQuestionDialog> createState() => _EditQuestionDialogState();
}

class _EditQuestionDialogState extends State<_EditQuestionDialog> {
  late final _ManualQuestionDraft _draft;

  @override
  void initState() {
    super.initState();
    _draft = _ManualQuestionDraft.fromQuestion(widget.question);
  }

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isNarrow = MediaQuery.of(context).size.width < 520;
    return AlertDialog(
      insetPadding: isNarrow
          ? const EdgeInsets.symmetric(horizontal: 12, vertical: 16)
          : const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      title: Text('Edit Question ${widget.index + 1}'),
      content: SizedBox(
        width: 680,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _draft.buildStructuredFormBody(context, () => setState(() {})),
              const SizedBox(height: 12),
              _draft.buildOptionsEditor(context, () => setState(() {})),
              const SizedBox(height: 8),
              _draft.buildExplanationField(context, () => setState(() {})),
              const SizedBox(height: 4),
              _draft.buildAdditionalDetailsSection(
                context,
                () => setState(() {}),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () {
            final updated = _draft.toAdminMcq(
              marks: widget.question.marks,
              fromEditDialog: true,
            );
            widget.onSave(updated);
            Navigator.of(context).pop();
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: primaryBlue,
            foregroundColor: Colors.white,
          ),
          child: const Text('Save Changes'),
        ),
      ],
    );
  }
}

// ============================================================
// COURSE & MODULE DROPDOWNS FOR COURSE TEST
// ============================================================
class _CourseAndModuleDropdowns extends StatefulWidget {
  final GrandMockProvider provider;

  const _CourseAndModuleDropdowns({required this.provider});

  @override
  State<_CourseAndModuleDropdowns> createState() =>
      _CourseAndModuleDropdownsState();
}

class _CourseAndModuleDropdownsState extends State<_CourseAndModuleDropdowns> {
  final CourseApiService _apiService = CourseApiService();
  List<CourseModel> _courses = [];
  List<CourseModuleItem> _modules = [];

  bool _loadingCourses = false;
  bool _loadingModules = false;
  String? _coursesError;
  String? _modulesError;
  List<String> _observedCourseIds = [];

  @override
  void initState() {
    super.initState();
    _observedCourseIds = List<String>.from(widget.provider.selectedCourseIds);
    widget.provider.addListener(_handleCourseSelectionChanged);
    _fetchCourses();
    if (widget.provider.selectedCourseIds.isNotEmpty) _fetchModules();
  }

  @override
  void didUpdateWidget(covariant _CourseAndModuleDropdowns oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.provider != widget.provider) {
      oldWidget.provider.removeListener(_handleCourseSelectionChanged);
      _observedCourseIds = List<String>.from(widget.provider.selectedCourseIds);
      widget.provider.addListener(_handleCourseSelectionChanged);
      _refreshModulesForSelection();
    }
  }

  @override
  void dispose() {
    widget.provider.removeListener(_handleCourseSelectionChanged);
    super.dispose();
  }

  void _handleCourseSelectionChanged() {
    final currentIds = List<String>.from(widget.provider.selectedCourseIds);
    if (currentIds.join('|') == _observedCourseIds.join('|')) return;
    _observedCourseIds = currentIds;
    _refreshModulesForSelection();
  }

  void _refreshModulesForSelection() {
    if (!mounted) return;
    if (widget.provider.selectedCourseIds.isNotEmpty) {
      _fetchModules();
    } else {
      setState(() {
        _modules = [];
        _loadingModules = false;
        _modulesError = null;
      });
      widget.provider.setSelectedModuleIds(const []);
    }
  }

  Future<void> _fetchCourses() async {
    setState(() {
      _loadingCourses = true;
      _coursesError = null;
    });

    try {
      final courses = await _apiService.getCourses();
      if (mounted) {
        setState(() {
          _courses = courses;
          _loadingCourses = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loadingCourses = false;
          _coursesError = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  Future<void> _fetchModules() async {
    final requestedCourseIds = List<String>.from(
      widget.provider.selectedCourseIds,
    );
    setState(() {
      _loadingModules = true;
      _modulesError = null;
      _modules = [];
    });

    try {
      final fetchedModules = await _apiService.getModulesForCourses(
        requestedCourseIds,
      );
      final modules = <CourseModuleItem>[];
      final seen = <String>{};
      for (final module in fetchedModules) {
        if (seen.add(module.id)) modules.add(module);
      }
      if (mounted &&
          requestedCourseIds.join('|') ==
              widget.provider.selectedCourseIds.join('|')) {
        final validSelectedIds = widget.provider.selectedModuleIds
            .where(seen.contains)
            .toList();
        if (validSelectedIds.length !=
            widget.provider.selectedModuleIds.length) {
          widget.provider.setSelectedModuleIds(validSelectedIds);
        }
        setState(() {
          _modules = modules;
          _loadingModules = false;
        });
      }
    } catch (e) {
      if (mounted &&
          requestedCourseIds.join('|') ==
              widget.provider.selectedCourseIds.join('|')) {
        setState(() {
          _loadingModules = false;
          _modulesError = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  InputDecoration _dropdownDecoration(
    BuildContext context,
    String label,
    String hint, {
    bool isLoading = false,
  }) {
    final theme = Theme.of(context);
    return InputDecoration(
      labelText: label,
      hintText: hint,
      filled: true,
      fillColor: theme.cardColor,
      suffixIcon: isLoading
          ? const Padding(
              padding: EdgeInsets.all(12),
              child: SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: primaryBlue,
                ),
              ),
            )
          : null,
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
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 450;

        final selectedCourses = _courses
            .where(
              (course) => widget.provider.selectedCourseIds.contains(course.id),
            )
            .toList();
        final courseDropdown = InputDecorator(
          decoration: _dropdownDecoration(
            context,
            'Select Courses',
            _loadingCourses ? 'Loading courses...' : 'Choose courses',
            isLoading: _loadingCourses,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final course in selectedCourses)
                    InputChip(
                      label: Text(course.title),
                      onDeleted: () =>
                          widget.provider.removeSelectedCourseId(course.id),
                    ),
                ],
              ),
              if (selectedCourses.isNotEmpty) const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _loadingCourses
                      ? null
                      : () async {
                          final chosen = Set<String>.from(
                            widget.provider.selectedCourseIds,
                          );
                          final result = await showDialog<Set<String>>(
                            context: context,
                            builder: (dialogContext) => StatefulBuilder(
                              builder: (context, setDialogState) => AlertDialog(
                                title: const Text('Select Courses'),
                                content: SizedBox(
                                  width: 420,
                                  child: SingleChildScrollView(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: _courses
                                          .map(
                                            (course) => CheckboxListTile(
                                              value: chosen.contains(course.id),
                                              title: Text(course.title),
                                              controlAffinity:
                                                  ListTileControlAffinity
                                                      .leading,
                                              contentPadding: EdgeInsets.zero,
                                              onChanged: (checked) =>
                                                  setDialogState(() {
                                                    if (checked == true) {
                                                      chosen.add(course.id);
                                                    } else {
                                                      chosen.remove(course.id);
                                                    }
                                                  }),
                                            ),
                                          )
                                          .toList(),
                                    ),
                                  ),
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.pop(dialogContext),
                                    child: const Text('Cancel'),
                                  ),
                                  FilledButton(
                                    onPressed: () =>
                                        Navigator.pop(dialogContext, chosen),
                                    child: const Text('Done'),
                                  ),
                                ],
                              ),
                            ),
                          );
                          if (result != null) {
                            widget.provider.setSelectedCourseIds(result);
                          }
                        },
                  icon: const Icon(Icons.add),
                  label: Text(
                    selectedCourses.isEmpty ? 'Choose courses' : 'Add courses',
                  ),
                ),
              ),
            ],
          ),
        );

        final selectedModules = _modules
            .where(
              (module) => widget.provider.selectedModuleIds.contains(module.id),
            )
            .toList();
        final moduleDropdown = InputDecorator(
          decoration: _dropdownDecoration(
            context,
            'Select Modules',
            widget.provider.selectedCourseIds.isEmpty
                ? 'Select Courses first'
                : (_loadingModules
                      ? 'Loading modules...'
                      : (_modulesError != null
                            ? 'Could not load modules'
                            : (_modules.isEmpty
                                  ? 'No modules found'
                                  : 'Choose modules'))),
            isLoading: _loadingModules,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (selectedModules.isNotEmpty) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: selectedModules
                      .map(
                        (module) => InputChip(
                          label: Text(module.title),
                          onDeleted: () =>
                              widget.provider.removeSelectedModuleId(module.id),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 8),
              ],
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed:
                      _loadingModules ||
                          widget.provider.selectedCourseIds.isEmpty ||
                          _modulesError != null ||
                          _modules.isEmpty
                      ? null
                      : () async {
                          final chosen = Set<String>.from(
                            widget.provider.selectedModuleIds,
                          );
                          final result = await showDialog<Set<String>>(
                            context: context,
                            builder: (dialogContext) => StatefulBuilder(
                              builder: (context, setDialogState) => AlertDialog(
                                title: const Text('Select Modules'),
                                content: SizedBox(
                                  width: 420,
                                  child: SingleChildScrollView(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: _modules
                                          .map(
                                            (module) => CheckboxListTile(
                                              value: chosen.contains(module.id),
                                              title: Text(module.title),
                                              controlAffinity:
                                                  ListTileControlAffinity
                                                      .leading,
                                              contentPadding: EdgeInsets.zero,
                                              onChanged: (checked) =>
                                                  setDialogState(() {
                                                    if (checked == true) {
                                                      chosen.add(module.id);
                                                    } else {
                                                      chosen.remove(module.id);
                                                    }
                                                  }),
                                            ),
                                          )
                                          .toList(),
                                    ),
                                  ),
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.pop(dialogContext),
                                    child: const Text('Cancel'),
                                  ),
                                  FilledButton(
                                    onPressed: () =>
                                        Navigator.pop(dialogContext, chosen),
                                    child: const Text('Done'),
                                  ),
                                ],
                              ),
                            ),
                          );
                          if (result != null) {
                            widget.provider.setSelectedModuleIds(result);
                          }
                        },
                  icon: const Icon(Icons.add),
                  label: const Text('Add modules'),
                ),
              ),
            ],
          ),
        );

        if (isCompact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              courseDropdown,
              if (_coursesError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4, left: 4),
                  child: Text(
                    _coursesError!,
                    style: const TextStyle(color: dangerRed, fontSize: 12),
                  ),
                ),
              const SizedBox(height: 18),
              moduleDropdown,
              if (_modulesError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4, left: 4),
                  child: Text(
                    _modulesError!,
                    style: const TextStyle(color: dangerRed, fontSize: 12),
                  ),
                ),
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: courseDropdown),
                const SizedBox(width: 16),
                Expanded(child: moduleDropdown),
              ],
            ),
            if (_coursesError != null || _modulesError != null) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: _coursesError != null
                        ? Text(
                            _coursesError!,
                            style: const TextStyle(
                              color: dangerRed,
                              fontSize: 12,
                            ),
                          )
                        : const SizedBox(),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _modulesError != null
                        ? Text(
                            _modulesError!,
                            style: const TextStyle(
                              color: dangerRed,
                              fontSize: 12,
                            ),
                          )
                        : const SizedBox(),
                  ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}
