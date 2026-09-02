import 'package:flutter/material.dart';
import 'package:homeopathy/core/theme/app_colors.dart';
import 'package:homeopathy/core/theme/app_text_styles.dart';
import 'package:homeopathy/models/course_model.dart';
import 'package:homeopathy/services/course_api_service.dart';
import 'course_view/add_lessons/add_lesson_dialog.dart';
import 'course_view/widgets/unified_lesson_action_modal.dart';

class CourseDetailsScreen extends StatefulWidget {
  final CourseModel course;
  final VoidCallback onBack;
  final ValueChanged<String> onEditLesson;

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



  // Mock modules data structure
  final List<Map<String, dynamic>> _modules = [
    {
      'id': 'm1',
      'title': 'Module 1 — Introduction to Homeopathy',
      'subtitle': '3 Lessons • 2 Hours 0 Mins',
      'lessons': [
        {
          'id': 'l1_1',
          'title': '1.1 Fundamentals of Organon of Medicine',
          'type': 'Recorded Video',
          'duration': '45 mins',
          'status': 'Published',
          'icon': Icons.play_circle_fill_rounded,
          'color': const Color(0xFF10B981), // Emerald
          'bgColor': const Color(0xFFDCFCE7),
        },
        {
          'id': 'l1_2',
          'title': '1.2 Case Taking Techniques & Principles',
          'type': 'Live Class',
          'duration': '60 mins',
          'status': 'Published',
          'icon': Icons.video_camera_front_rounded,
          'color': const Color(0xFF8B5CF6), // Purple
          'bgColor': const Color(0xFFF3E8FF),
        },
        {
          'id': 'l1_3',
          'title': '1.3 Posology & Potency Selection Notes',
          'type': 'PDF Notes',
          'duration': '15 pages',
          'status': 'Published',
          'icon': Icons.picture_as_pdf_rounded,
          'color': const Color(0xFFF59E0B), // Amber
          'bgColor': const Color(0xFFFEF3C7),
        },
      ],
    },
    {
      'id': 'm2',
      'title': 'Module 2 — Organon & Chronic Diseases',
      'subtitle': '3 Lessons • 2 Hours 25 Mins',
      'lessons': [
        {
          'id': 'l2_1',
          'title': '2.1 Theory of Miasms (Psora, Sycosis, Syphilis)',
          'type': 'Recorded Video',
          'duration': '50 mins',
          'status': 'Published',
          'icon': Icons.play_circle_fill_rounded,
          'color': const Color(0xFF10B981),
          'bgColor': const Color(0xFFDCFCE7),
        },
        {
          'id': 'l2_2',
          'title': '2.2 Chronic Case Evaluation & Hierarchy',
          'type': 'Live Class',
          'duration': '75 mins',
          'status': 'Draft',
          'icon': Icons.video_camera_front_rounded,
          'color': const Color(0xFF8B5CF6),
          'bgColor': const Color(0xFFF3E8FF),
        },
        {
          'id': 'l2_3',
          'title': '2.3 Symptom Grading Reference Guide',
          'type': 'PDF Notes',
          'duration': '22 pages',
          'status': 'Published',
          'icon': Icons.picture_as_pdf_rounded,
          'color': const Color(0xFFF59E0B),
          'bgColor': const Color(0xFFFEF3C7),
        },
      ],
    },
    {
      'id': 'm3',
      'title': 'Module 3 — Materia Medica & Therapeutics',
      'subtitle': '2 Lessons • 1 Hour 10 Mins',
      'lessons': [
        {
          'id': 'l3_1',
          'title': '3.1 Polychrest Remedy Profiles (Sulphur, Calcarea)',
          'type': 'Recorded Video',
          'duration': '40 mins',
          'status': 'Published',
          'icon': Icons.play_circle_fill_rounded,
          'color': const Color(0xFF10B981),
          'bgColor': const Color(0xFFDCFCE7),
        },
        {
          'id': 'l3_2',
          'title': '3.2 Keynote Differentiation Matrix',
          'type': 'PDF Notes',
          'duration': '18 pages',
          'status': 'Published',
          'icon': Icons.picture_as_pdf_rounded,
          'color': const Color(0xFFF59E0B),
          'bgColor': const Color(0xFFFEF3C7),
        },
      ],
    },
  ];

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToFormAndEdit(String lessonTitle) {
    widget.onEditLesson(lessonTitle);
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
        Column(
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
                      onPressed: () {
                        showDialog(
                          context: context,
                          builder: (context) => AddLessonDialog(
                            courseId: widget.course.id,
                            initialModuleTitle: mod['title'],
                          ),
                        );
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
                    child: ListView.separated(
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
                                              lesson['title'] as String);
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

  // Detailed Lesson Material Breakdown (Recorded Class Parts + PDF Notes)
  Widget _buildLessonMaterialBreakdown(Map<String, dynamic> lesson) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
        boxShadow: AppColors.softShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section 1: Recorded Class Parts
          Row(
            children: const [
              Icon(Icons.video_library_rounded,
                  size: 16, color: AppColors.primary),
              SizedBox(width: 6),
              Text(
                'Recorded Class Parts (2)',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.scaffoldBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(Icons.play_circle_fill_rounded,
                    size: 20, color: AppColors.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text(
                        'Part 1: Core Fundamentals & Principles',
                        style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 12.5,
                            color: AppColors.textPrimary),
                      ),
                      Text(
                        'Duration: 45 mins • HD 1080p',
                        style: TextStyle(
                            fontSize: 11, color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Playing Part 1 video...'),
                        duration: Duration(seconds: 2),
                      ),
                    );
                  },
                  icon: const Icon(Icons.play_arrow_rounded,
                      size: 16, color: AppColors.primary),
                  label: const Text('Play',
                      style: TextStyle(
                          color: AppColors.primary,
                          fontSize: 12,
                          fontWeight: FontWeight.bold)),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 4),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.scaffoldBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(Icons.play_circle_fill_rounded,
                    size: 20, color: AppColors.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text(
                        'Part 2: Clinical Practice & Case Studies',
                        style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 12.5,
                            color: AppColors.textPrimary),
                      ),
                      Text(
                        'Duration: 35 mins • HD 1080p',
                        style: TextStyle(
                            fontSize: 11, color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Playing Part 2 video...'),
                        duration: Duration(seconds: 2),
                      ),
                    );
                  },
                  icon: const Icon(Icons.play_arrow_rounded,
                      size: 16, color: AppColors.primary),
                  label: const Text('Play',
                      style: TextStyle(
                          color: AppColors.primary,
                          fontSize: 12,
                          fontWeight: FontWeight.bold)),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 4),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Section 2: Notes & PDF Attachments
          Row(
            children: const [
              Icon(Icons.picture_as_pdf_rounded,
                  size: 16, color: AppColors.primary),
              SizedBox(width: 6),
              Text(
                'Notes & Attachments (2)',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.scaffoldBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(Icons.picture_as_pdf_rounded,
                    size: 20, color: Colors.redAccent),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text(
                        'Organon_Aphorisms_Keynotes.pdf',
                        style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 12.5,
                            color: AppColors.textPrimary),
                      ),
                      Text(
                        'Size: 1.8 MB • PDF Document',
                        style: TextStyle(
                            fontSize: 11, color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.visibility_outlined,
                      size: 18, color: AppColors.primary),
                  tooltip: 'View Document',
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Opening PDF document...'),
                        duration: Duration(seconds: 2),
                      ),
                    );
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.download_rounded,
                      size: 18, color: AppColors.primary),
                  tooltip: 'Download File',
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                            'Downloading Organon_Aphorisms_Keynotes.pdf...'),
                        duration: Duration(seconds: 2),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.scaffoldBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(Icons.picture_as_pdf_rounded,
                    size: 20, color: Colors.redAccent),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text(
                        'Clinical_Prescribing_Chart.pdf',
                        style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 12.5,
                            color: AppColors.textPrimary),
                      ),
                      Text(
                        'Size: 2.4 MB • PDF Document',
                        style: TextStyle(
                            fontSize: 11, color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.visibility_outlined,
                      size: 18, color: AppColors.primary),
                  tooltip: 'View Document',
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Opening PDF document...'),
                        duration: Duration(seconds: 2),
                      ),
                    );
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.download_rounded,
                      size: 18, color: AppColors.primary),
                  tooltip: 'Download File',
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                            'Downloading Clinical_Prescribing_Chart.pdf...'),
                        duration: Duration(seconds: 2),
                      ),
                    );
                  },
                ),
              ],
            ),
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
                      child: const Text(
                        '03:45',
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
                    const Text(
                      'Course Overview & Syllabus Summary',
                      style: TextStyle(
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
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // 2. COURSE PROGRESS (AVG.) CARD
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
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Course Progress (avg.)',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      '68%',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: const LinearProgressIndicator(
                  value: 0.68,
                  backgroundColor: Color(0xFFF1F5F9),
                  color: AppColors.primary,
                  minHeight: 8,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Overall Student Completion Rate',
                style: TextStyle(
                  fontSize: 11.5,
                  color: AppColors.textMuted,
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
  void _showEditLessonDialog(BuildContext context, Map<String, dynamic> lesson) {
    UnifiedLessonActionModal.showEditModal(
      context: context,
      currentTitle: lesson['title']?.toString() ?? '',
      currentType: lesson['type']?.toString() ?? 'Video Lesson',
      currentStatus: lesson['status']?.toString() ?? 'Published',
      onSave: (newTitle, newType, newStatus) {
        setState(() {
          lesson['title'] = newTitle;
          lesson['type'] = newType;
          lesson['status'] = newStatus;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Lesson '$newTitle' updated successfully."),
            backgroundColor: AppColors.primary,
          ),
        );
      },
    );
  }

  // Unified Action Handler 3: Delete Confirmation Dialog
  void _showDeleteLessonConfirmationDialog(BuildContext context, Map<String, dynamic> lesson) {
    UnifiedLessonActionModal.showDeleteConfirmation(
      context: context,
      title: lesson['title']?.toString() ?? 'Lesson',
      onConfirmDelete: () {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Lesson '${lesson['title']}' deleted successfully."),
            backgroundColor: AppColors.primary,
          ),
        );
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
            'Are you sure you want to delete "${mod['title']}"? All associated lessons in this module will be permanently removed.',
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
                    SnackBar(
                      content: Text('Module "${mod['title']}" deleted successfully.'),
                      backgroundColor: const Color(0xFFEF4444),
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
