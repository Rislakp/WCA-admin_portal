import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:homeopathy/services/course_api_service.dart';
import 'package:homeopathy/utils/app_colors.dart';
import '../course_content_screen.dart';

class AddLessonDialog extends StatefulWidget {
  final bool isEdit;
  final String? courseId;
  final String? initialModuleId;
  final String? initialModuleTitle;
  final String? initialLessonId;
  final String? initialLessonTitle;
  final dynamic lesson;
  final String? initialCategory;
  final String? initialLessonType;
  final String? initialStatus;
  final String? initialDurationOrPages;
  final String? initialMediaUrl;
  final String? initialMeetingUrl;
  final String? initialScheduleTime;
  final List<LessonAttachmentItem>? initialAttachments;
  final Function(Map<String, dynamic> updatedData)? onUpdate;

  const AddLessonDialog({
    super.key,
    this.isEdit = false,
    this.courseId,
    this.initialModuleId,
    this.initialModuleTitle,
    this.initialLessonId,
    this.initialLessonTitle,
    this.lesson,
    this.initialCategory,
    this.initialLessonType,
    this.initialStatus,
    this.initialDurationOrPages,
    this.initialMediaUrl,
    this.initialMeetingUrl,
    this.initialScheduleTime,
    this.initialAttachments,
    this.onUpdate,
  });

  @override
  State<AddLessonDialog> createState() => _AddLessonDialogState();
}

class LessonAttachmentItem {
  String name;
  String category;
  int sizeInBytes;

  LessonAttachmentItem({
    required this.name,
    this.category = 'Video Part 1',
    this.sizeInBytes = 0,
  });
}

class _AddLessonDialogState extends State<AddLessonDialog> {
  final _formKey = GlobalKey<FormState>();
  final _moduleController = TextEditingController();
  final _titleController = TextEditingController();
  final _typeController = TextEditingController();
  
  String? _selectedModuleId;
  String _selectedCategory = 'Recorded Video';
  final _scheduleTimeController = TextEditingController();
  final _platformController = TextEditingController();

  final List<Map<String, dynamic>> _categoryCardOptions = [
    {
      'id': 'Live Class',
      'title': 'Live Class',
      'subtitle': 'Real-time session',
      'icon': Icons.sensors_rounded,
    },
    {
      'id': 'Recorded Video',
      'title': 'Recorded Video',
      'subtitle': 'Pre-recorded parts',
      'icon': Icons.play_circle_fill_rounded,
    },
    {
      'id': 'PDF Notes',
      'title': 'PDF Notes',
      'subtitle': 'Document & notes',
      'icon': Icons.picture_as_pdf_rounded,
    },
    {
      'id': 'Assignment',
      'title': 'Assignment',
      'subtitle': 'Homework & tasks',
      'icon': Icons.assignment_turned_in_rounded,
    },
  ];

  final List<LessonAttachmentItem> _attachments = [];
  
  bool _isPlayingVideo = false;
  int _activeVideoPartIndex = 0;
  final _meetingUrlController = TextEditingController();

  String? _selectedFileName;
  bool _isNewFileSelected = false;

  Future<void> _selectDateTime(BuildContext context) async {
    final now = DateTime.now();
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now.add(const Duration(days: 365 * 2)),
    );

    if (pickedDate != null && mounted) {
      final pickedTime = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.now(),
      );

      if (pickedTime != null && mounted) {
        final formattedTime = pickedTime.format(context);
        final dateStr = "${pickedDate.day}/${pickedDate.month}/${pickedDate.year}";
        setState(() {
          _scheduleTimeController.text = "$dateStr, $formattedTime";
        });
      }
    }
  }

  String _normalizeCategory(String? raw) {
    if (raw == null || raw.trim().isEmpty) return 'Recorded Video';
    final str = raw.trim().toLowerCase();
    if (str == 'live' || str.contains('live')) return 'Live Class';
    if (str == 'document' || str == 'pdf' || str.contains('pdf') || str.contains('note') || str.contains('doc')) return 'PDF Notes';
    if (str == 'assignment' || str.contains('assign')) return 'Assignment';
    if (str == 'video' || str.contains('video') || str.contains('recorded')) return 'Recorded Video';
    return 'Recorded Video';
  }

  @override
  void initState() {
    super.initState();
    if (widget.initialModuleId != null && widget.initialModuleId!.isNotEmpty) {
      _selectedModuleId = widget.initialModuleId;
    }
    if (widget.initialModuleTitle != null && widget.initialModuleTitle!.isNotEmpty) {
      _moduleController.text = widget.initialModuleTitle!;
    }
    if (widget.initialLessonTitle != null && widget.initialLessonTitle!.isNotEmpty) {
      _titleController.text = widget.initialLessonTitle!;
    }

    String? categorySource = widget.initialCategory ?? widget.initialLessonType;
    if (widget.lesson != null) {
      if (widget.lesson is Map) {
        categorySource ??= widget.lesson['lessonType']?.toString() ?? widget.lesson['type']?.toString();
      } else {
        try {
          categorySource ??= (widget.lesson as dynamic).lessonType?.toString();
        } catch (_) {}
      }
    }
    _selectedCategory = _normalizeCategory(categorySource);

    if (widget.initialMeetingUrl != null && widget.initialMeetingUrl!.isNotEmpty) {
      _meetingUrlController.text = widget.initialMeetingUrl!;
    }
    if (widget.initialScheduleTime != null && widget.initialScheduleTime!.isNotEmpty) {
      _scheduleTimeController.text = widget.initialScheduleTime!;
    }
    if (widget.initialMediaUrl != null && widget.initialMediaUrl!.isNotEmpty) {
      _selectedFileName = widget.initialMediaUrl!;
    }
    if (widget.initialAttachments != null && widget.initialAttachments!.isNotEmpty) {
      _attachments.addAll(widget.initialAttachments!);
    } else if (widget.isEdit) {
      _attachments.addAll([
        LessonAttachmentItem(
          name: widget.initialMediaUrl ?? 'Lecture_Video_Part1.mp4',
          category: 'Video Part 1',
          sizeInBytes: 25 * 1024 * 1024,
        ),
      ]);
    }
  }

  @override
  void dispose() {
    _moduleController.dispose();
    _titleController.dispose();
    _typeController.dispose();
    _meetingUrlController.dispose();
    _scheduleTimeController.dispose();
    _platformController.dispose();
    super.dispose();
  }

  bool _isPickingFile = false;

  Future<void> _pickFileForResource() async {
    if (_isPickingFile) return;
    _isPickingFile = true;

    try {
      List<String>? allowedExts;
      if (_selectedCategory == 'PDF Notes') {
        allowedExts = ['pdf', 'doc', 'docx', 'ppt', 'pptx', 'txt'];
      } else if (_selectedCategory == 'Recorded Video') {
        allowedExts = ['mp4', 'avi', 'mov', 'mkv', 'flv', 'wmv'];
      } else if (_selectedCategory == 'Assignment') {
        allowedExts = ['pdf', 'doc', 'docx', 'zip', 'rar', 'txt'];
      }

      final result = await FilePicker.platform.pickFiles(
        type: allowedExts != null ? FileType.custom : FileType.any,
        allowedExtensions: allowedExts,
      );

      if (result != null && result.files.isNotEmpty) {
        final picked = result.files.single;
        setState(() {
          _selectedFileName = picked.name;
          _isNewFileSelected = true;

          _attachments.removeWhere((a) => a.name == picked.name);
          _attachments.insert(
            0,
            LessonAttachmentItem(
              name: picked.name,
              category: _selectedCategory == 'Recorded Video' ? 'Video Part 1' : 'Attachment Document',
              sizeInBytes: picked.size,
            ),
          );
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text("Selected file '${picked.name}' ready to publish."),
              backgroundColor: AppColors.primary,
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 2),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint("Error picking file: $e");
    } finally {
      _isPickingFile = false;
    }
  }

  Future<void> _pickMultipleFiles() async {
    if (_isPickingFile) return;
    _isPickingFile = true;

    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const [
          'pdf', 'doc', 'docx', 'ppt', 'pptx', 'xls', 'xlsx', 
          'jpg', 'jpeg', 'png', 'gif', 'bmp', 'webp',
          'mp4', 'avi', 'mov', 'mkv', 'flv', 'wmv'
        ],
        allowMultiple: true,
      );
      
      if (result == null || result.files.isEmpty) {
        return;
      }
      
      final newItems = <LessonAttachmentItem>[];
      final existingNames = _attachments.map((a) => a.name.trim().toLowerCase()).toSet();

      for (var file in result.files) {
        final normalizedName = file.name.trim().toLowerCase();
        if (!existingNames.contains(normalizedName)) {
          existingNames.add(normalizedName);
          final ext = file.extension?.toLowerCase() ?? '';
          final isVideo = ['mp4', 'avi', 'mov', 'mkv', 'flv', 'wmv'].contains(ext);
          final videoPartsCount = _attachments.where((a) => a.category.startsWith('Video Part')).length;
          String defaultCat = isVideo
              ? (videoPartsCount == 0 ? 'Video Part 1' : 'Video Part ${videoPartsCount + 1}')
              : 'Lecture Notes PDF';

          newItems.add(LessonAttachmentItem(
            name: file.name,
            category: defaultCat,
            sizeInBytes: file.size,
          ));
        }
      }

      if (newItems.isNotEmpty && mounted) {
        setState(() {
          _attachments.addAll(newItems);
        });
      }
    } catch (e) {
      debugPrint('Error picking files: $e');
      if (mounted) {
        _showErrorDialog(
          "File Selection Error",
          "Failed to select files: ${e.toString()}",
        );
      }
    } finally {
      _isPickingFile = false;
    }
  }

  void _showErrorDialog(String title, String message) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return AlertDialog(
          backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
          title: Text(
            title,
            style: GoogleFonts.inter(
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : const Color(0xFF1F2937),
            ),
          ),
          content: Text(
            message,
            style: GoogleFonts.inter(
              color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF4B5563),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                "OK",
                style: GoogleFonts.inter(
                  color: AppColors.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildInlineVideoPreviewPlayer(bool isDark, Color textColor, Color secColor) {
    final List<Map<String, String>> videoParts = [];
    final videoItems = _attachments.where((a) =>
      a.category.startsWith('Video Part') ||
      ['mp4', 'avi', 'mov', 'mkv', 'flv', 'wmv'].any((ext) => a.name.toLowerCase().endsWith(ext))
    ).toList();

    if (videoItems.isNotEmpty) {
      for (int i = 0; i < videoItems.length; i++) {
        final item = videoItems[i];
        final double sizeMb = (item.sizeInBytes > 0) ? (item.sizeInBytes / (1024 * 1024)) : 24.5;
        videoParts.add({
          'title': item.name,
          'duration': '45:00',
          'size': '${sizeMb.toStringAsFixed(1)} MB',
        });
      }
    } else if (_selectedFileName != null && _selectedFileName!.isNotEmpty) {
      videoParts.add({
        'title': _selectedFileName!,
        'duration': '45:00',
        'size': '25.0 MB',
      });
    } else if (widget.initialMediaUrl != null && widget.initialMediaUrl!.isNotEmpty) {
      videoParts.add({
        'title': widget.initialMediaUrl!,
        'duration': '45:00',
        'size': '25.0 MB',
      });
    }

    if (videoParts.isEmpty) {
      return GestureDetector(
        onTap: _pickFileForResource,
        child: Container(
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 28),
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF334155)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.video_library_rounded, size: 44, color: AppColors.primary),
              const SizedBox(height: 10),
              Text(
                "No Video File Selected Yet",
                style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
              ),
              const SizedBox(height: 4),
              Text(
                "Click 'Choose Videos' above to select a video file for this lesson.",
                style: GoogleFonts.inter(fontSize: 12, color: Colors.white70),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    final safeIndex = _activeVideoPartIndex < videoParts.length ? _activeVideoPartIndex : 0;
    final activeVideo = videoParts[safeIndex];

    return Container(
      margin: const EdgeInsets.only(top: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Bar
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    "PREVIEW",
                    style: GoogleFonts.inter(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    activeVideo['title']!,
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (_isNewFileSelected) ...[
                  Container(
                    margin: const EdgeInsets.only(right: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.green.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: Colors.green.shade400, width: 0.8),
                    ),
                    child: Text(
                      "New File",
                      style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.green.shade300),
                    ),
                  ),
                ],
                IconButton(
                  icon: const Icon(Icons.fullscreen_rounded, size: 20, color: Colors.white70),
                  onPressed: () {},
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  tooltip: "Fullscreen",
                ),
              ],
            ),
          ),

          // Video Player Screen
          GestureDetector(
            onTap: () {
              setState(() {
                _isPlayingVideo = !_isPlayingVideo;
              });
            },
            child: Container(
              height: 180,
              width: double.infinity,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Icon(
                    Icons.ondemand_video_rounded,
                    size: 72,
                    color: Colors.white.withValues(alpha: 0.06),
                  ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.4),
                          blurRadius: 16,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: Icon(
                      _isPlayingVideo ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      size: 32,
                      color: Colors.white,
                    ),
                  ),
                  Positioned(
                    bottom: 12,
                    left: 14,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        _isPlayingVideo ? "14:20 / ${activeVideo['duration']}" : "00:00 / ${activeVideo['duration']}",
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 12,
                    right: 14,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        activeVideo['size']!,
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Colors.white70,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Timeline Scrubber & Part Tabs
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Column(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: _isPlayingVideo ? 0.32 : 0.0,
                    backgroundColor: const Color(0xFF334155),
                    valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
                    minHeight: 4,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text(
                      "Parts:",
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Colors.white60,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: List.generate(videoParts.length, (index) {
                            final bool isActivePart = _activeVideoPartIndex == index;
                            return Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: Text("Part ${index + 1}"),
                                selected: isActivePart,
                                selectedColor: AppColors.primary,
                                backgroundColor: const Color(0xFF1E293B),
                                labelStyle: GoogleFonts.inter(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: isActivePart ? Colors.white : Colors.white70,
                                ),
                                side: BorderSide(
                                  color: isActivePart ? AppColors.primary : const Color(0xFF334155),
                                ),
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                onSelected: (bool selected) {
                                  if (selected) {
                                    setState(() {
                                      _activeVideoPartIndex = index;
                                      _isPlayingVideo = false;
                                    });
                                  }
                                },
                              ),
                            );
                          }),
                        ),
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
    // Attempt to access CourseContentProvider safely to enable fallback mock behaviour
    CourseContentProvider? provider;
    try {
      provider = context.watch<CourseContentProvider>();
    } catch (_) {
      provider = null;
    }

    final isDark = provider?.isDarkMode ?? false;
    final dialogBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF1F2937);
    final secColor = isDark ? const Color(0xFF94A3B8) : const Color(0xFF4B5563);
    final labelColor = isDark ? const Color(0xFFCBD5E1) : const Color(0xFF374151);
    final border = BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFE5E7EB));
    
    // Changed to Colors.white for an exact match with the screenshot's crisp UI
    final fieldBg = isDark ? const Color(0xFF0F172A) : Colors.white;

    // Modules list from live provider state
    final modulesList = provider?.modules ?? [];

    if (_selectedModuleId == null && modulesList.isNotEmpty) {
      _selectedModuleId = modulesList.first.id;
    }

    return Dialog(
      backgroundColor: dialogBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 10,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 650,
          maxHeight: MediaQuery.of(context).size.height * 0.9,
        ),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // =============================================================
                // 1. HEADER SECTION
                // =============================================================
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      widget.isEdit ? "Edit Lesson Details" : "Add Lesson",
                      style: GoogleFonts.inter(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: textColor,
                      ),
                    ),
                    Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE5E7EB)),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close, size: 18),
                        color: secColor,
                        padding: const EdgeInsets.all(6),
                        constraints: const BoxConstraints(),
                        tooltip: "Close",
                      ),
                    ),
                  ],
                ),
                
                const SizedBox(height: 24),

                // =============================================================
                // 2. FORM BODY (Vertical Scrollable)
                // =============================================================
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // A. Target Module Field (Read-only / Fixed Context)
                        Text(
                          "Target Module",
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: labelColor,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _moduleController,
                          readOnly: true,
                          enabled: false,
                          style: GoogleFonts.inter(
                            color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569),
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                            prefixIcon: const Icon(Icons.folder_special_rounded, size: 18, color: Color(0xFF64748B)),
                            suffixIcon: const Padding(
                              padding: EdgeInsets.only(right: 12),
                              child: Icon(Icons.lock_outline_rounded, size: 18, color: Color(0xFF94A3B8)),
                            ),
                            suffixIconConstraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                            hintText: "Module 1 — Introduction to Homeopathy",
                            hintStyle: GoogleFonts.inter(
                              color: isDark ? const Color(0xFF64748B) : const Color(0xFF9CA3AF),
                              fontSize: 15,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(
                                color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                              ),
                            ),
                            disabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(
                                color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 18),

                        // B. Lesson Title
                        Text(
                          "Lesson Title",
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: labelColor,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _titleController,
                          style: GoogleFonts.inter(color: textColor, fontSize: 15),
                          validator: (val) => val == null || val.trim().isEmpty ? "Title is required" : null,
                          decoration: _getInputDecoration(fieldBg, border).copyWith(
                            hintText: "e.g. Understanding Miasms in Practice",
                            hintStyle: GoogleFonts.inter(
                              color: isDark ? const Color(0xFF64748B) : const Color(0xFF9CA3AF),
                              fontSize: 15,
                            ),
                          ),
                        ),

                        const SizedBox(height: 18),

                        // C. Lesson Categories & Material Types (Interactive Grid Cards)
                        Text(
                          "Lesson Categories & Material Types",
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: labelColor,
                          ),
                        ),
                        const SizedBox(height: 8),

                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _categoryCardOptions.length,
                          separatorBuilder: (_, index) => const SizedBox(height: 8),
                          itemBuilder: (context, idx) {
                            final option = _categoryCardOptions[idx];
                            final String catId = option['id'];
                            final bool isSelected = _selectedCategory == catId;

                            return InkWell(
                              onTap: () {
                                setState(() {
                                  _selectedCategory = catId;
                                });
                              },
                              borderRadius: BorderRadius.circular(10),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 150),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? AppColors.primary.withValues(alpha: 0.08)
                                      : (isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC)),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: isSelected
                                        ? AppColors.primary
                                        : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                                    width: isSelected ? 1.8 : 1.0,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? AppColors.primary
                                            : (isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0)),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Icon(
                                        option['icon'] as IconData,
                                        size: 18,
                                        color: isSelected
                                            ? Colors.white
                                            : (isDark ? Colors.white70 : const Color(0xFF475569)),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            option['title'],
                                            style: GoogleFonts.inter(
                                              fontSize: 14,
                                              fontWeight: FontWeight.bold,
                                              color: isSelected ? AppColors.primary : textColor,
                                            ),
                                          ),
                                          Text(
                                            option['subtitle'],
                                            style: GoogleFonts.inter(
                                              fontSize: 11.5,
                                              color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Icon(
                                      isSelected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                                      size: 22,
                                      color: isSelected ? AppColors.primary : secColor,
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),

                        const SizedBox(height: 18),

                        // D. Stacked Dynamic Upload Sections per Selected Tile
                        // D. Conditional Dynamic Upload Sections per Selected Category
                        if (_selectedCategory == 'Recorded Video') ...[
                          Container(
                            margin: const EdgeInsets.only(bottom: 14),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Row(
                                        children: [
                                          const Icon(Icons.play_circle_fill_rounded, size: 18, color: AppColors.primary),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              "Recorded Video Upload & Preview Player",
                                              style: GoogleFonts.inter(
                                                fontSize: 13,
                                                fontWeight: FontWeight.bold,
                                                color: textColor,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                              maxLines: 1,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    OutlinedButton.icon(
                                      onPressed: _pickMultipleFiles,
                                      icon: const Icon(Icons.video_library_rounded, size: 16, color: AppColors.primary),
                                      label: Text(
                                        "Choose Videos",
                                        style: GoogleFonts.inter(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.bold,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        side: const BorderSide(color: AppColors.primary),
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                                      ),
                                    ),
                                  ],
                                ),
                                _buildInlineVideoPreviewPlayer(isDark, textColor, secColor),
                              ],
                            ),
                          ),
                        ] else if (_selectedCategory == 'PDF Notes') ...[
                          Container(
                            margin: const EdgeInsets.only(bottom: 14),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Row(
                                        children: [
                                          const Icon(Icons.picture_as_pdf_rounded, size: 18, color: Colors.redAccent),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              "PDF Notes & Reference Documents",
                                              style: GoogleFonts.inter(
                                                fontSize: 13,
                                                fontWeight: FontWeight.bold,
                                                color: textColor,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                              maxLines: 1,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    OutlinedButton.icon(
                                      onPressed: _pickFileForResource,
                                      icon: const Icon(Icons.picture_as_pdf_rounded, size: 16, color: AppColors.primary),
                                      label: Text(
                                        _selectedFileName != null ? "Replace File" : "Choose Files",
                                        style: GoogleFonts.inter(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.bold,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        side: const BorderSide(color: AppColors.primary),
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                                      ),
                                    ),
                                  ],
                                ),
                                 const SizedBox(height: 12),
                                 if (_isNewFileSelected && _selectedFileName != null)
                                   Container(
                                     margin: const EdgeInsets.only(bottom: 10),
                                     padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                     decoration: BoxDecoration(
                                       color: Colors.green.withValues(alpha: 0.12),
                                       borderRadius: BorderRadius.circular(6),
                                       border: Border.all(color: Colors.green.shade400),
                                     ),
                                     child: Row(
                                       mainAxisSize: MainAxisSize.min,
                                       children: [
                                         const Icon(Icons.check_circle_rounded, size: 16, color: Colors.green),
                                         const SizedBox(width: 6),
                                         Text(
                                           "Newly Selected File: $_selectedFileName (Ready to Publish)",
                                           style: GoogleFonts.inter(
                                             fontSize: 11.5,
                                             fontWeight: FontWeight.bold,
                                             color: Colors.green.shade800,
                                           ),
                                         ),
                                       ],
                                     ),
                                   ),
                                 if (_attachments.isEmpty)
                                  GestureDetector(
                                    onTap: _pickMultipleFiles,
                                    child: Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                      decoration: BoxDecoration(
                                        color: isDark ? const Color(0xFF1E293B) : Colors.white,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(Icons.upload_file_rounded, size: 20, color: AppColors.primary),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Text(
                                              "Click to select and upload PDF notes for this lesson...",
                                              style: GoogleFonts.inter(fontSize: 13, color: secColor),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  )
                                else
                                  ListView.separated(
                                    shrinkWrap: true,
                                    physics: const NeverScrollableScrollPhysics(),
                                    itemCount: _attachments.length,
                                    separatorBuilder: (_, index) => const SizedBox(height: 8),
                                    itemBuilder: (context, index) {
                                      final item = _attachments[index];
                                      final double sizeMb = (item.sizeInBytes > 0) ? (item.sizeInBytes / (1024 * 1024)) : 1.8;

                                      return Container(
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: isDark ? const Color(0xFF1E293B) : Colors.white,
                                          borderRadius: BorderRadius.circular(10),
                                          border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                                        ),
                                        child: Row(
                                          children: [
                                            const Icon(Icons.picture_as_pdf_rounded, size: 20, color: Colors.redAccent),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    item.name,
                                                    style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.bold, color: textColor),
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                  Text(
                                                    "${sizeMb.toStringAsFixed(1)} MB • PDF Document",
                                                    style: GoogleFonts.inter(fontSize: 11, color: secColor),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const Icon(Icons.check_circle_rounded, size: 16, color: AppColors.primary),
                                            IconButton(
                                              icon: const Icon(Icons.close_rounded, size: 18, color: Colors.redAccent),
                                              padding: EdgeInsets.zero,
                                              constraints: const BoxConstraints(),
                                              tooltip: "Remove file",
                                              onPressed: () {
                                                setState(() {
                                                  _attachments.removeAt(index);
                                                });
                                              },
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                              ],
                            ),
                          ),
                        ] else if (_selectedCategory == 'Live Class') ...[
                          Container(
                            margin: const EdgeInsets.only(bottom: 14),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Icon(Icons.sensors_rounded, size: 18, color: AppColors.primary),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        "Live Class Stream & Session Configuration",
                                        style: GoogleFonts.inter(
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                          color: textColor,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                        maxLines: 1,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  "Meeting Link / Stream URL",
                                  style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: labelColor),
                                ),
                                const SizedBox(height: 6),
                                TextFormField(
                                  controller: _meetingUrlController,
                                  style: GoogleFonts.inter(color: textColor, fontSize: 14),
                                  decoration: _getInputDecoration(fieldBg, border).copyWith(
                                    prefixIcon: const Icon(Icons.link_rounded, size: 18, color: AppColors.primary),
                                    hintText: "https://us02web.zoom.us/j/987654321",
                                    hintStyle: GoogleFonts.inter(
                                      color: isDark ? const Color(0xFF64748B) : const Color(0xFF9CA3AF),
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  "Scheduled Date & Time",
                                  style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: labelColor),
                                ),
                                const SizedBox(height: 6),
                                TextFormField(
                                  controller: _scheduleTimeController,
                                  style: GoogleFonts.inter(color: textColor, fontSize: 14),
                                  decoration: _getInputDecoration(fieldBg, border).copyWith(
                                    prefixIcon: IconButton(
                                      icon: const Icon(Icons.calendar_today_rounded, size: 18, color: AppColors.primary),
                                      onPressed: () => _selectDateTime(context),
                                    ),
                                    hintText: "Select date & time (e.g. Today, 10:00 AM - 11:30 AM)",
                                    hintStyle: GoogleFonts.inter(
                                      color: isDark ? const Color(0xFF64748B) : const Color(0xFF9CA3AF),
                                      fontSize: 14,
                                    ),
                                  ),
                                  onTap: () {
                                    if (_scheduleTimeController.text.isEmpty) {
                                      _selectDateTime(context);
                                    }
                                  },
                                ),
                              ],
                            ),
                          ),
                        ] else ...[
                          Container(
                            margin: const EdgeInsets.only(bottom: 14),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Row(
                                        children: [
                                          const Icon(Icons.assignment_turned_in_rounded, size: 18, color: AppColors.primary),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              "Assignment & Task Worksheets",
                                              style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.bold, color: textColor),
                                              overflow: TextOverflow.ellipsis,
                                              maxLines: 1,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    OutlinedButton.icon(
                                      onPressed: _pickMultipleFiles,
                                      icon: const Icon(Icons.add_rounded, size: 16, color: AppColors.primary),
                                      label: Text(
                                        "Attach Worksheet",
                                        style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold, color: AppColors.primary),
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        side: const BorderSide(color: AppColors.primary),
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],


                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 24),
                
                // Divider removed to match the extremely clean layout in the image
                // =============================================================
                // 3. FOOTER SECTION (Action Buttons)
                // =============================================================
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    // Cancel Button
                    OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFE5E7EB)),
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      child: Text(
                        "Cancel",
                        style: GoogleFonts.inter(
                          color: secColor,
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),

                    // Add Lesson Button
                    ElevatedButton(
                      onPressed: () async {
                        if (_formKey.currentState!.validate()) {
                          _formKey.currentState!.save();
                          if (widget.isEdit) {
                            if (widget.onUpdate != null) {
                              widget.onUpdate!({
                                'title': _titleController.text.trim(),
                                'module': _moduleController.text.trim(),
                                'category': _selectedCategory,
                                'attachments': _attachments,
                              });
                            }
                            Navigator.pop(context, true);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  "Lesson '${_titleController.text.trim()}' updated successfully!",
                                  style: GoogleFonts.inter(),
                                ),
                                backgroundColor: AppColors.primary,
                                behavior: SnackBarBehavior.floating,
                                width: 320,
                              ),
                            );
                          } else {
                            // Resolve target module's database ObjectId (_id)
                            String targetModuleId = widget.initialModuleId ?? '';
                            if (targetModuleId.isEmpty && _selectedModuleId != null && _selectedModuleId!.isNotEmpty) {
                              targetModuleId = _selectedModuleId!;
                            }
                            if (targetModuleId.isEmpty && modulesList.isNotEmpty) {
                              final typedModuleName = _moduleController.text.trim().toLowerCase();
                              final matchedModule = modulesList.firstWhere(
                                (m) => m.id == typedModuleName || m.title.trim().toLowerCase() == typedModuleName || m.title.toLowerCase().contains(typedModuleName),
                                orElse: () => modulesList.first,
                              );
                              targetModuleId = matchedModule.id;
                            }

                            final targetCourseId = widget.courseId ?? provider?.courseId;

                            final lessonTitle = _titleController.text.trim();
                            final lessonType = CourseApiService.normalizeLessonType(_selectedCategory);

                            String durationOrPages = '45 mins';
                            if (_selectedCategory == 'Live Class') {
                              durationOrPages = _scheduleTimeController.text.trim().isNotEmpty
                                  ? _scheduleTimeController.text.trim()
                                  : '1 hour';
                            } else if (_selectedCategory == 'Recorded Video') {
                              durationOrPages = '${_attachments.isNotEmpty ? _attachments.length : 1} Parts';
                            } else if (_selectedCategory == 'PDF Notes') {
                              durationOrPages = '${_attachments.isNotEmpty ? _attachments.length * 5 : 15} pages';
                            }

                            String mediaUrlOrPath = '';
                            if (_selectedCategory == 'Live Class') {
                              mediaUrlOrPath = _meetingUrlController.text.trim().isNotEmpty
                                  ? _meetingUrlController.text.trim()
                                  : 'https://zoom.us/j/123456789';
                            } else if (_attachments.isNotEmpty) {
                              mediaUrlOrPath = _attachments.first.name;
                            } else {
                              mediaUrlOrPath = 'https://example.com/video.mp4';
                            }

                            final videoPartsList = _attachments
                                .where((a) => a.category.startsWith('Video Part'))
                                .map((a) => {'title': a.name, 'subtitle': a.category, 'url': a.name})
                                .toList();
                            final attachmentsList = _attachments
                                .where((a) => !a.category.startsWith('Video Part'))
                                .map((a) => {'name': a.name, 'size': 'Attachment File', 'url': a.name})
                                .toList();

                            debugPrint('================ ADD/UPDATE LESSON DIALOG DEBUG ================');
                            debugPrint('Selected Category: $_selectedCategory');
                            debugPrint('Normalized lessonType: $lessonType');
                            debugPrint('Target Course ID: $targetCourseId | Module ID: $targetModuleId');
                            debugPrint('=================================================================');

                            if (widget.isEdit && targetCourseId != null && targetCourseId.isNotEmpty && targetModuleId.isNotEmpty && widget.initialLessonId != null && widget.initialLessonId!.isNotEmpty) {
                              try {
                                final apiService = CourseApiService();
                                await apiService.updateLesson(
                                  courseId: targetCourseId,
                                  moduleId: targetModuleId,
                                  lessonId: widget.initialLessonId!,
                                  lessonTitle: lessonTitle,
                                  lessonType: lessonType,
                                  durationOrPages: durationOrPages,
                                  status: widget.initialStatus ?? 'Published',
                                  mediaUrlOrPath: mediaUrlOrPath,
                                  videoParts: videoPartsList,
                                );

                                if (provider != null) {
                                  await provider.fetchLessonsForModule(targetModuleId);
                                }
                              } catch (e) {
                                debugPrint("API updateLesson exception: $e");
                              }
                            } else if (!widget.isEdit && targetCourseId != null && targetCourseId.isNotEmpty && targetModuleId.isNotEmpty) {
                              try {
                                final apiService = CourseApiService();
                                await apiService.addLesson(
                                  courseId: targetCourseId,
                                  moduleId: targetModuleId,
                                  lessonTitle: lessonTitle,
                                  lessonType: lessonType,
                                  durationOrPages: durationOrPages,
                                  status: 'Published',
                                  mediaUrlOrPath: mediaUrlOrPath,
                                  videoParts: videoPartsList,
                                  fileOrLink: mediaUrlOrPath,
                                );

                                // Immediately GET re-fetch live lessons for target module
                                if (provider != null) {
                                  await provider.fetchLessonsForModule(targetModuleId);
                                }
                              } catch (e) {
                                debugPrint("API addLesson exception: $e");
                              }
                            } else if (provider != null && targetModuleId.isNotEmpty) {
                              if (widget.isEdit && widget.initialLessonId != null) {
                                provider.renameLesson(targetModuleId, widget.initialLessonId!, lessonTitle);
                              } else {
                                final newLesson = LessonItem(
                                  id: "l-${DateTime.now().millisecondsSinceEpoch}",
                                  title: lessonTitle,
                                  type: _selectedCategory == 'Live Class'
                                      ? LessonType.liveClass
                                      : (_selectedCategory == 'PDF Notes'
                                          ? LessonType.document
                                          : (_selectedCategory == 'Assignment'
                                              ? LessonType.assignment
                                              : LessonType.video)),
                                  durationText: _selectedCategory == 'Live Class'
                                      ? 'Live Class • ${_scheduleTimeController.text.trim()}'
                                      : (_selectedCategory == 'PDF Notes'
                                          ? '${_attachments.length} PDF File(s)'
                                          : 'Recorded Video • ${_attachments.length} Parts'),
                                  status: 'Published',
                                  isLocked: false,
                                  videoParts: videoPartsList,
                                  attachments: attachmentsList,
                                  mediaUrlOrPath: mediaUrlOrPath,
                                  fileOrLink: mediaUrlOrPath,
                                  rawType: lessonType,
                                  durationOrPages: durationOrPages,
                                );
                                provider.addLesson(targetModuleId, newLesson);
                              }
                            }

                            widget.onUpdate?.call({
                              'title': lessonTitle,
                              'category': _selectedCategory,
                              'type': lessonType,
                              'durationOrPages': durationOrPages,
                              'mediaUrlOrPath': mediaUrlOrPath,
                              'videoParts': videoPartsList,
                            });

                            if (context.mounted) {
                              Navigator.pop(context, true);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    widget.isEdit
                                        ? "Lesson '$lessonTitle' updated successfully!"
                                        : "Lesson '$lessonTitle' added successfully!",
                                    style: GoogleFonts.inter(),
                                  ),
                                  backgroundColor: AppColors.primary,
                                  behavior: SnackBarBehavior.floating,
                                  width: 320,
                                ),
                              );
                            }
                          }
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary, // Native primary theme
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      child: Text(
                        widget.isEdit ? "Update" : "Add Lesson",
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Input Field Decoration Helper
  InputDecoration _getInputDecoration(Color fieldBg, BorderSide border) {
    return InputDecoration(
      filled: true,
      fillColor: fieldBg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12), // Adjusted vertical padding for cleaner look
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: border,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Colors.redAccent),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
      ),
    );
  }
}
