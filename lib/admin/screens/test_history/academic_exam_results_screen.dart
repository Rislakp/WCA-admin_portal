import 'dart:async';
import 'dart:math' as math;

import 'package:excel/excel.dart' as xlsx;
import 'package:flutter/material.dart';
import 'package:homeopathy/admin/models/academic_exam_result_model.dart';
import 'package:homeopathy/admin/widgets/common/admin_pagination.dart';
import 'package:homeopathy/admin/widgets/common/app_shimmer.dart';
import 'package:homeopathy/models/exam_summary_model.dart';
import 'package:homeopathy/services/exam_service.dart';
import 'package:intl/intl.dart';
import 'package:universal_html/html.dart' as html;

class AcademicExamResultsDialog extends StatefulWidget {
  final ExamSummaryModel exam;
  final ExamService? examService;

  const AcademicExamResultsDialog({
    super.key,
    required this.exam,
    this.examService,
  });

  @override
  State<AcademicExamResultsDialog> createState() =>
      _AcademicExamResultsDialogState();
}

class _AcademicExamResultsDialogState extends State<AcademicExamResultsDialog> {
  late final ExamService _examService = widget.examService ?? ExamService();
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;
  bool _isLoading = true;
  String? _errorMessage;
  List<AcademicExamResultModel> _results = [];
  List<StudentExamGroup> _studentGroups = [];
  int _currentPage = 1;
  int _pageSize = 20;
  int _totalResults = 0;
  int _totalPages = 1;
  String _search = '';
  int _loadRequestId = 0;
  bool _isExporting = false;

  int? _studentsAttended;
  int? _totalQuestions;
  int? _durationMinutes;
  String? _examTitle;

  @override
  void initState() {
    super.initState();
    _loadResults();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    final trimmed = value.trim();
    if (trimmed == _search) return;
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      _search = trimmed;
      _loadResults(page: 1);
    });
  }

  int get _computedStudentsAttended {
    if (_studentsAttended != null) return _studentsAttended!;
    if (_studentGroups.isNotEmpty) {
      return _studentGroups.length;
    }
    if (_results.isNotEmpty) {
      final distinctStudents = <String>{};
      for (final r in _results) {
        final key = r.studentId ?? r.studentEmail ?? r.studentName;
        if (key != null && key.trim().isNotEmpty) {
          distinctStudents.add(key.trim());
        }
      }
      if (distinctStudents.isNotEmpty) {
        return distinctStudents.length;
      }
    }
    return widget.exam.studentsAttended;
  }

  List<StudentExamGroup> get _filteredStudentGroups {
    if (_search.isEmpty) return _studentGroups;
    final query = _search.toLowerCase();
    return _studentGroups.where((group) {
      final name = (group.studentName ?? group.latestAttempt.studentName ?? '')
          .toLowerCase();
      final email =
          (group.studentEmail ?? group.latestAttempt.studentEmail ?? '')
              .toLowerCase();
      return name.contains(query) || email.contains(query);
    }).toList();
  }

  Future<void> _loadResults({int? page, int? limit}) async {
    final requestId = ++_loadRequestId;
    final requestedPage = page ?? _currentPage;
    final requestedLimit = limit ?? _pageSize;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _currentPage = requestedPage;
      _pageSize = requestedLimit;
    });
    try {
      final response = await _examService.getAdminExamResults(
        widget.exam.id,
        page: requestedPage,
        limit: requestedLimit,
        search: _search,
      );
      if (!mounted || requestId != _loadRequestId) return;
      setState(() {
        _results = response.data
            .where(
              (result) =>
                  result.examId == null ||
                  result.examId!.trim().isEmpty ||
                  result.examId!.trim() == widget.exam.id.trim(),
            )
            .toList();
        _studentGroups = StudentExamGroup.groupResults(_results);
        _currentPage = response.pagination.page;
        _pageSize = response.pagination.limit;
        _totalResults = response.pagination.total;
        _totalPages = response.pagination.totalPages;
        _studentsAttended = response.studentsAttended;
        _totalQuestions = response.totalQuestions;
        _durationMinutes = response.durationMinutes;
        if (response.examTitle != null &&
            response.examTitle!.trim().isNotEmpty) {
          _examTitle = response.examTitle!.trim();
        }
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted || requestId != _loadRequestId) return;
      setState(() {
        _errorMessage = error.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _exportResults() async {
    if (_isExporting || _studentGroups.isEmpty) return;

    final search = _searchController.text.trim();
    setState(() => _isExporting = true);
    try {
      final allResults = <AcademicExamResultModel>[];
      var page = 1;
      var totalPages = 1;
      do {
        final response = await _examService.getAdminExamResults(
          widget.exam.id,
          page: page,
          limit: 100,
          search: search,
        );
        allResults.addAll(
          response.data.where(
            (result) =>
                result.examId == null ||
                result.examId!.trim().isEmpty ||
                result.examId!.trim() == widget.exam.id.trim(),
          ),
        );
        totalPages = response.pagination.totalPages;
        page++;
      } while (page <= totalPages);

      if (allResults.isEmpty) {
        _showExportMessage('No student results available to export.');
        return;
      }

      final allGroups = StudentExamGroup.groupResults(allResults);

      final workbook = xlsx.Excel.createExcel();
      workbook.rename('Sheet1', 'Student Summary');
      final summarySheet = workbook['Student Summary'];

      const summaryHeaders = [
        'Exam Name',
        'Exam Type',
        'Student Name',
        'Email',
        'Score',
        'Percentage',
        'Correct',
        'Wrong',
        'Unanswered',
        'Total Attempts',
        'Status',
        'Latest Submitted Date',
      ];
      summarySheet.appendRow(
        summaryHeaders.map(xlsx.TextCellValue.new).toList(),
      );
      for (var column = 0; column < summaryHeaders.length; column++) {
        summarySheet
            .cell(
              xlsx.CellIndex.indexByColumnRow(columnIndex: column, rowIndex: 0),
            )
            .cellStyle = xlsx.CellStyle(
          bold: true,
        );
      }

      for (final group in allGroups) {
        final latest = group.latestAttempt;
        summarySheet.appendRow([
          xlsx.TextCellValue(_examTitle ?? widget.exam.title),
          xlsx.TextCellValue(_examTypeText),
          xlsx.TextCellValue(group.studentName ?? latest.studentName ?? '—'),
          xlsx.TextCellValue(group.studentEmail ?? latest.studentEmail ?? '—'),
          xlsx.TextCellValue(_scoreText(latest)),
          xlsx.TextCellValue(_percentageText(latest)),
          xlsx.TextCellValue(latest.correct?.toString() ?? '—'),
          xlsx.TextCellValue(latest.wrong?.toString() ?? '—'),
          xlsx.TextCellValue(latest.unanswered?.toString() ?? '—'),
          xlsx.TextCellValue(group.attemptCount.toString()),
          xlsx.TextCellValue(latest.attemptStatus ?? '—'),
          xlsx.TextCellValue(
            latest.formattedSubmittedDate ?? latest.submittedAt ?? '—',
          ),
        ]);
      }

      final detailsSheet = workbook['Attempt Details'];
      const detailsHeaders = [
        'Exam Name',
        'Student Name',
        'Email',
        'Attempt',
        'Score',
        'Percentage',
        'Correct',
        'Wrong',
        'Unanswered',
        'Status',
        'Submitted Date',
      ];
      detailsSheet.appendRow(
        detailsHeaders.map(xlsx.TextCellValue.new).toList(),
      );
      for (var column = 0; column < detailsHeaders.length; column++) {
        detailsSheet
            .cell(
              xlsx.CellIndex.indexByColumnRow(columnIndex: column, rowIndex: 0),
            )
            .cellStyle = xlsx.CellStyle(
          bold: true,
        );
      }

      for (final group in allGroups) {
        for (var i = 0; i < group.attempts.length; i++) {
          final attempt = group.attempts[i];
          final attNum = _resolveAttemptNumber(attempt, i, group.attempts);
          detailsSheet.appendRow([
            xlsx.TextCellValue(_examTitle ?? widget.exam.title),
            xlsx.TextCellValue(group.studentName ?? attempt.studentName ?? '—'),
            xlsx.TextCellValue(
              group.studentEmail ?? attempt.studentEmail ?? '—',
            ),
            xlsx.TextCellValue('Attempt $attNum'),
            xlsx.TextCellValue(_scoreText(attempt)),
            xlsx.TextCellValue(_percentageText(attempt)),
            xlsx.TextCellValue(attempt.correct?.toString() ?? '—'),
            xlsx.TextCellValue(attempt.wrong?.toString() ?? '—'),
            xlsx.TextCellValue(attempt.unanswered?.toString() ?? '—'),
            xlsx.TextCellValue(attempt.attemptStatus ?? '—'),
            xlsx.TextCellValue(
              attempt.formattedSubmittedDate ?? attempt.submittedAt ?? '—',
            ),
          ]);
        }
      }

      final bytes = workbook.save();
      if (bytes == null || bytes.isEmpty) {
        throw StateError('The Excel workbook could not be generated.');
      }
      final blob = html.Blob([
        bytes,
      ], 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
      final downloadUrl = html.Url.createObjectUrlFromBlob(blob);
      html.AnchorElement(href: downloadUrl)
        ..setAttribute('download', _exportFileName())
        ..click();
      html.Url.revokeObjectUrl(downloadUrl);
      _showExportMessage(
        allGroups.length == allResults.length
            ? 'Exported ${allGroups.length} student result(s).'
            : 'Exported ${allGroups.length} student(s) (${allResults.length} total attempt(s)).',
      );
    } catch (error) {
      _showExportMessage(
        'Unable to export exam results: ${error.toString().replaceFirst('Exception: ', '')}',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  String _scoreText(AcademicExamResultModel result) {
    if (result.score == null) return '—';
    if (result.totalMarks == null) return result.score.toString();
    return '${result.score} / ${result.totalMarks}';
  }

  String _percentageText(AcademicExamResultModel result) {
    final percentage = result.percentage;
    if (percentage == null) return '—';
    final text = percentage.toString();
    return text.endsWith('%') ? text : '$text%';
  }

  String get _examTypeText =>
      widget.exam.isCourseTest ? 'Course Test' : 'Grand Mock Test';

  String _exportFileName() {
    final title = (_examTitle != null && _examTitle!.isNotEmpty)
        ? _examTitle!
        : widget.exam.title;
    final examName = title
        .trim()
        .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '')
        .replaceAll(RegExp(r'\s+'), '_');
    final safeName = examName.isEmpty ? 'Exam' : examName;
    return 'Exam_Results_${safeName}_${DateFormat('yyyy-MM-dd').format(DateTime.now())}.xlsx';
  }

  void _showExportMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final screenSize = MediaQuery.sizeOf(context);
    final screenWidth = screenSize.width;
    final screenHeight = screenSize.height;

    final isDesktopOrLaptop = screenWidth >= 1024;
    final isMobile = screenWidth < 600;

    final dialogWidth = isDesktopOrLaptop
        ? screenWidth
        : (isMobile ? screenWidth - 16 : screenWidth - 40);

    final dialogHeight = isDesktopOrLaptop
        ? screenHeight
        : math.max(320.0, isMobile ? screenHeight - 16 : screenHeight - 40);

    final insetPadding = isDesktopOrLaptop
        ? EdgeInsets.zero
        : EdgeInsets.symmetric(
            horizontal: isMobile ? 8 : 20,
            vertical: isMobile ? 8 : 20,
          );

    final borderRadius = isDesktopOrLaptop
        ? BorderRadius.zero
        : BorderRadius.circular(16);

    return Dialog(
      insetPadding: insetPadding,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: borderRadius),
      child: SizedBox(
        width: dialogWidth,
        height: dialogHeight,
        child: Column(
          children: [
            _buildDialogHeader(theme, colorScheme),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: _buildExamSummary(theme, colorScheme),
            ),
            const Divider(height: 1),
            _buildResultsToolbar(theme, colorScheme),
            Expanded(
              child: _isLoading
                  ? const AdminCardListShimmer(itemCount: 4)
                  : _errorMessage != null
                  ? _buildErrorState(colorScheme)
                  : _filteredStudentGroups.isEmpty
                  ? _buildEmptyState(colorScheme)
                  : LayoutBuilder(
                      builder: (context, constraints) =>
                          constraints.maxWidth < 760
                          ? _buildResultCards(colorScheme)
                          : _buildResultTable(colorScheme),
                    ),
            ),
            if (!_isLoading &&
                _errorMessage == null &&
                _studentGroups.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: AdminPagination(
                  currentPage: _currentPage,
                  totalPages: _totalPages,
                  totalRows: _totalPages <= 1
                      ? _studentGroups.length
                      : _totalResults,
                  rowsPerPage: _pageSize,
                  onPageChanged: (page) => _loadResults(page: page),
                  onRowsPerPageChanged: (limit) =>
                      _loadResults(page: 1, limit: limit),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Done'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDialogHeader(ThemeData theme, ColorScheme colorScheme) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 12, 14),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.assessment_outlined,
                color: colorScheme.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Exam Results',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    (_examTitle != null && _examTitle!.isNotEmpty)
                        ? _examTitle!
                        : (widget.exam.title.isEmpty
                              ? 'Untitled Exam'
                              : widget.exam.title),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Close',
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close_rounded),
            ),
          ],
        ),
      );

  Widget _buildExamSummary(ThemeData theme, ColorScheme colorScheme) {
    final attended = _isLoading || _errorMessage != null
        ? '—'
        : '$_computedStudentsAttended';
    final questions = _totalQuestions ?? widget.exam.totalQuestions;
    final duration = _durationMinutes ?? widget.exam.durationMinutes;

    return LayoutBuilder(
      builder: (context, constraints) {
        final cards = [
          _summaryCard(theme, colorScheme, 'Students Attended', attended),
          _summaryCard(
            theme,
            colorScheme,
            'Total Questions',
            questions.toString(),
          ),
          _summaryCard(theme, colorScheme, 'Duration', '$duration mins'),
        ];
        if (constraints.maxWidth >= 760) {
          return Row(
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(width: 12),
                Expanded(child: cards[i]),
              ],
            ],
          );
        }
        final cardWidth = constraints.maxWidth < 420
            ? constraints.maxWidth
            : (constraints.maxWidth - 12) / 2;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: cards
              .map((card) => SizedBox(width: cardWidth, child: card))
              .toList(),
        );
      },
    );
  }

  Widget _summaryCard(
    ThemeData theme,
    ColorScheme colorScheme,
    String label,
    String value,
  ) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    decoration: BoxDecoration(
      color: colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: colorScheme.outlineVariant),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );

  Widget _buildResultsToolbar(ThemeData theme, ColorScheme colorScheme) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final searchField = SizedBox(
              width: constraints.maxWidth < 540
                  ? double.infinity
                  : constraints.maxWidth * 0.42,
              child: TextField(
                controller: _searchController,
                onChanged: _onSearchChanged,
                decoration: InputDecoration(
                  hintText: 'Search student name or email...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _searchController.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          onPressed: () {
                            _searchController.clear();
                            _searchDebounce?.cancel();
                            _search = '';
                            _loadResults(page: 1);
                          },
                          icon: const Icon(Icons.close_rounded),
                        ),
                  filled: true,
                  fillColor: theme.colorScheme.surfaceContainerLow,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            );
            final exportButton = FilledButton.icon(
              onPressed: _isExporting || _isLoading || _studentGroups.isEmpty
                  ? null
                  : _exportResults,
              icon: _isExporting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.file_download_outlined, size: 18),
              label: Text(_isExporting ? 'Exporting...' : 'Export Excel'),
            );
            if (constraints.maxWidth < 540) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Student Results', style: theme.textTheme.titleLarge),
                  const SizedBox(height: 12),
                  searchField,
                  const SizedBox(height: 8),
                  Align(alignment: Alignment.centerLeft, child: exportButton),
                ],
              );
            }
            return Row(
              children: [
                Expanded(
                  child: Text(
                    'Student Results',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                searchField,
                const SizedBox(width: 12),
                exportButton,
              ],
            );
          },
        ),
      );

  Widget _buildErrorState(ColorScheme colorScheme) => Center(
    child: SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 48, color: colorScheme.error),
            const SizedBox(height: 12),
            Text(
              _errorMessage ?? 'Unable to load exam results.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _loadResults,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _buildEmptyState(ColorScheme colorScheme) => Center(
    child: SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.assignment_outlined,
              size: 48,
              color: colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
            Text(
              _search.isEmpty
                  ? 'No student attempts recorded yet'
                  : 'No students found for "$_search"',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              _search.isEmpty
                  ? 'Student scores will appear here once students submit this test.'
                  : 'Try searching with a different name or email.',
              textAlign: TextAlign.center,
              style: TextStyle(color: colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _loadResults,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Refresh'),
            ),
          ],
        ),
      ),
    ),
  );

  ({int count, bool isPreview}) _getAttemptInfo(
    AcademicExamResultModel result,
  ) {
    final data = result.data;
    final potentialKeys = [
      'attemptNumber',
      'attempt_number',
      'attempt',
      'attemptsNumber',
      'attemptCount',
      'attempts',
      'totalAttempts',
      'attemptsCount',
      'attempt_count',
      'total_attempts',
    ];
    for (final key in potentialKeys) {
      final val = data[key];
      if (val is int && val > 0) {
        return (count: val, isPreview: false);
      }
      if (val is num && val > 0) {
        return (count: val.toInt(), isPreview: false);
      }
      if (val is String) {
        final parsed = int.tryParse(val.trim());
        if (parsed != null && parsed > 0) {
          return (count: parsed, isPreview: false);
        }
      }
    }
    final attemptsList =
        data['attempts'] ?? data['attemptHistory'] ?? data['history'];
    if (attemptsList is List && attemptsList.isNotEmpty) {
      return (count: attemptsList.length, isPreview: false);
    }

    if (result.resultId != null && result.resultId!.isNotEmpty) {
      return (count: 1, isPreview: false);
    }

    return (count: 1, isPreview: true);
  }

  ({int count, bool isPreview}) _getGroupAttemptInfo(StudentExamGroup group) {
    if (group.attemptCount > 1) {
      return (count: group.attemptCount, isPreview: false);
    }
    return _getAttemptInfo(group.latestAttempt);
  }

  String _formatGroupAttempts(StudentExamGroup group) {
    final info = _getGroupAttemptInfo(group);
    return info.isPreview ? '${info.count} (Preview)' : '${info.count}';
  }

  int _resolveAttemptNumber(
    AcademicExamResultModel attempt,
    int index,
    List<AcademicExamResultModel> allAttempts,
  ) {
    return attempt.parsedAttemptNumber ?? (index + 1);
  }

  Widget _buildResultTable(ColorScheme colorScheme) {
    final groups = _filteredStudentGroups;
    final columns = _availableColumns();
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth - 32;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: colorScheme.outlineVariant.withValues(alpha: 0.5),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.02),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: SingleChildScrollView(
              scrollDirection: Axis.vertical,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: availableWidth > 0 ? availableWidth : 0,
                  ),
                  child: Theme(
                    data: Theme.of(context).copyWith(
                      dividerColor: colorScheme.outlineVariant.withValues(
                        alpha: 0.4,
                      ),
                    ),
                    child: DataTable(
                      headingRowColor: WidgetStateProperty.all(
                        const Color(0xFFF8FAFC),
                      ),
                      horizontalMargin: 20,
                      columnSpacing: 28,
                      headingRowHeight: 48,
                      dataRowMinHeight: 52,
                      dataRowMaxHeight: 58,
                      border: TableBorder(
                        horizontalInside: BorderSide(
                          color: colorScheme.outlineVariant.withValues(
                            alpha: 0.35,
                          ),
                          width: 1,
                        ),
                      ),
                      columns: columns
                          .map(
                            (column) => DataColumn(
                              label: Text(
                                column.label,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                  color: Color(0xFF475569),
                                ),
                              ),
                            ),
                          )
                          .toList(),
                      rows: groups
                          .map(
                            (group) => DataRow(
                              cells: columns
                                  .map(
                                    (column) =>
                                        _groupCell(group, column, colorScheme),
                                  )
                                  .toList(),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  List<_GroupColumn> _availableColumns() {
    bool any(bool Function(AcademicExamResultModel) hasValue) =>
        _studentGroups.any((g) => hasValue(g.latestAttempt));
    return [
      if (_studentGroups.any(
        (g) => (g.studentName ?? g.latestAttempt.studentName) != null,
      ))
        _GroupColumn(
          'Student',
          (g) => g.studentName ?? g.latestAttempt.studentName,
        ),
      if (_studentGroups.any(
        (g) => (g.studentEmail ?? g.latestAttempt.studentEmail) != null,
      ))
        _GroupColumn(
          'Email',
          (g) => g.studentEmail ?? g.latestAttempt.studentEmail,
        ),
      if (any((r) => r.score != null))
        _GroupColumn('Score', (g) => g.latestAttempt.score),
      if (any((r) => r.percentage != null))
        _GroupColumn(
          'Percentage',
          (g) => g.latestAttempt.percentage,
          suffix: '%',
        ),
      if (any((r) => r.correct != null))
        _GroupColumn('Correct', (g) => g.latestAttempt.correct),
      if (any((r) => r.wrong != null))
        _GroupColumn('Wrong', (g) => g.latestAttempt.wrong),
      if (any((r) => r.unanswered != null))
        _GroupColumn('Unanswered', (g) => g.latestAttempt.unanswered),
      _GroupColumn('Attempts', (g) => _formatGroupAttempts(g)),
      if (any((r) => r.submittedAt != null))
        _GroupColumn(
          'Submitted Date',
          (g) =>
              g.latestAttempt.formattedSubmittedDate ??
              g.latestAttempt.submittedAt,
        ),
      const _GroupColumn('Action', null, isAction: true),
    ];
  }

  DataCell _groupCell(
    StudentExamGroup group,
    _GroupColumn column,
    ColorScheme colorScheme,
  ) {
    if (column.isAction) {
      return DataCell(
        TextButton(
          onPressed: () => _showStudentDetails(group),
          child: const Text('Details'),
        ),
      );
    }
    if (column.label == 'Attempts') {
      final info = _getGroupAttemptInfo(group);
      if (info.isPreview) {
        return DataCell(
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: colorScheme.outlineVariant),
            ),
            child: Text(
              '${info.count} (Preview)',
              style: TextStyle(
                fontSize: 13,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        );
      }
      return DataCell(Text('${info.count}'));
    }
    final latest = group.latestAttempt;
    final value = column.valueOf?.call(group);
    if (column.label == 'Score' && value != null && latest.totalMarks != null) {
      return DataCell(Text('$value / ${latest.totalMarks}'));
    }
    return DataCell(Text(_withSuffix(value, column.suffix)));
  }

  String _withSuffix(Object? value, String suffix) {
    if (value == null) return '—';
    final text = value.toString();
    return suffix.isNotEmpty && !text.endsWith(suffix) ? '$text$suffix' : text;
  }

  Widget _buildResultCards(ColorScheme colorScheme) {
    final groups = _filteredStudentGroups;
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: groups.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final group = groups[index];
        final latest = group.latestAttempt;
        final title =
            group.studentName ??
            group.studentEmail ??
            latest.studentName ??
            latest.studentEmail ??
            'Student Result';
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          if (group.studentEmail != null &&
                              group.studentName != null) ...[
                            const SizedBox(height: 4),
                            Text(group.studentEmail!),
                          ],
                        ],
                      ),
                    ),
                    if (group.attemptCount > 1)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: colorScheme.secondaryContainer,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${group.attemptCount} Attempts',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: colorScheme.onSecondaryContainer,
                          ),
                        ),
                      ),
                  ],
                ),
                const Divider(height: 24),
                if (latest.score != null)
                  _resultDetailLine(
                    'Score',
                    latest.totalMarks == null
                        ? latest.score.toString()
                        : '${latest.score} / ${latest.totalMarks}',
                  ),
                if (latest.percentage != null)
                  _resultDetailLine(
                    'Percentage',
                    _withSuffix(latest.percentage, '%'),
                  ),
                if (latest.totalAttempted != null)
                  _resultDetailLine(
                    'Total Attempted',
                    '${latest.totalAttempted}',
                  ),
                if (latest.correct != null)
                  _resultDetailLine('Correct', '${latest.correct}'),
                if (latest.wrong != null)
                  _resultDetailLine('Wrong', '${latest.wrong}'),
                if (latest.unanswered != null)
                  _resultDetailLine('Unanswered', '${latest.unanswered}'),
                _resultDetailLine('Attempts', _formatGroupAttempts(group)),
                if (latest.submittedAt != null)
                  _resultDetailLine(
                    'Submitted Date',
                    latest.formattedSubmittedDate ?? latest.submittedAt!,
                  ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => _showStudentDetails(group),
                    icon: const Icon(Icons.open_in_new_rounded, size: 16),
                    label: const Text('Details'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _resultDetailLine(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        const SizedBox(width: 12),
        Flexible(child: Text(value, textAlign: TextAlign.end)),
      ],
    ),
  );

  void _showStudentDetails(StudentExamGroup group) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final totalAttempts = group.attemptCount;
    final studentName =
        group.studentName ??
        group.latestAttempt.studentName ??
        'Student Result';
    final studentEmail = group.studentEmail ?? group.latestAttempt.studentEmail;

    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                Icons.history_edu_outlined,
                size: 20,
                color: colorScheme.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    studentName,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (studentEmail != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      studentEmail,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close_rounded, size: 20),
              tooltip: 'Close',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
        content: SizedBox(
          width: 500,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Attempt History',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: colorScheme.outlineVariant,
                          width: 0.8,
                        ),
                      ),
                      child: Text(
                        totalAttempts == 1
                            ? '1 Attempt'
                            : '$totalAttempts Attempts',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ...group.attempts.asMap().entries.map((entry) {
                  final index = entry.key;
                  final attempt = entry.value;
                  final isLatest = index == group.attempts.length - 1;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _buildAttemptCard(
                      theme: theme,
                      colorScheme: colorScheme,
                      attempt: attempt,
                      index: index,
                      totalAttempts: totalAttempts,
                      isLatest: isLatest,
                      allAttempts: group.attempts,
                    ),
                  );
                }),
                const Divider(),
                const SizedBox(height: 8),
                Text(
                  'Record Details',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                ..._buildRecordDetails(group).map(
                  (detail) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 2,
                          child: Text(
                            detail.label,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(flex: 3, child: Text(detail.value.toString())),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  List<({String label, Object value})> _buildRecordDetails(
    StudentExamGroup group,
  ) {
    final details = <({String label, Object value})>[];
    final bestScore = group.bestScore;
    for (final detail in group.latestAttempt.availableDetails) {
      if (detail.label == 'Score') {
        details.add((label: 'Latest Score', value: detail.value));
        if (bestScore != null) {
          details.add((label: 'Best Score', value: bestScore));
        }
      } else {
        details.add(detail);
      }
    }
    return details;
  }

  Widget _buildAttemptCard({
    required ThemeData theme,
    required ColorScheme colorScheme,
    required AcademicExamResultModel attempt,
    required int index,
    required int totalAttempts,
    required bool isLatest,
    required List<AcademicExamResultModel> allAttempts,
  }) {
    final attemptNumber = _resolveAttemptNumber(attempt, index, allAttempts);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isLatest && totalAttempts > 1
              ? colorScheme.primary.withValues(alpha: 0.5)
              : colorScheme.outlineVariant,
          width: isLatest && totalAttempts > 1 ? 1.4 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isLatest && totalAttempts > 1
                            ? colorScheme.primary
                            : colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'Attempt $attemptNumber',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          color: isLatest && totalAttempts > 1
                              ? colorScheme.onPrimary
                              : colorScheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                    if (isLatest && totalAttempts > 1)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: colorScheme.outlineVariant,
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          'Latest',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (attempt.submittedAt != null) ...[
                const SizedBox(width: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.access_time_rounded,
                      size: 14,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      attempt.formattedSubmittedDate ?? attempt.submittedAt!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _detailMetricBox(
                  theme,
                  colorScheme,
                  'Score',
                  _scoreText(attempt),
                  subtitle: _percentageText(attempt),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _detailMetricBox(
                  theme,
                  colorScheme,
                  'Percentage',
                  _percentageText(attempt),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _detailMetricBox(
                  theme,
                  colorScheme,
                  'Correct',
                  '${attempt.correct ?? '—'}',
                  accentColor: Colors.green.shade700,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _detailMetricBox(
                  theme,
                  colorScheme,
                  'Wrong',
                  '${attempt.wrong ?? '—'}',
                  accentColor: Colors.red.shade700,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _detailMetricBox(
                  theme,
                  colorScheme,
                  'Unanswered',
                  '${attempt.unanswered ?? '—'}',
                  accentColor: Colors.orange.shade800,
                ),
              ),
            ],
          ),
          if (attempt.submittedAt != null) ...[
            const SizedBox(height: 10),
            Text(
              'Submission: ${attempt.formattedSubmittedDate ?? attempt.submittedAt!}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _detailMetricBox(
    ThemeData theme,
    ColorScheme colorScheme,
    String label,
    String value, {
    String? subtitle,
    Color? accentColor,
  }) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    decoration: BoxDecoration(
      color: colorScheme.surface,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(
        color: colorScheme.outlineVariant.withValues(alpha: 0.6),
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 6,
          children: [
            Text(
              value,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: accentColor,
              ),
            ),
            if (subtitle != null)
              Text(
                subtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ],
    ),
  );
}

class _GroupColumn {
  final String label;
  final Object? Function(StudentExamGroup group)? valueOf;
  final String suffix;
  final bool isAction;

  const _GroupColumn(
    this.label,
    this.valueOf, {
    this.suffix = '',
    this.isAction = false,
  });
}
