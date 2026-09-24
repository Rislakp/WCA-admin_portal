import 'package:flutter/material.dart';
import 'widgets/unani_test_card.dart';
import 'widgets/unani_test_dialogs.dart';

const Color unaniPrimaryColor = Color(0xFF5F0515);

class UnaniTestHistoryScreen extends StatefulWidget {
  const UnaniTestHistoryScreen({super.key});

  @override
  State<UnaniTestHistoryScreen> createState() => _UnaniTestHistoryScreenState();
}

class _UnaniTestHistoryScreenState extends State<UnaniTestHistoryScreen> {
  String _searchQuery = '';
  String _selectedFilter = 'All Unani Tests'; // 'All Unani Tests', 'Grand Mock Test', 'Subject / Module Test'

  // Default Mock Unani Test History Dataset
  late List<Map<String, dynamic>> _tests;

  @override
  void initState() {
    super.initState();
    _resetDataset();
  }

  void _resetDataset() {
    setState(() {
      _searchQuery = '';
      _tests = [
        {
          'id': 'UNANI-101',
          'title': 'Unani Kulliyat Grand Mock 2026',
          'category': 'Grand Mock Test',
          'subject': 'Kulliyat (Fundamentals)',
          'questions': 100,
          'duration': 120,
          'marks': 3,
          'attended': 0,
          'date': '2026-09-20',
        },
        {
          'id': 'UNANI-102',
          'title': 'Unani Tashreeh-ul-Badan Module Test',
          'category': 'Subject / Module Test',
          'subject': 'Tashreeh-ul-Badan (Anatomy)',
          'questions': 50,
          'duration': 60,
          'marks': 2,
          'attended': 0,
          'date': '2026-09-18',
        },
        {
          'id': 'UNANI-103',
          'title': 'Unani Moalajat Grand Mock Series 2026',
          'category': 'Grand Mock Test',
          'subject': 'Moalajat (Medicine)',
          'questions': 100,
          'duration': 180,
          'marks': 4,
          'attended': 25,
          'date': '2026-09-15',
        },
        {
          'id': 'UNANI-104',
          'title': 'Unani Ilmul Advia Pharmacognosy Module Test',
          'category': 'Subject / Module Test',
          'subject': 'Ilmul Advia (Pharmacology)',
          'questions': 40,
          'duration': 45,
          'marks': 3,
          'attended': 12,
          'date': '2026-09-12',
        },
        {
          'id': 'UNANI-105',
          'title': 'Unani Amraz-e-Niswan Revision Test',
          'category': 'Subject / Module Test',
          'subject': 'Amraz-e-Niswan (Gynaecology)',
          'questions': 60,
          'duration': 60,
          'marks': 3,
          'attended': 0,
          'date': '2026-09-10',
        },
      ];
    });
  }

  List<Map<String, dynamic>> get _filteredTests {
    return _tests.where((test) {
      final title = (test['title'] ?? '').toString().toLowerCase();
      final id = (test['id'] ?? '').toString().toLowerCase();
      final query = _searchQuery.trim().toLowerCase();

      final matchesSearch = query.isEmpty || title.contains(query) || id.contains(query);

      if (_selectedFilter == 'All Unani Tests') {
        return matchesSearch;
      }
      return matchesSearch && test['category'] == _selectedFilter;
    }).toList();
  }

  void _deleteTest(Map<String, dynamic> test) {
    setState(() {
      _tests.removeWhere((t) => t['id'] == test['id']);
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Test "${test['title']}" deleted successfully.'),
          backgroundColor: unaniPrimaryColor,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final List<Map<String, dynamic>> filteredList = _filteredTests;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
      //   backgroundColor: theme.scaffoldBackgroundColor,
      //   elevation: 0,
      //   scrolledUnderElevation: 0,
      //   title: Text(
      //     'Unani Test History',
      //     style: theme.textTheme.titleLarge?.copyWith(
      //       fontWeight: FontWeight.bold,
      //       color: colorScheme.onSurface,
      //     ),
      //   ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: unaniPrimaryColor),
            tooltip: 'Refresh Unani Tests',
            onPressed: () {
              _resetDataset();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Unani test history refreshed.'),
                  backgroundColor: unaniPrimaryColor,
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          _buildSearchBar(theme),
          _buildFilterTabs(theme, colorScheme),
          const Divider(height: 1),
          Expanded(
            child: _tests.isEmpty
                ? _buildEmptyState(
                    icon: Icons.assignment_outlined,
                    title: 'No Unani tests found',
                    subtitle: 'There are no Unani test records available.',
                  )
                : filteredList.isEmpty
                    ? _buildEmptyState(
                        icon: Icons.filter_list_off_rounded,
                        title: 'No matching tests found',
                        subtitle: 'No tests match your current search or filter criteria.',
                        actionLabel: 'Show All Unani Tests',
                        onAction: () {
                          setState(() {
                            _selectedFilter = 'All Unani Tests';
                            _searchQuery = '';
                          });
                        },
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(20),
                        itemCount: filteredList.length,
                        separatorBuilder: (context, index) => const SizedBox(height: 16),
                        itemBuilder: (context, index) {
                          final test = filteredList[index];
                          return UnaniTestCard(
                            test: test,
                            onView: () {
                              showDialog(
                                context: context,
                                builder: (_) => UnaniViewTestDialog(test: test),
                              );
                            },
                            onDelete: () {
                              showDialog(
                                context: context,
                                builder: (_) => UnaniDeleteTestDialog(
                                  test: test,
                                  onDeleteConfirmed: () => _deleteTest(test),
                                ),
                              );
                            },
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      color: theme.cardColor,
      child: TextField(
        onChanged: (val) => setState(() => _searchQuery = val),
        decoration: InputDecoration(
          hintText: 'Search Unani test title or ID...',
          prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF64748B)),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear_rounded, size: 18),
                  onPressed: () => setState(() => _searchQuery = ''),
                )
              : null,
          filled: true,
          fillColor: theme.scaffoldBackgroundColor,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
    final allCount = _tests.length;
    final grandMockCount = _tests.where((t) => t['category'] == 'Grand Mock Test').length;
    final subjectTestCount = _tests.where((t) => t['category'] == 'Subject / Module Test').length;

    final filters = [
      {'label': 'All Unani Tests', 'count': allCount},
      {'label': 'Grand Mock Test', 'count': grandMockCount},
      {'label': 'Subject / Module Test', 'count': subjectTestCount},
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
                        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                        color: isSelected ? Colors.white : colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? Colors.white.withValues(alpha: 0.25)
                            : colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '$count',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: isSelected ? Colors.white : colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
                selectedColor: unaniPrimaryColor,
                backgroundColor: colorScheme.surfaceContainerLow,
                side: BorderSide(
                  color: isSelected ? unaniPrimaryColor : colorScheme.outlineVariant,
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
            Icon(
              icon,
              size: 56,
              color: colorScheme.onSurfaceVariant,
            ),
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
              ActionChip(
                label: Text(actionLabel),
                onPressed: onAction,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
