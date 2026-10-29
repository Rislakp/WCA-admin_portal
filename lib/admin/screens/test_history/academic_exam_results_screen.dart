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
  int _currentPage = 1;
  int _pageSize = 20;
  int _totalResults = 0;
  int _totalPages = 1;
  String _search = '';
  int _loadRequestId = 0;
  bool _isExporting = false;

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
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      _search = value.trim();
      _loadResults(page: 1);
    });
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
        _currentPage = response.pagination.page;
        _pageSize = response.pagination.limit;
        _totalResults = response.pagination.total;
        _totalPages = response.pagination.totalPages;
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
    if (_isExporting || _totalResults == 0) return;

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
        allResults.addAll(response.data.where(
          (result) =>
              result.examId == null ||
              result.examId!.trim().isEmpty ||
              result.examId!.trim() == widget.exam.id.trim(),
        ));
        totalPages = response.pagination.totalPages;
        page++;
      } while (page <= totalPages);

      if (allResults.isEmpty) {
        _showExportMessage('No student results available to export.');
        return;
      }

      final workbook = xlsx.Excel.createExcel();
      final sheet = workbook['Sheet1'];
      const headers = [
        'Exam Name', 'Exam Type', 'Student Name', 'Email', 'Score', 'Percentage',
        'Correct', 'Wrong', 'Unanswered', 'Attempts', 'Status', 'Submitted Date',
      ];
      sheet.appendRow(headers.map(xlsx.TextCellValue.new).toList());
      for (var column = 0; column < headers.length; column++) {
        sheet.cell(xlsx.CellIndex.indexByColumnRow(
          columnIndex: column,
          rowIndex: 0,
        )).cellStyle = xlsx.CellStyle(bold: true);
      }

      for (final result in allResults) {
        sheet.appendRow([
          xlsx.TextCellValue(widget.exam.title),
          xlsx.TextCellValue(_examTypeText),
          xlsx.TextCellValue(result.studentName ?? '—'),
          xlsx.TextCellValue(result.studentEmail ?? '—'),
          xlsx.TextCellValue(_scoreText(result)),
          xlsx.TextCellValue(_percentageText(result)),
          xlsx.TextCellValue(result.correct?.toString() ?? '—'),
          xlsx.TextCellValue(result.wrong?.toString() ?? '—'),
          xlsx.TextCellValue(result.unanswered?.toString() ?? '—'),
          xlsx.TextCellValue(result.attempts?.toString() ?? '1'),
          xlsx.TextCellValue(result.attemptStatus ?? '—'),
          xlsx.TextCellValue(result.submittedAt ?? '—'),
        ]);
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
      _showExportMessage('Exported ${allResults.length} student result(s).');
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
    final examName = widget.exam.title
        .trim()
        .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '')
        .replaceAll(RegExp(r'\s+'), '_');
    final safeName = examName.isEmpty ? 'Exam' : examName;
    return 'Exam_Results_${safeName}_${DateFormat('yyyy-MM-dd').format(DateTime.now())}.xlsx';
  }

  void _showExportMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final screenSize = MediaQuery.sizeOf(context);
    final isNarrow = screenSize.width < 700;

    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: isNarrow ? 12 : 32,
        vertical: isNarrow ? 12 : 24,
      ),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: SizedBox(
        width: math.min(1120.0, screenSize.width - (isNarrow ? 24 : 64)),
        height: math.min(
          820.0,
          screenSize.height - (screenSize.height < 600 ? 24 : 64),
        ),
        child: Column(
          children: [
            _buildDialogHeader(theme, colorScheme),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: _buildExamSummary(theme, colorScheme),
            ),
            const Divider(height: 1),
            _buildResultsToolbar(theme, colorScheme),
            Expanded(
              child: _isLoading
                  ? const AdminCardListShimmer(itemCount: 4)
                  : _errorMessage != null
                  ? _buildErrorState(colorScheme)
                  : _results.isEmpty
                  ? _buildEmptyState(colorScheme)
                  : LayoutBuilder(
                      builder: (context, constraints) =>
                          constraints.maxWidth < 760
                          ? _buildResultCards(colorScheme)
                          : _buildResultTable(colorScheme),
                    ),
            ),
            if (!_isLoading && _errorMessage == null && _totalResults > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: AdminPagination(
                  currentPage: _currentPage,
                  totalPages: _totalPages,
                  totalRows: _totalResults,
                  rowsPerPage: _pageSize,
                  onPageChanged: (page) => _loadResults(page: page),
                  onRowsPerPageChanged: (limit) =>
                      _loadResults(page: 1, limit: limit),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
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
        padding: const EdgeInsets.fromLTRB(20, 18, 12, 14),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.assessment_outlined, color: colorScheme.primary),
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
                    widget.exam.title.isEmpty
                        ? 'Untitled Exam'
                        : widget.exam.title,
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
        : _totalResults.toString();
    return LayoutBuilder(
      builder: (context, constraints) {
        final cards = [
          _summaryCard(theme, colorScheme, 'Students Attended', attended),
          _summaryCard(
            theme,
            colorScheme,
            'Total Questions',
            widget.exam.totalQuestions.toString(),
          ),
          _summaryCard(
            theme,
            colorScheme,
            'Duration',
            '${widget.exam.durationMinutes} mins',
          ),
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
  ) =>
      Container(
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
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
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
              onPressed: _isExporting || _isLoading || _totalResults == 0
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

  Widget _buildResultTable(ColorScheme colorScheme) {
    final columns = _availableColumns();
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columns: columns
              .map((column) => DataColumn(label: Text(column.label)))
              .toList(),
          rows: _results
              .map(
                (result) => DataRow(
                  cells: columns
                      .map((column) => _resultCell(result, column))
                      .toList(),
                ),
              )
              .toList(),
        ),
      ),
    );
  }

  List<_ResultColumn> _availableColumns() {
    bool any(bool Function(AcademicExamResultModel) hasValue) =>
        _results.any(hasValue);
    return [
      if (any((result) => result.studentName != null))
        _ResultColumn('Student', (result) => result.studentName),
      if (any((result) => result.studentEmail != null))
        _ResultColumn('Email', (result) => result.studentEmail),
      if (any((result) => result.score != null))
        _ResultColumn('Score', (result) => result.score),
      if (any((result) => result.percentage != null))
        _ResultColumn('Percentage', (result) => result.percentage, suffix: '%'),
      if (any((result) => result.correct != null))
        _ResultColumn('Correct', (result) => result.correct),
      if (any((result) => result.wrong != null))
        _ResultColumn('Wrong', (result) => result.wrong),
      if (any((result) => result.unanswered != null))
        _ResultColumn('Unanswered', (result) => result.unanswered),
      if (any((result) => result.attemptStatus != null))
        _ResultColumn('Status', (result) => result.attemptStatus),
      if (any((result) => result.submittedAt != null))
        _ResultColumn('Submitted Date', (result) => result.submittedAt),
      if (any((result) => result.resultId != null))
        const _ResultColumn('Action', null, isAction: true),
    ];
  }

  DataCell _resultCell(AcademicExamResultModel result, _ResultColumn column) {
    if (column.isAction) {
      return DataCell(
        TextButton(
          onPressed: () => _showResultDetails(result),
          child: const Text('Details'),
        ),
      );
    }
    final value = column.valueOf?.call(result);
    if (column.label == 'Score' && value != null && result.totalMarks != null) {
      return DataCell(Text('$value / ${result.totalMarks}'));
    }
    return DataCell(Text(_withSuffix(value, column.suffix)));
  }

  String _withSuffix(Object? value, String suffix) {
    if (value == null) return '—';
    final text = value.toString();
    return suffix.isNotEmpty && !text.endsWith(suffix) ? '$text$suffix' : text;
  }

  Widget _buildResultCards(ColorScheme colorScheme) => ListView.separated(
    padding: const EdgeInsets.all(16),
    itemCount: _results.length,
    separatorBuilder: (_, _) => const SizedBox(height: 12),
    itemBuilder: (context, index) {
      final result = _results[index];
      final title =
          result.studentName ?? result.studentEmail ?? 'Student Result';
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              if (result.studentEmail != null &&
                  result.studentName != null) ...[
                const SizedBox(height: 4),
                Text(result.studentEmail!),
              ],
              const Divider(height: 24),
              if (result.score != null)
                _resultDetailLine(
                  'Score',
                  result.totalMarks == null
                      ? result.score.toString()
                      : '${result.score} / ${result.totalMarks}',
                ),
              if (result.percentage != null)
                _resultDetailLine(
                  'Percentage',
                  _withSuffix(result.percentage, '%'),
                ),
              if (result.totalAttempted != null)
                _resultDetailLine(
                  'Total Attempted',
                  '${result.totalAttempted}',
                ),
              if (result.correct != null)
                _resultDetailLine('Correct', '${result.correct}'),
              if (result.wrong != null)
                _resultDetailLine('Wrong', '${result.wrong}'),
              if (result.unanswered != null)
                _resultDetailLine('Unanswered', '${result.unanswered}'),
              if (result.attemptStatus != null)
                _resultDetailLine('Status', result.attemptStatus!),
              if (result.submittedAt != null)
                _resultDetailLine('Submitted Date', result.submittedAt!),
              if (result.resultId != null) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => _showResultDetails(result),
                    icon: const Icon(Icons.open_in_new_rounded, size: 16),
                    label: const Text('Details'),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    },
  );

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

  void _showResultDetails(AcademicExamResultModel result) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(result.studentName ?? 'Student Result'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: result.availableDetails
                  .map(
                    (detail) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 2,
                            child: Text(
                              detail.label,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(child: Text(detail.value.toString())),
                        ],
                      ),
                    ),
                  )
                  .toList(),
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
}

class _ResultColumn {
  final String label;
  final Object? Function(AcademicExamResultModel result)? valueOf;
  final String suffix;
  final bool isAction;

  const _ResultColumn(
    this.label,
    this.valueOf, {
    this.suffix = '',
    this.isAction = false,
  });
}
