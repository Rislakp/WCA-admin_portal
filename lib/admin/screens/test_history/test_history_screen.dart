import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:homeopathy/models/exam_summary_model.dart';
import 'package:homeopathy/models/exam_detail_model.dart';
import 'package:homeopathy/services/exam_service.dart';
import 'package:homeopathy/services/course_api_service.dart';
import 'package:homeopathy/admin/models/admin_menu_item.dart';
import 'package:homeopathy/admin/providers/drawer_provider.dart';
import 'package:homeopathy/admin/screens/grandmocktest/provider/test_provider.dart';
import 'package:homeopathy/admin/screens/grandmocktest/widgets/structured_mcq_widgets.dart';
import 'package:homeopathy/admin/screens/test_history/academic_exam_results_screen.dart';
import 'package:homeopathy/admin/widgets/common/admin_pagination.dart';
import 'package:homeopathy/admin/widgets/common/app_shimmer.dart';
import 'package:provider/provider.dart';

// ---------------------------------------------------------------------------
// Academic Test History - UI styled to match Unani Test History.
// All data comes from the existing Academic/Course Test APIs (ExamService).
// No Unani APIs are used here.
// ---------------------------------------------------------------------------

/// Screen to display the history and list of all created Academic/Course exams.
class TestHistoryScreen extends StatefulWidget {
  const TestHistoryScreen({super.key});

  @override
  State<TestHistoryScreen> createState() => _TestHistoryScreenState();
}

class _TestHistoryScreenState extends State<TestHistoryScreen> {
  final ExamService _examService = ExamService();
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;

  String _searchQuery = '';
  String _selectedFilter = 'All Tests';

  bool _isLoading = true;
  String? _errorMessage;
  List<ExamSummaryModel> _exams = [];
  int _currentPage = 1;
  int _pageSize = 10;
  String? _openingEditId;

  List<ExamSummaryModel> get _filteredExams {
    List<ExamSummaryModel> list = _exams;
    if (_selectedFilter == 'Grand Mock Test') {
      list = list.where((e) => !e.isCourseTest).toList();
    } else if (_selectedFilter == 'Course Test') {
      list = list.where((e) => e.isCourseTest).toList();
    }
    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      list = list
          .where(
            (e) =>
                e.title.toLowerCase().contains(q) ||
                e.id.toLowerCase().contains(q) ||
                (e.displayCourseName?.toLowerCase().contains(q) ?? false) ||
                (e.courseName?.toLowerCase().contains(q) ?? false),
          )
          .toList();
    }
    return list;
  }

  int get _allCount => _exams.length;
  int get _grandMockCount => _exams.where((e) => !e.isCourseTest).length;
  int get _courseTestCount => _exams.where((e) => e.isCourseTest).length;

  @override
  void initState() {
    super.initState();
    _loadExams();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String query) {
    if (_debounce?.isActive ?? false) _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) {
        setState(() {
          _searchQuery = query.trim();
          _currentPage = 1;
        });
      }
    });
  }

  Future<void>? _inFlightLoadExams;

  Future<void> _loadExams({bool force = false}) async {
    if (!mounted) return;
    if (_inFlightLoadExams != null) {
      return _inFlightLoadExams!;
    }
    if (_exams.isNotEmpty && !force) {
      return;
    }
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    _inFlightLoadExams = _performLoadExams(force: force).whenComplete(() {
      _inFlightLoadExams = null;
    });
    return _inFlightLoadExams!;
  }

  final CourseApiService _courseApiService = CourseApiService();
  Map<String, String> _courseMap = {};

  Future<Map<String, String>> _fetchCourseMap({bool force = false}) async {
    if (!force && _courseMap.isNotEmpty) {
      return _courseMap;
    }
    try {
      final courses = await _courseApiService.getCourses();
      final map = <String, String>{};
      for (final c in courses) {
        final id = c.id.trim();
        final title = c.title.trim();
        if (id.isNotEmpty && title.isNotEmpty) {
          map[id] = title;
          map[id.toLowerCase()] = title;
        }
      }
      _courseMap = map;
      return map;
    } catch (e) {
      debugPrint('[TestHistoryScreen] Could not load courses for name resolution: $e');
      return _courseMap;
    }
  }

  Future<void> _performLoadExams({bool force = false}) async {
    try {
      final results = await Future.wait([
        _examService.getGrandMockExams(forceRefresh: force),
        _fetchCourseMap(force: force),
      ]);
      final list = results[0] as List<ExamSummaryModel>;
      final map = results[1] as Map<String, String>;

      final resolvedList = list
          .map((e) => e.resolveCourseNames(map))
          .toList();

      if (mounted) {
        setState(() {
          _exams = resolvedList;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceAll('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  void _deleteExamFromUi(ExamSummaryModel exam) {
    setState(() {
      _exams.removeWhere((e) => e.id == exam.id);
    });
    if (mounted) {
      final label = exam.title.isNotEmpty ? exam.title : 'Exam';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Test "$label" deleted successfully.'),
          backgroundColor: Theme.of(context).colorScheme.primary,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _openViewDialog(ExamSummaryModel exam) {
    showDialog(
      context: context,
      builder: (_) =>
          _AcademicViewTestDialog(
            exam: exam,
            examService: _examService,
            courseMap: _courseMap,
          ),
    );
  }

  void _openExamResults(ExamSummaryModel exam) {
    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => AcademicExamResultsDialog(exam: exam),
    );
  }

  Future<void> _openEditBuilder(ExamSummaryModel exam) async {
    setState(() => _openingEditId = exam.id);
    try {
      final detail = await _examService.getExamDetailsById(exam.id);
      if (!mounted) return;
      context.read<GrandMockProvider>().loadExamForEdit(detail);
      context.read<DrawerProvider>().selectMenu(AdminMenuItem.grandmocktest);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Unable to open exam: ${error.toString().replaceFirst('Exception: ', '')}',
          ),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _openingEditId = null);
    }
  }

  void _openDeleteDialog(ExamSummaryModel exam) {
    showDialog(
      context: context,
      builder: (_) => _AcademicDeleteTestDialog(
        exam: exam,
        examService: _examService,
        onSuccess: () => _deleteExamFromUi(exam),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Column(
        children: [
          _buildSearchBar(theme, colorScheme),
          _buildFilterChips(theme, colorScheme),
          const Divider(height: 1),
          Expanded(
            child: _isLoading
                ? _buildLoadingState()
                : _errorMessage != null
                ? _buildErrorState(theme, colorScheme)
                : _buildContent(theme, colorScheme),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar(ThemeData theme, ColorScheme colorScheme) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      color: theme.cardColor,
      child: TextField(
        controller: _searchController,
        onChanged: _onSearchChanged,
        decoration: InputDecoration(
          hintText: 'Search test title or ID...',
          prefixIcon: const Icon(
            Icons.search_rounded,
            color: Color(0xFF64748B),
          ),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear_rounded, size: 18),
                  onPressed: () {
                    _searchController.clear();
                    setState(() {
                      _searchQuery = '';
                    });
                  },
                )
              : null,
          filled: true,
          fillColor: theme.scaffoldBackgroundColor,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 12,
          ),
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
            borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChips(ThemeData theme, ColorScheme colorScheme) {
    final filters = [
      {'label': 'All Tests', 'count': _allCount},
      {'label': 'Grand Mock Test', 'count': _grandMockCount},
      {'label': 'Course Test', 'count': _courseTestCount},
    ];
    return Container(
      width: double.infinity,
      color: colorScheme.surface,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: filters.map((f) {
            final label = f['label'] as String;
            final count = f['count'] as int;
            final isSelected = _selectedFilter == label;
            return Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilterChip(
                selected: isSelected,
                showCheckmark: false,
                label: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: isSelected
                            ? Colors.white
                            : colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? Colors.white.withValues(alpha: 0.25)
                            : colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _isLoading ? '...' : '$count',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: isSelected
                              ? Colors.white
                              : colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
                selectedColor: colorScheme.primary,
                backgroundColor: colorScheme.surfaceContainerLow,
                side: BorderSide(
                  color: isSelected
                      ? colorScheme.primary
                      : colorScheme.outlineVariant,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                onSelected: (selected) {
                  if (selected) {
                    setState(() {
                      _selectedFilter = label;
                      _currentPage = 1;
                    });
                  }
                },
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildContent(ThemeData theme, ColorScheme colorScheme) {
    final filtered = _filteredExams;
    if (_exams.isEmpty) {
      return _buildEmptyState(
        icon: Icons.assignment_outlined,
        title: 'No tests found',
        subtitle: 'There are no exams created yet.',
        actionLabel: 'Refresh',
        onAction: _loadExams,
        colorScheme: colorScheme,
        theme: theme,
      );
    }
    if (filtered.isEmpty) {
      final isSearch = _searchQuery.isNotEmpty;
      return _buildEmptyState(
        icon: isSearch
            ? Icons.search_off_rounded
            : Icons.filter_list_off_rounded,
        title: isSearch
            ? 'No results for "$_searchQuery"'
            : 'No $_selectedFilter found',
        subtitle: isSearch
            ? 'No tests match your search query.'
            : 'No exams match the selected filter.',
        actionLabel: isSearch ? 'Clear Search' : 'Show All Tests',
        onAction: () {
          if (isSearch) {
            _searchController.clear();
            setState(() => _searchQuery = '');
          } else {
            setState(() => _selectedFilter = 'All Tests');
          }
        },
        colorScheme: colorScheme,
        theme: theme,
      );
    }
    final totalRows = filtered.length;
    final totalPages = (totalRows / _pageSize).ceil().clamp(1, 999999);
    final validPage = _currentPage.clamp(1, totalPages);
    final startIndex = (validPage - 1) * _pageSize;
    final endIndex = (startIndex + _pageSize).clamp(0, totalRows);
    final pageItems = filtered.sublist(startIndex, endIndex);

    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: _loadExams,
            color: colorScheme.primary,
            backgroundColor: colorScheme.surface,
            child: ListView.separated(
              padding: const EdgeInsets.all(20),
              itemCount: pageItems.length,
              separatorBuilder: (_, _) => const SizedBox(height: 16),
              itemBuilder: (context, index) {
                final exam = pageItems[index];
                return _AcademicTestCard(
                  exam: exam,
                  onView: () => _openViewDialog(exam),
                  onResults: () => _openExamResults(exam),
                  onEdit: () => _openEditBuilder(exam),
                  isOpeningEdit: _openingEditId == exam.id,
                  onDelete: () => _openDeleteDialog(exam),
                );
              },
            ),
          ),
        ),
        if (totalRows > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: AdminPagination(
              currentPage: validPage,
              totalPages: totalPages,
              totalRows: totalRows,
              rowsPerPage: _pageSize,
              onPageChanged: (page) {
                setState(() => _currentPage = page);
              },
              onRowsPerPageChanged: (size) {
                setState(() {
                  _pageSize = size;
                  _currentPage = 1;
                });
              },
            ),
          ),
      ],
    );
  }

  Widget _buildLoadingState() {
    return const AdminCardListShimmer(itemCount: 6);
  }

  Widget _buildErrorState(ThemeData theme, ColorScheme colorScheme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 56, color: colorScheme.error),
            const SizedBox(height: 16),
            Text(
              'Failed to load test history',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _errorMessage ?? 'An error occurred while fetching tests.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _loadExams,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Retry'),
              style: ElevatedButton.styleFrom(
                backgroundColor: colorScheme.primary,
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
      ),
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
    required String actionLabel,
    required VoidCallback onAction,
    required ColorScheme colorScheme,
    required ThemeData theme,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: colorScheme.onSurfaceVariant),
            const SizedBox(height: 16),
            Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(
                color: colorScheme.onSurface,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ActionChip(label: Text(actionLabel), onPressed: onAction),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// Academic Test Card – visually identical to UnaniTestCard
// =============================================================================

typedef _AcademicTestCard = AcademicTestCard;

class AcademicTestCard extends StatelessWidget {
  final ExamSummaryModel exam;
  final VoidCallback onView;
  final VoidCallback onResults;
  final VoidCallback onEdit;
  final bool isOpeningEdit;
  final VoidCallback onDelete;

  const AcademicTestCard({
    super.key,
    required this.exam,
    required this.onView,
    required this.onResults,
    required this.onEdit,
    required this.isOpeningEdit,
    required this.onDelete,
  });

  String _formatDate(DateTime? dt) {
    if (dt != null) return DateFormat('MMM dd, yyyy').format(dt);
    return 'N/A';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final String title = exam.title.isNotEmpty ? exam.title : 'Untitled Exam';
    final bool isCourseTest = exam.isCourseTest;
    final String displayType = isCourseTest ? 'Course Test' : 'Grand Mock Test';
    final String dateString = _formatDate(exam.createdAt);

    final badgeBg = isDark
        ? colorScheme.primaryContainer.withValues(alpha: 0.4)
        : colorScheme.primary.withValues(alpha: 0.08);
    final badgeBorder = colorScheme.primary.withValues(alpha: 0.25);
    final badgeTextColor = isDark
        ? colorScheme.primaryContainer
        : colorScheme.primary;

    final badgeRow = Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _ExamStatusBadge(status: exam.status),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: badgeBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: badgeBorder),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isCourseTest ? Icons.menu_book_rounded : Icons.school_rounded,
                size: 15,
                color: badgeTextColor,
              ),
              const SizedBox(width: 6),
              Text(
                displayType,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: badgeTextColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );

    final String? displayCourseName =
        exam.displayCourseName ??
        (exam.courseName != null && exam.courseName!.trim().isNotEmpty
            ? exam.courseName!.trim()
            : null);

    final metadataRow = Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (isCourseTest &&
            displayCourseName != null &&
            displayCourseName.trim().isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: theme.dividerColor),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.folder_outlined,
                  size: 15,
                  color: Color(0xFF64748B),
                ),
                const SizedBox(width: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 340),
                  child: Tooltip(
                    message: displayCourseName.trim(),
                    child: Text(
                      displayCourseName.trim(),
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: colorScheme.primaryContainer,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: colorScheme.primary.withValues(alpha: 0.2),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.quiz_outlined,
                size: 15,
                color: colorScheme.onPrimaryContainer,
              ),
              const SizedBox(width: 6),
              Text(
                'Total Questions: ${exam.totalQuestions}',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colorScheme.onPrimaryContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        if (exam.durationMinutes > 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.timer_outlined,
                  size: 14,
                  color: colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Text(
                  '${exam.durationMinutes} mins',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        if (exam.marksPerQuestion > 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.grade_outlined,
                  size: 14,
                  color: colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Text(
                  '${exam.marksPerQuestion} marks/Q',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.people_alt_outlined,
                size: 14,
                color: colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 4),
              Text(
                'Attended: ${exam.studentsAttended}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        if (dateString != 'N/A')
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.calendar_today_outlined,
                  size: 13,
                  color: colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Text(
                  dateString,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
      ],
    );

    final titleWidget = Text(
      title,
      style: theme.textTheme.titleMedium?.copyWith(
        color: colorScheme.onSurface,
        fontWeight: FontWeight.w700,
      ),
    );

    final viewButton = OutlinedButton.icon(
      onPressed: onView,
      icon: Icon(
        Icons.visibility_outlined,
        size: 16,
        color: colorScheme.primary,
      ),
      label: Text(
        'View',
        style: TextStyle(
          color: colorScheme.primary,
          fontWeight: FontWeight.w600,
        ),
      ),
      style: OutlinedButton.styleFrom(
        foregroundColor: colorScheme.primary,
        side: BorderSide(color: colorScheme.primary, width: 1.2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      ),
    );
    final editButton = OutlinedButton.icon(
      onPressed: isOpeningEdit ? null : onEdit,
      icon: isOpeningEdit
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.edit_outlined, size: 16),
      label: Text(isOpeningEdit ? 'Loading' : 'Edit'),
      style: OutlinedButton.styleFrom(
        foregroundColor: colorScheme.primary,
        side: BorderSide(color: colorScheme.primary, width: 1.2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      ),
    );
    final deleteButton = OutlinedButton.icon(
      onPressed: onDelete,
      icon: Icon(
        Icons.delete_outline_rounded,
        size: 16,
        color: colorScheme.error,
      ),
      label: Text(
        'Delete',
        style: TextStyle(color: colorScheme.error, fontWeight: FontWeight.w600),
      ),
      style: OutlinedButton.styleFrom(
        foregroundColor: colorScheme.error,
        side: BorderSide(color: colorScheme.error, width: 1.2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      ),
    );
    final resultButton = OutlinedButton.icon(
      onPressed: onResults,
      icon: const Icon(Icons.emoji_events_outlined, size: 16),
      label: const Text('Result'),
      style: OutlinedButton.styleFrom(
        foregroundColor: colorScheme.primary,
        side: BorderSide(color: colorScheme.primary, width: 1.2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      ),
    );

    final detailsColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        badgeRow,
        const SizedBox(height: 8),
        titleWidget,
        const SizedBox(height: 8),
        metadataRow,
      ],
    );
    Widget buildActionButtons(bool isMobile) {
      if (isMobile) {
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [viewButton, editButton, resultButton, deleteButton],
        );
      }
      return SizedBox(
        width: 200,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.end,
              children: [viewButton, editButton],
            ),
            const SizedBox(height: 8),
            Align(alignment: Alignment.centerRight, child: deleteButton),
            const SizedBox(height: 8),
            resultButton,
          ],
        ),
      );
    }

    return Card(
      elevation: 0,
      color: colorScheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colorScheme.outlineVariant, width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isNarrow = constraints.maxWidth < 620;
            if (isNarrow) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  detailsColumn,
                  const SizedBox(height: 14),
                  buildActionButtons(true),
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: detailsColumn),
                const SizedBox(width: 20),
                buildActionButtons(false),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ExamStatusBadge extends StatelessWidget {
  final String status;

  const _ExamStatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDraft = status.toLowerCase() == 'draft';
    final color = isDraft ? const Color(0xFFB7791F) : const Color(0xFF059669);
    final label = isDraft ? 'DRAFT' : 'PUBLISHED';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(
          alpha: theme.brightness == Brightness.dark ? 0.2 : 0.1,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelMedium?.copyWith(
          color: color,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

// =============================================================================
// Academic View Test Dialog
// Uses Academic API: ExamService.getExamDetailsById - NOT Unani APIs.
// =============================================================================

class _AcademicViewTestDialog extends StatefulWidget {
  final ExamSummaryModel exam;
  final ExamService examService;
  final Map<String, String> courseMap;

  const _AcademicViewTestDialog({
    required this.exam,
    required this.examService,
    this.courseMap = const {},
  });

  @override
  State<_AcademicViewTestDialog> createState() =>
      _AcademicViewTestDialogState();
}

class _AcademicViewTestDialogState extends State<_AcademicViewTestDialog> {
  bool _isLoading = true;
  String? _errorMessage;
  ExamDetailModel? _detail;

  @override
  void initState() {
    super.initState();
    _loadDetails();
  }

  Future<void> _loadDetails() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      var detail = await widget.examService.getExamDetailsById(
        widget.exam.id,
      );
      if (widget.courseMap.isNotEmpty) {
        detail = detail.resolveCourseNames(widget.courseMap);
      }
      if (mounted) {
        setState(() {
          _detail = detail;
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

  String _formatDate(DateTime? dt) {
    if (dt != null) return DateFormat('MMM dd, yyyy - hh:mm a').format(dt);
    return 'N/A';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final examItem = widget.exam;
    final detail = _detail;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      backgroundColor: colorScheme.surface,
      surfaceTintColor: Colors.transparent,
      child: Container(
        width: MediaQuery.of(context).size.width < 680
            ? MediaQuery.of(context).size.width * 0.9
            : 620,
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isDark
                        ? colorScheme.primaryContainer.withValues(alpha: 0.4)
                        : colorScheme.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.assignment_outlined,
                    color: colorScheme.primary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        detail?.title ??
                            (examItem.title.isNotEmpty
                                ? examItem.title
                                : 'Untitled Exam'),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: colorScheme.onSurface,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'ID: ${examItem.id}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(height: 1),
            const SizedBox(height: 16),
            Expanded(
              child: _isLoading
                  ? const AdminCardListShimmer(itemCount: 4)
                  : _errorMessage != null
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.error_outline_rounded,
                            size: 40,
                            color: colorScheme.error,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Unable to load test details.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: colorScheme.error,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _errorMessage!,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 14),
                          ElevatedButton.icon(
                            onPressed: _loadDetails,
                            icon: const Icon(Icons.refresh, size: 16),
                            label: const Text('Retry'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: colorScheme.primary,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    )
                  : SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 16,
                            runSpacing: 16,
                            children: [
                              _infoTile(
                                theme,
                                colorScheme,
                                'Exam Type',
                                (detail?.isCourseTest ?? examItem.isCourseTest)
                                    ? 'Course Test'
                                    : 'Grand Mock Test',
                                Icons.school_rounded,
                              ),
                              if ((detail?.isCourseTest ??
                                      examItem.isCourseTest) &&
                                  (detail?.displayCourseName ??
                                          examItem.displayCourseName ??
                                          examItem.courseName) !=
                                      null)
                                _infoTile(
                                  theme,
                                  colorScheme,
                                  'Course',
                                  detail?.displayCourseName ??
                                      examItem.displayCourseName ??
                                      examItem.courseName ??
                                      '',
                                  Icons.folder_outlined,
                                ),
                              if ((detail?.isCourseTest ??
                                      examItem.isCourseTest) &&
                                  detail?.displayModuleName != null)
                                _infoTile(
                                  theme,
                                  colorScheme,
                                  'Module',
                                  detail!.displayModuleName!,
                                  Icons.view_module_outlined,
                                ),
                              _infoTile(
                                theme,
                                colorScheme,
                                'Total Questions',
                                '${detail?.totalQuestions ?? examItem.totalQuestions}',
                                Icons.quiz_outlined,
                              ),
                              if ((detail?.durationMinutes ??
                                      examItem.durationMinutes) >
                                  0)
                                _infoTile(
                                  theme,
                                  colorScheme,
                                  'Duration',
                                  '${detail?.durationMinutes ?? examItem.durationMinutes} mins',
                                  Icons.timer_outlined,
                                ),
                              if ((detail?.marksPerQuestion ??
                                      examItem.marksPerQuestion) >
                                  0)
                                _infoTile(
                                  theme,
                                  colorScheme,
                                  'Marks / Question',
                                  '${detail?.marksPerQuestion ?? examItem.marksPerQuestion} marks',
                                  Icons.grade_outlined,
                                ),
                              _infoTile(
                                theme,
                                colorScheme,
                                'Students Attended',
                                '${examItem.studentsAttended}',
                                Icons.people_alt_outlined,
                              ),
                              _infoTile(
                                theme,
                                colorScheme,
                                'Date Created',
                                _formatDate(
                                  detail?.createdAt ?? examItem.createdAt,
                                ),
                                Icons.calendar_today_outlined,
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),
                          if (detail != null &&
                              detail.questions.isNotEmpty) ...[
                            Text(
                              'Questions (${detail.questions.length})',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: colorScheme.primary,
                              ),
                            ),
                            const SizedBox(height: 12),
                            ListView.separated(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: detail.questions.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 12),
                              itemBuilder: (context, index) {
                                final q = detail.questions[index];
                                return _buildQuestionTile(
                                  context,
                                  q,
                                  index,
                                  colorScheme,
                                  theme,
                                );
                              },
                            ),
                          ],
                        ],
                      ),
                    ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colorScheme.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                  ),
                  child: const Text(
                    'Close',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoTile(
    ThemeData theme,
    ColorScheme colorScheme,
    String label,
    String value,
    IconData icon,
  ) {
    return SizedBox(
      width: 250,
      child: Row(
        children: [
          Icon(icon, size: 18, color: colorScheme.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuestionTile(
    BuildContext context,
    QuestionModel q,
    int index,
    ColorScheme colorScheme,
    ThemeData theme,
  ) {
    Widget metaChip(String text) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: colorScheme.onSurfaceVariant,
        ),
      ),
    );

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              metaChip(questionTypeDisplayLabel(q.questionType)),
              if (q.questionNumber != null)
                metaChip('Paper Q#${q.questionNumber}'),
              if (q.sourceQuestionId != null &&
                  q.sourceQuestionId!.trim().isNotEmpty)
                metaChip('ID: ${q.sourceQuestionId!.trim()}'),
              if (q.subject != null && q.subject!.trim().isNotEmpty)
                metaChip(q.subject!.trim()),
              if (q.chapter != null && q.chapter!.trim().isNotEmpty)
                metaChip('Ch: ${q.chapter!.trim()}'),
              if (q.topic != null && q.topic!.trim().isNotEmpty)
                metaChip('Topic: ${q.topic!.trim()}'),
            ],
          ),
          const SizedBox(height: 8),
          if (q.imageUrl != null && q.imageUrl!.trim().isNotEmpty) ...[
            Container(
              constraints: const BoxConstraints(maxHeight: 220),
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 6),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.35,
                ),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: colorScheme.outlineVariant),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: StructuredQuestionImage(
                  url: q.imageUrl!.trim(),
                  fit: BoxFit.contain,
                ),
              ),
            ),
            if (q.imageCaption != null && q.imageCaption!.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  q.imageCaption!.trim(),
                  style: TextStyle(
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
          Text(
            'Q${index + 1}. ${q.questionText}',
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
          ),
          StructuredQuestionContent(
            questionType: q.questionType,
            questionData: q.questionData,
            passage: q.passage,
            tableData: q.tableData,
            optionImages: q.optionImages,
            accentColor: colorScheme.primary,
            borderColor: colorScheme.outlineVariant,
          ),
          if (q.options.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final key in ['A', 'B', 'C', 'D'])
              if ((q.options[key] ?? '').isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 12, bottom: 4),
                  child: Text(
                    '• ${q.displayLabelFor(key)}. ${q.options[key]}',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight:
                          key.toUpperCase() == q.correctOption.toUpperCase()
                          ? FontWeight.bold
                          : FontWeight.normal,
                      color: key.toUpperCase() == q.correctOption.toUpperCase()
                          ? Colors.green
                          : colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
          ],
          if (q.correctOption.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Correct Answer: ${q.displayLabelFor(q.correctOption)}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Colors.green,
              ),
            ),
          ],
          if (q.explanation != null && q.explanation!.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Explanation: ${q.explanation!.trim()}',
              style: TextStyle(
                fontSize: 12,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// =============================================================================
// Academic Delete Dialog
// Uses Academic API: ExamService.deleteExam - NOT Unani APIs.
// =============================================================================

class _AcademicDeleteTestDialog extends StatefulWidget {
  final ExamSummaryModel exam;
  final ExamService examService;
  final VoidCallback onSuccess;

  const _AcademicDeleteTestDialog({
    required this.exam,
    required this.examService,
    required this.onSuccess,
  });

  @override
  State<_AcademicDeleteTestDialog> createState() =>
      _AcademicDeleteTestDialogState();
}

class _AcademicDeleteTestDialogState extends State<_AcademicDeleteTestDialog> {
  bool _isDeleting = false;
  String? _errorMessage;

  Future<void> _handleDelete() async {
    setState(() {
      _isDeleting = true;
      _errorMessage = null;
    });
    try {
      await widget.examService.deleteExam(widget.exam.id);
      if (mounted) {
        widget.onSuccess();
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isDeleting = false;
          _errorMessage = e.toString().replaceAll('Exception: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final String title = widget.exam.title.isNotEmpty
        ? widget.exam.title
        : 'this test';

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      backgroundColor: colorScheme.surface,
      surfaceTintColor: Colors.transparent,
      child: Container(
        width: MediaQuery.of(context).size.width < 460
            ? MediaQuery.of(context).size.width * 0.9
            : 420,
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: colorScheme.error.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.warning_amber_rounded,
                    color: colorScheme.error,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Confirm Delete',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              'Are you sure you want to delete the test "$title"? This action cannot be undone.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
                height: 1.5,
              ),
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colorScheme.errorContainer.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: colorScheme.error.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.error_outline,
                      size: 18,
                      color: colorScheme.error,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: TextStyle(
                          fontSize: 13,
                          color: colorScheme.onErrorContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton(
                  onPressed: _isDeleting
                      ? null
                      : () => Navigator.of(context).pop(false),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    side: BorderSide(color: colorScheme.outlineVariant),
                  ),
                  child: Text(
                    'Cancel',
                    style: TextStyle(
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                ElevatedButton(
                  onPressed: _isDeleting ? null : _handleDelete,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colorScheme.error,
                    foregroundColor: colorScheme.onError,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    elevation: 0,
                  ),
                  child: _isDeleting
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              colorScheme.onError,
                            ),
                          ),
                        )
                      : const Text(
                          'Delete',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
