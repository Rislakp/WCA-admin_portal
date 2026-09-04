import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:homeopathy/core/theme/app_colors.dart';
import 'package:homeopathy/core/theme/app_text_styles.dart';
import 'package:homeopathy/services/course_api_service.dart';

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
  final String? courseId;
  final String? moduleId;
  final String? lessonId;
  final String? initialInstructor;
  final String? initialDuration;
  final String? initialDescription;
  final String? initialMediaUrl;
  final String? initialVisibility;
  final String? initialStatus;
  final String? initialScheduleDate;
  final String? initialScheduleTime;
  final VoidCallback onBack;
  final ValueChanged<String>? onSaved;

  const UpdateClassContentScreen({
    super.key,
    required this.lessonTitle,
    this.courseId,
    this.moduleId,
    this.lessonId,
    this.initialInstructor,
    this.initialDuration,
    this.initialDescription,
    this.initialMediaUrl,
    this.initialVisibility,
    this.initialStatus,
    this.initialScheduleDate,
    this.initialScheduleTime,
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
  late TextEditingController _instructorController;
  late TextEditingController _durationController;
  late TextEditingController _descriptionController;

  late String _selectedVisibility;
  DateTime _selectedDate = DateTime.now().add(const Duration(days: 2));
  TimeOfDay _selectedTime = const TimeOfDay(hour: 10, minute: 30);
  bool _isSaving = false;

  String? _videoPath;
  String? _notesPath;
  String? _thumbnailPath;
  List<String> _attachmentsList = [];
  final List<String> _resourceItems = [];

  final List<String> _visibilities = [
    'Public',
    'Private',
  ];

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.lessonTitle);
    _instructorController =
        TextEditingController(text: widget.initialInstructor ?? 'Dr. Renu Sharma');
    
    if (widget.initialVisibility != null &&
        widget.initialVisibility!.isNotEmpty &&
        _visibilities.contains(widget.initialVisibility)) {
      _selectedVisibility = widget.initialVisibility!;
    } else {
      _selectedVisibility = 'Public';
    }

    _durationController = TextEditingController(
      text: widget.initialDuration ?? '45 mins',
    );

    _descriptionController = TextEditingController(
      text: widget.initialDescription ??
          'In this session, we will cover the core fundamental principles of Organon of Medicine, including aphorisms 1-28, case taking protocols, and potency selection.',
    );

    if (widget.initialScheduleDate != null && widget.initialScheduleDate!.isNotEmpty) {
      try {
        _selectedDate = DateTime.parse(widget.initialScheduleDate!);
      } catch (_) {}
    }

    if (widget.initialScheduleTime != null && widget.initialScheduleTime!.isNotEmpty) {
      final parsedTime = _parseTimeOfDay(widget.initialScheduleTime!);
      if (parsedTime != null) {
        _selectedTime = parsedTime;
      }
    }

    if (widget.initialMediaUrl != null && widget.initialMediaUrl!.isNotEmpty) {
      _videoPath = widget.initialMediaUrl;
    }
  }

  TimeOfDay? _parseTimeOfDay(String timeStr) {
    try {
      final clean = timeStr.trim().toUpperCase();
      bool isPm = clean.contains('PM');
      bool isAm = clean.contains('AM');
      String digitsOnly = clean.replaceAll(RegExp(r'[^0-9:]'), '');
      List<String> parts = digitsOnly.split(':');
      if (parts.isNotEmpty) {
        int hour = int.parse(parts[0]);
        int minute = parts.length > 1 ? int.parse(parts[1]) : 0;
        if (isPm && hour < 12) hour += 12;
        if (isAm && hour == 12) hour = 0;
        return TimeOfDay(hour: hour, minute: minute);
      }
    } catch (_) {}
    return null;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _instructorController.dispose();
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

  // File & Resource Picker Handlers
  Future<void> _handleReplaceVideo() async {
    try {
      final result = await FilePicker.platform.pickFiles(type: FileType.video);
      if (result != null && result.files.isNotEmpty) {
        setState(() {
          _videoPath = result.files.single.name;
        });
        _showSuccessSnackBar("Video selected: $_videoPath");
      }
    } catch (e) {
      debugPrint("Error picking video: $e");
    }
  }

  Future<void> _handleUploadNotes() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'doc', 'docx', 'ppt', 'pptx'],
      );
      if (result != null && result.files.isNotEmpty) {
        setState(() {
          _notesPath = result.files.single.name;
        });
        _showSuccessSnackBar("Notes document selected: $_notesPath");
      }
    } catch (e) {
      debugPrint("Error picking notes: $e");
    }
  }

  Future<void> _handleUpdateThumbnail() async {
    try {
      final result = await FilePicker.platform.pickFiles(type: FileType.image);
      if (result != null && result.files.isNotEmpty) {
        setState(() {
          _thumbnailPath = result.files.single.name;
        });
        _showSuccessSnackBar("Thumbnail image selected: $_thumbnailPath");
      }
    } catch (e) {
      debugPrint("Error picking thumbnail: $e");
    }
  }

  Future<void> _handleReplaceAttachments() async {
    try {
      final result = await FilePicker.platform.pickFiles(allowMultiple: true);
      if (result != null && result.files.isNotEmpty) {
        setState(() {
          _attachmentsList = result.files.map((f) => f.name).toList();
        });
        _showSuccessSnackBar("${result.files.length} attachment file(s) selected.");
      }
    } catch (e) {
      debugPrint("Error picking attachments: $e");
    }
  }

  void _handleAddResources() {
    final resourceController = TextEditingController();
    showDialog(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Text("Add Supplementary Resource",
              style: GoogleFonts.inter(fontWeight: FontWeight.bold)),
          content: TextField(
            controller: resourceController,
            autofocus: true,
            decoration: const InputDecoration(
              hintText: "Enter resource link or name (e.g. Case_Taking_Guide.pdf)",
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              onPressed: () {
                final val = resourceController.text.trim();
                if (val.isNotEmpty) {
                  setState(() {
                    _resourceItems.add(val);
                  });
                  Navigator.pop(dialogCtx);
                  _showSuccessSnackBar("Resource '$val' added successfully.");
                }
              },
              child: const Text("Add Resource"),
            ),
          ],
        );
      },
    );
  }

  void _showSuccessSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: GoogleFonts.inter()),
        backgroundColor: _NeutralColors.darkSlate,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _handleSave({required bool isPublishing}) async {
    if (!_formKey.currentState!.validate()) return;
    _formKey.currentState!.save();

    setState(() => _isSaving = true);

    final title = _titleController.text.trim();
    final instructor = _instructorController.text.trim();
    final durationInput = _durationController.text.trim();
    final durationOrPages = durationInput.isNotEmpty
        ? (RegExp(r'^\d+$').hasMatch(durationInput) ? '$durationInput mins' : durationInput)
        : '45 mins';
    final description = _descriptionController.text.trim();
    final status = isPublishing ? 'Published' : 'Draft';
    final dateStr =
        '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';
    final timeStr = _selectedTime.format(context);

    // Payload construction per checklist item 2
    final Map<String, dynamic> body = {
      "lessonTitle": title,
      "instructor": instructor,
      "durationOrPages": durationOrPages,
      "description": description,
      "visibility": _selectedVisibility,
      "status": status,
      "scheduleDate": dateStr,
      "scheduleTime": timeStr,
      "mediaUrlOrPath": _videoPath ?? widget.initialMediaUrl ?? '',
    };

    bool isApiSuccess = false;
    String? apiErrorMessage;

    if (widget.courseId != null &&
        widget.courseId!.isNotEmpty &&
        widget.moduleId != null &&
        widget.moduleId!.isNotEmpty &&
        widget.lessonId != null &&
        widget.lessonId!.isNotEmpty) {
      try {
        await CourseApiService().updateLesson(
          courseId: widget.courseId!,
          moduleId: widget.moduleId!,
          lessonId: widget.lessonId!,
          lessonTitle: body['lessonTitle'],
          instructor: body['instructor'],
          durationOrPages: body['durationOrPages'],
          description: body['description'],
          status: body['status'],
          visibility: body['visibility'],
          scheduleDate: body['scheduleDate'],
          scheduleTime: body['scheduleTime'],
          mediaUrlOrPath: body['mediaUrlOrPath'],
        );
        isApiSuccess = true;
      } catch (e) {
        debugPrint("API updateLesson exception: $e");
        apiErrorMessage = e.toString();
      }
    } else {
      isApiSuccess = true;
    }

    if (mounted) {
      setState(() => _isSaving = false);

      if (isApiSuccess) {
        widget.onSaved?.call(title);

        final actionText = isPublishing ? 'published' : 'saved as draft';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: Colors.white),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Lesson "$title" $actionText successfully!',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            backgroundColor: _NeutralColors.charcoal,
            behavior: SnackBarBehavior.floating,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );

        if (Navigator.canPop(context)) {
          Navigator.pop(context, true);
        } else {
          widget.onBack();
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              apiErrorMessage ?? 'Failed to update lesson. Please try again.',
            ),
            backgroundColor: Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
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
                          const Divider(
                              height: 1, color: _NeutralColors.slate200),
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
                              _buildActionButton(
                                _videoPath != null ? 'Video Selected' : 'Replace Video',
                                Icons.ondemand_video_rounded,
                                _handleReplaceVideo,
                              ),
                              _buildActionButton(
                                _notesPath != null ? 'Notes Uploaded' : 'Upload New Notes',
                                Icons.note_add_rounded,
                                _handleUploadNotes,
                              ),
                              _buildActionButton(
                                _thumbnailPath != null ? 'Thumbnail Updated' : 'Update Thumbnail',
                                Icons.image_rounded,
                                _handleUpdateThumbnail,
                              ),
                              _buildActionButton(
                                _attachmentsList.isNotEmpty
                                    ? '${_attachmentsList.length} Attachments'
                                    : 'Replace Attachments',
                                Icons.attachment_rounded,
                                _handleReplaceAttachments,
                              ),
                              _buildActionButton(
                                _resourceItems.isNotEmpty
                                    ? '${_resourceItems.length} Resources'
                                    : 'Add Resources',
                                Icons.add_rounded,
                                _handleAddResources,
                              ),
                            ],
                          ),

                          const SizedBox(height: 28),
                          const Divider(
                              height: 1, color: _NeutralColors.slate200),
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
                                  side: const BorderSide(
                                      color: _NeutralColors.border),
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
                                    : const Icon(Icons.publish_rounded,
                                        size: 18),
                                label: Text(
                                  _isSaving
                                      ? 'Publishing...'
                                      : 'Publish Changes',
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
        TextFormField(
          controller: _instructorController,
          decoration: InputDecoration(
            hintText: 'e.g. Dr. Renu Sharma',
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
          validator: (v) => v == null || v.trim().isEmpty
              ? 'Instructor name is required'
              : null,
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

  Widget _buildActionButton(String label, IconData icon, VoidCallback onTap) {
    return OutlinedButton.icon(
      onPressed: onTap,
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
