import 'dart:convert';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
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

  Uint8List? _selectedImageBytes;
  String? _selectedProfileImageUrl;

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
      if (item.profileImage != null && item.profileImage!.trim().isNotEmpty) {
        _selectedProfileImageUrl = item.profileImage;
      }
    }

    _nameController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  Future<void> _pickImage() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        withData: true,
      );

      if (result != null && result.files.isNotEmpty) {
        final file = result.files.first;
        if (file.bytes != null) {
          final extension = file.extension ?? 'png';
          final base64String = 'data:image/$extension;base64,${base64Encode(file.bytes!)}';
          setState(() {
            _selectedImageBytes = file.bytes;
            _selectedProfileImageUrl = base64String;
          });
        }
      }
    } catch (e) {
      debugPrint('Error picking profile image: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to select image: $e'),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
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
          profileImage: _selectedProfileImageUrl,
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
          profileImage: _selectedProfileImageUrl,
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

  Widget _buildAvatarSection() {
    String initials = 'FM';
    final nameText = _nameController.text.trim();
    if (nameText.isNotEmpty) {
      final cleanName = nameText.replaceAll(RegExp(r'^(Dr\.|Prof\.|Mr\.|Mrs\.|Ms\.)\s+'), '').trim();
      final parts = cleanName.split(RegExp(r'\s+'));
      if (parts.isNotEmpty && parts.first.isNotEmpty) {
        if (parts.length == 1) {
          initials = parts.first[0].toUpperCase();
        } else {
          initials = (parts.first[0] + parts.last[0]).toUpperCase();
        }
      }
    }

    ImageProvider? imageProvider;
    if (_selectedImageBytes != null) {
      imageProvider = MemoryImage(_selectedImageBytes!);
    } else if (_selectedProfileImageUrl != null && _selectedProfileImageUrl!.isNotEmpty) {
      if (_selectedProfileImageUrl!.startsWith('data:image')) {
        try {
          final base64Data = _selectedProfileImageUrl!.split(',').last;
          final bytes = base64Decode(base64Data);
          imageProvider = MemoryImage(bytes);
        } catch (_) {}
      } else if (_selectedProfileImageUrl!.startsWith('http')) {
        imageProvider = NetworkImage(_selectedProfileImageUrl!);
      }
    }

    final bool hasImage = imageProvider != null;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Circular Avatar Preview
          GestureDetector(
            onTap: _pickImage,
            child: Stack(
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.primary.withValues(alpha: 0.1),
                    border: Border.all(color: AppColors.primary.withValues(alpha: 0.3), width: 2),
                    image: hasImage ? DecorationImage(image: imageProvider, fit: BoxFit.cover) : null,
                  ),
                  child: !hasImage
                      ? Center(
                          child: Text(
                            initials,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                            ),
                          ),
                        )
                      : null,
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                    child: const Icon(
                      Icons.camera_alt,
                      size: 13,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),

          // Upload / Change & Remove Buttons
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Profile Photo',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'JPG, PNG or WEBP (Max 5MB)',
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _isLoading ? null : _pickImage,
                      icon: const Icon(Icons.upload_file_rounded, size: 16),
                      label: Text(
                        hasImage ? 'Change Avatar' : 'Upload Photo',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                      ),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        side: const BorderSide(color: Color(0xFFCBD5E1)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                      ),
                    ),
                    if (hasImage)
                      TextButton.icon(
                        onPressed: _isLoading
                            ? null
                            : () {
                                setState(() {
                                  _selectedImageBytes = null;
                                  _selectedProfileImageUrl = null;
                                });
                              },
                        icon: const Icon(Icons.delete_outline_rounded, size: 16, color: Color(0xFFEF4444)),
                        label: const Text(
                          'Remove',
                          style: TextStyle(fontSize: 13, color: Color(0xFFEF4444), fontWeight: FontWeight.w500),
                        ),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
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
                      // Profile Avatar Section
                      _buildAvatarSection(),
                      const SizedBox(height: 16),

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

