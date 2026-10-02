import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:homeopathy/services/cloudinary_upload_service.dart';
import 'package:provider/provider.dart';
import '../models/unani_rank_holder_model.dart';
import '../provider/unani_rank_provider.dart';

const Color _primaryColor = Color(0xFF5F0515);
const Color _accentGold = Color(0xFFBD851E);

class UnaniAddEditRankDialog extends StatefulWidget {
  final UnaniRankHolderModel? rankHolder;

  const UnaniAddEditRankDialog({super.key, this.rankHolder});

  @override
  State<UnaniAddEditRankDialog> createState() => _UnaniAddEditRankDialogState();
}

class _UnaniAddEditRankDialogState extends State<UnaniAddEditRankDialog> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameController;
  late TextEditingController _examNameController;
  late TextEditingController _rankLabelController;
  late TextEditingController _yearController;
  late TextEditingController _categoryController;
  late TextEditingController _scoreController;
  late TextEditingController _percentageController;
  late TextEditingController _profileImageController;
  late TextEditingController _descriptionController;
  late TextEditingController _displayOrderController;

  bool _isActive = true;
  bool _isSaving = false;
  bool _isUploadingImage = false;

  @override
  void initState() {
    super.initState();
    final r = widget.rankHolder;

    _nameController = TextEditingController(text: r?.name ?? '');
    _examNameController = TextEditingController(text: r?.examName ?? '');
    _rankLabelController = TextEditingController(text: r?.rankLabel ?? '');
    _yearController = TextEditingController(
      text: r?.year.toString() ?? DateTime.now().year.toString(),
    );
    _categoryController = TextEditingController(text: r?.category ?? '');
    _scoreController = TextEditingController(
      text: r?.score != null ? r!.score.toString() : '',
    );
    _percentageController = TextEditingController(
      text: r?.percentage != null ? r!.percentage.toString() : '',
    );
    _profileImageController = TextEditingController(
      text: r?.profileImage ?? '',
    );
    _descriptionController = TextEditingController(text: r?.description ?? '');
    _displayOrderController = TextEditingController(
      text: r?.displayOrder.toString() ?? '1',
    );
    _isActive = r?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _examNameController.dispose();
    _rankLabelController.dispose();
    _yearController.dispose();
    _categoryController.dispose();
    _scoreController.dispose();
    _percentageController.dispose();
    _profileImageController.dispose();
    _descriptionController.dispose();
    _displayOrderController.dispose();
    super.dispose();
  }

  Future<void> _pickAndUploadImage() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        withData: true,
      );

      if (result != null && result.files.isNotEmpty) {
        final file = result.files.first;
        if (file.bytes == null) {
          throw Exception('Unable to read image bytes.');
        }

        setState(() => _isUploadingImage = true);

        final uploadedUrl = await CloudinaryUploadService.uploadQuestionImage(
          bytes: file.bytes!,
          fileName:
              'unani_rank_${DateTime.now().millisecondsSinceEpoch}_${file.name}',
          folder: 'unani_ranks',
        );

        if (mounted) {
          setState(() {
            _profileImageController.text = uploadedUrl;
            _isUploadingImage = false;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Profile image uploaded successfully!'),
              backgroundColor: Color(0xFF10B981),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isUploadingImage = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Failed to upload image: ${e.toString().replaceAll('Exception: ', '')}',
            ),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    final String name = _nameController.text.trim();
    final String examName = _examNameController.text.trim();
    final String rankLabel = _rankLabelController.text.trim();
    final int year = int.parse(_yearController.text.trim());
    final String category = _categoryController.text.trim();

    double? score;
    if (_scoreController.text.trim().isNotEmpty) {
      score = double.tryParse(_scoreController.text.trim());
    }

    double? percentage;
    if (_percentageController.text.trim().isNotEmpty) {
      percentage = double.tryParse(_percentageController.text.trim());
    }

    final String profileImage = _profileImageController.text.trim();
    final String description = _descriptionController.text.trim();
    final int displayOrder =
        int.tryParse(_displayOrderController.text.trim()) ?? 1;

    final Map<String, dynamic> payload = {
      'name': name,
      'examName': examName,
      'rankLabel': rankLabel,
      'year': year,
      'category': category,
      if (score != null) 'score': score,
      if (percentage != null) 'percentage': percentage,
      'profileImage': profileImage,
      'description': description,
      'displayOrder': displayOrder,
      'isActive': _isActive,
      'courseId': 'unani',
    };

    final provider = context.read<UnaniRankProvider>();

    try {
      if (widget.rankHolder == null) {
        // CREATE
        await provider.createRank(payload);
        if (mounted) {
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Unani rank holder created successfully!'),
              backgroundColor: Color(0xFF10B981),
            ),
          );
        }
      } else {
        // EDIT
        await provider.updateRank(widget.rankHolder!.id, payload);
        if (mounted) {
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Unani rank holder updated successfully!'),
              backgroundColor: Color(0xFF10B981),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Error: ${e.toString().replaceAll('Exception: ', '')}',
            ),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isEdit = widget.rankHolder != null;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 8,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width < 700
              ? MediaQuery.of(context).size.width * 0.9
              : 640,
          maxHeight: MediaQuery.of(context).size.height * 0.9,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
              decoration: BoxDecoration(
                color: _primaryColor,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(16),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.emoji_events_rounded,
                    color: Colors.white,
                    size: 24,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    isEdit ? 'Edit Unani Rank Holder' : 'Add Unani Rank Holder',
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, color: Colors.white),
                    tooltip: 'Close',
                  ),
                ],
              ),
            ),

            // Form Body
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. Name & Exam Name
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _buildTextField(
                              controller: _nameController,
                              label: 'Name *',
                              placeholder: 'Dr. Fatima Begum',
                              validator: (val) {
                                if (val == null || val.trim().isEmpty) {
                                  return 'Name is required';
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: _buildTextField(
                              controller: _examNameController,
                              label: 'Exam / Achievement Name *',
                              placeholder: 'AIAPGET',
                              validator: (val) {
                                if (val == null || val.trim().isEmpty) {
                                  return 'Exam Name is required';
                                }
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // 2. Rank & Year
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _buildTextField(
                              controller: _rankLabelController,
                              label: 'Rank *',
                              placeholder: 'AIR 07',
                              validator: (val) {
                                if (val == null || val.trim().isEmpty) {
                                  return 'Rank is required';
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: _buildTextField(
                              controller: _yearController,
                              label: 'Year *',
                              placeholder: '2025',
                              keyboardType: TextInputType.number,
                              validator: (val) {
                                if (val == null || val.trim().isEmpty) {
                                  return 'Year is required';
                                }
                                if (int.tryParse(val.trim()) == null) {
                                  return 'Must be a valid year';
                                }
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // 3. Category & Display Order
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _buildTextField(
                              controller: _categoryController,
                              label: 'Category *',
                              placeholder: 'AIAPGET',
                              validator: (val) {
                                if (val == null || val.trim().isEmpty) {
                                  return 'Category is required';
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: _buildTextField(
                              controller: _displayOrderController,
                              label: 'Display Order *',
                              placeholder: '1',
                              keyboardType: TextInputType.number,
                              validator: (val) {
                                if (val == null || val.trim().isEmpty) {
                                  return 'Display Order is required';
                                }
                                if (int.tryParse(val.trim()) == null) {
                                  return 'Must be a valid number';
                                }
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // 4. Score & Percentage
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _buildTextField(
                              controller: _scoreController,
                              label: 'Score',
                              placeholder: '380',
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              validator: (val) {
                                if (val != null && val.trim().isNotEmpty) {
                                  if (double.tryParse(val.trim()) == null) {
                                    return 'Must be numeric';
                                  }
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: _buildTextField(
                              controller: _percentageController,
                              label: 'Percentage (%)',
                              placeholder: '95',
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              validator: (val) {
                                if (val != null && val.trim().isNotEmpty) {
                                  if (double.tryParse(val.trim()) == null) {
                                    return 'Must be numeric';
                                  }
                                }
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // 5. Profile Image Upload / Input
                      Text(
                        'Profile Image',
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          color: isDark ? Colors.grey[300] : Colors.grey[800],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _profileImageController,
                              onChanged: (_) => setState(() {}),
                              decoration: InputDecoration(
                                hintText:
                                    'https://example.com/avatar.jpg or select image',
                                hintStyle: GoogleFonts.inter(
                                  fontSize: 13,
                                  color: Colors.grey[400],
                                ),
                                isDense: true,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          ElevatedButton.icon(
                            onPressed: _isUploadingImage
                                ? null
                                : _pickAndUploadImage,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _accentGold,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            icon: _isUploadingImage
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.upload_rounded, size: 18),
                            label: Text(
                              _isUploadingImage
                                  ? 'Uploading...'
                                  : 'Upload Image',
                            ),
                          ),
                        ],
                      ),
                      if (_profileImageController.text.trim().isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(20),
                              child: Image.network(
                                _profileImageController.text.trim(),
                                width: 40,
                                height: 40,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) {
                                  return Container(
                                    width: 40,
                                    height: 40,
                                    color: Colors.grey[300],
                                    child: const Icon(
                                      Icons.person,
                                      color: Colors.grey,
                                    ),
                                  );
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _profileImageController.text.trim(),
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  color: Colors.grey[600],
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            IconButton(
                              onPressed: () {
                                setState(() {
                                  _profileImageController.clear();
                                });
                              },
                              icon: const Icon(
                                Icons.close,
                                size: 16,
                                color: Colors.red,
                              ),
                              tooltip: 'Clear image',
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 16),

                      // 6. Description
                      _buildTextField(
                        controller: _descriptionController,
                        label: 'Description',
                        placeholder: 'Short bio or achievement details...',
                        maxLines: 3,
                      ),
                      const SizedBox(height: 16),

                      // 7. Active Status Toggle
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: isDark ? theme.cardColor : Colors.grey[50],
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: theme.dividerColor),
                        ),
                        child: Row(
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Active Status',
                                  style: GoogleFonts.inter(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                                Text(
                                  _isActive
                                      ? 'Visible on public rank holders section'
                                      : 'Hidden from public rank holders section',
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    color: Colors.grey[600],
                                  ),
                                ),
                              ],
                            ),
                            const Spacer(),
                            Switch(
                              value: _isActive,
                              activeTrackColor: const Color(0xFF10B981),
                              onChanged: (val) =>
                                  setState(() => _isActive = val),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Footer Buttons
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              decoration: BoxDecoration(
                color: isDark ? theme.cardColor : Colors.grey[100],
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(16),
                ),
                border: Border(top: BorderSide(color: theme.dividerColor)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _isSaving
                        ? null
                        : () => Navigator.of(context).pop(),
                    child: Text(
                      'Cancel',
                      style: GoogleFonts.inter(color: Colors.grey[700]),
                    ),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton(
                    onPressed: _isSaving ? null : _save,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: _isSaving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            isEdit ? 'Update Rank Holder' : 'Save Rank Holder',
                            style: GoogleFonts.inter(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String placeholder,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            fontWeight: FontWeight.w600,
            fontSize: 13,
            color: isDark ? Colors.grey[300] : Colors.grey[800],
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          maxLines: maxLines,
          validator: validator,
          style: GoogleFonts.inter(fontSize: 14),
          decoration: InputDecoration(
            hintText: placeholder,
            hintStyle: GoogleFonts.inter(fontSize: 13, color: Colors.grey[400]),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            isDense: true,
          ),
        ),
      ],
    );
  }
}
