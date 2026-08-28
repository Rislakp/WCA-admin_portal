import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../admin/theme/admin_colors.dart';
import '../../../../responsive/extensions.dart';
import '../provider/faculty_provider.dart';

class FacultySearchFilterBar extends StatefulWidget {
  final VoidCallback onExportPressed;
  final VoidCallback onAddFacultyPressed;

  const FacultySearchFilterBar({
    super.key,
    required this.onExportPressed,
    required this.onAddFacultyPressed,
  });

  @override
  State<FacultySearchFilterBar> createState() => _FacultySearchFilterBarState();
}

class _FacultySearchFilterBarState extends State<FacultySearchFilterBar> {
  late TextEditingController _searchController;

  final List<String> _departments = [
    'All Departments',
    'Classical Homeopathy',
    'Materia Medica',
    'Repertory',
    'Organon of Medicine',
    'Pharmacy',
    'Anatomy',
    'Physiology',
  ];

  final List<String> _statuses = [
    'All Status',
    'Active',
    'On Leave',
    'Inactive',
  ];

  @override
  void initState() {
    super.initState();
    final provider = context.read<FacultyProvider>();
    _searchController = TextEditingController(text: provider.searchQuery);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FacultyProvider>();
    final screenWidth = MediaQuery.of(context).size.width;
    final bool isMobile = screenWidth < 640;
    final bool isTablet = screenWidth >= 640 && screenWidth < 1024;

    if (isMobile) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildSearchField(provider),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _buildDepartmentDropdown(provider)),
                const SizedBox(width: 8),
                Expanded(child: _buildStatusDropdown(provider)),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _buildExportButton()),
                const SizedBox(width: 8),
                Expanded(child: _buildAddFacultyButton()),
              ],
            ),
          ],
        ),
      );
    }

    if (isTablet) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildSearchField(provider),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: _buildDepartmentDropdown(provider)),
                const SizedBox(width: 12),
                Expanded(child: _buildStatusDropdown(provider)),
                const SizedBox(width: 12),
                _buildExportButton(),
                const SizedBox(width: 12),
                _buildAddFacultyButton(),
              ],
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          // Search Field
          Expanded(
            flex: 4,
            child: _buildSearchField(provider),
          ),
          const SizedBox(width: 12),
          // Department Filter
          SizedBox(
            width: 200,
            child: _buildDepartmentDropdown(provider),
          ),
          const SizedBox(width: 12),
          // Status Filter
          SizedBox(
            width: 160,
            child: _buildStatusDropdown(provider),
          ),
          const SizedBox(width: 12),
          // Export Button
          _buildExportButton(),
          const SizedBox(width: 12),
          // Add Faculty Button
          _buildAddFacultyButton(),
        ],
      ),
    );
  }

  Widget _buildSearchField(FacultyProvider provider) {
    return SizedBox(
      height: 46,
      child: TextField(
        controller: _searchController,
        onChanged: (value) => provider.searchFaculty(value),
        style: const TextStyle(fontSize: 16, color: Color(0xFF111827)),
        decoration: InputDecoration(
          hintText: 'Search faculty names, emails, or subjects...',
          hintStyle: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 16),
          prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF9CA3AF), size: 20),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear, color: Color(0xFF9CA3AF), size: 18),
                  onPressed: () {
                    _searchController.clear();
                    provider.searchFaculty('');
                  },
                )
              : null,
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
          ),
        ),
      ),
    );
  }

  Widget _buildDepartmentDropdown(FacultyProvider provider) {
    return SizedBox(
      height: 46,
      child: DropdownButtonFormField<String>(
        value: provider.selectedDepartment,
        isExpanded: true,
        decoration: InputDecoration(
          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
          ),
        ),
        items: _departments.map((dept) {
          return DropdownMenuItem<String>(
            value: dept,
            child: Text(
              dept,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16, color: Color(0xFF374151)),
            ),
          );
        }).toList(),
        onChanged: (val) {
          if (val != null) provider.filterDepartment(val);
        },
      ),
    );
  }

  Widget _buildStatusDropdown(FacultyProvider provider) {
    return SizedBox(
      height: 46,
      child: DropdownButtonFormField<String>(
        value: provider.selectedStatus,
        isExpanded: true,
        decoration: InputDecoration(
          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
          ),
        ),
        items: _statuses.map((status) {
          Color? dotColor;
          switch (status.toLowerCase()) {
            case 'active':
              dotColor = const Color(0xFF10B981);
              break;
            case 'on leave':
              dotColor = const Color(0xFFF59E0B);
              break;
            case 'inactive':
              dotColor = const Color(0xFF9CA3AF);
              break;
          }

          return DropdownMenuItem<String>(
            value: status,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (dotColor != null) ...[
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 8),
                ],
                Text(
                  status,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 16, color: Color(0xFF374151)),
                ),
              ],
            ),
          );
        }).toList(),
        onChanged: (val) {
          if (val != null) provider.filterStatus(val);
        },
      ),
    );
  }

  Widget _buildExportButton() {
    return OutlinedButton.icon(
      onPressed: widget.onExportPressed,
      icon: const Icon(Icons.download_rounded, size: 18, color: Color(0xFF374151)),
      label: const Text(
        'Export',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Color(0xFF374151)),
      ),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 46),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        side: const BorderSide(color: Color(0xFFD1D5DB)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        backgroundColor: Colors.white,
      ),
    );
  }

  Widget _buildAddFacultyButton() {
    return ElevatedButton.icon(
      onPressed: widget.onAddFacultyPressed,
      icon: const Icon(Icons.add_rounded, size: 20),
      label: const Text(
        '+ Add Faculty',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
      style: ElevatedButton.styleFrom(
        minimumSize: const Size(0, 46),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}

