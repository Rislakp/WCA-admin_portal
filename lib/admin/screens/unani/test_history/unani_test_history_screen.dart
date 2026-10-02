import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../models/admin_menu_item.dart';
import '../../../providers/drawer_provider.dart';
import '../../../service/unani_exam_service.dart';
import '../../../widgets/common/app_shimmer.dart';
import '../exams/provider/unani_exam_provider.dart';
import 'models/unani_test_history_model.dart';
import 'widgets/unani_rank_dialog.dart';
import 'widgets/unani_test_card.dart';
import 'widgets/unani_test_dialogs.dart';

const Color unaniPrimaryColor = Color(0xFF5F0515);

class UnaniTestHistoryScreen extends StatefulWidget {
  const UnaniTestHistoryScreen({super.key});

  @override
  State<UnaniTestHistoryScreen> createState() => _UnaniTestHistoryScreenState();
}

class _UnaniTestHistoryScreenState extends State<UnaniTestHistoryScreen> {
  final UnaniExamService _service = UnaniExamService();
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;

  String _searchQuery = '';
  String _selectedFilter =
      'All Unani Tests'; // 'All Unani Tests', 'Grand Mock Test'

  bool _isLoading = true;
  String? _errorMessage;
  List<UnaniTestHistoryItem> _tests = [];
  int _totalCount = 0;
  int _currentPage = 1;
  final int _limit = 10;

  @override
  void initState() {
    super.initState();
    _fetchHistory();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String query) {
    if (_debounce?.isActive ?? false) _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      setState(() {
        _searchQuery = query.trim();
        _currentPage = 1;
      });
      _fetchHistory();
    });
  }

  Future<void> _fetchHistory({int? page}) async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      if (page != null) _currentPage = page;
    });

    try {
      final response = await _service.getUnaniExamHistory(
        page: _currentPage,
        limit: _limit,
        search: _searchQuery.isNotEmpty ? _searchQuery : null,
      );

      if (mounted) {
        setState(() {
          _tests = response.tests;
          _totalCount = response.total;
          _currentPage = response.page;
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

  Future<void> _deleteTest(UnaniTestHistoryItem test) async {
    try {
      final success = await _service.deleteUnaniExamHistory(test.id);
      if (success && mounted) {
        setState(() {
          _tests.removeWhere((t) => t.id == test.id);
          if (_totalCount > 0) _totalCount--;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Unani Grand Mock Test "${test.title}" deleted successfully.',
            ),
            backgroundColor: unaniPrimaryColor,
            behavior: SnackBarBehavior.floating,
          ),
        );

        // Refresh list to keep pagination consistent
        _fetchHistory();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to delete test: $e'),
            backgroundColor: Colors.red.shade800,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _openRankDialog(UnaniTestHistoryItem test) {
    showDialog(
      context: context,
      builder: (_) => UnaniRankDialog(test: test),
    );
  }

  Future<void> _editTest(UnaniTestHistoryItem test) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: CircularProgressIndicator(color: unaniPrimaryColor),
      ),
    );

    try {
      final examMap = await _service.getUnaniExamById(test.id);
      if (mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }

      if (!mounted) return;
      final examModel = UnaniExamModel.fromJson(examMap);
      context.read<UnaniExamProvider>().loadExamForEditing(examModel);
      context.read<DrawerProvider>().selectMenu(AdminMenuItem.unaniExams);
    } catch (e) {
      if (mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to load test details for editing: $e'),
            backgroundColor: Colors.red.shade800,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _openViewDialog(UnaniTestHistoryItem test) {
    showDialog(
      context: context,
      builder: (_) =>
          UnaniViewTestDialog(test: test, onEdit: () => _editTest(test)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final int totalPages = (_totalCount / _limit).ceil().clamp(1, 9999);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Column(
        children: [
          _buildSearchBar(theme),
          _buildFilterTabs(theme, colorScheme),
          const Divider(height: 1),
          Expanded(
            child: _isLoading
                ? _buildLoadingState()
                : _errorMessage != null
                ? _buildErrorState(colorScheme)
                : _tests.isEmpty
                ? _buildEmptyState(
                    icon: Icons.quiz_outlined,
                    title: 'No Unani grand mock tests found.',
                    subtitle: _searchQuery.isNotEmpty
                        ? 'No tests match your search query "$_searchQuery".'
                        : 'There are no Unani Grand Mock Test records currently available.',
                    actionLabel: _searchQuery.isNotEmpty
                        ? 'Clear Search'
                        : 'Refresh',
                    onAction: () {
                      if (_searchQuery.isNotEmpty) {
                        _searchController.clear();
                        setState(() {
                          _searchQuery = '';
                          _currentPage = 1;
                        });
                      }
                      _fetchHistory();
                    },
                  )
                : Column(
                    children: [
                      Expanded(
                        child: ListView.separated(
                          padding: const EdgeInsets.all(20),
                          itemCount: _tests.length,
                          separatorBuilder: (context, index) =>
                              const SizedBox(height: 16),
                          itemBuilder: (context, index) {
                            final test = _tests[index];
                            return UnaniTestCard(
                              test: test,
                              onView: () => _openViewDialog(test),
                              onEdit: () => _editTest(test),
                              onDelete: () {
                                showDialog(
                                  context: context,
                                  builder: (_) => UnaniDeleteTestDialog(
                                    test: test,
                                    onDeleteConfirmed: () => _deleteTest(test),
                                  ),
                                );
                              },
                              onRank: () => _openRankDialog(test),
                            );
                          },
                        ),
                      ),
                      if (_totalCount > _limit)
                        _buildPaginationBar(theme, colorScheme, totalPages),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingState() {
    return const AdminCardListShimmer(itemCount: 6);
  }

  Widget _buildErrorState(ColorScheme colorScheme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 56, color: colorScheme.error),
            const SizedBox(height: 16),
            Text(
              'Failed to load Unani test history',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _errorMessage ??
                  'An error occurred while fetching Unani grand mock tests.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () => _fetchHistory(),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Retry'),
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
      ),
    );
  }

  Widget _buildSearchBar(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      color: theme.cardColor,
      child: TextField(
        controller: _searchController,
        onChanged: _onSearchChanged,
        decoration: InputDecoration(
          hintText: 'Search Unani test title or ID...',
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
                      _currentPage = 1;
                    });
                    _fetchHistory();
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
            borderSide: const BorderSide(color: unaniPrimaryColor, width: 1.5),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterTabs(ThemeData theme, ColorScheme colorScheme) {
    final filters = [
      {'label': 'All Unani Tests', 'count': _totalCount},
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
                selectedColor: unaniPrimaryColor,
                backgroundColor: colorScheme.surfaceContainerLow,
                side: BorderSide(
                  color: isSelected
                      ? unaniPrimaryColor
                      : colorScheme.outlineVariant,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                onSelected: (selected) {
                  if (selected) {
                    setState(() {
                      _selectedFilter = label;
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

  Widget _buildPaginationBar(
    ThemeData theme,
    ColorScheme colorScheme,
    int totalPages,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: theme.cardColor,
        border: Border(top: BorderSide(color: theme.dividerColor)),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 12,
        children: [
          Text(
            'Showing page $_currentPage of $totalPages ($_totalCount tests total)',
            style: TextStyle(fontSize: 13, color: colorScheme.onSurfaceVariant),
          ),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: _currentPage > 1
                    ? () => _fetchHistory(page: _currentPage - 1)
                    : null,
                icon: const Icon(Icons.chevron_left_rounded, size: 18),
                label: const Text('Previous'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: _currentPage < totalPages
                    ? () => _fetchHistory(page: _currentPage + 1)
                    : null,
                icon: const Icon(Icons.chevron_right_rounded, size: 18),
                label: const Text('Next'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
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
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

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
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 16),
              ActionChip(label: Text(actionLabel), onPressed: onAction),
            ],
          ],
        ),
      ),
    );
  }
}
