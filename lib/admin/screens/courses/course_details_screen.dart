import 'package:flutter/material.dart';
import 'package:homeopathy/core/theme/app_colors.dart';
import 'package:homeopathy/core/theme/app_text_styles.dart';
import 'package:homeopathy/models/course_model.dart';
import 'package:homeopathy/services/course_api_service.dart';
import 'package:homeopathy/utils/document_viewer_utils.dart';
import 'package:homeopathy/utils/video_player_modal.dart';
import 'package:homeopathy/widgets/add_demo_video_dialog.dart';
import 'package:homeopathy/widgets/edit_demo_video_dialog.dart';
import 'course_view/add_lessons/add_lesson_dialog.dart';
import 'course_view/widgets/unified_lesson_action_modal.dart';

class CourseDetailsScreen extends StatefulWidget {
  final CourseModel course;
  final VoidCallback onBack;
  final Function(String lessonTitle, [Map<String, dynamic>? lessonData]) onEditLesson;

  const CourseDetailsScreen({
    super.key,
    required this.course,
    required this.onBack,
    required this.onEditLesson,
  });

  @override
  State<CourseDetailsScreen> createState() => _CourseDetailsScreenState();
}

class _CourseDetailsScreenState extends State<CourseDetailsScreen> {
  final _scrollController = ScrollController();

  final String _searchQuery = '';
  final Set<String> _lockedLessons = {};
  final Set<String> _expandedLessons = {};



  bool _isLoadingModules = false;
  List<Map<String, dynamic>> _modules = [];

  // Demo Video state
  Map<String, dynamic>? _demoVideo;
  String? _demoVideoId;
  String _demoVideoTitle = 'Course Overview & Syllabus Summary';
  String _demoVideoDuration = '03:45';
  bool _demoVideoDeleted = false;
  bool _isDemoVideoDeleting = false;

  @override
  void initState() {
    super.initState();
    _fetchModules();
  }

  Future<void> _fetchModules() async {
    if (mounted) {
      setState(() => _isLoadingModules = true);
    }
    try {
      final apiModules = await CourseApiService().getModules(widget.course.id);
      final List<Map<String, dynamic>> loadedModules = [];
      for (var item in apiModules) {
        final modId = item.id;
        List<dynamic> rawLessons = item.lessons;
        try {
          final liveLessons = await CourseApiService().getLessons(
            courseId: widget.course.id,
            moduleId: modId,
          );
          if (liveLessons.isNotEmpty) {
            rawLessons = liveLessons;
          }
        } catch (_) {}

        final List<Map<String, dynamic>> parsedLessons = [];
        for (var l in rawLessons) {
          if (l is Map) {
            final map = Map<String, dynamic>.from(l);
            final lId = (map['_id'] ?? map['id'] ?? map['lessonId'] ?? '').toString();

            Map<String, dynamic>? existingLesson;
            for (var m in _modules) {
              if (m['lessons'] is List) {
                for (var existingL in m['lessons']) {
                  if (existingL is Map && existingL['id'] == lId) {
                    existingLesson = Map<String, dynamic>.from(existingL);
                    break;
                  }
                }
              }
            }

            final parsedTitle = (map['lessonTitle'] ?? map['title'] ?? map['name'] ?? '').toString();
            final parsedDuration = (map['durationOrPages'] ?? map['duration'] ?? map['pages'] ?? '').toString();

            parsedLessons.add({
              'id': lId,
              'moduleId': modId,
              'title': parsedTitle.isNotEmpty ? parsedTitle : (existingLesson?['title'] ?? 'Untitled Lesson'),
              'type': (map['lessonType'] ?? map['type'] ?? existingLesson?['type'] ?? 'Recorded Video').toString(),
              'duration': parsedDuration.isNotEmpty ? parsedDuration : (existingLesson?['duration'] ?? ''),
              'durationOrPages': parsedDuration.isNotEmpty ? parsedDuration : (existingLesson?['durationOrPages'] ?? ''),
              'status': (map['status'] ?? existingLesson?['status'] ?? 'Published').toString(),
              'mediaUrlOrPath': (map['mediaUrlOrPath'] ?? map['fileOrLink'] ?? existingLesson?['mediaUrlOrPath'] ?? '').toString(),
              'videoParts': map['videoParts'] ?? existingLesson?['videoParts'] ?? [],
              'attachments': map['attachments'] ?? existingLesson?['attachments'] ?? [],
              'icon': Icons.play_circle_fill_rounded,
              'color': const Color(0xFF10B981),
              'bgColor': const Color(0xFFDCFCE7),
            });
          }
        }

        loadedModules.add({
          'id': modId,
          'title': item.title.isNotEmpty ? item.title : 'Untitled Module',
          'subtitle': '${parsedLessons.length} Lessons',
          'lessons': parsedLessons,
        });
      }
      if (mounted) {
        _modules = loadedModules;
      }
    } catch (e) {
      debugPrint('Error loading modules: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoadingModules = false);
      }
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToFormAndEdit(String lessonTitle, [Map<String, dynamic>? lessonData]) {
    widget.onEditLesson(lessonTitle, lessonData);
  }

  @override
  Widget build(BuildContext context) {
    final double width = MediaQuery.of(context).size.width;
    final bool isMobile = width < 900;
    final course = widget.course;

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      body: SafeArea(
        bottom: true,
        child: SingleChildScrollView(
          controller: _scrollController,
          padding: EdgeInsets.fromLTRB(
            isMobile ? 14.0 : 24.0,
            isMobile ? 14.0 : 24.0,
            isMobile ? 14.0 : 24.0,
            isMobile ? 90.0 : 50.0,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1280),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Back to Courses Navigation Button
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () {
                        if (Navigator.canPop(context)) {
                          Navigator.pop(context);
                        } else {
                          widget.onBack();
                        }
                      },
                      icon: const Icon(Icons.arrow_back_rounded,
                          size: 18, color: AppColors.primary),
                      label: const Text(
                        'Back to Courses',
                        style: TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 6),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ),

                  const SizedBox(height: 10),

                  // Course Overview Banner Card
                  _buildCourseBannerCard(course, isMobile),

                  const SizedBox(height: 16),

                  // Main Section: Left Side (Course Content) + Right Side (Version History Sidebar)
                  if (isMobile) ...[
                    _buildCourseContentSection(),
                    const SizedBox(height: 16),
                    _buildVersionHistorySidebar(),
                  ] else ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Left Main Column: Modules & Lessons
                        Expanded(
                          flex: 7,
                          child: _buildCourseContentSection(),
                        ),
                        const SizedBox(width: 24),

                        // Right Sidebar Column: Version History Timeline
                        Expanded(
                          flex: 3,
                          child: _buildVersionHistorySidebar(),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Course Overview Banner Card
  Widget _buildCourseBannerCard(CourseModel course, bool isMobile) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: AppColors.softShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          // Banner Gradient Header
          Container(
            padding: const EdgeInsets.all(20),
            width: double.infinity,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [AppColors.primary, AppColors.primaryDark],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.school_rounded,
                    color: Colors.white,
                    size: 32,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              course.status.toUpperCase(),
                              style: const TextStyle(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w800,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        course.title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 20,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Metadata Responsive Grid/Wrap Row
          Padding(
            padding: const EdgeInsets.all(18),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final double cardWidth = constraints.maxWidth;
                final bool isNarrow = cardWidth < 600;

                return Wrap(
                  spacing: 16,
                  runSpacing: 14,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    _buildMetaPill(
                      Icons.person_outline_rounded,
                      'Instructor',
                      course.instructor.isNotEmpty
                          ? course.instructor
                          : 'Dr. Renu Sharma',
                      minWidth: isNarrow ? (cardWidth / 2 - 24) : 140,
                    ),
                    _buildMetaPill(
                      Icons.schedule_rounded,
                      'Duration',
                      course.duration.isNotEmpty
                          ? course.duration
                          : '~10 Months',
                      minWidth: isNarrow ? (cardWidth / 2 - 24) : 130,
                    ),
                    _buildMetaPill(
                      Icons.currency_rupee_rounded,
                      'Price',
                      '₹${course.price.toStringAsFixed(0)}',
                      minWidth: isNarrow ? (cardWidth / 2 - 24) : 110,
                    ),
                    if (!isMobile)
                      _buildMetaPill(
                        Icons.people_outline_rounded,
                        'Enrollments',
                        '${course.students} Students',
                        minWidth: 140,
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetaPill(IconData icon, String label, String value,
      {double minWidth = 120}) {
    return ConstrainedBox(
      constraints: BoxConstraints(minWidth: minWidth),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: AppColors.primary),
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.textMuted,
                    fontSize: 11,
                  ),
                ),
                Text(
                  value,
                  style: AppTextStyles.titleSmall.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Main Section: Course Content Modules & Lessons
  Widget _buildCourseContentSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section Title Bar with "+ Add Lesson" Button on Top-Right
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Course Content',
                    style: AppTextStyles.headlineSmall.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Manage modules, lessons, and media materials.',
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.textMuted,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            ElevatedButton.icon(
              onPressed: () => _showAddModuleDialogHeader(),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add Module'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.textOnPrimary,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
            ),
          ],
        ),

        const SizedBox(height: 16),

        // Modules List
        _isLoadingModules
            ? const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                ),
              )
            : _modules.isEmpty
                ? Container(
                    padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFF1F5F9)),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.view_module_outlined,
                          size: 48,
                          color: AppColors.textMuted,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'No modules added yet',
                          style: AppTextStyles.titleSmall.copyWith(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Click "Add Module" to create your first content module.',
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  )
                : Column(
                    children: _modules.map((mod) {
                      final lessons = (mod['lessons'] as List<Map<String, dynamic>>);
                      final filteredLessons = lessons.where((l) {
                        if (_searchQuery.trim().isEmpty) return true;
                        return l['title']
                            .toString()
                            .toLowerCase()
                            .contains(_searchQuery.toLowerCase().trim());
                      }).toList();

                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFF1F5F9)),
                          boxShadow: AppColors.softShadow,
                        ),
                        child: ExpansionTile(
                          initiallyExpanded: true,
                          shape: const Border(),
                          collapsedShape: const Border(),
                          tilePadding:
                              const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                          title: Text(
                            mod['title'],
                            style: AppTextStyles.titleSmall.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                          subtitle: Text(
                            mod['subtitle'],
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.textMuted,
                              fontSize: 12,
                            ),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TextButton.icon(
                                onPressed: () async {
                                  final success = await showDialog<bool>(
                                    context: context,
                                    builder: (context) => AddLessonDialog(
                                      courseId: widget.course.id,
                                      initialModuleId: mod['id'],
                                      initialModuleTitle: mod['title'],
                                    ),
                                  );
                                  if (success == true) {
                                    await _fetchModules();
                                    if (mounted) setState(() {});
                                  }
                                },
                                icon: const Icon(Icons.add_rounded, size: 16, color: AppColors.primary),
                                label: Text(
                                  'Add Lesson',
                                  style: AppTextStyles.caption.copyWith(
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  backgroundColor: AppColors.primary.withValues(alpha: 0.08),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                              ),
                              const SizedBox(width: 8),
                              IconButton(
                                icon: const Icon(
                                  Icons.edit_outlined,
                                  size: 18,
                                  color: Color(0xFF4B5563),
                                ),
                                tooltip: 'Edit Module',
                                onPressed: () => _showEditModuleDialog(mod),
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 18,
                                  color: Color(0xFFEF4444),
                                ),
                                tooltip: 'Delete Module',
                                onPressed: () => _showDeleteModuleDialog(mod),
                              ),
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: Color(0xFF4B5563),
                                size: 22,
                              ),
                            ],
                          ),
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(
                                  left: 16, right: 16, bottom: 16, top: 4),
                              child: filteredLessons.isEmpty
                                  ? Container(
                                      padding: const EdgeInsets.symmetric(vertical: 20),
                                      child: Center(
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons.auto_stories_outlined,
                                              size: 32,
                                              color: AppColors.textMuted,
                                            ),
                                            const SizedBox(height: 8),
                                            Text(
                                              'No lessons available',
                                              style: AppTextStyles.caption.copyWith(
                                                color: AppColors.textMuted,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    )
                                  : ListView.separated(
                                      shrinkWrap: true,
                                      physics: const NeverScrollableScrollPhysics(),
                                      itemCount: filteredLessons.length,
                                      separatorBuilder: (context, index) =>
                                          const SizedBox(height: 10),
                                      itemBuilder: (context, idx) {
                        final lesson = filteredLessons[idx];
                        final lessonId = lesson['id'] as String;
                        final isLocked = _lockedLessons.contains(lessonId);
                        final isExpanded = _expandedLessons.contains(lessonId);

                        return Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                                color: isExpanded
                                    ? AppColors.primary
                                    : const Color(0xFFF1F5F9)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              InkWell(
                                onTap: () {
                                  setState(() {
                                    if (isExpanded) {
                                      _expandedLessons.remove(lessonId);
                                    } else {
                                      _expandedLessons.add(lessonId);
                                    }
                                  });
                                },
                                child: LayoutBuilder(
                                  builder: (context, constraints) {
                                    final double tileWidth = constraints.maxWidth;
                                    final bool isNarrowTile = tileWidth < 480;

                                    if (isNarrowTile) {
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Row(
                                      children: [
                                        // Type Tag Badge
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: lesson['bgColor'],
                                            borderRadius:
                                                BorderRadius.circular(6),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                lesson['icon'] as IconData,
                                                size: 14,
                                                color: lesson['color'] as Color,
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                lesson['type'],
                                                style: TextStyle(
                                                  color: lesson['color'] as Color,
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 10.5,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            lesson['title'],
                                            style: AppTextStyles.bodyMedium
                                                .copyWith(
                                              color: AppColors.textPrimary,
                                              fontWeight: FontWeight.w600,
                                              fontSize: 13.5,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Row(
                                          children: [
                                            const Icon(Icons.timer_outlined,
                                                size: 12,
                                                color: AppColors.textMuted),
                                            const SizedBox(width: 4),
                                            Text(
                                              lesson['duration'],
                                              style: AppTextStyles.caption
                                                  .copyWith(
                                                color: AppColors.textMuted,
                                                fontSize: 11.5,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Container(
                                              padding: const EdgeInsets
                                                  .symmetric(
                                                  horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: lesson['status'] ==
                                                        'Published'
                                                    ? AppColors.successBg
                                                    : AppColors.warningBg,
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                              ),
                                              child: Text(
                                                lesson['status'],
                                                style: TextStyle(
                                                  color: lesson['status'] ==
                                                          'Published'
                                                      ? AppColors.successText
                                                      : AppColors.warningText,
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 10,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),

                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            IconButton(
                                              constraints:
                                                  const BoxConstraints(
                                                      minWidth: 30,
                                                      minHeight: 30),
                                              padding: EdgeInsets.zero,
                                              icon: Icon(
                                                isLocked
                                                    ? Icons.lock_rounded
                                                    : Icons.lock_open_rounded,
                                                size: 16,
                                                color: isLocked
                                                    ? AppColors.dangerText
                                                    : AppColors.textMuted,
                                              ),
                                              tooltip: isLocked
                                                  ? 'Unlock Lesson'
                                                  : 'Lock Lesson',
                                              onPressed: () {
                                                setState(() {
                                                  if (isLocked) {
                                                    _lockedLessons
                                                        .remove(lessonId);
                                                  } else {
                                                    _lockedLessons
                                                        .add(lessonId);
                                                  }
                                                });
                                              },
                                            ),
                                             IconButton(
                                               constraints:
                                                   const BoxConstraints(
                                                       minWidth: 30,
                                                       minHeight: 30),
                                               padding: EdgeInsets.zero,
                                               icon: const Icon(
                                                 Icons.visibility_rounded,
                                                 size: 16,
                                                 color: AppColors.primary,
                                               ),
                                               tooltip: 'View Lesson Details',
                                               onPressed: () =>
                                                   _showLessonDetailsModal(context, lesson),
                                             ),
                                             IconButton(
                                               constraints:
                                                   const BoxConstraints(
                                                       minWidth: 30,
                                                       minHeight: 30),
                                               padding: EdgeInsets.zero,
                                               icon: const Icon(
                                                 Icons.edit_rounded,
                                                 size: 16,
                                                 color: Color(0xFF475569),
                                               ),
                                               tooltip: 'Edit Lesson Details',
                                               onPressed: () =>
                                                   _showEditLessonDialog(context, lesson),
                                             ),
                                             IconButton(
                                               constraints:
                                                   const BoxConstraints(
                                                       minWidth: 30,
                                                       minHeight: 30),
                                               padding: EdgeInsets.zero,
                                               icon: const Icon(
                                                 Icons.delete_outline_rounded,
                                                 size: 16,
                                                 color: AppColors.dangerText,
                                               ),
                                               tooltip: 'Delete Lesson',
                                               onPressed: () =>
                                                   _showDeleteLessonConfirmationDialog(context, lesson),
                                             ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ],
                                );
                              }

                              return Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: lesson['bgColor'],
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          lesson['icon'] as IconData,
                                          size: 16,
                                          color: lesson['color'] as Color,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          lesson['type'],
                                          style: TextStyle(
                                            color: lesson['color'] as Color,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),

                                  const SizedBox(width: 12),

                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          lesson['title'],
                                          style:
                                              AppTextStyles.bodyMedium.copyWith(
                                            color: AppColors.textPrimary,
                                            fontWeight: FontWeight.w600,
                                            fontSize: 14,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 2),
                                        Row(
                                          children: [
                                            const Icon(Icons.timer_outlined,
                                                size: 12,
                                                color: AppColors.textMuted),
                                            const SizedBox(width: 4),
                                            Text(
                                              lesson['duration'],
                                              style: AppTextStyles.caption
                                                  .copyWith(
                                                color: AppColors.textMuted,
                                                fontSize: 12,
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Container(
                                              padding: const EdgeInsets
                                                  .symmetric(
                                                  horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: lesson['status'] ==
                                                        'Published'
                                                    ? AppColors.successBg
                                                    : AppColors.warningBg,
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                              ),
                                              child: Text(
                                                lesson['status'],
                                                style: TextStyle(
                                                  color: lesson['status'] ==
                                                          'Published'
                                                      ? AppColors.successText
                                                      : AppColors.warningText,
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 10,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),

                                  const SizedBox(width: 8),

                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        constraints: const BoxConstraints(
                                            minWidth: 32, minHeight: 32),
                                        padding: EdgeInsets.zero,
                                        icon: Icon(
                                          isLocked
                                              ? Icons.lock_rounded
                                              : Icons.lock_open_rounded,
                                          size: 18,
                                          color: isLocked
                                              ? AppColors.dangerText
                                              : AppColors.textMuted,
                                        ),
                                        tooltip: isLocked
                                            ? 'Unlock Lesson'
                                            : 'Lock Lesson',
                                        onPressed: () {
                                          setState(() {
                                            if (isLocked) {
                                              _lockedLessons.remove(lessonId);
                                            } else {
                                              _lockedLessons.add(lessonId);
                                            }
                                          });
                                        },
                                      ),
                                      IconButton(
                                        constraints: const BoxConstraints(
                                            minWidth: 32, minHeight: 32),
                                        padding: EdgeInsets.zero,
                                        icon: const Icon(
                                          Icons.visibility_rounded,
                                          size: 18,
                                          color: AppColors.accent,
                                        ),
                                        tooltip: 'Preview Lesson',
                                        onPressed: () {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                  'Previewing lesson: ${lesson['title']}'),
                                              duration: const Duration(
                                                  seconds: 2),
                                            ),
                                          );
                                        },
                                      ),
                                      IconButton(
                                        constraints: const BoxConstraints(
                                            minWidth: 32, minHeight: 32),
                                        padding: EdgeInsets.zero,
                                        icon: const Icon(
                                          Icons.edit_rounded,
                                          size: 18,
                                          color: Color(0xFF10B981),
                                        ),
                                        tooltip:
                                            'Edit / Update Class Content',
                                        onPressed: () {
                                          _scrollToFormAndEdit(
                                              lesson['title'] as String,
                                              lesson);
                                        },
                                      ),
                                      IconButton(
                                        constraints: const BoxConstraints(
                                            minWidth: 32, minHeight: 32),
                                        padding: EdgeInsets.zero,
                                        icon: const Icon(
                                          Icons.delete_outline_rounded,
                                          size: 18,
                                          color: AppColors.dangerText,
                                        ),
                                        tooltip: 'Delete Lesson',
                                        onPressed: () {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                  'Deleted lesson: ${lesson['title']}'),
                                              duration: const Duration(
                                                  seconds: 2),
                                            ),
                                          );
                                        },
                                      ),
                                    ],
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                        if (isExpanded)
                          _buildLessonMaterialBreakdown(lesson),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      );
    }).toList(),
  ),
],
);
}

  Widget _buildLessonMaterialBreakdown(Map<String, dynamic> lesson) {
    final rawType = (lesson['lessonType'] ?? lesson['type'] ?? 'Recorded Video').toString();
    final isVideoOrLive = rawType.toLowerCase().contains('video') || rawType.toLowerCase().contains('live');
    final mediaUrlOrPath = (lesson['mediaUrlOrPath'] ?? lesson['mediaUrl'] ?? '').toString();
    final fileOrLink = (lesson['fileOrLink'] ?? '').toString();
    final lessonTitle = (lesson['lessonTitle'] ?? lesson['title'] ?? 'Lesson').toString();
    final durationOrPages = (lesson['durationOrPages'] ?? lesson['duration'] ?? '').toString();

    // Extract or synthesize video parts
    List<Map<String, dynamic>> videoParts = [];
    if (lesson['videoParts'] is List && (lesson['videoParts'] as List).isNotEmpty) {
      for (var vp in lesson['videoParts']) {
        if (vp is Map) {
          videoParts.add(Map<String, dynamic>.from(vp));
        } else if (vp is String && vp.isNotEmpty) {
          videoParts.add({'title': vp, 'subtitle': 'Video Part', 'url': mediaUrlOrPath});
        }
      }
    }
    if (videoParts.isEmpty && isVideoOrLive) {
      final url = mediaUrlOrPath.isNotEmpty ? mediaUrlOrPath : (fileOrLink.isNotEmpty ? fileOrLink : '');
      videoParts.add({
        'title': 'Part 1: Main Video',
        'subtitle': durationOrPages.isNotEmpty ? durationOrPages : 'Full Video Content',
        'url': url,
      });
    }

    // Extract or synthesize attachments
    List<Map<String, dynamic>> attachments = [];
    if (lesson['attachments'] is List && (lesson['attachments'] as List).isNotEmpty) {
      for (var att in lesson['attachments']) {
        if (att is Map) {
          attachments.add(Map<String, dynamic>.from(att));
        } else if (att is String && att.isNotEmpty) {
          attachments.add({'name': att, 'size': 'Document File', 'url': att});
        }
      }
    }
    if (attachments.isEmpty && !isVideoOrLive) {
      final fileName = fileOrLink.isNotEmpty
          ? fileOrLink
          : (mediaUrlOrPath.isNotEmpty ? mediaUrlOrPath : '${lessonTitle}_Notes.pdf');
      attachments.add({
        'name': fileName,
        'size': durationOrPages.isNotEmpty ? durationOrPages : '1.8 MB • PDF Document',
        'url': mediaUrlOrPath.isNotEmpty ? mediaUrlOrPath : fileOrLink,
      });
    }

    final subItems = isVideoOrLive ? videoParts : attachments;
    final headerTitle = isVideoOrLive
        ? 'Recorded Class Parts (${subItems.length})'
        : 'Notes & Attachments (${subItems.length})';

    if (subItems.isEmpty) {
      return Container(
        margin: const EdgeInsets.only(top: 8, left: 16, right: 8, bottom: 4),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Icon(
              isVideoOrLive ? Icons.video_library_rounded : Icons.picture_as_pdf_rounded,
              size: 16,
              color: AppColors.textMuted,
            ),
            const SizedBox(width: 8),
            Text(
              isVideoOrLive ? 'No video parts uploaded yet' : 'No notes or attachments uploaded yet',
              style: AppTextStyles.caption.copyWith(
                color: AppColors.textMuted,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(top: 8, left: 16, right: 8, bottom: 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isVideoOrLive ? Icons.video_library_rounded : Icons.picture_as_pdf_rounded,
                size: 16,
                color: isVideoOrLive ? AppColors.primary : Colors.redAccent,
              ),
              const SizedBox(width: 6),
              Text(
                headerTitle,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: subItems.length,
            separatorBuilder: (context, idx) => const SizedBox(height: 6),
            itemBuilder: (context, idx) {
              final item = subItems[idx];
              final titleStr = (item['title'] ?? item['name'] ?? 'Part ${idx + 1}').toString();
              final subStr = (item['subtitle'] ?? item['duration'] ?? item['category'] ?? item['size'] ?? '').toString();
              final urlStr = (item['url'] ?? item['path'] ?? item['mediaUrlOrPath'] ?? '').toString();

              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  children: [
                    Icon(
                      isVideoOrLive ? Icons.play_circle_fill_rounded : Icons.picture_as_pdf_rounded,
                      size: 18,
                      color: isVideoOrLive ? AppColors.primary : Colors.redAccent,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            titleStr,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 12.5,
                              color: AppColors.textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (subStr.isNotEmpty)
                            Text(
                              subStr,
                              style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                            ),
                        ],
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () {
                        final targetStr = urlStr.isNotEmpty ? urlStr : mediaUrlOrPath;
                        if (!isVideoOrLive) {
                          DocumentViewerUtils.downloadFile(
                            context,
                            targetStr,
                            title: titleStr,
                          );
                        } else {
                          final fullVideoUrl = DocumentViewerUtils.getFileUrl(targetStr);
                          VideoPlayerModal.show(
                            context,
                            videoUrl: fullVideoUrl,
                            title: titleStr,
                          );
                        }
                      },
                      icon: Icon(
                        isVideoOrLive ? Icons.play_arrow_rounded : Icons.download_rounded,
                        size: 16,
                        color: isVideoOrLive ? AppColors.primary : Colors.redAccent,
                      ),
                      label: Text(
                        isVideoOrLive ? 'Play' : 'Download',
                        style: TextStyle(
                          color: isVideoOrLive ? AppColors.primary : Colors.redAccent,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  // Right Sidebar: Course Details Side Panel (Demo Video, Progress, Version History, Quick Actions, Course Code)
  Widget _buildVersionHistorySidebar() {
    final timeline = [
      {
        'action': 'Dr. Renu Sharma updated Lesson 1.1 video media',
        'time': '10 mins ago',
        'icon': Icons.video_library_rounded,
      },
      {
        'action': 'Dr. Renu Sharma added PDF Notes for Module 2',
        'time': '2 hours ago',
        'icon': Icons.picture_as_pdf_rounded,
      },
      {
        'action': 'Dr. A. K. Gupta scheduled Live Class for Aphorisms',
        'time': '1 day ago',
        'icon': Icons.event_rounded,
      },
      {
        'action': 'Initial Course Structure & Syllabus Published',
        'time': '3 days ago',
        'icon': Icons.verified_rounded,
      },
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. DEMO VIDEO CARD
        Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFF1F5F9)),
            boxShadow: AppColors.softShadow,
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Video Thumbnail Box with Overlay Play Button
              Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    height: 140,
                    width: double.infinity,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: Center(
                      child: Icon(
                        Icons.play_circle_fill_rounded,
                        size: 52,
                        color: Colors.white.withValues(alpha: 0.9),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.75),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        _demoVideoDuration,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Demo Video',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _demoVideoDeleted ? 'Demo video has been deleted' : _demoVideoTitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Playing Demo Video...'),
                              duration: Duration(seconds: 2),
                            ),
                          );
                        },
                        icon: const Icon(Icons.play_arrow_rounded, size: 18),
                        label: const Text('Preview Demo'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          side: const BorderSide(color: AppColors.primary),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          AddDemoVideoDialog.show(
                            context,
                            courseId: widget.course.id,
                          );
                        },
                        icon: const Icon(Icons.add_circle_outline_rounded, size: 16),
                        label: const Text('Add Demo Video'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0F172A),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _handleEditDemoVideo(context),
                            icon: const Icon(Icons.edit_outlined, size: 16),
                            label: const Text('Edit'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF1E293B),
                              side: const BorderSide(color: Color(0xFFCBD5E1)),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _handleDeleteDemoVideo(context),
                            icon: const Icon(Icons.delete_outline_rounded, size: 16),
                            label: const Text('Delete'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.redAccent,
                              side: const BorderSide(color: Colors.redAccent),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8)),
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
        ),


        const SizedBox(height: 16),

        // 3. VERSION HISTORY CARD
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFF1F5F9)),
            boxShadow: AppColors.softShadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: const [
                  Icon(Icons.history_rounded,
                      color: AppColors.primary, size: 20),
                  SizedBox(width: 10),
                  Text(
                    'Version History',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Divider(height: 1, color: Color(0xFFF1F5F9)),
              const SizedBox(height: 16),

              // Timeline Items
              Column(
                children: timeline.map((item) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: const BoxDecoration(
                            color: AppColors.primaryLight,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            item['icon'] as IconData,
                            size: 14,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item['action'] as String,
                                style: AppTextStyles.bodySmall.copyWith(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12.5,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                item['time'] as String,
                                style: AppTextStyles.caption.copyWith(
                                  color: AppColors.textMuted,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // 4. QUICK ACTIONS CARD
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFF1F5F9)),
            boxShadow: AppColors.softShadow,
          ),
        ),

        const SizedBox(height: 16),

        // 5. COURSE CODE BADGE
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.primaryLight,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.primaryBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Course Code: ${widget.course.id.isNotEmpty ? widget.course.id : 'WCA-HOM-2026'}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Last Modified: Today, 10:45 AM',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // =============================================================================
  // DEMO VIDEO ACTION HANDLERS (Edit & Delete API Integration)
  // =============================================================================

  void _handleEditDemoVideo(BuildContext context) {
    if (_demoVideoDeleted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No demo video available to edit. Add one first.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final demoVideoId = _demoVideoId;
    if (demoVideoId == null || demoVideoId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Demo video ID is missing. Please reload and try again.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    EditDemoVideoDialog.show(
      context,
      demoVideoId: demoVideoId,
      courseId: widget.course.id,
      initialTitle: _demoVideoTitle,
      initialDuration: _demoVideoDuration,
      onSuccess: () {
        if (mounted) {
          setState(() {});
        }
      },
    );
  }

  Future<void> _handleDeleteDemoVideo(BuildContext context) async {
    if (_demoVideoDeleted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No demo video available to delete.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    if (_isDemoVideoDeleting) return;

    final demoVideoId = _demoVideoId;
    if (demoVideoId == null || demoVideoId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Demo video ID is missing. Please reload and try again.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final messenger = ScaffoldMessenger.of(context);

    // Show confirmation dialog
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text(
            'Delete Demo Video',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Color(0xFFEF4444),
            ),
          ),
          content: Text(
            'Are you sure you want to delete this demo video?',
            style: AppTextStyles.bodyMedium,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFEF4444),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Delete', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isDemoVideoDeleting = true);

    try {
      final success = await CourseApiService().deleteDemoVideo(
        demoVideoId: demoVideoId,
      );

      if (success && mounted) {
        setState(() {
          _demoVideo = null;
          _demoVideoId = null;
          _demoVideoDeleted = true;
          _demoVideoTitle = 'Course Overview & Syllabus Summary';
          _demoVideoDuration = '03:45';
          _isDemoVideoDeleting = false;
        });

        messenger.showSnackBar(
          SnackBar(
            content: Text('Demo video deleted successfully!'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      debugPrint('Error deleting demo video: $e');
      if (mounted) {
        setState(() => _isDemoVideoDeleting = false);

        messenger.showSnackBar(
          SnackBar(
            content: Text(
              'Failed to delete demo video: ${e.toString().replaceAll('Exception: ', '')}',
              style: const TextStyle(color: Colors.white),
            ),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    }
  }

  // Unified Action Handler 1: Detailed View Modal
  void _showLessonDetailsModal(BuildContext context, Map<String, dynamic> lesson) {
    UnifiedLessonActionModal.showViewModal(
      context: context,
      title: lesson['title']?.toString() ?? 'Lesson Title',
      type: lesson['type']?.toString() ?? 'Recorded Video',
      duration: lesson['duration']?.toString() ?? '45 mins',
      status: lesson['status']?.toString() ?? 'Published',
      isLocked: lesson['isLocked'] == true,
      description: lesson['description']?.toString(),
      onEditPressed: () => _showEditLessonDialog(context, lesson),
      onDeletePressed: () => _showDeleteLessonConfirmationDialog(context, lesson),
    );
  }

  // Unified Action Handler 2: Edit Dialog
  void _showEditLessonDialog(BuildContext context, Map<String, dynamic> lesson) async {
    final moduleId = lesson['moduleId']?.toString() ?? (_modules.isNotEmpty ? _modules.first['id']?.toString() : '');
    final lessonId = (lesson['id'] ?? lesson['_id'] ?? '').toString();

    final result = await showDialog(
      context: context,
      builder: (ctx) => AddLessonDialog(
        isEdit: true,
        courseId: widget.course.id,
        initialModuleId: moduleId,
        initialLessonId: lessonId,
        initialLessonTitle: lesson['title']?.toString() ?? '',
        initialCategory: lesson['type']?.toString() ?? 'Recorded Video',
        initialStatus: lesson['status']?.toString() ?? 'Published',
        initialDurationOrPages: (lesson['durationOrPages'] ?? lesson['duration'] ?? '').toString(),
        initialMediaUrl: (lesson['mediaUrlOrPath'] ?? '').toString(),
        onUpdate: (data) {
          if (mounted) {
            setState(() {
              if (data['title'] != null) lesson['title'] = data['title'];
              if (data['type'] != null) lesson['type'] = data['type'];
              if (data['durationOrPages'] != null) {
                lesson['duration'] = data['durationOrPages'];
                lesson['durationOrPages'] = data['durationOrPages'];
              }
            });
          }
        },
      ),
    );

    if ((result == true || result != null) && mounted) {
      await _fetchModules();
      setState(() {});
    }
  }

  // Unified Action Handler 3: Delete Confirmation Dialog
  void _showDeleteLessonConfirmationDialog(BuildContext context, Map<String, dynamic> lesson) {
    final lessonTitle = lesson['title']?.toString() ?? 'Lesson';
    final moduleId = lesson['moduleId']?.toString() ?? (_modules.isNotEmpty ? _modules.first['id']?.toString() : '');
    final lessonId = (lesson['id'] ?? lesson['_id'] ?? '').toString();
    final messenger = ScaffoldMessenger.of(context);

    UnifiedLessonActionModal.showDeleteConfirmation(
      context: context,
      title: lessonTitle,
      onConfirmDelete: () async {
        if (widget.course.id.isNotEmpty && moduleId != null && moduleId.isNotEmpty && lessonId.isNotEmpty) {
          try {
            await CourseApiService().deleteLesson(
              courseId: widget.course.id,
              moduleId: moduleId,
              lessonId: lessonId,
            );
          } catch (e) {
            debugPrint("API deleteLesson error: $e");
          }
        }

        // Instant local state update
        if (mounted) {
          setState(() {
            for (var mod in _modules) {
              final lessons = mod['lessons'] as List<Map<String, dynamic>>?;
              if (lessons != null) {
                lessons.removeWhere((l) => (l['id'] ?? l['_id']) == lessonId || l['title'] == lessonTitle);
              }
            }
          });

          messenger.showSnackBar(
            SnackBar(
              content: Text("Lesson '$lessonTitle' deleted successfully."),
              backgroundColor: Colors.redAccent,
              behavior: SnackBarBehavior.floating,
              width: 320,
            ),
          );
        }
      },
    );
  }

  void _showEditModuleDialog(Map<String, dynamic> mod) {
    final titleController = TextEditingController(text: mod['title'] ?? '');
    final subtitleController = TextEditingController(text: mod['subtitle'] ?? '');

    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            'Edit Module',
            style: AppTextStyles.titleMedium.copyWith(
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleController,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Module Title',
                  hintText: 'e.g. Module 1 — Introduction to Homeopathy',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: subtitleController,
                decoration: const InputDecoration(
                  labelText: 'Description / Subtitle',
                  hintText: 'e.g. 3 Lessons • 2 Hours 0 Mins',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: () async {
                final newTitle = titleController.text.trim();
                final newSubtitle = subtitleController.text.trim();
                if (newTitle.isEmpty) return;

                Navigator.pop(dialogContext);

                try {
                  if (widget.course.id.isNotEmpty) {
                    await CourseApiService().updateModule(
                      courseId: widget.course.id,
                      moduleId: mod['id'] ?? '',
                      moduleName: newTitle,
                    );
                  }
                } catch (e) {
                  debugPrint('Error updating module API: $e');
                }

                setState(() {
                  mod['title'] = newTitle;
                  mod['subtitle'] = newSubtitle;
                });

                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Module updated successfully to "$newTitle"'),
                      backgroundColor: AppColors.primary,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              },
              child: const Text('Save Changes', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  void _showDeleteModuleDialog(Map<String, dynamic> mod) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            'Delete Module',
            style: AppTextStyles.titleMedium.copyWith(
              fontWeight: FontWeight.bold,
              color: const Color(0xFFEF4444),
            ),
          ),
          content: Text(
            'Are you sure you want to delete this module and all its lessons?',
            style: AppTextStyles.bodyMedium,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFEF4444),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: () async {
                Navigator.pop(dialogContext);

                try {
                  if (widget.course.id.isNotEmpty) {
                    await CourseApiService().deleteModule(
                      courseId: widget.course.id,
                      moduleId: mod['id'] ?? '',
                    );
                  }
                } catch (e) {
                  debugPrint('Error deleting module API: $e');
                }

                setState(() {
                  _modules.removeWhere((m) => m['id'] == mod['id']);
                });

                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Module deleted successfully'),
                      backgroundColor: Color(0xFF10B981),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              },
              child: const Text('Delete', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  void _showAddModuleDialogHeader() {
    final nameController = TextEditingController();

    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            '+ Add New Module',
            style: AppTextStyles.titleMedium.copyWith(fontWeight: FontWeight.bold),
          ),
          content: TextField(
            controller: nameController,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Module Title',
              hintText: 'e.g. Module 1 — Fundamentals of Homeopathy',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: () async {
                final moduleName = nameController.text.trim();
                if (moduleName.isEmpty) return;
                Navigator.pop(dialogContext);

                try {
                  if (widget.course.id.isNotEmpty) {
                    await CourseApiService().addModule(
                      courseId: widget.course.id,
                      moduleName: moduleName,
                    );
                  }
                } catch (e) {
                  debugPrint('Error adding module via API: $e');
                }

                setState(() {
                  _modules.add({
                    'id': 'mod_${DateTime.now().millisecondsSinceEpoch}',
                    'title': moduleName,
                    'subtitle': '0 Lessons • 0 Mins',
                    'lessons': <Map<String, dynamic>>[],
                  });
                });

                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Module "$moduleName" created successfully!'),
                      backgroundColor: AppColors.primary,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              },
              child: const Text('Create Module', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }
}
