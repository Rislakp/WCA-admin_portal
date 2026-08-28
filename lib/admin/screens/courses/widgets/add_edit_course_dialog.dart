import 'package:flutter/material.dart';
import 'package:homeopathy/core/theme/app_colors.dart';
import 'package:homeopathy/core/theme/app_text_styles.dart';
import 'package:homeopathy/models/course_model.dart';
import 'package:provider/provider.dart';
import '../provider/course_provider.dart';

class AddEditCourseDialog extends StatefulWidget {
  final CourseModel? course;

  const AddEditCourseDialog({
    super.key,
    this.course,
  });

  @override
  State<AddEditCourseDialog> createState() => _AddEditCourseDialogState();
}

class _AddEditCourseDialogState extends State<AddEditCourseDialog> {
  final _formKey = GlobalKey<FormState>();

  late String _title;
  late String _instructor;
  late TextEditingController _categoryController;
  late double _price;
  late String _duration;
  late String _description;
  late String _status;
  late String _image;
  bool _isSaving = false;

  bool get isEditing => widget.course != null;

  final List<String> _statuses = [
    'Published',
    'Draft',
    'Archived',
  ];

  @override
  void initState() {
    super.initState();
    final c = widget.course;
    // In Add mode (c == null), leave text fields blank with hintText placeholders
    _title = c?.title ?? '';
    _instructor = c?.instructor ?? '';
    _categoryController = TextEditingController(
      text: c?.category ?? '',
    );
    _price = c?.price ?? 0.0;
    _duration = c?.duration ?? '';
    _description = c?.description ?? '';
    _status = c?.status ?? 'Published';
    _image = c?.image ?? 'menu_book';
  }

  @override
  void dispose() {
    _categoryController.dispose();
    super.dispose();
  }

  void _onSave() async {
    if (!_formKey.currentState!.validate()) return;
    _formKey.currentState!.save();

    final categoryValue = _categoryController.text.trim();

    setState(() => _isSaving = true);

    try {
      final provider = context.read<CourseProvider>();

      if (isEditing) {
        final updatedCourse = widget.course!.copyWith(
          title: _title,
          instructor: _instructor,
          category: categoryValue,
          price: _price,
          duration: _duration,
          description: _description,
          status: _status,
          image: _image,
        );

        await provider.updateCourse(updatedCourse);

        if (mounted) {
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Course "$_title" updated successfully!'),
              backgroundColor: AppColors.primary,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      } else {
        final newCourse = CourseModel(
          id: 'WCA-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
          title: _title,
          instructor: _instructor,
          category: categoryValue,
          price: _price,
          duration: _duration,
          students: 0,
          status: _status,
          description: _description,
          image: _image,
        );

        await provider.addCourse(newCourse);

        if (mounted) {
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Course "$_title" created successfully!'),
              backgroundColor: AppColors.primary,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save course: ${e.toString()}'),
            backgroundColor: AppColors.danger,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      backgroundColor: AppColors.surface,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 540),
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Dialog Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.primaryLight,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          isEditing
                              ? Icons.edit_note_rounded
                              : Icons.add_circle_outline_rounded,
                          color: AppColors.primary,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        isEditing ? 'Edit Course Details' : 'Add New Course',
                        style: AppTextStyles.headlineSmall.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 20,
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded,
                        color: AppColors.textMuted),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(height: 1, color: AppColors.divider),
              const SizedBox(height: 20),

              // Form Body
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      // Course Title
                      TextFormField(
                        initialValue: isEditing ? _title : '',
                        decoration: InputDecoration(
                          labelText: 'Course Title *',
                          hintText: 'e.g. AIAPGET, UPSC/State PSC, NTET',
                          prefixIcon: const Icon(Icons.title_rounded, size: 20),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        validator: (v) => v == null || v.trim().isEmpty
                            ? 'Course title is required'
                            : null,
                        onSaved: (v) => _title = v?.trim() ?? '',
                      ),
                      const SizedBox(height: 16),

                      // Instructor & Price Row
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              initialValue: isEditing ? _instructor : '',
                              decoration: InputDecoration(
                                labelText: 'Instructor / Coordinator *',
                                hintText: 'e.g. Dr. Renu Sharma',
                                prefixIcon: const Icon(
                                    Icons.person_outline_rounded,
                                    size: 20),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              validator: (v) => v == null || v.trim().isEmpty
                                  ? 'Instructor name is required'
                                  : null,
                              onSaved: (v) => _instructor = v?.trim() ?? '',
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: TextFormField(
                              initialValue: isEditing
                                  ? (_price > 0 ? _price.toStringAsFixed(0) : '')
                                  : '',
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                labelText: 'Price (₹) *',
                                hintText: 'e.g. 19999',
                                prefixIcon: const Icon(
                                    Icons.currency_rupee_rounded,
                                    size: 20),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              validator: (v) {
                                if (v == null || v.trim().isEmpty) {
                                  return 'Price is required';
                                }
                                if (double.tryParse(v.trim()) == null) {
                                  return 'Enter a valid number';
                                }
                                return null;
                              },
                              onSaved: (v) =>
                                  _price = double.parse(v!.trim()),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Duration & Category Row
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              initialValue: isEditing ? _duration : '',
                              decoration: InputDecoration(
                                labelText: 'Duration *',
                                hintText: 'e.g. ~10 Months, 6 Months',
                                prefixIcon: const Icon(
                                    Icons.schedule_rounded,
                                    size: 20),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              validator: (v) => v == null || v.trim().isEmpty
                                  ? 'Duration is required'
                                  : null,
                              onSaved: (v) => _duration = v?.trim() ?? '',
                            ),
                          ),
                          const SizedBox(width: 16),
                          // Category TextFormField
                          Expanded(
                            child: TextFormField(
                              controller: _categoryController,
                              decoration: InputDecoration(
                                labelText: 'Category *',
                                hintText: 'e.g. PG Entrance',
                                prefixIcon: const Icon(
                                    Icons.category_rounded,
                                    size: 20),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              validator: (v) {
                                if (v == null || v.trim().isEmpty) {
                                  return 'Please enter a category';
                                }
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Status Dropdown
                      DropdownButtonFormField<String>(
                        initialValue: _statuses.contains(_status)
                            ? _status
                            : _statuses.first,
                        decoration: InputDecoration(
                          labelText: 'Status *',
                          prefixIcon: const Icon(
                              Icons.published_with_changes_rounded,
                              size: 20),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        items: _statuses.map((st) {
                          return DropdownMenuItem(
                            value: st,
                            child: Text(st),
                          );
                        }).toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _status = v);
                        },
                      ),
                      const SizedBox(height: 16),

                      // Description / Module Breakdown Summary
                      TextFormField(
                        initialValue: isEditing ? _description : '',
                        maxLines: 3,
                        decoration: InputDecoration(
                          labelText: 'Description & Curriculum Overview *',
                          hintText:
                              'Enter a short summary of modules, format, and target audience...',
                          alignLabelWithHint: true,
                          prefixIcon: const Icon(
                              Icons.description_rounded,
                              size: 20),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        validator: (v) => v == null || v.trim().isEmpty
                            ? 'Description is required'
                            : null,
                        onSaved: (v) => _description = v?.trim() ?? '',
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 20),
              const Divider(height: 1, color: AppColors.divider),
              const SizedBox(height: 20),

              // Action Buttons Row
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed:
                        _isSaving ? null : () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 14),
                      side: const BorderSide(color: AppColors.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: Text(
                      'Cancel',
                      style: AppTextStyles.button.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    onPressed: _isSaving ? null : _onSave,
                    icon: _isSaving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              color: AppColors.textOnPrimary,
                              strokeWidth: 2,
                            ),
                          )
                        : Icon(
                            isEditing ? Icons.check_rounded : Icons.save_rounded,
                            size: 18),
                    label: Text(
                      _isSaving
                          ? 'Saving...'
                          : isEditing
                              ? 'Update Course'
                              : 'Save Course',
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.textOnPrimary,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 24, vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      textStyle: AppTextStyles.button.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
