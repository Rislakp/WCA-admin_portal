import 'package:flutter/material.dart';
import 'package:homeopathy/admin/theme/admin_colors.dart';
import 'package:provider/provider.dart';
import '../provider/student_provider.dart';

class SearchFilterBar extends StatefulWidget {
  final VoidCallback onExportPressed;
  final VoidCallback onAddStudentPressed;

  const SearchFilterBar({
    super.key,
    required this.onExportPressed,
    required this.onAddStudentPressed,
  });

  @override
  State<SearchFilterBar> createState() => _SearchFilterBarState();
}

class _SearchFilterBarState extends State<SearchFilterBar> {
  late TextEditingController _searchController;

  static const List<String> _approvalStatuses = [
    'All Status',
    'Approved',
    'Rejected',
  ];

  static const List<String> _subscriptionStatuses = [
    'All Status',
    'Active',
    'Expiring Soon',
    'Expired',
    'No Subscription',
  ];

  static const List<String> _subscriptionPlans = [
    'All Plans',
    'Quarterly',
    'Half Yearly',
    'Yearly',
    'No Plan',
  ];

  @override
  void initState() {
    super.initState();

    final provider = context.read<StudentProvider>();

    _searchController = TextEditingController(text: provider.searchQuery);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<StudentProvider>().loadCourseOptions();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<StudentProvider>();

    if (_searchController.text != provider.searchQuery) {
      _searchController.text = provider.searchQuery;
      _searchController.selection = TextSelection.fromPosition(
        TextPosition(offset: _searchController.text.length),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final isCompact = width < 560;
        final isTablet = width >= 560 && width < 1050;

        if (isCompact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildSearchField(provider),
              const SizedBox(height: 10),
              _buildCourseDropdown(provider),
              const SizedBox(height: 10),
              _buildApprovalStatusDropdown(provider),
              const SizedBox(height: 10),
              _buildSubscriptionStatusDropdown(provider),
              const SizedBox(height: 10),
              _buildSubscriptionPlanDropdown(provider),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: _buildExportButton()),
                  const SizedBox(width: 8),
                  Expanded(child: _buildAddButton()),
                ],
              ),
            ],
          );
        }

        if (isTablet) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(flex: 2, child: _buildSearchField(provider)),
                  const SizedBox(width: 10),
                  Expanded(child: _buildCourseDropdown(provider)),
                  const SizedBox(width: 10),
                  _buildExportButton(),
                  const SizedBox(width: 8),
                  _buildAddButton(),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: _buildApprovalStatusDropdown(provider)),
                  const SizedBox(width: 10),
                  Expanded(child: _buildSubscriptionStatusDropdown(provider)),
                  const SizedBox(width: 10),
                  Expanded(child: _buildSubscriptionPlanDropdown(provider)),
                ],
              ),
            ],
          );
        }

        // DESKTOP: row 1 = Search + Course + Export + Add; row 2 = 3 dedicated filters + Demo toggle
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(flex: 3, child: _buildSearchField(provider)),
                const SizedBox(width: 12),
                Flexible(flex: 2, child: _buildCourseDropdown(provider)),
                const SizedBox(width: 12),
                _buildSampleToggleChip(provider),
                const SizedBox(width: 10),
                _buildExportButton(),
                const SizedBox(width: 8),
                _buildAddButton(),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _buildApprovalStatusDropdown(provider)),
                const SizedBox(width: 12),
                Expanded(child: _buildSubscriptionStatusDropdown(provider)),
                const SizedBox(width: 12),
                Expanded(child: _buildSubscriptionPlanDropdown(provider)),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _buildSampleToggleChip(StudentProvider provider) {
    final active = provider.showSampleSubscriptionData;
    return FilterChip(
      label: Text(
        active ? 'Sample Records: On' : 'Preview Sample Records',
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: active ? AppColors.primary : const Color(0xFF4B5563),
        ),
      ),
      selected: active,
      onSelected: (val) => provider.setSampleSubscriptionPreview(val),
      backgroundColor: Colors.white,
      selectedColor: AppColors.primaryLight,
      checkmarkColor: AppColors.primary,
      side: BorderSide(
        color: active ? AppColors.primaryBorder : const Color(0xFFE5E7EB),
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
    );
  }

  Widget _buildSearchField(StudentProvider provider) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final inputBg = isDark ? theme.cardColor : Colors.white;
    final borderColor = isDark
        ? (theme.dividerTheme.color ?? const Color(0xFF2E2E2E))
        : const Color(0xFFE5E7EB);
    final textColor =
        isDark ? const Color(0xFFF8FAFC) : const Color(0xFF111827);

    return SizedBox(
      height: 46,
      child: TextField(
        controller: _searchController,
        onChanged: (value) => provider.searchStudents(value),
        style: TextStyle(fontSize: 15, color: textColor),
        decoration: InputDecoration(
          hintText: 'Search by student name or email...',
          hintStyle: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 15),
          prefixIcon: const Icon(
            Icons.search_rounded,
            size: 20,
            color: Color(0xFF9CA3AF),
          ),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: Color(0xFF9CA3AF),
                  ),
                  onPressed: () {
                    _searchController.clear();
                    provider.searchStudents('');
                    setState(() {});
                  },
                )
              : null,
          contentPadding: const EdgeInsets.symmetric(
            vertical: 0,
            horizontal: 16,
          ),
          filled: true,
          fillColor: inputBg,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: borderColor),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: borderColor),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(
              color: theme.colorScheme.primary,
              width: 1.5,
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _dropdownDecoration(BuildContext context, String label) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final inputBg = isDark ? theme.cardColor : Colors.white;
    final borderColor = isDark
        ? (theme.dividerTheme.color ?? const Color(0xFF2E2E2E))
        : const Color(0xFFE5E7EB);

    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(fontSize: 12.5, color: Color(0xFF6B7280)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      filled: true,
      fillColor: inputBg,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(
          color: theme.colorScheme.primary,
          width: 1.5,
        ),
      ),
    );
  }

  Widget _buildApprovalStatusDropdown(StudentProvider provider) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final inputBg = isDark ? theme.cardColor : Colors.white;
    final textColor =
        isDark ? const Color(0xFFE2E8F0) : const Color(0xFF374151);
    final selected = _approvalStatuses.contains(provider.selectedApprovalStatus)
        ? provider.selectedApprovalStatus
        : 'All Status';

    return SizedBox(
      height: 48,
      child: DropdownButtonFormField<String>(
        key: ValueKey('approval_$selected'),
        initialValue: selected,
        isExpanded: true,
        dropdownColor: inputBg,
        decoration: _dropdownDecoration(context, 'Student Approval Status'),
        items: _approvalStatuses.map((status) {
          return DropdownMenuItem<String>(
            value: status,
            child: Text(
              status,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 14, color: textColor),
            ),
          );
        }).toList(),
        onChanged: (value) {
          if (value != null) {
            provider.filterStatus(value);
          }
        },
      ),
    );
  }

  Widget _buildSubscriptionStatusDropdown(StudentProvider provider) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final inputBg = isDark ? theme.cardColor : Colors.white;
    final textColor =
        isDark ? const Color(0xFFE2E8F0) : const Color(0xFF374151);
    final selected =
        _subscriptionStatuses.contains(provider.selectedSubscriptionStatus)
            ? provider.selectedSubscriptionStatus
            : 'All Status';

    return SizedBox(
      height: 48,
      child: DropdownButtonFormField<String>(
        key: ValueKey('sub_status_$selected'),
        initialValue: selected,
        isExpanded: true,
        dropdownColor: inputBg,
        decoration: _dropdownDecoration(context, 'Subscription Status'),
        items: _subscriptionStatuses.map((status) {
          return DropdownMenuItem<String>(
            value: status,
            child: Text(
              status,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 14, color: textColor),
            ),
          );
        }).toList(),
        onChanged: (value) {
          if (value != null) {
            provider.filterSubscriptionStatus(value);
          }
        },
      ),
    );
  }

  Widget _buildSubscriptionPlanDropdown(StudentProvider provider) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final inputBg = isDark ? theme.cardColor : Colors.white;
    final textColor =
        isDark ? const Color(0xFFE2E8F0) : const Color(0xFF374151);
    final selected =
        _subscriptionPlans.contains(provider.selectedSubscriptionPlan)
            ? provider.selectedSubscriptionPlan
            : 'All Plans';

    return SizedBox(
      height: 48,
      child: DropdownButtonFormField<String>(
        key: ValueKey('sub_plan_$selected'),
        initialValue: selected,
        isExpanded: true,
        dropdownColor: inputBg,
        decoration: _dropdownDecoration(context, 'Subscription Plan'),
        items: _subscriptionPlans.map((plan) {
          return DropdownMenuItem<String>(
            value: plan,
            child: Text(
              plan,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 14, color: textColor),
            ),
          );
        }).toList(),
        onChanged: (value) {
          if (value != null) {
            provider.filterSubscriptionPlan(value);
          }
        },
      ),
    );
  }

  Widget _buildCourseDropdown(StudentProvider provider) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final inputBg = isDark ? theme.cardColor : Colors.white;
    final textColor =
        isDark ? const Color(0xFFE2E8F0) : const Color(0xFF374151);
    final seenCourseIds = <String>{};
    final courseItems = <DropdownMenuItem<String>>[
      DropdownMenuItem<String>(
        value: 'All Courses',
        child: Text(
          'All Courses',
          style: TextStyle(fontSize: 14.5, color: textColor),
        ),
      ),
      ...provider.courseOptions
          .where((course) {
            final cid = course.id.trim();
            return cid.isNotEmpty && seenCourseIds.add(cid);
          })
          .map((course) => DropdownMenuItem<String>(
                value: course.id,
                child: Text(
                  course.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14.5, color: textColor),
                ),
              )),
    ];

    return SizedBox(
      height: 46,
      child: DropdownButtonFormField<String>(
        key: ValueKey(provider.selectedCourse),
        initialValue:
            courseItems.any((item) => item.value == provider.selectedCourse)
                ? provider.selectedCourse
                : 'All Courses',
        isExpanded: true,
        dropdownColor: inputBg,
        decoration: _dropdownDecoration(context, 'Course'),
        items: courseItems,
        onChanged: provider.isLoadingCourseOptions ||
                provider.courseOptionsError != null
            ? null
            : (value) {
                if (value != null) provider.filterCourse(value);
              },
      ),
    );
  }

  Widget _buildExportButton() {
    final isExporting = context.watch<StudentProvider>().isExporting;

    return SizedBox(
      height: 46,
      child: OutlinedButton.icon(
        onPressed: isExporting ? null : widget.onExportPressed,
        icon: isExporting
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
                ),
              )
            : const Icon(
                Icons.file_download_outlined,
                size: 18,
                color: AppColors.primary,
              ),
        label: Text(
          isExporting ? 'Exporting...' : 'Export',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: isExporting ? const Color(0xFF94A3B8) : AppColors.primary,
            fontSize: 14.5,
            fontWeight: FontWeight.bold,
          ),
        ),
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          side: BorderSide(
            color: isExporting
                ? const Color(0xFFE2E8F0)
                : AppColors.primary.withValues(alpha: 0.5),
            width: 1.2,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14),
        ),
      ),
    );
  }

  Widget _buildAddButton() {
    return SizedBox(
      height: 46,
      child: ElevatedButton.icon(
        onPressed: widget.onAddStudentPressed,
        icon: const Icon(Icons.add, size: 18, color: Colors.white),
        label: const Text(
          'Add Student',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14),
        ),
      ),
    );
  }
}
