import 'package:flutter/material.dart';
import '../../theme/admin_colors.dart';

class AdminSearchFilterBar extends StatelessWidget {
  final String searchQuery;
  final ValueChanged<String> onSearchChanged;
  final String activeFilter;
  final ValueChanged<String> onFilterChanged;
  final VoidCallback onExportPressed;
  final VoidCallback? onAddNewPressed;
  final String addNewLabel;

  const AdminSearchFilterBar({
    super.key,
    required this.searchQuery,
    required this.onSearchChanged,
    required this.activeFilter,
    required this.onFilterChanged,
    required this.onExportPressed,
    this.onAddNewPressed,
    this.addNewLabel = 'Add New',
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark ? (theme.cardTheme.color ?? theme.colorScheme.surface) : AppColors.surface;
    final dropdownBg = isDark ? theme.scaffoldBackgroundColor : AppColors.surface;
    final borderColor = isDark ? (theme.dividerTheme.color ?? const Color(0xFF2E2E2E)) : AppColors.border;
    final primaryTextColor = isDark ? const Color(0xFFF8FAFC) : AppColors.textPrimary;
    final isMobile = MediaQuery.of(context).size.width < 768;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(AppColors.cardRadius),
        border: Border.all(color: borderColor),
      ),
      child: isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildSearchInput(theme, isDark),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: _buildFilterDropdown(dropdownBg, borderColor, primaryTextColor)),
                    const SizedBox(width: 8),
                    _buildExportButton(),
                  ],
                ),
                if (onAddNewPressed != null) ...[
                  const SizedBox(height: 12),
                  _buildAddNewButton(),
                ],
              ],
            )
          : Row(
              children: [
                Expanded(child: _buildSearchInput(theme, isDark)),
                const SizedBox(width: 12),
                _buildFilterDropdown(dropdownBg, borderColor, primaryTextColor),
                const SizedBox(width: 12),
                _buildExportButton(),
                if (onAddNewPressed != null) ...[
                  const SizedBox(width: 12),
                  _buildAddNewButton(),
                ],
              ],
            ),
    );
  }

  Widget _buildSearchInput(ThemeData theme, bool isDark) {
    return SizedBox(
      height: 44,
      child: TextField(
        onChanged: onSearchChanged,
        style: TextStyle(
          color: isDark ? const Color(0xFFF8FAFC) : AppColors.textPrimary,
          fontSize: 15,
        ),
        decoration: InputDecoration(
          hintText: 'Search records...',
          hintStyle: const TextStyle(
            color: AppColors.textMuted,
            fontSize: 15,
          ),
          prefixIcon: const Icon(
            Icons.search_rounded,
            size: 20,
            color: AppColors.textMuted,
          ),
          suffixIcon: searchQuery.isNotEmpty
              ? IconButton(
                  icon: const Icon(
                    Icons.clear_rounded,
                    size: 18,
                    color: AppColors.textMuted,
                  ),
                  onPressed: () => onSearchChanged(''),
                )
              : null,
          contentPadding: const EdgeInsets.symmetric(
            vertical: 0,
            horizontal: 16,
          ),
        ),
      ),
    );
  }

  Widget _buildFilterDropdown(Color dropdownBg, Color borderColor, Color textColor) {
    final filters = ['All', 'Active', 'Completed', 'Pending', 'In Progress'];
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: dropdownBg,
        borderRadius: BorderRadius.circular(AppColors.cardRadius),
        border: Border.all(color: borderColor),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: filters.contains(activeFilter) ? activeFilter : 'All',
          dropdownColor: dropdownBg,
          icon: const Icon(
            Icons.filter_list_rounded,
            color: AppColors.textSecondary,
            size: 20,
          ),
          style: TextStyle(
            color: textColor,
            fontSize: 15,
            fontWeight: FontWeight.w500,
          ),
          items: filters.map((f) {
            return DropdownMenuItem<String>(
              value: f,
              child: Text(f, style: TextStyle(color: textColor)),
            );
          }).toList(),
          onChanged: (val) {
            if (val != null) onFilterChanged(val);
          },
        ),
      ),
    );
  }

  Widget _buildExportButton() {
    return OutlinedButton.icon(
      onPressed: onExportPressed,
      icon: const Icon(Icons.download_rounded, size: 18),
      label: const Text('Export'),
      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
    );
  }

  Widget _buildAddNewButton() {
    return ElevatedButton.icon(
      onPressed: onAddNewPressed,
      icon: const Icon(Icons.add_rounded, size: 20),
      label: Text(addNewLabel),
      style: ElevatedButton.styleFrom(minimumSize: const Size(0, 44)),
    );
  }
}


