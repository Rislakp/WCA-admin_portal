import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/admin_menu_item.dart';
import '../../theme/admin_colors.dart';
import '../../widgets/common/admin_breadcrumbs.dart';
import '../../widgets/common/app_shimmer.dart';
import 'models/activity_log_model.dart';
import 'provider/activity_history_provider.dart';
import 'widgets/activity_log_card.dart';

class ActivityHistoryScreen extends StatefulWidget {
  const ActivityHistoryScreen({super.key});

  @override
  State<ActivityHistoryScreen> createState() => _ActivityHistoryScreenState();
}

class _ActivityHistoryScreenState extends State<ActivityHistoryScreen> {
  static const Color _burgundy = Color(0xFF8B1538);
  late final TextEditingController _searchController;
  final GlobalKey<FormFieldState<String>> _typeDropdownKey =
      GlobalKey<FormFieldState<String>>();

  @override
  void initState() {
    super.initState();
    final provider = context.read<ActivityHistoryProvider>();
    _searchController = TextEditingController(text: provider.searchQuery);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<ActivityHistoryProvider>().loadHistory();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _pickCustomDateRange(ActivityHistoryProvider provider) async {
    final now = DateTime.now();
    final initialStart =
        provider.customFrom ?? now.subtract(const Duration(days: 7));
    final initialEnd = provider.customTo ?? now;

    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024, 1, 1),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: DateTimeRange(start: initialStart, end: initialEnd),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(
              context,
            ).colorScheme.copyWith(primary: _burgundy, onPrimary: Colors.white),
          ),
          child: child!,
        );
      },
    );

    if (picked != null && mounted) {
      await provider.setDatePreset(
        HistoryDatePreset.custom,
        customFrom: picked.start,
        customTo: picked.end,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ActivityHistoryProvider>();
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 768;

    final cardBg = isDark
        ? (theme.cardTheme.color ?? theme.colorScheme.surface)
        : AppColors.surface;
    final borderColor = isDark
        ? (theme.dividerTheme.color ?? const Color(0xFF334155))
        : AppColors.border;

    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 16 : 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AdminBreadcrumbs(menuItem: AdminMenuItem.activityHistory),

          // Header
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            runSpacing: 12,
            spacing: 16,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Activity & Audit History',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: isDark
                          ? const Color(0xFFF8FAFC)
                          : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Track student logins, lesson interactions, Course Tests & Grand Mock Tests, and administrative changes in IST.',
                    style: TextStyle(
                      fontSize: 14,
                      color: isDark
                          ? const Color(0xFF94A3B8)
                          : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
              OutlinedButton.icon(
                onPressed: provider.isLoading ? null : provider.loadHistory,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Refresh'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _burgundy,
                  side: BorderSide(color: _burgundy.withValues(alpha: 0.4)),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          // Main Tabs: Student History | Admin History
          Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: HistoryTab.values.map((tab) {
                  final selected = provider.activeTab == tab;
                  return Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: InkWell(
                      onTap: () {
                        _typeDropdownKey.currentState?.didChange('all');
                        provider.setTab(tab);
                      },
                      borderRadius: BorderRadius.circular(9),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: selected ? _burgundy : Colors.transparent,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              switch (tab) {
                                HistoryTab.student => Icons.school_rounded,
                                HistoryTab.admin =>
                                  Icons.admin_panel_settings_rounded,
                                HistoryTab.all => Icons.history_rounded,
                              },
                              size: 18,
                              color: selected
                                  ? Colors.white
                                  : (isDark
                                        ? const Color(0xFFCBD5E1)
                                        : AppColors.textSecondary),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              tab.label,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                                color: selected
                                    ? Colors.white
                                    : (isDark
                                          ? const Color(0xFFCBD5E1)
                                          : AppColors.textSecondary),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Filter Toolbar Card
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(AppColors.cardRadius),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    // Search Field
                    SizedBox(
                      width: isMobile ? double.infinity : 320,
                      child: TextField(
                        controller: _searchController,
                        onChanged: (value) {
                          setState(() {});
                          provider.setSearchQuery(value);
                        },
                        onSubmitted: (value) =>
                            provider.setSearchQuery(value, immediate: true),
                        decoration: InputDecoration(
                          hintText: provider.activeTab == HistoryTab.student
                              ? 'Search student name, email, course, lesson...'
                              : 'Search admin name, course, exam, action...',
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            size: 19,
                          ),
                          suffixIcon: _searchController.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    size: 18,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _searchController.clear();
                                    });
                                    provider.setSearchQuery(
                                      '',
                                      immediate: true,
                                    );
                                  },
                                )
                              : null,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(color: borderColor),
                          ),
                        ),
                      ),
                    ),

                    // Type Dropdown
                    SizedBox(
                      width: isMobile ? double.infinity : 220,
                      child: DropdownButtonFormField<String>(
                        key: _typeDropdownKey,
                        initialValue:
                            provider.availableTypeOptions.any(
                              (opt) => opt.value == provider.selectedType,
                            )
                            ? provider.selectedType
                            : provider.availableTypeOptions.first.value,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: 'Activity Type',
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(color: borderColor),
                          ),
                        ),
                        items: provider.availableTypeOptions
                            .map(
                              (opt) => DropdownMenuItem<String>(
                                value: opt.value,
                                child: Text(
                                  opt.label,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (val) {
                          if (val != null) provider.setTypeFilter(val);
                        },
                      ),
                    ),

                    // Sort Toggle
                    OutlinedButton.icon(
                      onPressed: provider.toggleSortOrder,
                      icon: Icon(
                        provider.sortOrder == 'newest'
                            ? Icons.arrow_downward_rounded
                            : Icons.arrow_upward_rounded,
                        size: 16,
                      ),
                      label: Text(
                        provider.sortOrder == 'newest'
                            ? 'Newest First'
                            : 'Oldest First',
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: isDark
                            ? const Color(0xFFF8FAFC)
                            : AppColors.textPrimary,
                        side: BorderSide(color: borderColor),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),

                    // Clear Filters
                    if (provider.datePreset != HistoryDatePreset.allTime ||
                        provider.searchQuery.isNotEmpty ||
                        provider.selectedType != 'all' ||
                        provider.sortOrder != 'newest')
                      TextButton.icon(
                        onPressed: () {
                          _searchController.clear();
                          _typeDropdownKey.currentState?.didChange('all');
                          provider.clearFilters();
                        },
                        icon: const Icon(
                          Icons.filter_alt_off_rounded,
                          size: 17,
                        ),
                        label: const Text('Clear Filters'),
                        style: TextButton.styleFrom(foregroundColor: _burgundy),
                      ),
                  ],
                ),

                const SizedBox(height: 12),

                // Date & Time Filter Presets
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.schedule_rounded,
                          size: 16,
                          color: _burgundy,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Date & Time (IST):',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? const Color(0xFFCBD5E1)
                                : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    ...HistoryDatePreset.values.map((preset) {
                      final isSelected = provider.datePreset == preset;
                      String chipLabel = preset.label;
                      if (preset == HistoryDatePreset.custom &&
                          provider.customFrom != null &&
                          provider.customTo != null) {
                        final fmt = DateFormat('dd MMM');
                        chipLabel =
                            '${fmt.format(provider.customFrom!)} - ${fmt.format(provider.customTo!)}';
                      }
                      return ChoiceChip(
                        label: Text(chipLabel),
                        selected: isSelected,
                        selectedColor: _burgundy.withValues(alpha: 0.14),
                        labelStyle: TextStyle(
                          fontSize: 12.5,
                          fontWeight: isSelected
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: isSelected
                              ? _burgundy
                              : (isDark
                                    ? const Color(0xFFCBD5E1)
                                    : AppColors.textSecondary),
                        ),
                        side: BorderSide(
                          color: isSelected ? _burgundy : borderColor,
                        ),
                        onSelected: (_) {
                          if (preset == HistoryDatePreset.custom) {
                            _pickCustomDateRange(provider);
                          } else {
                            provider.setDatePreset(preset);
                          }
                        },
                      );
                    }),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Error Banner
          if (provider.errorMessage != null) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFCA5A5)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    color: Color(0xFFDC2626),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      provider.errorMessage!,
                      style: const TextStyle(color: Color(0xFF991B1B)),
                    ),
                  ),
                  TextButton(
                    onPressed: provider.loadHistory,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Activity Feed / Loading / Empty State
          if (provider.isLoading)
            _buildLoadingList()
          else if (provider.items.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(AppColors.cardRadius),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.history_toggle_off_rounded,
                    size: 52,
                    color: _burgundy.withValues(alpha: 0.45),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'No ${provider.activeTab.label.toLowerCase()} records found',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Try widening the date range, clearing search text, or switching activity filters.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: isDark
                          ? const Color(0xFF94A3B8)
                          : AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            )
          else ...[
            ...provider.items.map(
              (item) => ActivityLogCard(entry: item),
            ),
            const SizedBox(height: 8),
            _buildPaginationBar(provider, cardBg, borderColor, isDark),
          ],
        ],
      ),
    );
  }

  Widget _buildLoadingList() {
    return Column(
      children: List.generate(
        5,
        (_) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: AppShimmer(
            child: Container(
              height: 86,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPaginationBar(
    ActivityHistoryProvider provider,
    Color cardBg,
    Color borderColor,
    bool isDark,
  ) {
    final p = provider.pagination;
    final start = p.total == 0 ? 0 : ((p.page - 1) * p.limit) + 1;
    final end = p.total == 0
        ? 0
        : (((p.page - 1) * p.limit) + provider.items.length).clamp(0, p.total);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: 8,
        spacing: 12,
        children: [
          Text(
            'Showing $start-$end of ${p.total} records (Page ${p.page} of ${p.totalPages})',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              color: isDark ? const Color(0xFFCBD5E1) : AppColors.textSecondary,
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Rows:',
                style: TextStyle(
                  fontSize: 12.5,
                  color: isDark
                      ? const Color(0xFFCBD5E1)
                      : AppColors.textSecondary,
                ),
              ),
              const SizedBox(width: 6),
              DropdownButton<int>(
                value: [20, 50, 100].contains(provider.pageSize)
                    ? provider.pageSize
                    : 20,
                underline: const SizedBox.shrink(),
                isDense: true,
                items: const [20, 50, 100]
                    .map(
                      (s) => DropdownMenuItem<int>(
                        value: s,
                        child: Text('$s', style: const TextStyle(fontSize: 13)),
                      ),
                    )
                    .toList(),
                onChanged: (val) {
                  if (val != null) provider.setPageSize(val);
                },
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                onPressed: p.hasPrevPage
                    ? () => provider.goToPage(p.page - 1)
                    : null,
                icon: const Icon(Icons.chevron_left_rounded, size: 18),
                label: const Text('Previous'),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: p.hasNextPage
                    ? () => provider.goToPage(p.page + 1)
                    : null,
                icon: const Icon(Icons.chevron_right_rounded, size: 18),
                label: const Text('Next'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
