import 'package:flutter/material.dart';
import 'package:homeopathy/core/theme/app_colors.dart';
import 'package:homeopathy/core/theme/app_text_styles.dart';

/// Neutral color constants for charcoal / dark slate professional styling
class _NeutralColors {
  static const Color darkSlate = Color(0xFF1E293B); // Primary dark slate
  static const Color charcoal = Color(0xFF0F172A); // Deep charcoal
  static const Color slate700 = Color(0xFF334155);
  static const Color slate500 = Color(0xFF64748B);
  static const Color slate200 = Color(0xFFE2E8F0);
  static const Color slate100 = Color(0xFFF1F5F9);
  static const Color slate50 = Color(0xFFF8FAFC);
  static const Color border = Color(0xFFCBD5E1);
}

class UpdateClassContentScreen extends StatefulWidget {
  final String lessonTitle;
  final String? initialInstructor;
  final String? initialDuration;
  final VoidCallback onBack;
  final ValueChanged<String>? onSaved;

  const UpdateClassContentScreen({
    super.key,
    required this.lessonTitle,
    this.initialInstructor,
    this.initialDuration,
    required this.onBack,
    this.onSaved,
  });

  @override
  State<UpdateClassContentScreen> createState() =>
      _UpdateClassContentScreenState();
}

class _UpdateClassContentScreenState extends State<UpdateClassContentScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _titleController;
  late TextEditingController _durationController;
  late TextEditingController _descriptionController;

  late String _selectedInstructor;
  late String _selectedVisibility;
  DateTime _selectedDate = DateTime.now().add(const Duration(days: 2));
  TimeOfDay _selectedTime = const TimeOfDay(hour: 10, minute: 30);
  bool _isSaving = false;

  final List<String> _instructors = [
    'Dr. Renu Sharma',
    'Dr. A. K. Gupta',
    'Dr. S. P. Roy',
    'Dr. Priya Verma',
  ];

  final List<String> _visibilities = [
    'Public',
    'Private',
  ];

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.lessonTitle);
    _selectedInstructor = widget.initialInstructor ?? 'Dr. Renu Sharma';
    _selectedVisibility = 'Public';
    _durationController = TextEditingController(
      text: widget.initialDuration?.replaceAll(RegExp(r'[^0-9]'), '') ?? '45',
    );
    _descriptionController = TextEditingController(
      text:
          'In this session, we will cover the core fundamental principles of Organon of Medicine, including aphorisms 1-28, case taking protocols, and potency selection.',
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _durationController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2025),
      lastDate: DateTime(2030),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: _NeutralColors.darkSlate,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: _NeutralColors.charcoal,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: _NeutralColors.darkSlate,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: _NeutralColors.charcoal,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() => _selectedTime = picked);
    }
  }

  void _handleSave({required bool isPublishing}) async {
    if (!_formKey.currentState!.validate()) return;
    _formKey.currentState!.save();

    setState(() => _isSaving = true);

    await Future.delayed(const Duration(milliseconds: 500));

    if (mounted) {
      setState(() => _isSaving = false);
      widget.onSaved?.call(_titleController.text.trim());

      final actionText = isPublishing ? 'published' : 'saved as draft';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle_rounded, color: Colors.white),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Lesson "${_titleController.text.trim()}" $actionText successfully!',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          backgroundColor: _NeutralColors.charcoal,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );

      widget.onBack();
    }
  }

  void _triggerResourceAction(String actionName) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$actionName action triggered.'),
        duration: const Duration(seconds: 2),
        backgroundColor: _NeutralColors.darkSlate,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final double width = MediaQuery.of(context).size.width;
    final bool isMobile = width < 680;

    final dateStr =
        '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';
    final timeStr = _selectedTime.format(context);

    return Scaffold(
      backgroundColor: _NeutralColors.slate50,
      body: SafeArea(
        bottom: true,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            isMobile ? 14.0 : 24.0,
            isMobile ? 14.0 : 24.0,
            isMobile ? 14.0 : 24.0,
            isMobile ? 90.0 : 50.0,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Back Button Toolbar
                  Row(
                    children: [
                      OutlinedButton.icon(
                        onPressed: widget.onBack,
                        icon: const Icon(Icons.arrow_back_rounded, size: 18),
                        label: const Text('Back to Course Details'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _NeutralColors.slate700,
                          side: const BorderSide(color: _NeutralColors.border),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 12),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // Header Banner Card
                  Container(
                    padding: EdgeInsets.all(isMobile ? 18 : 24),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _NeutralColors.slate200),
                      boxShadow: AppColors.softShadow,
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: _NeutralColors.slate100,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.edit_note_rounded,
                            color: _NeutralColors.darkSlate,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Update Class Content',
                                style: AppTextStyles.headlineSmall.copyWith(
                                  color: _NeutralColors.charcoal,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Edit metadata, replace media, and publish changes',
                                style: AppTextStyles.caption.copyWith(
                                  color: _NeutralColors.slate500,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Main Form Grid Card
                  Container(
                    padding: EdgeInsets.all(isMobile ? 18 : 28),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _NeutralColors.slate200),
                      boxShadow: AppColors.softShadow,
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Section Header Label
                          Row(
                            children: const [
                              Icon(Icons.tune_rounded,
                                  size: 18, color: _NeutralColors.darkSlate),
                              SizedBox(width: 8),
                              Text(
                                'LESSON DETAILS & SETTINGS',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: _NeutralColors.slate500,
                                  letterSpacing: 0.6,
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 16),
                          const Divider(height: 1, color: _NeutralColors.slate200),
                          const SizedBox(height: 20),

                          // Form Grid Layout
                          if (isMobile) ...[
                            // Mobile Single Column Stacked
                            _buildTitleField(),
                            const SizedBox(height: 18),
                            _buildInstructorField(),
                            const SizedBox(height: 18),
                            _buildDateField(dateStr),
                            const SizedBox(height: 18),
                            _buildTimeField(timeStr),
                            const SizedBox(height: 18),
                            _buildDurationField(),
                            const SizedBox(height: 18),
                            _buildVisibilityField(),
                          ] else ...[
                            // Desktop/Tablet Grid:
                            // Row 1: Title & Instructor
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: _buildTitleField()),
                                const SizedBox(width: 16),
                                Expanded(child: _buildInstructorField()),
                              ],
                            ),
                            const SizedBox(height: 18),
                            // Row 2: Date & Time
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: _buildDateField(dateStr)),
                                const SizedBox(width: 16),
                                Expanded(child: _buildTimeField(timeStr)),
                              ],
                            ),
                            const SizedBox(height: 18),
                            // Row 3: Duration & Visibility
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: _buildDurationField()),
                                const SizedBox(width: 16),
                                Expanded(child: _buildVisibilityField()),
                              ],
                            ),
                          ],

                          const SizedBox(height: 20),

                          // Full Width: Description
                          Text(
                            'Description',
                            style: AppTextStyles.labelMedium.copyWith(
                              color: _NeutralColors.charcoal,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _descriptionController,
                            maxLines: 4,
                            decoration: InputDecoration(
                              hintText:
                                  'Provide a detailed summary, key takeaways, and learning objectives for this class...',
                              filled: true,
                              fillColor: _NeutralColors.slate50,
                              contentPadding: const EdgeInsets.all(14),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: const BorderSide(
                                    color: _NeutralColors.slate200),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: const BorderSide(
                                    color: _NeutralColors.slate200),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: const BorderSide(
                                    color: _NeutralColors.darkSlate,
                                    width: 1.5),
                              ),
                            ),
                          ),

                          const SizedBox(height: 24),

                          // Media Action Chips/Buttons Section
                          Row(
                            children: const [
                              Icon(Icons.folder_open_rounded,
                                  size: 18, color: _NeutralColors.darkSlate),
                              SizedBox(width: 8),
                              Text(
                                'MEDIA & RESOURCE ACTIONS',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: _NeutralColors.slate500,
                                  letterSpacing: 0.6,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: [
                              _buildActionButton('Replace Video',
                                  Icons.ondemand_video_rounded),
                              _buildActionButton(
                                  'Upload New Notes', Icons.note_add_rounded),
                              _buildActionButton(
                                  'Update Thumbnail', Icons.image_rounded),
                              _buildActionButton('Replace Attachments',
                                  Icons.attachment_rounded),
                              _buildActionButton('Add Resources',
                                  Icons.add_rounded),
                            ],
                          ),

                          const SizedBox(height: 28),
                          const Divider(height: 1, color: _NeutralColors.slate200),
                          const SizedBox(height: 24),

                          // Footer Primary Action Buttons
                          Row(
                            mainAxisAlignment: MainAxisAlignment.start,
                            children: [
                              // Save Draft Button (Secondary Outlined)
                              OutlinedButton.icon(
                                onPressed: _isSaving
                                    ? null
                                    : () => _handleSave(isPublishing: false),
                                icon: const Icon(Icons.save_outlined, size: 18),
                                label: const Text('Save Draft'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: _NeutralColors.darkSlate,
                                  side: const BorderSide(color: _NeutralColors.border),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 22, vertical: 14),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10)),
                                ),
                              ),

                              const SizedBox(width: 14),

                              // Publish Changes Button (Neutral Dark / Charcoal Primary)
                              ElevatedButton.icon(
                                onPressed: _isSaving
                                    ? null
                                    : () => _handleSave(isPublishing: true),
                                icon: _isSaving
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          color: Colors.white,
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.publish_rounded, size: 18),
                                label: Text(
                                  _isSaving ? 'Publishing...' : 'Publish Changes',
                                  style: AppTextStyles.button.copyWith(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _NeutralColors.charcoal,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 26, vertical: 14),
                                  elevation: 2,
                                  shadowColor: _NeutralColors.charcoal
                                      .withValues(alpha: 0.25),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10)),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTitleField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Class / Lesson Title',
          style: AppTextStyles.labelMedium.copyWith(
            color: _NeutralColors.charcoal,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: _titleController,
          decoration: InputDecoration(
            hintText: 'e.g. 1.1 Fundamentals of Organon',
            prefixIcon: const Icon(
              Icons.menu_book_outlined,
              size: 18,
              color: _NeutralColors.slate500,
            ),
            filled: true,
            fillColor: _NeutralColors.slate50,
            contentPadding:
                const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: _NeutralColors.slate200),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: _NeutralColors.slate200),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide:
                  const BorderSide(color: _NeutralColors.darkSlate, width: 1.5),
            ),
          ),
          validator: (v) => v == null || v.trim().isEmpty
              ? 'Lesson title is required'
              : null,
        ),
      ],
    );
  }

  Widget _buildInstructorField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Instructor',
          style: AppTextStyles.labelMedium.copyWith(
            color: _NeutralColors.charcoal,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          initialValue: _instructors.contains(_selectedInstructor)
              ? _selectedInstructor
              : _instructors.first,
          decoration: InputDecoration(
            prefixIcon: const Icon(
              Icons.person_outline_rounded,
              size: 18,
              color: _NeutralColors.slate500,
            ),
            filled: true,
            fillColor: _NeutralColors.slate50,
            contentPadding:
                const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: _NeutralColors.slate200),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: _NeutralColors.slate200),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide:
                  const BorderSide(color: _NeutralColors.darkSlate, width: 1.5),
            ),
          ),
          items: _instructors.map((ins) {
            return DropdownMenuItem(
              value: ins,
              child: Text(ins),
            );
          }).toList(),
          onChanged: (v) {
            if (v != null) {
              setState(() => _selectedInstructor = v);
            }
          },
        ),
      ],
    );
  }

  Widget _buildDateField(String dateStr) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Date',
          style: AppTextStyles.labelMedium.copyWith(
            color: _NeutralColors.charcoal,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        InkWell(
          onTap: _pickDate,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
            decoration: BoxDecoration(
              color: _NeutralColors.slate50,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _NeutralColors.slate200),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.calendar_today_rounded,
                  size: 18,
                  color: _NeutralColors.darkSlate,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    dateStr,
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: _NeutralColors.charcoal,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTimeField(String timeStr) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Time',
          style: AppTextStyles.labelMedium.copyWith(
            color: _NeutralColors.charcoal,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        InkWell(
          onTap: _pickTime,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
            decoration: BoxDecoration(
              color: _NeutralColors.slate50,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _NeutralColors.slate200),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.access_time_rounded,
                  size: 18,
                  color: _NeutralColors.darkSlate,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    timeStr,
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: _NeutralColors.charcoal,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDurationField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Duration (mins)',
          style: AppTextStyles.labelMedium.copyWith(
            color: _NeutralColors.charcoal,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: _durationController,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            hintText: '45',
            prefixIcon: const Icon(
              Icons.timer_outlined,
              size: 18,
              color: _NeutralColors.slate500,
            ),
            filled: true,
            fillColor: _NeutralColors.slate50,
            contentPadding:
                const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: _NeutralColors.slate200),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: _NeutralColors.slate200),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide:
                  const BorderSide(color: _NeutralColors.darkSlate, width: 1.5),
            ),
          ),
          validator: (v) {
            if (v == null || v.trim().isEmpty) {
              return 'Required';
            }
            if (int.tryParse(v.trim()) == null) {
              return 'Invalid';
            }
            return null;
          },
        ),
      ],
    );
  }

  Widget _buildVisibilityField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Visibility',
          style: AppTextStyles.labelMedium.copyWith(
            color: _NeutralColors.charcoal,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          initialValue: _visibilities.contains(_selectedVisibility)
              ? _selectedVisibility
              : _visibilities.first,
          decoration: InputDecoration(
            prefixIcon: const Icon(
              Icons.visibility_outlined,
              size: 18,
              color: _NeutralColors.slate500,
            ),
            filled: true,
            fillColor: _NeutralColors.slate50,
            contentPadding:
                const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: _NeutralColors.slate200),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: _NeutralColors.slate200),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide:
                  const BorderSide(color: _NeutralColors.darkSlate, width: 1.5),
            ),
          ),
          items: _visibilities.map((vis) {
            return DropdownMenuItem(
              value: vis,
              child: Text(vis),
            );
          }).toList(),
          onChanged: (v) {
            if (v != null) {
              setState(() => _selectedVisibility = v);
            }
          },
        ),
      ],
    );
  }

  Widget _buildActionButton(String label, IconData icon) {
    return OutlinedButton.icon(
      onPressed: () => _triggerResourceAction(label),
      icon: Icon(icon, size: 16),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        foregroundColor: _NeutralColors.slate700,
        side: const BorderSide(color: _NeutralColors.border),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }
}
