import 'package:flutter/material.dart';
import '../../../../admin/theme/admin_colors.dart';
import '../model/faculty_model.dart';
import '../provider/faculty_provider.dart';

class AddEditFacultyDialog extends StatefulWidget {
  final FacultyModel? faculty;
  final FacultyProvider facultyProvider;

  const AddEditFacultyDialog({
    super.key,
    this.faculty,
    required this.facultyProvider,
  });

  @override
  State<AddEditFacultyDialog> createState() => _AddEditFacultyDialogState();
}

class _AddEditFacultyDialogState extends State<AddEditFacultyDialog> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameController;
  late TextEditingController _emailController;
  late TextEditingController _phoneController;
  late TextEditingController _qualificationController;

  String _selectedDepartment = 'Classical Homeopathy';
  String _selectedRole = 'Lecturer';
  String _selectedStatus = 'Active';
  bool _isLoading = false;

  final List<String> _departments = [
    'Classical Homeopathy',
    'Materia Medica',
    'Repertory',
    'Organon of Medicine',
    'Pharmacy',
    'Anatomy',
    'Physiology',
  ];

  final List<String> _roles = [
    'Senior Professor',
    'Associate Professor',
    'Lecturer',
    'Department Head',
    'Visiting Faculty',
  ];

  final List<String> _statuses = ['Active', 'On Leave', 'Inactive'];

  @override
  void initState() {
    super.initState();
    final item = widget.faculty;
    _nameController = TextEditingController(text: item?.name ?? '');
    _emailController = TextEditingController(text: item?.email ?? '');
    _phoneController = TextEditingController(text: item?.phone ?? '');
    _qualificationController = TextEditingController(text: item?.qualification ?? 'MD (Hom)');

    if (item != null) {
      if (_departments.contains(item.department)) _selectedDepartment = item.department;
      if (_roles.contains(item.role)) _selectedRole = item.role;
      if (_statuses.contains(item.status)) _selectedStatus = item.status;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _qualificationController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    try {
      final isEdit = widget.faculty != null;
      FacultyModel resultModel;

      if (isEdit) {
        resultModel = await widget.facultyProvider.updateFaculty(
          id: widget.faculty!.id,
          fullName: _nameController.text.trim(),
          email: _emailController.text.trim(),
          phoneNumber: _phoneController.text.trim(),
          department: _selectedDepartment,
          role: _selectedRole,
          status: _selectedStatus,
          qualification: _qualificationController.text.trim(),
        );
      } else {
        resultModel = await widget.facultyProvider.createFaculty(
          fullName: _nameController.text.trim(),
          email: _emailController.text.trim(),
          phoneNumber: _phoneController.text.trim(),
          department: _selectedDepartment,
          role: _selectedRole,
          status: _selectedStatus,
          qualification: _qualificationController.text.trim(),
        );
      }

      // Refresh faculty table list
      await widget.facultyProvider.fetchFaculty(showLoading: false);

      if (mounted) {
        Navigator.of(context).pop(resultModel);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        final String errorMsg = e.toString().replaceAll('Exception: ', '');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save faculty: $errorMsg'),
            backgroundColor: const Color(0xFFEF4444),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.faculty != null;
    final screenWidth = MediaQuery.of(context).size.width;
    final isNarrow = screenWidth < 520;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Container(
        width: 540,
        constraints: BoxConstraints(
          maxWidth: 540,
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    isEdit ? 'Edit Faculty Member' : '+ Add Faculty Member',
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF111827)),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Color(0xFF9CA3AF), size: 20),
                  onPressed: () => Navigator.of(context).pop(),
                  tooltip: 'Close',
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 16),

            // Scrollable Form Body
            Flexible(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Full Name
                      _buildLabel('Full Name'),
                      TextFormField(
                        controller: _nameController,
                        decoration: _inputDecoration('e.g. Dr. Samuel Hahnemann', Icons.person_outline),
                        validator: (val) => val == null || val.trim().isEmpty ? 'Please enter full name' : null,
                      ),
                      const SizedBox(height: 14),

                      // Email & Phone
                      _buildRowOrColumn(
                        isNarrow: isNarrow,
                        child1: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildLabel('Email Address'),
                            TextFormField(
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              decoration: _inputDecoration('faculty@example.com', Icons.email_outlined),
                              validator: (val) => val == null || val.trim().isEmpty ? 'Please enter email' : null,
                            ),
                          ],
                        ),
                        child2: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildLabel('Phone Number'),
                            TextFormField(
                              controller: _phoneController,
                              keyboardType: TextInputType.phone,
                              decoration: _inputDecoration('+1 (555) 000-0000', Icons.phone_outlined),
                              validator: (val) => val == null || val.trim().isEmpty ? 'Please enter phone' : null,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Department & Role
                      _buildRowOrColumn(
                        isNarrow: isNarrow,
                        child1: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildLabel('Department / Subject'),
                            DropdownButtonFormField<String>(
                              value: _selectedDepartment,
                              isExpanded: true,
                              decoration: _inputDecoration('Select department', Icons.school_outlined),
                              items: _departments.map((d) {
                                return DropdownMenuItem(
                                  value: d,
                                  child: Text(d, overflow: TextOverflow.ellipsis, maxLines: 1),
                                );
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) setState(() => _selectedDepartment = val);
                              },
                            ),
                          ],
                        ),
                        child2: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildLabel('Role / Access'),
                            DropdownButtonFormField<String>(
                              value: _selectedRole,
                              isExpanded: true,
                              decoration: _inputDecoration('Select role', Icons.badge_outlined),
                              items: _roles.map((r) {
                                return DropdownMenuItem(
                                  value: r,
                                  child: Text(r, overflow: TextOverflow.ellipsis, maxLines: 1),
                                );
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) setState(() => _selectedRole = val);
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Status & Qualification
                      _buildRowOrColumn(
                        isNarrow: isNarrow,
                        child1: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildLabel('Status'),
                            DropdownButtonFormField<String>(
                              value: _selectedStatus,
                              isExpanded: true,
                              decoration: _inputDecoration('Select status', Icons.toggle_on_outlined),
                              items: _statuses.map((s) {
                                Color dotColor = s == 'Active'
                                    ? const Color(0xFF10B981)
                                    : s == 'On Leave'
                                        ? const Color(0xFFF59E0B)
                                        : const Color(0xFF9CA3AF);
                                return DropdownMenuItem(
                                  value: s,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(width: 7, height: 7, decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle)),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(s, overflow: TextOverflow.ellipsis, maxLines: 1),
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) setState(() => _selectedStatus = val);
                              },
                            ),
                          ],
                        ),
                        child2: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildLabel('Qualification'),
                            TextFormField(
                              controller: _qualificationController,
                              decoration: _inputDecoration('e.g. MD (Hom)', Icons.workspace_premium_outlined),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 16),
            const Divider(height: 1),
            const SizedBox(height: 16),

            // Footer Buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton(
                  onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 12),
                ElevatedButton(
                  onPressed: _isLoading ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    elevation: 0,
                  ),
                  child: _isLoading
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, valueColor: AlwaysStoppedAnimation(Colors.white)))
                      : Text(isEdit ? 'Update Faculty' : 'Save Faculty', style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRowOrColumn({required bool isNarrow, required Widget child1, required Widget child2}) {
    if (isNarrow) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          child1,
          const SizedBox(height: 14),
          child2,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: child1),
        const SizedBox(width: 12),
        Expanded(child: child2),
      ],
    );
  }

  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(text, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Color(0xFF374151))),
    );
  }

  InputDecoration _inputDecoration(String hint, IconData icon) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 15),
      prefixIcon: Icon(icon, color: const Color(0xFF9CA3AF), size: 18),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      filled: true,
      fillColor: const Color(0xFFF9FAFB),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE5E7EB))),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE5E7EB))),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
    );
  }
}

