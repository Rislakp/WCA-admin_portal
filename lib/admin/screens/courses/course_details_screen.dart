import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:homeopathy/core/theme/app_colors.dart';
import 'package:homeopathy/core/theme/app_text_styles.dart';
import 'package:homeopathy/models/course_model.dart';
import 'package:homeopathy/models/demo_video_model.dart';
import 'package:homeopathy/models/pdf_note_model.dart';
import 'package:homeopathy/models/resource_model.dart';
import 'package:homeopathy/models/video_part_model.dart';
import 'package:homeopathy/services/course_api_service.dart';
import 'package:homeopathy/services/demo_video_api_service.dart';
import 'package:homeopathy/utils/document_viewer_utils.dart';
import 'widgets/pdf_preview_screen.dart';
import 'package:homeopathy/utils/video_player_modal.dart';
import 'package:homeopathy/widgets/add_demo_video_dialog.dart';
import 'package:homeopathy/widgets/edit_demo_video_dialog.dart';
import 'package:provider/provider.dart';
import 'provider/course_provider.dart';
import 'course_view/add_lessons/add_lesson_dialog.dart';
import 'course_view/widgets/unified_lesson_action_modal.dart';

class CourseDetailsScreen extends StatefulWidget {
  final CourseModel course;
  final VoidCallback onBack;
  final Function(String lessonTitle, [Map<String, dynamic>? lessonData])
  onEditLesson;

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
  final Set<String> _deletedLessonIds = {};

  bool _isLoadingModules = false;
  List<Map<String, dynamic>> _modules = [];

  // Demo Video state
  List<DemoVideo> _demoVideos = [];
  bool _isLoadingDemoVideos = false;
  bool _demoVideoDeleted = false;
  bool _isDemoVideoDeleting = false;
  late String _currentStatus;
  bool _isTogglingPublish = false;

  // Version history state
  final List<Map<String, dynamic>> _versionHistory = [];

  void _addVersionLog({
    required String action,
    required IconData icon,
    String? time,
    String? author,
  }) {
    if (!mounted) return;
    setState(() {
      _versionHistory.insert(0, {
        'action': action,
        'icon': icon,
        'time': time ?? 'Just now',
        'author': author ?? 'Super Admin',
      });
      if (_versionHistory.length > 25) {
        _versionHistory.removeRange(25, _versionHistory.length);
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _currentStatus = widget.course.status.isNotEmpty
        ? widget.course.status
        : 'Published';
    _fetchModules();
    _fetchCourseDemoVideos();
  }

  @override
  void didUpdateWidget(covariant CourseDetailsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldCourseId = oldWidget.course.id.isNotEmpty
        ? oldWidget.course.id
        : oldWidget.course.courseId;
    final newCourseId = widget.course.id.isNotEmpty
        ? widget.course.id
        : widget.course.courseId;
    if (oldCourseId != newCourseId) {
      _fetchModules();
      _fetchCourseDemoVideos();
    }
  }

  Future<void> _fetchCourseDemoVideos() async {
    final currentCourseId = widget.course.id.isNotEmpty
        ? widget.course.id.trim()
        : widget.course.courseId.trim();

    // Prevent stale data by immediately resetting demo video state
    if (mounted) {
      setState(() {
        _demoVideos = [];
        _isLoadingDemoVideos = true;
        _demoVideoDeleted = false;
      });
    }

    try {
      final videos = await DemoVideoApiService().getDemoVideosByCourse(
        currentCourseId,
      );

      for (var demo in videos) {
        debugPrint('========== DEMO THUMBNAIL DEBUG ==========');
        debugPrint('Title: ${demo.title}');
        debugPrint('Video URL: ${demo.videoUrl}');
        debugPrint('thumbnailUrl: ${demo.thumbnailUrl}');
        debugPrint('thumbnail: ${demo.thumbnail}');
        debugPrint('effectiveThumbnailUrl: ${demo.effectiveThumbnailUrl}');
        debugPrint('==========================================');
      }

      if (mounted) {
        setState(() {
          _demoVideos = videos;
          _isLoadingDemoVideos = false;
        });
      }
    } catch (e) {
      debugPrint('Error fetching demo videos for course $currentCourseId: $e');
      if (mounted) {
        setState(() {
          _isLoadingDemoVideos = false;
        });
      }
    }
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
            final map = CourseApiService.sanitizeLessonData(
              Map<String, dynamic>.from(l),
            );
            final lId = (map['_id'] ?? map['id'] ?? map['lessonId'] ?? '')
                .toString();

            Map<String, dynamic>? existingLesson;
            if (lId.isNotEmpty) {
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
            }

            final parsedTitle =
                (map['lessonTitle'] ?? map['title'] ?? map['name'] ?? '')
                    .toString();
            final parsedDuration =
                (map['durationOrPages'] ??
                        map['duration'] ??
                        map['pages'] ??
                        '')
                    .toString();

            final parsedLessonMap = {
              'id': lId,
              'moduleId': modId,
              'title': parsedTitle.isNotEmpty
                  ? parsedTitle
                  : (existingLesson?['title'] ?? 'Untitled Lesson'),
              'type':
                  (map['lessonType'] ??
                          map['type'] ??
                          existingLesson?['type'] ??
                          'Recorded Video')
                      .toString(),
              'duration': parsedDuration.isNotEmpty
                  ? parsedDuration
                  : (existingLesson?['duration'] ?? ''),
              'durationOrPages': parsedDuration.isNotEmpty
                  ? parsedDuration
                  : (existingLesson?['durationOrPages'] ?? ''),
              'status':
                  (map['status'] ?? existingLesson?['status'] ?? 'Published')
                      .toString(),
              'mediaUrlOrPath':
                  (map['mediaUrlOrPath'] ??
                          map['fileOrLink'] ??
                          existingLesson?['mediaUrlOrPath'] ??
                          '')
                      .toString(),
              'fileOrLink':
                  (map['fileOrLink'] ?? existingLesson?['fileOrLink'] ?? '')
                      .toString(),
              'meetingUrl':
                  (map['meetingUrl'] ??
                          map['liveLink'] ??
                          map['meetingLink'] ??
                          existingLesson?['meetingUrl'] ??
                          '')
                      .toString(),
              'description':
                  (map['description'] ?? existingLesson?['description'] ?? '')
                      .toString(),
              'hasVideo':
                  map['hasVideo'] == true ||
                  existingLesson?['hasVideo'] == true,
              'hasPdfNotes':
                  map['hasPdfNotes'] == true ||
                  existingLesson?['hasPdfNotes'] == true,
              'hasAssignment':
                  map['hasAssignment'] == true ||
                  existingLesson?['hasAssignment'] == true,
              'videoParts':
                  map['videoParts'] ?? existingLesson?['videoParts'] ?? [],
              'pdfNotes':
                  map['pdfNotes'] ??
                  map['pdfFiles'] ??
                  map['pdfAttachments'] ??
                  existingLesson?['pdfNotes'] ??
                  [],
              'pdfFiles':
                  map['pdfFiles'] ??
                  map['pdfNotes'] ??
                  existingLesson?['pdfFiles'] ??
                  [],
              'assignmentFiles':
                  map['assignmentFiles'] ??
                  map['assignments'] ??
                  map['taskFiles'] ??
                  existingLesson?['assignmentFiles'] ??
                  [],
              'attachments':
                  map['attachments'] ?? existingLesson?['attachments'] ?? [],
              's3Key': (map['s3Key'] ?? map['videoS3Key'] ?? existingLesson?['s3Key'] ?? '').toString(),
              'storageProvider': (map['storageProvider'] ?? existingLesson?['storageProvider'] ?? '').toString(),
              'icon': Icons.play_circle_fill_rounded,
              'color': const Color(0xFF10B981),
              'bgColor': const Color(0xFFDCFCE7),
            };

            if (!_deletedLessonIds.contains(lId) &&
                !_deletedLessonIds.contains(parsedTitle)) {
              parsedLessons.add(parsedLessonMap);
            }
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
        if (_versionHistory.isEmpty) {
          int totalLessons = 0;
          for (var m in loadedModules) {
            if (m['lessons'] is List) {
              totalLessons += (m['lessons'] as List).length;
            }
          }
          _versionHistory.addAll([
            {
              'action':
                  'Curriculum loaded: ${loadedModules.length} module(s), $totalLessons lesson(s)',
              'icon': Icons.account_tree_outlined,
              'time': 'Just now',
              'author': 'System',
            },
            {
              'action': 'Course initialized with status "$_currentStatus"',
              'icon': Icons.verified_outlined,
              'time': 'Recent',
              'author': widget.course.instructor.isNotEmpty
                  ? widget.course.instructor
                  : 'Super Admin',
            },
            {
              'action': 'Initial course setup (${widget.course.title})',
              'icon': Icons.auto_stories_outlined,
              'time': 'Initial release',
              'author': 'Super Admin',
            },
          ]);
        }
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

  void _scrollToFormAndEdit(
    String lessonTitle, [
    Map<String, dynamic>? lessonData,
  ]) {
    widget.onEditLesson(lessonTitle, lessonData);
  }

  Future<void> _handleTogglePublishStatus() async {
    if (_isTogglingPublish) return;
    setState(() => _isTogglingPublish = true);
    try {
      final updated = await CourseApiService().togglePublishStatus(
        widget.course.copyWith(status: _currentStatus),
      );
      if (mounted) {
        setState(() {
          _currentStatus = updated.status;
          _isTogglingPublish = false;
        });

        final isLive = _currentStatus.toLowerCase() == 'published';
        _addVersionLog(
          action: isLive
              ? 'Published course to Student Portal'
              : 'Set course to Draft mode (Hidden from portal)',
          icon: isLive
              ? Icons.check_circle_outline_rounded
              : Icons.visibility_off_outlined,
        );
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(
                  isLive
                      ? Icons.check_circle_rounded
                      : Icons.info_outline_rounded,
                  color: Colors.white,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isLive
                        ? 'Course published! It is now accessible to students on the Student Portal.'
                        : 'Course moved to Draft. It is now hidden from the Student Portal.',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            backgroundColor: isLive
                ? Colors.green.shade700
                : AppColors.primaryDark,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      debugPrint("Error toggling publish status: $e");
      if (mounted) {
        setState(() => _isTogglingPublish = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Failed to update status: $e"),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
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
                      icon: const Icon(
                        Icons.arrow_back_rounded,
                        size: 18,
                        color: AppColors.primary,
                      ),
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
                          horizontal: 8,
                          vertical: 6,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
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
                        Expanded(flex: 7, child: _buildCourseContentSection()),
                        const SizedBox(width: 24),

                        // Right Sidebar Column: Version History Timeline
                        Expanded(flex: 3, child: _buildVersionHistorySidebar()),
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
    final rawBanner =
        course.bannerUrl ?? course.thumbnail ?? course.courseBanner;
    final hasBannerImage = rawBanner != null && rawBanner.trim().isNotEmpty;
    final bannerUrl = hasBannerImage ? resolveUrl(rawBanner.trim()) : null;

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
          // Banner Gradient/Image Header
          SizedBox(
            width: double.infinity,
            child: Stack(
              children: [
                if (hasBannerImage && bannerUrl != null && bannerUrl.isNotEmpty)
                  Positioned.fill(
                    child: Image.network(
                      bannerUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [AppColors.primary, AppColors.primaryDark],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                        ),
                      ),
                    ),
                  ),
                Container(
                  padding: const EdgeInsets.all(20),
                  width: double.infinity,
                  decoration: BoxDecoration(
                    gradient: hasBannerImage
                        ? LinearGradient(
                            colors: [
                              Colors.black.withValues(alpha: 0.75),
                              Colors.black.withValues(alpha: 0.45),
                            ],
                            begin: Alignment.bottomLeft,
                            end: Alignment.topRight,
                          )
                        : const LinearGradient(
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
                            LayoutBuilder(
                              builder: (context, constraints) {
                                final narrow = constraints.maxWidth < 420;
                                return Wrap(
                                  alignment: WrapAlignment.spaceBetween,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        (_currentStatus.toLowerCase() ==
                                            'published')
                                        ? Colors.green.shade600
                                        : Colors.amber.shade700,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        (_currentStatus.toLowerCase() ==
                                                'published')
                                            ? Icons.check_circle_rounded
                                            : Icons.edit_note_rounded,
                                        size: 13,
                                        color: Colors.white,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        _currentStatus.toUpperCase(),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (narrow)
                                  SizedBox(width: constraints.maxWidth),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: Colors.white.withValues(
                                        alpha: 0.3,
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        (_currentStatus.toLowerCase() ==
                                                'published')
                                            ? "Student Portal: Live"
                                            : "Student Portal: Hidden",
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      _isTogglingPublish
                                          ? const SizedBox(
                                              width: 16,
                                              height: 16,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                valueColor:
                                                    AlwaysStoppedAnimation<
                                                      Color
                                                    >(Colors.white),
                                              ),
                                            )
                                          : Switch(
                                              value:
                                                  _currentStatus
                                                      .toLowerCase() ==
                                                  'published',
                                              activeThumbColor: Colors.white,
                                              activeTrackColor:
                                                  Colors.green.shade400,
                                              inactiveThumbColor: Colors.white,
                                              inactiveTrackColor:
                                                  Colors.white38,
                                              materialTapTargetSize:
                                                  MaterialTapTargetSize
                                                      .shrinkWrap,
                                              onChanged: (val) =>
                                                  _handleTogglePublishStatus(),
                                            ),
                                    ],
                                  ),
                                ),
                                  ),
                                  ],
                                );
                              },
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
                      Builder(
                        builder: (context) {
                          final provider = context.watch<CourseProvider>();
                          final count = provider.getKnownEnrollmentCount(course.id);
                          final value = provider.isLoadingEnrollmentCounts
                              ? 'Loading…'
                              : provider.enrollmentCountError != null
                              ? 'Unavailable'
                              : count == null
                              ? 'Unavailable'
                              : '$count Students';
                          return _buildMetaPill(
                            Icons.people_outline_rounded,
                            'Enrollments',
                            value,
                            minWidth: 140,
                          );
                        },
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

  Widget _buildMetaPill(
    IconData icon,
    String label,
    String value, {
    double minWidth = 120,
  }) {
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
        // Section Title Bar with "+ Add Module" Button (Right-Aligned)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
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
            const SizedBox(width: 16),
            ElevatedButton.icon(
              onPressed: () => _showAddModuleDialogHeader(),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add Module'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.textOnPrimary,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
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
                padding: const EdgeInsets.symmetric(
                  vertical: 40,
                  horizontal: 20,
                ),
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
                  final lessons =
                      (mod['lessons'] as List<Map<String, dynamic>>);
                  final filteredLessons = lessons.where((l) {
                    if (_searchQuery.trim().isEmpty) return true;
                    return l['title'].toString().toLowerCase().contains(
                      _searchQuery.toLowerCase().trim(),
                    );
                  }).toList();

                  return Container(
                    key: ValueKey(
                      mod['id'] ?? mod['title'] ?? mod.hashCode.toString(),
                    ),
                    margin: const EdgeInsets.only(bottom: 20),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.03),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: ExpansionTile(
                      initiallyExpanded: true,
                      shape: const Border(),
                      collapsedShape: const Border(),
                      tilePadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      title: Text(
                        mod['title'],
                        style: AppTextStyles.titleSmall.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          mod['subtitle'],
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.textMuted,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                      trailing: LayoutBuilder(
                        builder: (context, constraints) {
                          final screenWidth = MediaQuery.of(context).size.width;
                          final bool isCompact = screenWidth < 600;

                          if (isCompact) {
                            return Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(
                                    Icons.add_circle_outline_rounded,
                                    size: 20,
                                    color: AppColors.primary,
                                  ),
                                  tooltip: 'Add Lesson',
                                  onPressed: () async {
                                    final success = await showDialog<bool>(
                                      context: context,
                                      builder: (context) => AddLessonDialog(
                                        courseId: widget.course.id,
                                        courseTitle: widget.course.title,
                                        initialModuleId: mod['id'],
                                        initialModuleTitle: mod['title'],
                                      ),
                                    );
                                    if (success == true) {
                                      _addVersionLog(
                                        action:
                                            'Added new lesson to module "${mod['title']}"',
                                        icon: Icons.post_add_rounded,
                                      );
                                      await _fetchModules();
                                      if (mounted) setState(() {});
                                    }
                                  },
                                ),
                                PopupMenuButton<String>(
                                  icon: const Icon(
                                    Icons.more_vert_rounded,
                                    size: 20,
                                    color: Color(0xFF4B5563),
                                  ),
                                  onSelected: (val) async {
                                    if (val == 'edit') {
                                      _showEditModuleDialog(mod);
                                    } else if (val == 'delete') {
                                      _showDeleteModuleDialog(mod);
                                    }
                                  },
                                  itemBuilder: (context) => [
                                    const PopupMenuItem(
                                      value: 'edit',
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.edit_outlined,
                                            size: 16,
                                            color: Color(0xFF4B5563),
                                          ),
                                          SizedBox(width: 8),
                                          Text(
                                            'Edit Module',
                                            style: TextStyle(fontSize: 13),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const PopupMenuItem(
                                      value: 'delete',
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.delete_outline_rounded,
                                            size: 16,
                                            color: Color(0xFFEF4444),
                                          ),
                                          SizedBox(width: 8),
                                          Text(
                                            'Delete Module',
                                            style: TextStyle(
                                              fontSize: 13,
                                              color: Color(0xFFEF4444),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            );
                          }

                          return Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TextButton.icon(
                                onPressed: () async {
                                  final success = await showDialog<bool>(
                                    context: context,
                                    builder: (context) => AddLessonDialog(
                                      courseId: widget.course.id,
                                      courseTitle: widget.course.title,
                                      initialModuleId: mod['id'],
                                      initialModuleTitle: mod['title'],
                                    ),
                                  );
                                  if (success == true) {
                                    _addVersionLog(
                                      action:
                                          'Added new lesson to module "${mod['title']}"',
                                      icon: Icons.post_add_rounded,
                                    );
                                    await _fetchModules();
                                    if (mounted) setState(() {});
                                  }
                                },
                                icon: const Icon(
                                  Icons.add_rounded,
                                  size: 16,
                                  color: AppColors.primary,
                                ),
                                label: Text(
                                  'Add Lesson',
                                  style: AppTextStyles.caption.copyWith(
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  backgroundColor: AppColors.primary.withValues(
                                    alpha: 0.08,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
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
                          );
                        },
                      ),
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                          child: filteredLessons.isEmpty
                              ? Container(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 24,
                                  ),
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
                                          'No lessons available in this module',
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
                                      const SizedBox(height: 12),
                                  itemBuilder: (context, idx) {
                                    final lesson = filteredLessons[idx];
                                    final lessonId = lesson['id'] as String;
                                    final isLocked = _lockedLessons.contains(
                                      lessonId,
                                    );
                                    final isExpanded = _expandedLessons
                                        .contains(lessonId);

                                    return Container(
                                      key: ValueKey(lessonId),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 14,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isExpanded
                                            ? Colors.white
                                            : const Color(0xFFF8FAFC),
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: isExpanded
                                              ? AppColors.primary
                                              : const Color(0xFFE2E8F0),
                                          width: isExpanded ? 1.5 : 1,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withValues(
                                              alpha: isExpanded ? 0.04 : 0.015,
                                            ),
                                            blurRadius: 6,
                                            offset: const Offset(0, 2),
                                          ),
                                        ],
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          InkWell(
                                            onTap: () {
                                              setState(() {
                                                if (isExpanded) {
                                                  _expandedLessons.remove(
                                                    lessonId,
                                                  );
                                                } else {
                                                  _expandedLessons.add(
                                                    lessonId,
                                                  );
                                                }
                                              });
                                            },
                                            child: LayoutBuilder(
                                              builder: (context, constraints) {
                                                final double tileWidth =
                                                    constraints.maxWidth;
                                                final bool isNarrowTile =
                                                    tileWidth < 480;

                                                if (isNarrowTile) {
                                                  return Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      Text(
                                                        lesson['title'],
                                                        style: AppTextStyles
                                                            .bodyMedium
                                                            .copyWith(
                                                              color: AppColors
                                                                  .textPrimary,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600,
                                                              fontSize: 13.5,
                                                            ),
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                      ),
                                                      const SizedBox(height: 8),
                                                      Row(
                                                        mainAxisAlignment:
                                                            MainAxisAlignment
                                                                .spaceBetween,
                                                        children: [
                                                          Row(
                                                            children: [
                                                              const Icon(
                                                                Icons
                                                                    .timer_outlined,
                                                                size: 12,
                                                                color: AppColors
                                                                    .textMuted,
                                                              ),
                                                              const SizedBox(
                                                                width: 4,
                                                              ),
                                                              Text(
                                                                lesson['duration'],
                                                                style: AppTextStyles
                                                                    .caption
                                                                    .copyWith(
                                                                      color: AppColors
                                                                          .textMuted,
                                                                      fontSize:
                                                                          11.5,
                                                                    ),
                                                              ),
                                                              const SizedBox(
                                                                width: 8,
                                                              ),
                                                              Container(
                                                                padding:
                                                                    const EdgeInsets.symmetric(
                                                                      horizontal:
                                                                          6,
                                                                      vertical:
                                                                          2,
                                                                    ),
                                                                decoration: BoxDecoration(
                                                                  color:
                                                                      lesson['status'] ==
                                                                          'Published'
                                                                      ? AppColors
                                                                            .successBg
                                                                      : AppColors
                                                                            .warningBg,
                                                                  borderRadius:
                                                                      BorderRadius.circular(
                                                                        4,
                                                                      ),
                                                                ),
                                                                child: Text(
                                                                  lesson['status'],
                                                                  style: TextStyle(
                                                                    color:
                                                                        lesson['status'] ==
                                                                            'Published'
                                                                        ? AppColors
                                                                              .successText
                                                                        : AppColors
                                                                              .warningText,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .bold,
                                                                    fontSize:
                                                                        10,
                                                                  ),
                                                                ),
                                                              ),
                                                            ],
                                                          ),

                                                          Row(
                                                            mainAxisSize:
                                                                MainAxisSize
                                                                    .min,
                                                            children: [
                                                              IconButton(
                                                                constraints:
                                                                    const BoxConstraints(
                                                                      minWidth:
                                                                          30,
                                                                      minHeight:
                                                                          30,
                                                                    ),
                                                                padding:
                                                                    EdgeInsets
                                                                        .zero,
                                                                icon: Icon(
                                                                  isLocked
                                                                      ? Icons
                                                                            .lock_rounded
                                                                      : Icons
                                                                            .lock_open_rounded,
                                                                  size: 16,
                                                                  color:
                                                                      isLocked
                                                                      ? AppColors
                                                                            .dangerText
                                                                      : AppColors
                                                                            .textMuted,
                                                                ),
                                                                tooltip:
                                                                    isLocked
                                                                    ? 'Unlock Lesson'
                                                                    : 'Lock Lesson',
                                                                onPressed: () {
                                                                  setState(() {
                                                                    if (isLocked) {
                                                                      _lockedLessons
                                                                          .remove(
                                                                            lessonId,
                                                                          );
                                                                    } else {
                                                                      _lockedLessons
                                                                          .add(
                                                                            lessonId,
                                                                          );
                                                                    }
                                                                  });
                                                                },
                                                              ),
                                                              IconButton(
                                                                constraints:
                                                                    const BoxConstraints(
                                                                      minWidth:
                                                                          30,
                                                                      minHeight:
                                                                          30,
                                                                    ),
                                                                padding:
                                                                    EdgeInsets
                                                                        .zero,
                                                                icon: const Icon(
                                                                  Icons
                                                                      .visibility_rounded,
                                                                  size: 16,
                                                                  color: AppColors
                                                                      .primary,
                                                                ),
                                                                tooltip:
                                                                    'View Lesson Details',
                                                                onPressed: () =>
                                                                    _showLessonDetailsModal(
                                                                      context,
                                                                      lesson,
                                                                    ),
                                                              ),
                                                              IconButton(
                                                                constraints:
                                                                    const BoxConstraints(
                                                                      minWidth:
                                                                          30,
                                                                      minHeight:
                                                                          30,
                                                                    ),
                                                                padding:
                                                                    EdgeInsets
                                                                        .zero,
                                                                icon: const Icon(
                                                                  Icons
                                                                      .edit_rounded,
                                                                  size: 16,
                                                                  color: Color(
                                                                    0xFF475569,
                                                                  ),
                                                                ),
                                                                tooltip:
                                                                    'Edit Lesson Details',
                                                                onPressed: () =>
                                                                    _showEditLessonDialog(
                                                                      context,
                                                                      lesson,
                                                                    ),
                                                              ),
                                                              IconButton(
                                                                constraints:
                                                                    const BoxConstraints(
                                                                      minWidth:
                                                                          30,
                                                                      minHeight:
                                                                          30,
                                                                    ),
                                                                padding:
                                                                    EdgeInsets
                                                                        .zero,
                                                                icon: const Icon(
                                                                  Icons
                                                                      .delete_outline_rounded,
                                                                  size: 16,
                                                                  color: AppColors
                                                                      .dangerText,
                                                                ),
                                                                tooltip:
                                                                    'Delete Lesson',
                                                                onPressed: () =>
                                                                    _showDeleteLessonConfirmationDialog(
                                                                      context,
                                                                      lesson,
                                                                    ),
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
                                                    Expanded(
                                                      child: Column(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        mainAxisSize:
                                                            MainAxisSize.min,
                                                        children: [
                                                          Text(
                                                            lesson['title'],
                                                            style: AppTextStyles
                                                                .bodyMedium
                                                                .copyWith(
                                                                  color: AppColors
                                                                      .textPrimary,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w600,
                                                                  fontSize: 14,
                                                                ),
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                          ),
                                                          const SizedBox(
                                                            height: 2,
                                                          ),
                                                          Row(
                                                            children: [
                                                              const Icon(
                                                                Icons
                                                                    .timer_outlined,
                                                                size: 12,
                                                                color: AppColors
                                                                    .textMuted,
                                                              ),
                                                              const SizedBox(
                                                                width: 4,
                                                              ),
                                                              Text(
                                                                lesson['duration'],
                                                                style: AppTextStyles
                                                                    .caption
                                                                    .copyWith(
                                                                      color: AppColors
                                                                          .textMuted,
                                                                      fontSize:
                                                                          12,
                                                                    ),
                                                              ),
                                                              const SizedBox(
                                                                width: 10,
                                                              ),
                                                              Container(
                                                                padding:
                                                                    const EdgeInsets.symmetric(
                                                                      horizontal:
                                                                          6,
                                                                      vertical:
                                                                          2,
                                                                    ),
                                                                decoration: BoxDecoration(
                                                                  color:
                                                                      lesson['status'] ==
                                                                          'Published'
                                                                      ? AppColors
                                                                            .successBg
                                                                      : AppColors
                                                                            .warningBg,
                                                                  borderRadius:
                                                                      BorderRadius.circular(
                                                                        4,
                                                                      ),
                                                                ),
                                                                child: Text(
                                                                  lesson['status'],
                                                                  style: TextStyle(
                                                                    color:
                                                                        lesson['status'] ==
                                                                            'Published'
                                                                        ? AppColors
                                                                              .successText
                                                                        : AppColors
                                                                              .warningText,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .bold,
                                                                    fontSize:
                                                                        10,
                                                                  ),
                                                                ),
                                                              ),
                                                            ],
                                                          ),
                                                        ],
                                                      ),
                                                    ),

                                                    const SizedBox(width: 8),
                                                    Wrap(
                                                      alignment:
                                                          WrapAlignment.end,
                                                      spacing: 2,
                                                      runSpacing: 4,
                                                      children: [
                                                        IconButton(
                                                          constraints:
                                                              const BoxConstraints(
                                                                minWidth: 32,
                                                                minHeight: 32,
                                                              ),
                                                          padding:
                                                              EdgeInsets.zero,
                                                          icon: Icon(
                                                            isLocked
                                                                ? Icons
                                                                      .lock_rounded
                                                                : Icons
                                                                      .lock_open_rounded,
                                                            size: 18,
                                                            color: isLocked
                                                                ? AppColors
                                                                      .dangerText
                                                                : AppColors
                                                                      .textMuted,
                                                          ),
                                                          tooltip: isLocked
                                                              ? 'Unlock Lesson'
                                                              : 'Lock Lesson',
                                                          onPressed: () {
                                                            setState(() {
                                                              if (isLocked) {
                                                                _lockedLessons
                                                                    .remove(
                                                                      lessonId,
                                                                    );
                                                              } else {
                                                                _lockedLessons
                                                                    .add(
                                                                      lessonId,
                                                                    );
                                                              }
                                                            });
                                                          },
                                                        ),
                                                        IconButton(
                                                          constraints:
                                                              const BoxConstraints(
                                                                minWidth: 32,
                                                                minHeight: 32,
                                                              ),
                                                          padding:
                                                              EdgeInsets.zero,
                                                          icon: const Icon(
                                                            Icons
                                                                .visibility_rounded,
                                                            size: 18,
                                                            color: AppColors
                                                                .accent,
                                                          ),
                                                          tooltip:
                                                              'Preview Lesson',
                                                          onPressed: () {
                                                            _previewLessonContent(
                                                              context,
                                                              lesson,
                                                            );
                                                          },
                                                        ),
                                                        IconButton(
                                                          constraints:
                                                              const BoxConstraints(
                                                                minWidth: 32,
                                                                minHeight: 32,
                                                              ),
                                                          padding:
                                                              EdgeInsets.zero,
                                                          icon: const Icon(
                                                            Icons.edit_rounded,
                                                            size: 18,
                                                            color: Color(
                                                              0xFF10B981,
                                                            ),
                                                          ),
                                                          tooltip:
                                                              'Edit / Update Class Content',
                                                          onPressed: () {
                                                            _scrollToFormAndEdit(
                                                              lesson['title']
                                                                  as String,
                                                              lesson,
                                                            );
                                                          },
                                                        ),
                                                        IconButton(
                                                          constraints:
                                                              const BoxConstraints(
                                                                minWidth: 32,
                                                                minHeight: 32,
                                                              ),
                                                          padding:
                                                              EdgeInsets.zero,
                                                          icon: const Icon(
                                                            Icons
                                                                .delete_outline_rounded,
                                                            size: 18,
                                                            color: AppColors
                                                                .dangerText,
                                                          ),
                                                          tooltip:
                                                              'Delete Lesson',
                                                          onPressed: () {
                                                            _showDeleteLessonConfirmationDialog(
                                                              context,
                                                              Map<
                                                                String,
                                                                dynamic
                                                              >.from(lesson),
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
                                            _buildLessonMaterialBreakdown(
                                              lesson,
                                            ),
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
    final rawType = (lesson['lessonType'] ?? lesson['type'] ?? 'Recorded Video')
        .toString();
    final isVideoOrLive =
        rawType.toLowerCase().contains('video') ||
        rawType.toLowerCase().contains('live');
    final mediaUrlOrPath =
        (lesson['mediaUrlOrPath'] ??
                lesson['mediaUrl'] ??
                lesson['fileUrl'] ??
                lesson['documentUrl'] ??
                lesson['document_url'] ??
                lesson['url'] ??
                lesson['secure_url'] ??
                lesson['videoUrl'] ??
                '')
            .toString();
    final fileOrLink = (lesson['fileOrLink'] ?? '').toString();
    final lessonTitle = (lesson['lessonTitle'] ?? lesson['title'] ?? 'Lesson')
        .toString();
    final durationOrPages =
        (lesson['durationOrPages'] ?? lesson['duration'] ?? '').toString();
    String meetingUrl =
        (lesson['meetingUrl'] ??
                lesson['liveLink'] ??
                lesson['meetingLink'] ??
                '')
            .toString()
            .trim();

    final meetingUrlLower = meetingUrl.toLowerCase();
    if (meetingUrlLower.contains('s3.amazonaws.com') ||
        meetingUrlLower.contains('whitecoat-media-prod') ||
        meetingUrlLower.endsWith('.mp4') ||
        meetingUrlLower.contains('/videos/') ||
        meetingUrlLower.contains('cloudinary.com/video') ||
        meetingUrlLower.contains('res.cloudinary.com') ||
        meetingUrlLower.contains('recordings/')) {
      meetingUrl = '';
    }

    // 1. Extract or synthesize video parts
    List<Map<String, dynamic>> videoParts = [];
    if (lesson['videoParts'] is List &&
        (lesson['videoParts'] as List).isNotEmpty) {
      for (var vp in lesson['videoParts']) {
        if (vp is Map) {
          final unnested = (vp['_doc'] is Map)
              ? (Map<String, dynamic>.from(vp['_doc'] as Map)..addAll(Map<String, dynamic>.from(vp)))
              : Map<String, dynamic>.from(vp);
          final s3Key = (unnested['s3Key'] ?? unnested['key'])?.toString().trim();
          final rawUrl = (unnested['url'] ??
                  unnested['secure_url'] ??
                  unnested['secureUrl'] ??
                  unnested['videoUrl'] ??
                  unnested['fileUrl'] ??
                  unnested['path'] ??
                  '')
              .toString();
          final url = rawUrl.isNotEmpty ? rawUrl : (s3Key ?? '');
          unnested['url'] = url;
          if (s3Key != null && s3Key.isNotEmpty) {
            unnested['s3Key'] = s3Key;
            unnested['storageProvider'] = 's3';
          }
          videoParts.add(unnested);
        } else if (vp is String && vp.isNotEmpty) {
          videoParts.add({
            'title': vp,
            'subtitle': 'Video Part',
            'url': mediaUrlOrPath.isNotEmpty ? mediaUrlOrPath : vp,
          });
        }
      }
    }
    if (videoParts.isEmpty &&
        (isVideoOrLive ||
            (lesson['s3Key'] != null && lesson['s3Key'].toString().isNotEmpty) ||
            (lesson['videoS3Key'] != null && lesson['videoS3Key'].toString().isNotEmpty))) {
      final s3Key = (lesson['s3Key'] ?? lesson['videoS3Key'])?.toString().trim() ??
          (DocumentViewerUtils.extractS3VideoKey(mediaUrlOrPath) ??
              DocumentViewerUtils.extractS3VideoKey(fileOrLink));
      final url = mediaUrlOrPath.isNotEmpty
          ? mediaUrlOrPath
          : (fileOrLink.isNotEmpty ? fileOrLink : (s3Key ?? ''));
      if (url.isNotEmpty || (s3Key != null && s3Key.isNotEmpty)) {
        videoParts.add({
          'title': lessonTitle.isNotEmpty ? lessonTitle : 'Part 1: Main Video',
          'subtitle': durationOrPages.isNotEmpty
              ? durationOrPages
              : 'Full Video Content',
          'url': url,
          if (s3Key != null && s3Key.isNotEmpty) 's3Key': s3Key,
          if (s3Key != null && s3Key.isNotEmpty) 'storageProvider': 's3',
        });
      }
    }

    String getCanonicalKey(Map? item, String url) {
      final id = item == null
          ? ''
          : (item['_id'] ??
                    item['id'] ??
                    item['documentId'] ??
                    item['materialId'] ??
                    item['attachmentId'] ??
                    item['fileId'] ??
                    item['public_id'] ??
                    item['publicId'] ??
                    '')
                .toString()
                .trim();
      return id.isNotEmpty ? 'id:$id' : 'url:${url.trim().toLowerCase()}';
    }

    // 2. Extract PDF Notes
    List<Map<String, dynamic>> pdfNotes = [];
    final rawPdfKey =
        lesson['pdfNotes'] ?? lesson['pdfFiles'] ?? lesson['pdfAttachments'];
    if (rawPdfKey is List && rawPdfKey.isNotEmpty) {
      for (var pdf in rawPdfKey) {
        if (pdf is Map) {
          final normalized = Map<String, dynamic>.from(pdf);
          final url =
              (pdf['url'] ??
                      pdf['fileUrl'] ??
                      pdf['documentUrl'] ??
                      pdf['document_url'] ??
                      pdf['secure_url'] ??
                      pdf['secureUrl'] ??
                      pdf['pdfUrl'] ??
                      pdf['path'] ??
                      '')
                  .toString();
          normalized['url'] = url;

          final key = getCanonicalKey(pdf, url);
          final isDuplicate = pdfNotes.any((p) {
            return getCanonicalKey(p, (p['url'] ?? '').toString()) == key;
          });

          if (!isDuplicate) {
            pdfNotes.add(normalized);
          }
        } else if (pdf is String && pdf.isNotEmpty) {
          final isDuplicate = pdfNotes.any(
            (p) => (p['url'] ?? '').toString() == pdf,
          );
          if (!isDuplicate) {
            pdfNotes.add({'name': pdf, 'size': 'PDF Notes', 'url': pdf});
          }
        }
      }
    }

    // 3. Extract Attachments and Assignment files
    List<Map<String, dynamic>> attachments = [];
    if (lesson['attachments'] is List &&
        (lesson['attachments'] as List).isNotEmpty) {
      for (var att in lesson['attachments']) {
        if (att is Map) {
          final normalized = Map<String, dynamic>.from(att);
          final url =
              (att['url'] ??
                      att['fileUrl'] ??
                      att['documentUrl'] ??
                      att['document_url'] ??
                      att['secure_url'] ??
                      att['secureUrl'] ??
                      att['path'] ??
                      '')
                  .toString();
          final publicId = (att['public_id'] ?? att['publicId'] ?? '')
              .toString();
          normalized['url'] = url;
          if (publicId.isNotEmpty) normalized['public_id'] = publicId;

          // Prevent accidental duplicate if exact same URL or public_id exists in pdfNotes
          final isAccidentalPdfDuplicate = pdfNotes.any((p) {
            final pUrl = getDocumentUrl(p);
            final pPublicId = (p['public_id'] ?? p['publicId'] ?? '')
                .toString();
            if (url.isNotEmpty && pUrl.isNotEmpty && url == pUrl) return true;
            if (publicId.isNotEmpty &&
                pPublicId.isNotEmpty &&
                publicId == pPublicId)
              return true;
            return false;
          });

          if (!isAccidentalPdfDuplicate) {
            attachments.add(normalized);
          }
        } else if (att is String && att.isNotEmpty) {
          final isAccidentalPdfDuplicate = pdfNotes.any((p) {
            final pUrl = getDocumentUrl(p);
            return pUrl.isNotEmpty && pUrl == att;
          });
          if (!isAccidentalPdfDuplicate) {
            attachments.add({'name': att, 'size': 'Document File', 'url': att});
          }
        }
      }
    }

    final rawAssKey =
        lesson['assignmentFiles'] ??
        lesson['assignments'] ??
        lesson['taskFiles'];
    if (rawAssKey is List && rawAssKey.isNotEmpty) {
      for (var asgn in rawAssKey) {
        if (asgn is Map) {
          final normalized = Map<String, dynamic>.from(asgn);
          final url =
              (asgn['url'] ??
                      asgn['fileUrl'] ??
                      asgn['documentUrl'] ??
                      asgn['document_url'] ??
                      asgn['secure_url'] ??
                      asgn['secureUrl'] ??
                      asgn['path'] ??
                      '')
                  .toString();
          final publicId = (asgn['public_id'] ?? asgn['publicId'] ?? '')
              .toString();
          normalized['url'] = url;
          if (publicId.isNotEmpty) normalized['public_id'] = publicId;

          final isDuplicateInPdf = pdfNotes.any((p) {
            final pUrl = getDocumentUrl(p);
            final pPublicId = (p['public_id'] ?? p['publicId'] ?? '')
                .toString();
            if (url.isNotEmpty && pUrl.isNotEmpty && url == pUrl) return true;
            if (publicId.isNotEmpty &&
                pPublicId.isNotEmpty &&
                publicId == pPublicId)
              return true;
            return false;
          });

          final isAlreadyInAttachments = attachments.any((a) {
            final aUrl = getDocumentUrl(a);
            final aPublicId = (a['public_id'] ?? a['publicId'] ?? '')
                .toString();
            if (url.isNotEmpty && aUrl.isNotEmpty && url == aUrl) return true;
            if (publicId.isNotEmpty &&
                aPublicId.isNotEmpty &&
                publicId == aPublicId)
              return true;
            return false;
          });

          if (!isDuplicateInPdf && !isAlreadyInAttachments) {
            attachments.add(normalized);
          }
        } else if (asgn is String && asgn.isNotEmpty) {
          if (!attachments.any((a) => a['url'] == asgn)) {
            attachments.add({
              'name': asgn,
              'size': 'Assignment Task',
              'url': asgn,
            });
          }
        }
      }
    }

    // Synthesize fallback notes if pure document lesson has no explicit files
    if (pdfNotes.isEmpty &&
        attachments.isEmpty &&
        !isVideoOrLive &&
        meetingUrl.isEmpty) {
      final fileName = fileOrLink.isNotEmpty
          ? fileOrLink
          : (mediaUrlOrPath.isNotEmpty
                ? mediaUrlOrPath
                : '${lessonTitle}_Notes.pdf');
      if (fileName.isNotEmpty) {
        pdfNotes.add({
          'name': fileName,
          'size': durationOrPages.isNotEmpty ? durationOrPages : 'PDF Document',
          'url': mediaUrlOrPath.isNotEmpty ? mediaUrlOrPath : fileOrLink,
        });
      }
    }

    final bool hasAnyContent =
        meetingUrl.isNotEmpty ||
        videoParts.isNotEmpty ||
        pdfNotes.isNotEmpty ||
        attachments.isNotEmpty;

    if (!hasAnyContent) {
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
            const Icon(
              Icons.info_outline_rounded,
              size: 16,
              color: AppColors.textMuted,
            ),
            const SizedBox(width: 8),
            Text(
              'No video parts, notes, or attachments uploaded yet.',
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
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── SECTION 1: LIVE CLASS / MEETING LINK ──────────────────────────
          if (meetingUrl.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Icon(
                      Icons.sensors_rounded,
                      size: 18,
                      color: Color(0xFF10B981),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Live Class Meeting Link',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12.5,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          meetingUrl,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.primary,
                            decoration: TextDecoration.underline,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton.icon(
                    onPressed: () async {
                      final uri = Uri.tryParse(meetingUrl);
                      if (uri != null && await canLaunchUrl(uri)) {
                        await launchUrl(
                          uri,
                          mode: LaunchMode.externalApplication,
                        );
                      } else {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Could not launch meeting link'),
                            ),
                          );
                        }
                      }
                    },
                    icon: const Icon(
                      Icons.open_in_new_rounded,
                      size: 15,
                      color: AppColors.primary,
                    ),
                    label: const Text(
                      'Open Link',
                      style: TextStyle(
                        color: AppColors.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      backgroundColor: AppColors.primary.withValues(
                        alpha: 0.08,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6),
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          // ── SECTION 2: RECORDED VIDEO PARTS ───────────────────────────────
          if (videoParts.isNotEmpty) ...[
            Row(
              children: [
                const Icon(
                  Icons.play_circle_fill_rounded,
                  size: 16,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 6),
                Text(
                  'Recorded Video Parts (${videoParts.length})',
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
              itemCount: videoParts.length,
              separatorBuilder: (context, idx) => const SizedBox(height: 6),
              itemBuilder: (context, idx) {
                final vp = videoParts[idx];
                final videoModel = VideoPartModel.fromJson(vp);
                final titleStr =
                    videoModel.title;
                final subStr = videoModel.displaySubtitle;
                final _ =
                    (vp['subtitle'] ??
                            vp['duration'] ??
                            vp['category'] ??
                            'HD Video Content')
                        .toString();
                final urlStr = videoModel.url;
                final _ =
                    (vp['url'] ?? vp['path'] ?? vp['mediaUrlOrPath'] ?? '')
                        .toString();

                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final isNarrow = constraints.maxWidth < 450;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.play_circle_fill_rounded,
                                size: 18,
                                color: AppColors.primary,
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
                                    ),
                                    if (subStr.isNotEmpty)
                                      Text(
                                        subStr,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: AppColors.textMuted,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              if (!isNarrow) ...[
                                TextButton.icon(
                                  onPressed: () {
                                    final s3Key = (vp['s3Key'] ?? vp['key'])
                                        ?.toString();
                                    final rawTarget = urlStr.isNotEmpty
                                        ? urlStr
                                        : ((s3Key != null && s3Key.isNotEmpty)
                                            ? s3Key
                                            : mediaUrlOrPath);
                                    if (rawTarget.trim().isEmpty) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Video file path is empty or not available',
                                          ),
                                        ),
                                      );
                                      return;
                                    }
                                    VideoPlayerModal.show(
                                      context,
                                      videoUrl: rawTarget,
                                      s3Key: s3Key,
                                      courseId: widget.course.id,
                                      title: titleStr,
                                    );
                                  },
                                  icon: const Icon(
                                    Icons.play_arrow_rounded,
                                    size: 16,
                                    color: AppColors.primary,
                                  ),
                                  label: const Text(
                                    'Play',
                                    style: TextStyle(
                                      color: AppColors.primary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                TextButton.icon(
                                  onPressed: () async {
                                    final s3Key = (vp['s3Key'] ?? vp['key'])
                                        ?.toString();
                                    String downloadUrl = urlStr;
                                    if (s3Key != null && s3Key.isNotEmpty) {
                                      try {
                                        downloadUrl = await CourseApiService()
                                            .getS3MediaAccessUrl(
                                          s3Key,
                                          courseId: widget.course.id,
                                        );
                                      } catch (e) {
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                'Failed to authorize download: $e',
                                              ),
                                              backgroundColor:
                                                  Colors.redAccent,
                                            ),
                                          );
                                        }
                                        return;
                                      }
                                    }
                                    if (downloadUrl.trim().isEmpty) {
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'No download URL available',
                                            ),
                                          ),
                                        );
                                      }
                                      return;
                                    }
                                    final fileName = titleStr.endsWith('.mp4')
                                        ? titleStr
                                        : '$titleStr.mp4';
                                    if (context.mounted) {
                                      await DocumentViewerUtils.downloadFile(
                                        context,
                                        downloadUrl,
                                        fileName: fileName,
                                        title: titleStr,
                                      );
                                    }
                                  },
                                  icon: const Icon(
                                    Icons.download_rounded,
                                    size: 15,
                                    color: AppColors.textSecondary,
                                  ),
                                  label: const Text(
                                    'Download',
                                    style: TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          if (isNarrow) ...[
                            const SizedBox(height: 8),
                            Wrap(
                              alignment: WrapAlignment.end,
                              children: [
                                TextButton.icon(
                                  onPressed: () {
                                    final s3Key = (vp['s3Key'] ?? vp['key'])
                                        ?.toString();
                                    final rawTarget = urlStr.isNotEmpty
                                        ? urlStr
                                        : ((s3Key != null && s3Key.isNotEmpty)
                                            ? s3Key
                                            : mediaUrlOrPath);
                                    if (rawTarget.trim().isEmpty) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Video file path is empty or not available',
                                          ),
                                        ),
                                      );
                                      return;
                                    }
                                    VideoPlayerModal.show(
                                      context,
                                      videoUrl: rawTarget,
                                      s3Key: s3Key,
                                      courseId: widget.course.id,
                                      title: titleStr,
                                    );
                                  },
                                  icon: const Icon(
                                    Icons.play_arrow_rounded,
                                    size: 16,
                                    color: AppColors.primary,
                                  ),
                                  label: const Text(
                                    'Play',
                                    style: TextStyle(
                                      color: AppColors.primary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                TextButton.icon(
                                  onPressed: () async {
                                    final s3Key = (vp['s3Key'] ?? vp['key'])
                                        ?.toString();
                                    String downloadUrl = urlStr;
                                    if (s3Key != null && s3Key.isNotEmpty) {
                                      try {
                                        downloadUrl = await CourseApiService()
                                            .getS3MediaAccessUrl(
                                          s3Key,
                                          courseId: widget.course.id,
                                        );
                                      } catch (e) {
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                'Failed to authorize download: $e',
                                              ),
                                              backgroundColor:
                                                  Colors.redAccent,
                                            ),
                                          );
                                        }
                                        return;
                                      }
                                    }
                                    if (downloadUrl.trim().isEmpty) {
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'No download URL available',
                                            ),
                                          ),
                                        );
                                      }
                                      return;
                                    }
                                    final fileName = titleStr.endsWith('.mp4')
                                        ? titleStr
                                        : '$titleStr.mp4';
                                    if (context.mounted) {
                                      await DocumentViewerUtils.downloadFile(
                                        context,
                                        downloadUrl,
                                        fileName: fileName,
                                        title: titleStr,
                                      );
                                    }
                                  },
                                  icon: const Icon(
                                    Icons.download_rounded,
                                    size: 15,
                                    color: AppColors.textSecondary,
                                  ),
                                  label: const Text(
                                    'Download',
                                    style: TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
          ],

          // ── SECTION 3: PDF NOTES ──────────────────────────────────────────
          if (pdfNotes.isNotEmpty) ...[
            Row(
              children: [
                const Icon(
                  Icons.picture_as_pdf_rounded,
                  size: 16,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 6),
                Text(
                  'PDF Notes (${pdfNotes.length})',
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
              itemCount: pdfNotes.length,
              separatorBuilder: (context, idx) => const SizedBox(height: 6),
              itemBuilder: (context, idx) {
                final pdf = pdfNotes[idx];
                final pdfModel = PdfNoteModel.fromJson(pdf);
                final titleStr =
                    (pdf['name'] ??
                            pdf['title'] ??
                            (pdfModel.name.isNotEmpty
                                ? pdfModel.name
                                : 'Notes ${idx + 1}'))
                        .toString();
                final subStr = formatResourceSize(
                  pdf['size'] ??
                      pdf['fileSize'] ??
                      pdf['bytes'] ??
                      pdf['subtitle'],
                  fallback: 'PDF Document',
                );
                // Priority: secure_url → secureUrl → url → path
                final urlStr = getDocumentUrl(pdf);
                final downloadUrl = getDocumentDownloadUrl(pdf);
                final resType =
                    (pdf['resource_type'] ?? pdf['resourceType'] ?? 'raw')
                        .toString();
                final mimeType =
                    (pdf['mimetype'] ??
                            pdf['mimeType'] ??
                            pdf['mime_type'] ??
                            '')
                        .toString();
                final publicId = (pdf['public_id'] ?? pdf['publicId'] ?? '')
                    .toString();

                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final isNarrow = constraints.maxWidth < 450;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.picture_as_pdf_rounded,
                                size: 18,
                                color: AppColors.primary,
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
                                    ),
                                    if (subStr.isNotEmpty)
                                      Text(
                                        subStr,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: AppColors.textMuted,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              if (!isNarrow) ...[
                                TextButton.icon(
                                  onPressed: () {
                                    final rawTarget = urlStr.isNotEmpty
                                        ? urlStr
                                        : mediaUrlOrPath;
                                    final fullPdfUrl = getSafeFileUrl(
                                      rawTarget,
                                    );
                                    if (fullPdfUrl.trim().isEmpty) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'PDF file path is empty or not available',
                                          ),
                                        ),
                                      );
                                      return;
                                    }
                                    PDFPreviewScreen.show(
                                      context,
                                      pdfUrl: fullPdfUrl,
                                      title: titleStr,
                                      mimeType: mimeType,
                                      resourceType: resType,
                                      publicId: publicId,
                                      downloadUrl: downloadUrl,
                                    );
                                  },
                                  icon: const Icon(
                                    Icons.visibility_rounded,
                                    size: 16,
                                    color: AppColors.primary,
                                  ),
                                  label: const Text(
                                    'Preview',
                                    style: TextStyle(
                                      color: AppColors.primary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                TextButton.icon(
                                  onPressed: () {
                                    final rawTarget = urlStr.isNotEmpty
                                        ? urlStr
                                        : mediaUrlOrPath;
                                    final resolvedUrl =
                                        DocumentViewerUtils.getFileUrl(
                                          rawTarget,
                                        );
                                    final targetDownloadUrl =
                                        downloadUrl.isNotEmpty
                                        ? downloadUrl
                                        : getDownloadUrl(resolvedUrl);
                                    DocumentViewerUtils.downloadFile(
                                      context,
                                      targetDownloadUrl,
                                      fileName: titleStr,
                                      title: titleStr,
                                    );
                                  },
                                  icon: const Icon(
                                    Icons.download_rounded,
                                    size: 16,
                                    color: AppColors.primary,
                                  ),
                                  label: const Text(
                                    'Download',
                                    style: TextStyle(
                                      color: AppColors.primary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          if (isNarrow) ...[
                            const SizedBox(height: 8),
                            Wrap(
                              alignment: WrapAlignment.end,
                              spacing: 8,
                              children: [
                                TextButton.icon(
                                  onPressed: () {
                                    final rawTarget = urlStr.isNotEmpty
                                        ? urlStr
                                        : mediaUrlOrPath;
                                    final fullPdfUrl = getSafeFileUrl(
                                      rawTarget,
                                    );
                                    if (fullPdfUrl.trim().isEmpty) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'PDF file path is empty or not available',
                                          ),
                                        ),
                                      );
                                      return;
                                    }
                                    PDFPreviewScreen.show(
                                      context,
                                      pdfUrl: fullPdfUrl,
                                      title: titleStr,
                                      mimeType: mimeType,
                                      resourceType: resType,
                                      publicId: publicId,
                                      downloadUrl: downloadUrl,
                                    );
                                  },
                                  icon: const Icon(
                                    Icons.visibility_rounded,
                                    size: 16,
                                    color: AppColors.primary,
                                  ),
                                  label: const Text(
                                    'Preview',
                                    style: TextStyle(
                                      color: AppColors.primary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed: () {
                                    final rawTarget = urlStr.isNotEmpty
                                        ? urlStr
                                        : mediaUrlOrPath;
                                    final resolvedUrl =
                                        DocumentViewerUtils.getFileUrl(
                                          rawTarget,
                                        );
                                    final targetDownloadUrl =
                                        downloadUrl.isNotEmpty
                                        ? downloadUrl
                                        : getDownloadUrl(resolvedUrl);
                                    DocumentViewerUtils.downloadFile(
                                      context,
                                      targetDownloadUrl,
                                      fileName: titleStr,
                                      title: titleStr,
                                    );
                                  },
                                  icon: const Icon(
                                    Icons.download_rounded,
                                    size: 16,
                                    color: AppColors.primary,
                                  ),
                                  label: const Text(
                                    'Download',
                                    style: TextStyle(
                                      color: AppColors.primary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
          ],

          // ── SECTION 4: ATTACHMENTS & ASSIGNMENTS ──────────────────────────
          if (attachments.isNotEmpty) ...[
            Row(
              children: [
                const Icon(
                  Icons.attachment_rounded,
                  size: 16,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 6),
                Text(
                  'Attachments & Resources (${attachments.length})',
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
              itemCount: attachments.length,
              separatorBuilder: (context, idx) => const SizedBox(height: 6),
              itemBuilder: (context, idx) {
                final att = attachments[idx];
                final resourceModel = ResourceModel.fromJson(att);
                final titleStr =
                    (att['name'] ??
                            att['title'] ??
                            (resourceModel.name.isNotEmpty
                                ? resourceModel.name
                                : 'Attachment ${idx + 1}'))
                        .toString();
                final subStr = formatResourceSize(
                  att['size'] ??
                      att['fileSize'] ??
                      att['bytes'] ??
                      att['subtitle'] ??
                      att['category'],
                  fallback: 'Resource Document',
                );
                // Priority: secure_url → secureUrl → url → path
                final urlStr = getDocumentUrl(att);
                final downloadUrl = getDocumentDownloadUrl(att);
                final resType =
                    (att['resource_type'] ?? att['resourceType'] ?? '')
                        .toString();
                final mimeType =
                    (att['mimetype'] ??
                            att['mimeType'] ??
                            att['mime_type'] ??
                            '')
                        .toString();
                final publicId = (att['public_id'] ?? att['publicId'] ?? '')
                    .toString();

                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final isNarrow = constraints.maxWidth < 450;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.insert_drive_file_rounded,
                                size: 18,
                                color: AppColors.primary,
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
                                    ),
                                    if (subStr.isNotEmpty)
                                      Text(
                                        subStr,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: AppColors.textMuted,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              if (!isNarrow) ...[
                                TextButton.icon(
                                  onPressed: () {
                                    final rawTarget = urlStr.isNotEmpty
                                        ? urlStr
                                        : mediaUrlOrPath;
                                    final resolvedUrl = getSafeFileUrl(
                                      rawTarget,
                                    );
                                    if (resolvedUrl.trim().isEmpty) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Assignment file URL is empty or not available',
                                          ),
                                        ),
                                      );
                                      return;
                                    }
                                    final isPdf =
                                        resolvedUrl.toLowerCase().contains(
                                          '.pdf',
                                        ) ||
                                        titleStr.toLowerCase().contains(
                                          '.pdf',
                                        ) ||
                                        mimeType.contains('pdf');
                                    if (isPdf) {
                                      PDFPreviewScreen.show(
                                        context,
                                        pdfUrl: resolvedUrl,
                                        title: titleStr,
                                        mimeType: mimeType,
                                        resourceType: resType,
                                        publicId: publicId,
                                        downloadUrl: downloadUrl,
                                      );
                                    } else {
                                      DocumentViewerUtils.launchDocumentUrl(
                                        context,
                                        resolvedUrl,
                                        title: titleStr,
                                      );
                                    }
                                  },
                                  icon: const Icon(
                                    Icons.visibility_rounded,
                                    size: 16,
                                    color: AppColors.primary,
                                  ),
                                  label: const Text(
                                    'Preview',
                                    style: TextStyle(
                                      color: AppColors.primary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                TextButton.icon(
                                  onPressed: () {
                                    final rawTarget = urlStr.isNotEmpty
                                        ? urlStr
                                        : mediaUrlOrPath;
                                    final resolvedUrl =
                                        DocumentViewerUtils.getFileUrl(
                                          rawTarget,
                                        );
                                    final targetDownloadUrl =
                                        downloadUrl.isNotEmpty
                                        ? downloadUrl
                                        : getDownloadUrl(resolvedUrl);
                                    DocumentViewerUtils.downloadFile(
                                      context,
                                      targetDownloadUrl,
                                      fileName: titleStr,
                                      title: titleStr,
                                    );
                                  },
                                  icon: const Icon(
                                    Icons.download_rounded,
                                    size: 16,
                                    color: AppColors.primary,
                                  ),
                                  label: const Text(
                                    'Download',
                                    style: TextStyle(
                                      color: AppColors.primary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          if (isNarrow) ...[
                            const SizedBox(height: 8),
                            Wrap(
                              alignment: WrapAlignment.end,
                              spacing: 8,
                              children: [
                                TextButton.icon(
                                  onPressed: () {
                                    final rawTarget = urlStr.isNotEmpty
                                        ? urlStr
                                        : mediaUrlOrPath;
                                    final resolvedUrl = getSafeFileUrl(
                                      rawTarget,
                                    );
                                    if (resolvedUrl.trim().isEmpty) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Assignment file URL is empty or not available',
                                          ),
                                        ),
                                      );
                                      return;
                                    }
                                    final isPdf =
                                        resolvedUrl.toLowerCase().contains(
                                          '.pdf',
                                        ) ||
                                        titleStr.toLowerCase().contains(
                                          '.pdf',
                                        ) ||
                                        mimeType.contains('pdf');
                                    if (isPdf) {
                                      PDFPreviewScreen.show(
                                        context,
                                        pdfUrl: resolvedUrl,
                                        title: titleStr,
                                        mimeType: mimeType,
                                        resourceType: resType,
                                        publicId: publicId,
                                        downloadUrl: downloadUrl,
                                      );
                                    } else {
                                      DocumentViewerUtils.launchDocumentUrl(
                                        context,
                                        resolvedUrl,
                                        title: titleStr,
                                      );
                                    }
                                  },
                                  icon: const Icon(
                                    Icons.visibility_rounded,
                                    size: 16,
                                    color: AppColors.primary,
                                  ),
                                  label: const Text(
                                    'Preview',
                                    style: TextStyle(
                                      color: AppColors.primary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed: () {
                                    final rawTarget = urlStr.isNotEmpty
                                        ? urlStr
                                        : mediaUrlOrPath;
                                    final resolvedUrl =
                                        DocumentViewerUtils.getFileUrl(
                                          rawTarget,
                                        );
                                    final targetDownloadUrl =
                                        downloadUrl.isNotEmpty
                                        ? downloadUrl
                                        : getDownloadUrl(resolvedUrl);
                                    DocumentViewerUtils.downloadFile(
                                      context,
                                      targetDownloadUrl,
                                      fileName: titleStr,
                                      title: titleStr,
                                    );
                                  },
                                  icon: const Icon(
                                    Icons.download_rounded,
                                    size: 16,
                                    color: AppColors.primary,
                                  ),
                                  label: const Text(
                                    'Download',
                                    style: TextStyle(
                                      color: AppColors.primary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  // Right Sidebar: Course Details Side Panel (Demo Video, Progress, Version History, Quick Actions, Course Code)
  Widget _buildVersionHistorySidebar() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. DEMO VIDEO SECTION (Course-Specific)
        _buildDemoVideoSection(context),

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
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: const [
                      Icon(
                        Icons.history_rounded,
                        color: AppColors.primary,
                        size: 20,
                      ),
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
                  if (_versionHistory.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${_versionHistory.length} events',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              const Divider(height: 1, color: Color(0xFFF1F5F9)),
              const SizedBox(height: 16),

              if (_versionHistory.isEmpty)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Column(
                      children: const [
                        Icon(
                          Icons.history_toggle_off_rounded,
                          size: 32,
                          color: AppColors.textMuted,
                        ),
                        SizedBox(height: 8),
                        Text(
                          'No recent activity',
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                // Timeline Items
                Column(
                  children: _versionHistory.asMap().entries.map((entry) {
                    final index = entry.key;
                    final item = entry.value;
                    final isLast = index == _versionHistory.length - 1;

                    return IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Column(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: const BoxDecoration(
                                  color: AppColors.primaryLight,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  (item['icon'] as IconData?) ??
                                      Icons.history_rounded,
                                  size: 14,
                                  color: AppColors.primary,
                                ),
                              ),
                              if (!isLast)
                                Expanded(
                                  child: Container(
                                    width: 2,
                                    margin: const EdgeInsets.symmetric(
                                      vertical: 3,
                                    ),
                                    color: const Color(0xFFE2E8F0),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Padding(
                              padding: EdgeInsets.only(bottom: isLast ? 0 : 16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item['action'] as String,
                                    style: AppTextStyles.bodySmall.copyWith(
                                      color: AppColors.textPrimary,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Row(
                                    children: [
                                      Text(
                                        item['time'] as String,
                                        style: AppTextStyles.caption.copyWith(
                                          color: AppColors.textMuted,
                                          fontSize: 11,
                                        ),
                                      ),
                                      if (item['author'] != null) ...[
                                        const SizedBox(width: 6),
                                        Text(
                                          '•  ${item['author']}',
                                          style: AppTextStyles.caption.copyWith(
                                            color: AppColors.textMuted,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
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
                'Course ID: ${widget.course.id.isNotEmpty ? widget.course.id : widget.course.courseId}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // =============================================================================
  // DEMO VIDEO SECTION & ACTION HANDLERS (Course-Specific)
  // =============================================================================

  Widget _buildDemoVideoSection(BuildContext context) {
    if (_isLoadingDemoVideos) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFF1F5F9)),
          boxShadow: AppColors.softShadow,
        ),
        child: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: AppColors.primary,
                ),
              ),
              SizedBox(height: 12),
              Text(
                'Loading demo videos...',
                style: TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_demoVideos.isEmpty || _demoVideoDeleted) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFF1F5F9)),
          boxShadow: AppColors.softShadow,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: AppColors.primaryLight,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.video_library_outlined,
                size: 32,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'No demo video added for this course.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Upload an intro or overview video to give students a preview of this course.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () async {
                  final currentCourseId = widget.course.id.isNotEmpty
                      ? widget.course.id
                      : widget.course.courseId;
                  final created = await AddDemoVideoDialog.show(
                    context,
                    courseId: currentCourseId,
                  );
                  if (created == true) {
                    await _fetchCourseDemoVideos();
                  }
                },
                icon: const Icon(Icons.add_circle_outline_rounded, size: 16),
                label: const Text('Add Demo Video'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F172A),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    // Multiple demo videos support (Requirement 12, 21)
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_demoVideos.length > 1) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Demo Videos (${_demoVideos.length})',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                TextButton.icon(
                  onPressed: () async {
                    final currentCourseId = widget.course.id.isNotEmpty
                        ? widget.course.id
                        : widget.course.courseId;
                    final created = await AddDemoVideoDialog.show(
                      context,
                      courseId: currentCourseId,
                    );
                    if (created == true) {
                      await _fetchCourseDemoVideos();
                    }
                  },
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Add Another'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
          ),
        ],
        ..._demoVideos.asMap().entries.map((entry) {
          final int index = entry.key;
          final DemoVideo demo = entry.value;
          return Padding(
            padding: EdgeInsets.only(
              bottom: index < _demoVideos.length - 1 ? 16 : 0,
            ),
            child: _buildSingleDemoVideoCard(context, demo),
          );
        }),
      ],
    );
  }

  Widget _buildDemoVideoPlaceholder() {
    return Container(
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
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.5),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.play_arrow_rounded,
            size: 32,
            color: Colors.white,
          ),
        ),
      ),
    );
  }

  Widget _buildSingleDemoVideoCard(BuildContext context, DemoVideo demo) {
    final thumbUrl = demo.effectiveThumbnailUrl;

    return Container(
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
          GestureDetector(
            onTap: () {
              if (demo.videoUrl.isNotEmpty) {
                VideoPlayerModal.show(
                  context,
                  videoUrl: demo.resolvedVideoUrl,
                  title: demo.title,
                );
              }
            },
            child: SizedBox(
              height: 140,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                alignment: Alignment.center,
                children: [
                  if (thumbUrl != null && thumbUrl.isNotEmpty) ...[
                    Positioned.fill(
                      child: Image.network(
                        thumbUrl,
                        fit: BoxFit.cover,
                        loadingBuilder: (context, child, loadingProgress) {
                          if (loadingProgress == null) {
                            return child;
                          }
                          return Container(
                            color: const Color(0xFF0F172A),
                            child: Center(
                              child: SizedBox(
                                width: 28,
                                height: 28,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  value:
                                      loadingProgress.expectedTotalBytes != null
                                      ? loadingProgress.cumulativeBytesLoaded /
                                            loadingProgress.expectedTotalBytes!
                                      : null,
                                  color: Colors.white70,
                                ),
                              ),
                            ),
                          );
                        },
                        errorBuilder: (context, error, stackTrace) {
                          debugPrint('[DemoThumbnail] URL: $thumbUrl');
                          debugPrint('[DemoThumbnail] ERROR: $error');
                          debugPrint('[DemoThumbnail] Title: ${demo.title}');
                          return _buildDemoVideoPlaceholder();
                        },
                      ),
                    ),
                    Center(
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.5),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.play_arrow_rounded,
                          size: 32,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ] else ...[
                    _buildDemoVideoPlaceholder(),
                  ],
                  if (demo.duration != null && demo.duration!.isNotEmpty)
                    Positioned(
                      bottom: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.75),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          demo.duration!,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  demo.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (demo.description.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    demo.description,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      if (demo.videoUrl.isNotEmpty) {
                        VideoPlayerModal.show(
                          context,
                          videoUrl: demo.resolvedVideoUrl,
                          title: demo.title,
                        );
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'No video URL available for preview.',
                            ),
                            duration: Duration(seconds: 2),
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.play_arrow_rounded, size: 18),
                    label: const Text('Preview Demo'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      side: const BorderSide(color: AppColors.primary),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _handleEditDemoVideo(context, demo),
                        icon: const Icon(Icons.edit_outlined, size: 16),
                        label: const Text('Edit'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF1E293B),
                          side: const BorderSide(color: Color(0xFFCBD5E1)),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _handleDeleteDemoVideo(context, demo),
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 16,
                        ),
                        label: const Text('Delete'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.redAccent,
                          side: const BorderSide(color: Colors.redAccent),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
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

  void _handleEditDemoVideo(BuildContext context, DemoVideo demo) {
    if (demo.id.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Demo video ID is missing. Please reload and try again.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final currentCourseId = widget.course.id.isNotEmpty
        ? widget.course.id
        : widget.course.courseId;

    EditDemoVideoDialog.show(
      context,
      demoVideoId: demo.id,
      courseId: currentCourseId,
      initialTitle: demo.title,
      initialDescription: demo.description,
      initialDuration: demo.duration,
      initialVideoUrl: demo.videoUrl,
      initialThumbnailUrl: demo.thumbnailUrl,
      initialThumbnail: demo.thumbnail,
      onSuccess: () async {
        await _fetchCourseDemoVideos();
      },
    );
  }

  Future<void> _handleDeleteDemoVideo(
    BuildContext context,
    DemoVideo demo,
  ) async {
    if (_isDemoVideoDeleting) return;

    if (demo.id.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Demo video ID is missing. Please reload and try again.',
          ),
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
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text(
            'Delete Demo Video',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Color(0xFFEF4444),
            ),
          ),
          content: Text(
            'Are you sure you want to delete "${demo.title}"?',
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
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text(
                'Delete',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isDemoVideoDeleting = true);

    try {
      await DemoVideoApiService().deleteDemoVideo(demo.id);

      if (mounted) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Demo video deleted successfully!'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
            duration: Duration(seconds: 3),
          ),
        );
        await _fetchCourseDemoVideos();
      }
    } catch (e) {
      debugPrint('Error deleting demo video: $e');
      if (mounted) {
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
    } finally {
      if (mounted) {
        setState(() => _isDemoVideoDeleting = false);
      }
    }
  }

  // Preview Handler: Opens primary PDF, video, or attachment directly
  void _previewLessonContent(
    BuildContext context,
    Map<String, dynamic> lesson,
  ) {
    final lessonTitle = (lesson['title'] ?? lesson['lessonTitle'] ?? 'Lesson')
        .toString();

    // 1. Direct document / media URL on the lesson
    final directDocUrl = getDocumentUrl(lesson);
    final directMediaUrl =
        (lesson['mediaUrlOrPath'] ??
                lesson['mediaUrl'] ??
                lesson['fileUrl'] ??
                lesson['documentUrl'] ??
                lesson['document_url'] ??
                lesson['url'] ??
                lesson['videoUrl'] ??
                '')
            .toString()
            .trim();
    final primaryUrl = directDocUrl.isNotEmpty
        ? directDocUrl
        : directMediaUrl;

    if (primaryUrl.isNotEmpty) {
      final safeUrl = getSafeFileUrl(primaryUrl);
      final isPdf =
          safeUrl.toLowerCase().contains('.pdf') ||
          (lesson['mimeType'] ?? lesson['mimetype'] ?? '').toString().contains(
            'pdf',
          );
      final isVideo =
          safeUrl.toLowerCase().contains('.mp4') ||
          safeUrl.toLowerCase().contains('.m3u8') ||
          safeUrl.toLowerCase().contains('.webm') ||
          (lesson['type'] ?? lesson['lessonType'] ?? '')
              .toString()
              .toLowerCase()
              .contains('video');

      if (isPdf) {
        PDFPreviewScreen.show(
          context,
          pdfUrl: safeUrl,
          title: lessonTitle,
          mimeType: (lesson['mimeType'] ?? lesson['mimetype'] ?? '').toString(),
          resourceType:
              (lesson['resource_type'] ?? lesson['resourceType'] ?? 'raw')
                  .toString(),
          publicId: (lesson['public_id'] ?? lesson['publicId'] ?? '')
              .toString(),
        );
        return;
      }
      if (isVideo) {
        VideoPlayerModal.show(
          context,
          videoUrl: primaryUrl,
          s3Key: (lesson['videoS3Key'] ?? lesson['s3Key'])?.toString(),
          courseId: widget.course.id,
          title: lessonTitle,
        );
        return;
      }
      DocumentViewerUtils.launchDocumentUrl(
        context,
        safeUrl,
        title: lessonTitle,
      );
      return;
    }

    // 2. Check PDF Notes
    final rawPdfList =
        lesson['pdfNotes'] ?? lesson['pdfFiles'] ?? lesson['pdfAttachments'];
    if (rawPdfList is List && rawPdfList.isNotEmpty) {
      final firstPdf = rawPdfList.first;
      final pdfUrl = getDocumentUrl(firstPdf);
      if (pdfUrl.isNotEmpty) {
        final title =
            (firstPdf is Map ? (firstPdf['name'] ?? firstPdf['title']) : null)
                ?.toString() ??
            '$lessonTitle - Notes';
        PDFPreviewScreen.show(
          context,
          pdfUrl: getSafeFileUrl(pdfUrl),
          title: title,
          mimeType:
              (firstPdf is Map
                      ? (firstPdf['mimetype'] ?? firstPdf['mimeType'])
                      : null)
                  ?.toString() ??
              '',
          resourceType:
              (firstPdf is Map
                      ? (firstPdf['resource_type'] ?? firstPdf['resourceType'])
                      : null)
                  ?.toString() ??
              'raw',
          publicId:
              (firstPdf is Map
                      ? (firstPdf['public_id'] ?? firstPdf['publicId'])
                      : null)
                  ?.toString() ??
              '',
        );
        return;
      }
    }

    // 3. Check Attachments
    if (lesson['attachments'] is List &&
        (lesson['attachments'] as List).isNotEmpty) {
      final firstAtt = (lesson['attachments'] as List).first;
      final attUrl = getDocumentUrl(firstAtt);
      if (attUrl.isNotEmpty) {
        final title =
            (firstAtt is Map ? (firstAtt['name'] ?? firstAtt['title']) : null)
                ?.toString() ??
            '$lessonTitle - Attachment';
        final isPdf =
            attUrl.toLowerCase().contains('.pdf') ||
            (firstAtt is Map &&
                (firstAtt['mimeType'] ?? firstAtt['mimetype'] ?? '')
                    .toString()
                    .contains('pdf'));
        if (isPdf) {
          PDFPreviewScreen.show(
            context,
            pdfUrl: getSafeFileUrl(attUrl),
            title: title,
            mimeType:
                (firstAtt is Map
                        ? (firstAtt['mimetype'] ?? firstAtt['mimeType'])
                        : null)
                    ?.toString() ??
                '',
            resourceType:
                (firstAtt is Map
                        ? (firstAtt['resource_type'] ??
                              firstAtt['resourceType'])
                        : null)
                    ?.toString() ??
                'raw',
            publicId:
                (firstAtt is Map
                        ? (firstAtt['public_id'] ?? firstAtt['publicId'])
                        : null)
                    ?.toString() ??
                '',
          );
        } else {
          DocumentViewerUtils.launchDocumentUrl(
            context,
            getSafeFileUrl(attUrl),
            title: title,
          );
        }
        return;
      }
    }

    // 3b. Check Assignment / Task Files
    final rawAssList =
        lesson['assignmentFiles'] ??
        lesson['assignments'] ??
        lesson['taskFiles'];
    if (rawAssList is List && rawAssList.isNotEmpty) {
      final firstAss = rawAssList.first;
      final assUrl = getDocumentUrl(firstAss);
      if (assUrl.isNotEmpty) {
        final title =
            (firstAss is Map ? (firstAss['name'] ?? firstAss['title']) : null)
                ?.toString() ??
            '$lessonTitle - Assignment';
        final isPdf =
            assUrl.toLowerCase().contains('.pdf') ||
            (firstAss is Map &&
                (firstAss['mimeType'] ?? firstAss['mimetype'] ?? '')
                    .toString()
                    .contains('pdf'));
        if (isPdf) {
          PDFPreviewScreen.show(
            context,
            pdfUrl: getSafeFileUrl(assUrl),
            title: title,
            mimeType:
                (firstAss is Map
                        ? (firstAss['mimetype'] ?? firstAss['mimeType'])
                        : null)
                    ?.toString() ??
                '',
            resourceType:
                (firstAss is Map
                        ? (firstAss['resource_type'] ??
                              firstAss['resourceType'])
                        : null)
                    ?.toString() ??
                'raw',
            publicId:
                (firstAss is Map
                        ? (firstAss['public_id'] ?? firstAss['publicId'])
                        : null)
                    ?.toString() ??
                '',
          );
        } else {
          DocumentViewerUtils.launchDocumentUrl(
            context,
            getSafeFileUrl(assUrl),
            title: title,
          );
        }
        return;
      }
    }

    // 4. Check Video Parts
    if (lesson['videoParts'] is List &&
        (lesson['videoParts'] as List).isNotEmpty) {
      final firstVp = (lesson['videoParts'] as List).first;
      final vpUrl = getDocumentUrl(firstVp);
      final s3Key = firstVp is Map
          ? (firstVp['s3Key'] ?? firstVp['key'])?.toString()
          : null;
      if (vpUrl.isNotEmpty || (s3Key != null && s3Key.isNotEmpty)) {
        final title =
            (firstVp is Map ? firstVp['title'] : null)?.toString() ??
            '$lessonTitle - Video';
        VideoPlayerModal.show(
          context,
          videoUrl: vpUrl.isNotEmpty ? vpUrl : (s3Key ?? ''),
          s3Key: s3Key,
          courseId: widget.course.id,
          title: title,
        );
        return;
      }
    }

    // 5. Check Live Stream Link
    final meetingUrl =
        (lesson['meetingUrl'] ??
                lesson['liveLink'] ??
                lesson['meetingLink'] ??
                '')
            .toString()
            .trim();
    if (meetingUrl.isNotEmpty) {
      DocumentViewerUtils.launchDocumentUrl(
        context,
        meetingUrl,
        title: '$lessonTitle - Live Stream',
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'No previewable media or document found for "$lessonTitle"',
        ),
        backgroundColor: Colors.orangeAccent,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // Unified Action Handler 1: Detailed View Modal
  void _showLessonDetailsModal(
    BuildContext context,
    Map<String, dynamic> lesson,
  ) {
    final List<Map<String, dynamic>> videos = [];
    if (lesson['videoParts'] is List) {
      for (var vp in (lesson['videoParts'] as List)) {
        if (vp is Map<String, dynamic>) {
          final model = VideoPartModel.fromJson(vp);
          videos.add({
            ...vp,
            ...model.toJson(),
            'size': model.formattedSize,
            'formattedSize': model.formattedSize,
            'duration': model.formattedDuration ?? '',
            'subtitle': model.displaySubtitle,
          });
        } else if (vp is Map) {
          final vpMap = Map<String, dynamic>.from(vp);
          final model = VideoPartModel.fromJson(vpMap);
          videos.add({
            ...vpMap,
            ...model.toJson(),
            'size': model.formattedSize,
            'formattedSize': model.formattedSize,
            'duration': model.formattedDuration ?? '',
            'subtitle': model.displaySubtitle,
          });
        }
      }
    }
    final List<Map<String, dynamic>> pdfs = [];
    final rawPdfList =
        lesson['pdfNotes'] ?? lesson['pdfFiles'] ?? lesson['pdfAttachments'];
    if (rawPdfList is List) {
      for (var p in rawPdfList) {
        if (p is Map<String, dynamic>) {
          pdfs.add(p);
        } else if (p is Map) {
          pdfs.add(Map<String, dynamic>.from(p));
        }
      }
    }
    if (lesson['attachments'] is List) {
      for (var a in (lesson['attachments'] as List)) {
        if (a is Map<String, dynamic>) {
          pdfs.add(a);
        } else if (a is Map) {
          pdfs.add(Map<String, dynamic>.from(a));
        }
      }
    }
    final List<Map<String, dynamic>> assignments = [];
    final rawAssList =
        lesson['assignmentFiles'] ??
        lesson['assignments'] ??
        lesson['taskFiles'];
    if (rawAssList is List) {
      for (var af in rawAssList) {
        if (af is Map<String, dynamic>) {
          assignments.add(af);
        } else if (af is Map) {
          assignments.add(Map<String, dynamic>.from(af));
        }
      }
    }

    final docUrl = getDocumentUrl(lesson);
    if (pdfs.isEmpty && docUrl.isNotEmpty) {
      pdfs.add({'title': lesson['title'] ?? 'Document Notes', 'url': docUrl});
    }

    final meetingUrl =
        (lesson['meetingUrl'] ??
                lesson['liveLink'] ??
                lesson['meetingLink'] ??
                '')
            .toString();

    UnifiedLessonActionModal.showViewModal(
      context: context,
      title: lesson['title']?.toString() ?? 'Lesson Title',
      type: lesson['type']?.toString() ?? 'Recorded Video',
      duration: lesson['duration']?.toString() ?? '45 mins',
      status: lesson['status']?.toString() ?? 'Published',
      isLocked: lesson['isLocked'] == true,
      description: lesson['description']?.toString(),
      meetingUrl: meetingUrl.isNotEmpty ? meetingUrl : null,
      videos: videos,
      pdfs: pdfs,
      assignments: assignments,
      courseId: widget.course.id,
      onEditPressed: () => _showEditLessonDialog(context, lesson),
      onDeletePressed: () =>
          _showDeleteLessonConfirmationDialog(context, lesson),
    );
  }

  // Unified Action Handler 2: Edit Dialog
  void _showEditLessonDialog(
    BuildContext context,
    Map<String, dynamic> lesson,
  ) async {
    final moduleId =
        lesson['moduleId']?.toString() ??
        (_modules.isNotEmpty ? _modules.first['id']?.toString() : '');
    final lessonId = (lesson['id'] ?? lesson['_id'] ?? '').toString();

    // Build attachment items from existing lesson data for prefilling
    final List<LessonAttachmentItem> existingAttachments = [];

    // Video parts
    if (lesson['videoParts'] is List) {
      for (var vp in (lesson['videoParts'] as List)) {
        if (vp is Map) {
          final unnested = (vp['_doc'] is Map)
              ? (Map<String, dynamic>.from(vp['_doc'] as Map)..addAll(Map<String, dynamic>.from(vp)))
              : Map<String, dynamic>.from(vp);
          final name = (unnested['title'] ?? unnested['name'] ?? unnested['fileName'] ?? unnested['url'] ?? 'Video').toString();
          final s3Key = (unnested['s3Key'] ?? unnested['key'])?.toString();
          final secUrl = (unnested['secure_url'] ?? unnested['secureUrl'] ?? unnested['url'])?.toString();
          final pubId = (unnested['public_id'] ?? unnested['publicId'])?.toString();
          final size = int.tryParse((unnested['size'] ?? unnested['fileSize'] ?? unnested['bytes'] ?? 0).toString()) ?? 0;
          final s3Meta = (s3Key != null && s3Key.isNotEmpty)
              ? {
                  'storageProvider': 's3',
                  's3Key': s3Key,
                  if (unnested['fileName'] != null) 'fileName': unnested['fileName'],
                  if (unnested['contentType'] != null) 'contentType': unnested['contentType'],
                  if (size > 0) 'size': size,
                  if (size > 0) 'fileSize': size,
                }
              : null;
          existingAttachments.add(
            LessonAttachmentItem(
              name: name,
              category:
                  'Video Part ${existingAttachments.where((a) => a.category.contains('Video')).length + 1}',
              secureUrl: secUrl,
              publicId: pubId,
              sizeInBytes: size,
              s3Metadata: s3Meta,
              isUploaded: true,
            ),
          );
        } else if (vp is String && vp.isNotEmpty) {
          existingAttachments.add(
            LessonAttachmentItem(
              name: vp,
              category:
                  'Video Part ${existingAttachments.where((a) => a.category.contains('Video')).length + 1}',
              secureUrl: vp,
              sizeInBytes: 0,
              isUploaded: true,
            ),
          );
        }
      }
    }

    // Fallback: If no video parts were found, but lesson has top-level s3Key
    if (existingAttachments.where((a) => a.category.contains('Video')).isEmpty) {
      final lessonS3 =
          (lesson['s3Key'] ?? lesson['videoS3Key'])?.toString().trim();
      if (lessonS3 != null && lessonS3.isNotEmpty) {
        final name = (lesson['title'] ??
                lesson['lessonTitle'] ??
                lesson['name'] ??
                'Part 1: Main Video')
            .toString();
        existingAttachments.add(
          LessonAttachmentItem(
            name: name,
            category: 'Video Part 1',
            s3Metadata: {
              'storageProvider': 's3',
              's3Key': lessonS3,
              'fileName': name,
            },
            isUploaded: true,
            uploadState: VideoUploadState.ready,
          ),
        );
      }
    }

    // PDF notes
    final rawPdfs = lesson['pdfNotes'] ?? lesson['pdfFiles'];
    if (rawPdfs is List) {
      for (var pdf in rawPdfs) {
        if (pdf is Map) {
          final unnested = (pdf['_doc'] is Map)
              ? (Map<String, dynamic>.from(pdf['_doc'] as Map)..addAll(Map<String, dynamic>.from(pdf)))
              : Map<String, dynamic>.from(pdf);
          final name = (unnested['name'] ?? unnested['title'] ?? unnested['url'] ?? 'PDF Notes').toString();
          final s3Key = (unnested['s3Key'] ?? unnested['key'])?.toString();
          final secUrl = (unnested['secure_url'] ?? unnested['secureUrl'] ?? unnested['url'])?.toString();
          final pubId = (unnested['public_id'] ?? unnested['publicId'])?.toString();
          final size = int.tryParse((unnested['size'] ?? unnested['fileSize'] ?? unnested['bytes'] ?? 0).toString()) ?? 0;
          final s3Meta = (s3Key != null && s3Key.isNotEmpty)
              ? {
                  'storageProvider': 's3',
                  's3Key': s3Key,
                  if (unnested['fileName'] != null) 'fileName': unnested['fileName'],
                  if (unnested['contentType'] != null) 'contentType': unnested['contentType'],
                  if (size > 0) 'size': size,
                  if (size > 0) 'fileSize': size,
                }
              : null;
          existingAttachments.add(
            LessonAttachmentItem(
              name: name,
              category: 'PDF Notes',
              secureUrl: secUrl,
              publicId: pubId,
              sizeInBytes: size,
              s3Metadata: s3Meta,
              isUploaded: true,
            ),
          );
        } else if (pdf is String && pdf.isNotEmpty) {
          existingAttachments.add(
            LessonAttachmentItem(
              name: pdf,
              category: 'PDF Notes',
              secureUrl: pdf,
              sizeInBytes: 0,
              isUploaded: true,
            ),
          );
        }
      }
    }

    // Assignment files
    final rawAssignments = lesson['assignmentFiles'] ?? lesson['assignments'];
    if (rawAssignments is List) {
      for (var asgn in rawAssignments) {
        if (asgn is Map) {
          final unnested = (asgn['_doc'] is Map)
              ? (Map<String, dynamic>.from(asgn['_doc'] as Map)..addAll(Map<String, dynamic>.from(asgn)))
              : Map<String, dynamic>.from(asgn);
          final name = (unnested['name'] ?? unnested['title'] ?? unnested['url'] ?? 'Assignment').toString();
          final s3Key = (unnested['s3Key'] ?? unnested['key'])?.toString();
          final secUrl = (unnested['secure_url'] ?? unnested['secureUrl'] ?? unnested['url'])?.toString();
          final pubId = (unnested['public_id'] ?? unnested['publicId'])?.toString();
          final size = int.tryParse((unnested['size'] ?? unnested['fileSize'] ?? unnested['bytes'] ?? 0).toString()) ?? 0;
          final s3Meta = (s3Key != null && s3Key.isNotEmpty)
              ? {
                  'storageProvider': 's3',
                  's3Key': s3Key,
                  if (unnested['fileName'] != null) 'fileName': unnested['fileName'],
                  if (unnested['contentType'] != null) 'contentType': unnested['contentType'],
                  if (size > 0) 'size': size,
                  if (size > 0) 'fileSize': size,
                }
              : null;
          existingAttachments.add(
            LessonAttachmentItem(
              name: name,
              category: 'Assignment',
              secureUrl: secUrl,
              publicId: pubId,
              sizeInBytes: size,
              s3Metadata: s3Meta,
              isUploaded: true,
            ),
          );
        } else if (asgn is String && asgn.isNotEmpty) {
          existingAttachments.add(
            LessonAttachmentItem(
              name: asgn,
              category: 'Assignment',
              secureUrl: asgn,
              sizeInBytes: 0,
              isUploaded: true,
            ),
          );
        }
      }
    }

    final result = await showDialog(
      context: context,
      builder: (ctx) => AddLessonDialog(
        isEdit: true,
        courseId: widget.course.id,
        courseTitle: widget.course.title,
        initialModuleId: moduleId,
        initialLessonId: lessonId,
        initialLessonTitle: lesson['title']?.toString() ?? '',
        lesson: lesson,
        initialCategory: lesson['type']?.toString() ?? 'Recorded Video',
        initialStatus: lesson['status']?.toString() ?? 'Published',
        initialDurationOrPages:
            (lesson['durationOrPages'] ?? lesson['duration'] ?? '').toString(),
        initialMediaUrl: (lesson['mediaUrlOrPath'] ?? '').toString(),
        initialMeetingUrl:
            (lesson['meetingUrl'] ??
                    lesson['liveLink'] ??
                    lesson['meetingLink'] ??
                    '')
                .toString(),
        initialAttachments: existingAttachments.isNotEmpty
            ? existingAttachments
            : null,
        onUpdate: (data) {
          if (mounted) {
            setState(() {
              if (data['title'] != null) lesson['title'] = data['title'];
              if (data['type'] != null) lesson['type'] = data['type'];
              if (data['durationOrPages'] != null) {
                lesson['duration'] = data['durationOrPages'];
                lesson['durationOrPages'] = data['durationOrPages'];
              }
              if (data['description'] != null) {
                lesson['description'] = data['description'];
              }
              if (data['meetingUrl'] != null) {
                lesson['meetingUrl'] = data['meetingUrl'];
              }
              if (data['videoParts'] != null) {
                lesson['videoParts'] = data['videoParts'];
              }
              if (data['s3Key'] != null) {
                lesson['s3Key'] = data['s3Key'];
                lesson['videoS3Key'] = data['s3Key'];
              }
              if (data['storageProvider'] != null) {
                lesson['storageProvider'] = data['storageProvider'];
              }
              if (data['pdfNotes'] != null) {
                lesson['pdfNotes'] = data['pdfNotes'];
              }
              if (data['assignmentFiles'] != null) {
                lesson['assignmentFiles'] = data['assignmentFiles'];
              }
              if (data['attachments'] != null) {
                lesson['attachments'] = data['attachments'];
              }
            });
          }
        },
      ),
    );

    if ((result == true || result != null) && mounted) {
      _addVersionLog(
        action: 'Updated lesson details: "${lesson['title']}"',
        icon: Icons.edit_note_rounded,
      );
      await _fetchModules();
      setState(() {});
    }
  }

  // Unified Action Handler 3: Delete Confirmation Dialog
  void _showDeleteLessonConfirmationDialog(
    BuildContext context,
    Map<String, dynamic> lesson,
  ) {
    final lessonTitle = lesson['title']?.toString() ?? 'Lesson';
    final moduleId =
        lesson['moduleId']?.toString() ??
        (_modules.isNotEmpty ? _modules.first['id']?.toString() : '');
    final lessonId = (lesson['id'] ?? lesson['_id'] ?? '').toString();
    final messenger = ScaffoldMessenger.of(context);

    UnifiedLessonActionModal.showDeleteConfirmation(
      context: context,
      title: lessonTitle,
      onConfirmDelete: () async {
        try {
          bool success = true;
          if (widget.course.id.isNotEmpty &&
              moduleId != null &&
              moduleId.isNotEmpty &&
              lessonId.isNotEmpty) {
            success = await CourseApiService().deleteLesson(
              courseId: widget.course.id,
              moduleId: moduleId,
              lessonId: lessonId,
            );
          }

          if (success) {
            if (mounted) {
              if (lessonId.isNotEmpty) _deletedLessonIds.add(lessonId);
              if (lessonTitle.isNotEmpty) _deletedLessonIds.add(lessonTitle);

              _addVersionLog(
                action: 'Deleted lesson "$lessonTitle"',
                icon: Icons.delete_outline_rounded,
              );

              setState(() {
                for (var mod in _modules) {
                  if (mod['lessons'] is List) {
                    (mod['lessons'] as List).removeWhere((l) {
                      if (l is Map) {
                        final targetId = (l['id'] ?? l['_id'] ?? '').toString();
                        final targetTitle = (l['title'] ?? '').toString();
                        return targetId == lessonId ||
                            (lessonId.isNotEmpty && targetId == lessonId) ||
                            (lessonTitle.isNotEmpty &&
                                targetTitle == lessonTitle);
                      }
                      return false;
                    });
                  }
                }
              });

              await _fetchModules();

              messenger.showSnackBar(
                SnackBar(
                  content: Text("Lesson '$lessonTitle' deleted successfully."),
                  backgroundColor: const Color(0xFF10B981),
                  behavior: SnackBarBehavior.floating,
                  width: 320,
                ),
              );
            }
          }
        } catch (e) {
          debugPrint("API deleteLesson error: $e");
          if (mounted) {
            messenger.showSnackBar(
              SnackBar(
                content: Text("Failed to delete lesson: $e"),
                backgroundColor: Colors.redAccent,
                behavior: SnackBarBehavior.floating,
                width: 320,
              ),
            );
          }
        }
      },
    );
  }

  void _showEditModuleDialog(Map<String, dynamic> mod) {
    final titleController = TextEditingController(text: mod['title'] ?? '');
    final subtitleController = TextEditingController(
      text: mod['subtitle'] ?? '',
    );

    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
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
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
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

                _addVersionLog(
                  action: 'Updated module: "$newTitle"',
                  icon: Icons.drive_file_rename_outline_rounded,
                );

                setState(() {
                  mod['title'] = newTitle;
                  mod['subtitle'] = newSubtitle;
                });

                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Module updated successfully to "$newTitle"',
                      ),
                      backgroundColor: AppColors.primary,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              },
              child: const Text(
                'Save Changes',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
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
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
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
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: () async {
                Navigator.pop(dialogContext);

                try {
                  bool success = true;
                  if (widget.course.id.isNotEmpty) {
                    success = await CourseApiService().deleteModule(
                      courseId: widget.course.id,
                      moduleId: mod['id'] ?? '',
                    );
                  }
                  if (success) {
                    final deletedTitle = mod['title'] ?? 'Module';
                    _addVersionLog(
                      action: 'Deleted module "$deletedTitle"',
                      icon: Icons.delete_outline_rounded,
                    );

                    setState(() {
                      _modules.removeWhere((m) => m['id'] == mod['id']);
                    });

                    await _fetchModules();

                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Module deleted successfully'),
                          backgroundColor: Color(0xFF10B981),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    }
                  }
                } catch (e) {
                  debugPrint('Error deleting module API: $e');
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Failed to delete module: $e'),
                        backgroundColor: const Color(0xFFEF4444),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  }
                }
              },
              child: const Text(
                'Delete',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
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
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            '+ Add New Module',
            style: AppTextStyles.titleMedium.copyWith(
              fontWeight: FontWeight.bold,
            ),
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
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: () async {
                final moduleName = nameController.text.trim();
                if (moduleName.isEmpty) return;
                Navigator.pop(dialogContext);

                try {
                  if (widget.course.id.isNotEmpty) {
                    final createdModule = await CourseApiService().addModule(
                      courseId: widget.course.id,
                      moduleName: moduleName,
                    );

                    _addVersionLog(
                      action: 'Created module "$moduleName"',
                      icon: Icons.create_new_folder_outlined,
                    );

                    await _fetchModules();

                    if (!_modules.any((m) => m['id'] == createdModule.id)) {
                      if (mounted) {
                        setState(() {
                          _modules.add({
                            'id': createdModule.id,
                            'title': createdModule.title.isNotEmpty
                                ? createdModule.title
                                : moduleName,
                            'subtitle': '0 Lessons • 0 Mins',
                            'lessons': <Map<String, dynamic>>[],
                          });
                        });
                      }
                    }
                  }
                } catch (e) {
                  debugPrint('Error adding module via API: $e');
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Failed to create module: $e'),
                        backgroundColor: Colors.redAccent,
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  }
                  return;
                }

                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Module "$moduleName" created successfully!',
                      ),
                      backgroundColor: AppColors.primary,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              },
              child: const Text(
                'Create Module',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
