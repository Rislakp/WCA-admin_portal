import 'package:flutter/material.dart';
import 'package:homeopathy/admin/screens/courses/provider/course_provider.dart';
import 'package:homeopathy/admin/theme/admin_colors.dart';
import 'package:provider/provider.dart';
import '../model/course_model.dart';

class AddCourseDialog extends StatefulWidget {
  const AddCourseDialog({super.key});

  @override
  State<AddCourseDialog> createState() => _AddCourseDialogState();
}

class _AddCourseDialogState extends State<AddCourseDialog> {
  final _formKey = GlobalKey<FormState>();

  String _title = '';
  String _instructor = '';
  String _category = 'Materia Medica';
  double _price = 0.0;
  String _duration = '';
  int _students = 0;
  String _status = 'Published';
  String _description = '';
  String _image = 'menu_book'; // Default Icon code
  String _courseBanner = '';
  bool _isSaving = false;

  final List<String> _categories = [
    'Anatomy',
    'Physiology',
    'Pathology',
    'Materia Medica',
    'Repertory',
    'Organon',
  ];

  final List<String> _statuses = ['Published', 'Draft', 'Archived'];

  final Map<String, IconData> _iconOptions = {
    'menu_book': Icons.menu_book,
    'auto_stories': Icons.auto_stories,
    'troubleshoot': Icons.troubleshoot,
    'history_edu': Icons.history_edu,
    'accessibility': Icons.accessibility,
    'favorite': Icons.favorite,
    'biotech': Icons.biotech,
    'groups': Icons.groups,
    'vaccines': Icons.vaccines,
    'local_hospital': Icons.local_hospital,
    'content_cut': Icons.content_cut,
    'gavel': Icons.gavel,
  };

  void _onSave() async {
    if (!_formKey.currentState!.validate()) return;
    _formKey.currentState!.save();

    setState(() {
      _isSaving = true;
    });

    try {
      final provider = context.read<CourseProvider>();
      final newCourse = CourseModel(
        id: '',
        title: _title,
        instructor: _instructor,
        category: _category,
        price: _price,
        students: _students,
        status: _status,
        description: _description,
        image: _image,
        duration: _duration.isNotEmpty ? _duration : '~10 Months',
        courseBanner: _courseBanner,
      );

      await provider.addCourse(newCourse);
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Course added successfully!'),
            backgroundColor: AppColors.primary,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to add course: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 520),
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Add New Course',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.close,
                      size: 20,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
              const Divider(height: 20, color: AppColors.border),
              Flexible(
                child: SingleChildScrollView(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final bool isCompact = constraints.maxWidth < 420;

                      final categoryField = DropdownButtonFormField<String>(
                        initialValue: _category,
                        decoration: const InputDecoration(
                          labelText: 'Category',
                        ),
                        items: _categories.map((c) {
                          return DropdownMenuItem(value: c, child: Text(c));
                        }).toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _category = v);
                        },
                      );

                      final statusField = DropdownButtonFormField<String>(
                        initialValue: _status,
                        decoration: const InputDecoration(labelText: 'Status'),
                        items: _statuses.map((s) {
                          return DropdownMenuItem(value: s, child: Text(s));
                        }).toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _status = v);
                        },
                      );

                      final priceField = TextFormField(
                        decoration: const InputDecoration(
                          labelText: 'Price (₹)',
                          prefixIcon: Icon(Icons.currency_rupee, size: 18),
                        ),
                        keyboardType: TextInputType.number,
                        validator: (v) {
                          if (v == null || v.trim().isEmpty)
                            return 'Price is required';
                          if (double.tryParse(v.trim()) == null)
                            return 'Enter valid price';
                          return null;
                        },
                        onSaved: (v) => _price = double.parse(v!.trim()),
                      );

                      final studentsField = TextFormField(
                        decoration: const InputDecoration(
                          labelText: 'Student Count',
                          prefixIcon: Icon(Icons.people_outline, size: 18),
                        ),
                        keyboardType: TextInputType.number,
                        validator: (v) {
                          if (v == null || v.trim().isEmpty)
                            return 'Student Count is required';
                          if (int.tryParse(v.trim()) == null)
                            return 'Enter valid integer';
                          return null;
                        },
                        onSaved: (v) => _students = int.parse(v!.trim()),
                      );

                      return Column(
                        children: [
                          // Title
                          TextFormField(
                            decoration: const InputDecoration(
                              labelText: 'Course Name',
                              prefixIcon: Icon(Icons.book_outlined, size: 18),
                            ),
                            validator: (v) => v == null || v.trim().isEmpty
                                ? 'Course Name is required'
                                : null,
                            onSaved: (v) => _title = v ?? '',
                          ),
                          const SizedBox(height: 16),

                          // Category & Status
                          if (isCompact) ...[
                            categoryField,
                            const SizedBox(height: 16),
                            statusField,
                          ] else ...[
                            Row(
                              children: [
                                Expanded(child: categoryField),
                                const SizedBox(width: 16),
                                Expanded(child: statusField),
                              ],
                            ),
                          ],
                          const SizedBox(height: 16),
                          // Price & Students
                          if (isCompact) ...[
                            priceField,
                            const SizedBox(height: 16),
                            studentsField,
                          ] else ...[
                            Row(
                              children: [
                                Expanded(child: priceField),
                                const SizedBox(width: 16),
                                Expanded(child: studentsField),
                              ],
                            ),
                          ],
                          const SizedBox(height: 16),
                          // Duration
                          TextFormField(
                            initialValue: _duration,
                            decoration: const InputDecoration(
                              labelText: 'Duration',
                              hintText: 'e.g. ~6 Months',
                              prefixIcon: Icon(Icons.timer_outlined, size: 20),
                            ),
                            validator: (v) => v == null || v.trim().isEmpty
                                ? 'Duration is required'
                                : null,
                            onSaved: (v) => _duration = v?.trim() ?? '',
                          ),
                          const SizedBox(height: 16),
                          // Dropdown of Illustration Icon
                          DropdownButtonFormField<String>(
                            initialValue: _image,
                            decoration: const InputDecoration(
                              labelText: 'Course Icon/Illustration',
                            ),
                            items: _iconOptions.keys.map((k) {
                              return DropdownMenuItem(
                                value: k,
                                child: Row(
                                  children: [
                                    Icon(
                                      _iconOptions[k],
                                      size: 18,
                                      color: AppColors.primary,
                                    ),
                                    const SizedBox(width: 10),
                                    Text(k.replaceAll('_', ' ')),
                                  ],
                                ),
                              );
                            }).toList(),
                            onChanged: (v) {
                              if (v != null) setState(() => _image = v);
                            },
                          ),
                          const SizedBox(height: 16),
                          // Course Banner URL / Path
                          TextFormField(
                            decoration: const InputDecoration(
                              labelText: 'Course Banner Image URL / Path',
                              prefixIcon: Icon(Icons.image_outlined, size: 18),
                              hintText:
                                  'e.g. banner.png or https://example.com/banner.jpg',
                            ),
                            onSaved: (v) => _courseBanner = v?.trim() ?? '',
                          ),
                          const SizedBox(height: 16),
                          // Description
                          TextFormField(
                            decoration: const InputDecoration(
                              labelText: 'Description',
                              hintText: 'Enter course overview and summary...',
                              alignLabelWithHint: true,
                            ),
                            maxLines: 3,
                            validator: (v) => v == null || v.trim().isEmpty
                                ? 'Description is required'
                                : null,
                            onSaved: (v) => _description = v ?? '',
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
              const Divider(height: 24, color: AppColors.border),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: _isSaving
                        ? null
                        : () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppColors.border),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text(
                      'Cancel',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton(
                    onPressed: _isSaving ? null : _onSave,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      elevation: 0,
                    ),
                    child: _isSaving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Text('Create Course'),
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
