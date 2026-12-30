import 'package:flutter/material.dart';
import 'package:homeopathy/utils/document_viewer_utils.dart';
import 'package:homeopathy/core/theme/app_colors.dart';
import 'package:homeopathy/core/theme/app_text_styles.dart';
import 'package:homeopathy/models/course_model.dart';
import 'package:homeopathy/widgets/course_adaptive_banner.dart';
import '../../widgets/common/shimmer_loading_widgets.dart';
import '../../widgets/common/admin_pagination.dart';
import 'package:provider/provider.dart';
import 'provider/course_provider.dart';
import 'widgets/add_edit_course_dialog.dart';
import 'widgets/delete_course_dialog.dart';
import 'widgets/duplicate_course_dialog.dart';

import 'course_details_screen.dart' show CourseDetailsScreen;
import 'update_class_content_screen.dart';
import '../students/students_screen.dart';

class AdminCourseManagementScreen extends StatefulWidget {
  const AdminCourseManagementScreen({super.key});

  @override
  State<AdminCourseManagementScreen> createState() =>
      _AdminCourseManagementScreenState();
}

class _AdminCourseManagementScreenState
    extends State<AdminCourseManagementScreen> {
  bool _isGridView = true;
  int _currentViewIndex =
      0; // 0 = Catalog, 1 = Details, 2 = Update Class Content
  CourseModel? _selectedCourse;
  String _selectedLessonTitle = '1.1 Fundamentals of Organon of Medicine';
  Map<String, dynamic>? _selectedLessonData;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<CourseProvider>().fetchCourses();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CourseProvider>();
    final double width = MediaQuery.of(context).size.width;
    final bool isMobile = width < 768;

    // View 1: Course Details Screen
    if (_currentViewIndex == 1 && _selectedCourse != null) {
      return CourseDetailsScreen(
        course: _selectedCourse!,
        onBack: () => setState(() => _currentViewIndex = 0),
        onEditLesson: (lessonTitle, [lessonData]) {
          setState(() {
            _selectedLessonTitle = lessonTitle;
            _selectedLessonData = lessonData;
            _currentViewIndex = 2;
          });
        },
      );
    }

    // View 2: Update Class Content Screen
    if (_currentViewIndex == 2) {
      final lessonData = _selectedLessonData;
      return UpdateClassContentScreen(
        lessonTitle: _selectedLessonTitle,
        lesson:
            lessonData, // pass full map so initState can prefill videoParts/pdfNotes/attachments
        courseId: _selectedCourse?.id,
        moduleId: lessonData?['moduleId']?.toString(),
        lessonId: (lessonData?['id'] ?? lessonData?['_id'])?.toString(),
        initialInstructor:
            lessonData?['instructor']?.toString() ??
            _selectedCourse?.instructor,
        initialDuration:
            (lessonData?['durationOrPages'] ?? lessonData?['duration'])
                ?.toString() ??
            _selectedCourse?.duration,
        initialDescription: lessonData?['description']?.toString(),
        initialMediaUrl: () {
          final raw = (lessonData?['mediaUrlOrPath'] ?? '').toString().trim();
          return !DocumentViewerUtils.isMeetingUrl(raw) ? raw : '';
        }(),
        initialMeetingUrl: () {
          final raw = (lessonData?['meetingUrl'] ??
                  lessonData?['liveLink'] ??
                  lessonData?['meetingLink'] ??
                  '')
              .toString()
              .trim();
          return (DocumentViewerUtils.isMeetingUrl(raw) &&
                  !DocumentViewerUtils.isMediaOrRecordingUrl(raw))
              ? raw
              : '';
        }(),
        initialVisibility: lessonData?['visibility']?.toString(),
        initialStatus: lessonData?['status']?.toString(),
        onBack: () async {
          final courseId = _selectedCourse?.id;
          if (courseId != null && courseId.isNotEmpty) {
            try {
              final updatedCourse = await context
                  .read<CourseProvider>()
                  .fetchCourseById(courseId);
              if (updatedCourse != null) {
                _selectedCourse = updatedCourse;
              }
            } catch (_) {}
          }
          if (mounted) {
            setState(() => _currentViewIndex = 1);
          }
        },
        onSaved: (newTitle) async {
          setState(() => _selectedLessonTitle = newTitle);
          final courseId = _selectedCourse?.id;
          if (courseId != null && courseId.isNotEmpty) {
            try {
              final updatedCourse = await context
                  .read<CourseProvider>()
                  .fetchCourseById(courseId);
              if (updatedCourse != null) {
                _selectedCourse = updatedCourse;
              }
            } catch (_) {}
          }
        },
      );
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        bottom: true,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            isMobile ? 14.0 : 24.0,
            isMobile ? 14.0 : 24.0,
            isMobile ? 14.0 : 24.0,
            isMobile ? 90.0 : 50.0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // KPI Stats Cards Row
              _buildStatsRow(provider.courses),

              const SizedBox(height: 18),

              // Search & Filter Toolbar + Single "+ Add Course" Button
              _buildFilterToolbar(provider),

              const SizedBox(height: 18),

              // Main Course Display Area (Grid or Table View)
              provider.isLoading && provider.courses.isEmpty
                  ? LayoutBuilder(
                      builder: (context, constraints) {
                        final double width = constraints.maxWidth;
                        int crossAxisCount = 3;
                        if (width < 680) {
                          crossAxisCount = 1;
                        } else if (width < 1200) {
                          crossAxisCount = 2;
                        }
                        return ShimmerCourseGrid(
                          crossAxisCount: crossAxisCount,
                          childAspectRatio: 0.95,
                          itemCount: crossAxisCount == 1 ? 3 : 6,
                        );
                      },
                    )
                  : provider.courses.isEmpty
                  ? (provider.errorMessage != null
                        ? _buildErrorState(provider)
                        : _buildEmptyState(provider))
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (provider.isLoading)
                          const Padding(
                            padding: EdgeInsets.only(bottom: 12),
                            child: LinearProgressIndicator(minHeight: 3),
                          ),
                        if (provider.errorMessage != null) ...[
                          _buildErrorBanner(provider),
                          const SizedBox(height: 16),
                        ],
                        _isGridView
                            ? _buildCourseGrid(context, provider)
                            : _buildCourseTable(context, provider, isMobile),
                        if (provider.totalCourses > 0 ||
                            provider.courses.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          _buildPaginationFooter(context, provider),
                        ],
                      ],
                    ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPaginationFooter(
    BuildContext context,
    CourseProvider provider,
  ) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark
        ? (theme.cardTheme.color ?? theme.colorScheme.surface)
        : Colors.white;

    if (provider.showAll) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: theme.dividerColor),
        ),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            Text(
              'Showing all ${provider.courses.length} of ${provider.totalCourses} courses',
              style: AppTextStyles.bodyMedium.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
            OutlinedButton.icon(
              onPressed: provider.isLoading
                  ? null
                  : () => provider.setShowAll(false),
              icon: const Icon(Icons.view_agenda_outlined, size: 18),
              label: const Text('Paginate'),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminPagination(
          currentPage: provider.currentPage,
          totalPages: provider.totalPages > 0 ? provider.totalPages : 1,
          totalRows: provider.totalCourses,
          rowsPerPage: provider.pageSize,
          onPageChanged: (page) => provider.setPage(page),
          onRowsPerPageChanged: (size) => provider.setPageSize(size),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: provider.isLoading
                ? null
                : () => provider.setShowAll(true),
            icon: const Icon(Icons.unfold_more_rounded, size: 18),
            label: Text('Load all (${provider.totalCourses})'),
          ),
        ),
      ],
    );
  }

  Widget _buildStatsRow(List<CourseModel> courses) {
    final courseProvider = context.watch<CourseProvider>();
    final totalCourses =
        courseProvider.totalCourses > 0 || courses.isEmpty
            ? courseProvider.totalCourses
            : courses.length;
    final allCountsKnown = courses.every(
      (course) => courseProvider.getKnownEnrollmentCount(course.id) != null,
    );
    final totalStudents = allCountsKnown
        ? courses.fold<int>(
            0,
            (sum, item) =>
                sum + courseProvider.getKnownEnrollmentCount(item.id)!,
          )
        : null;
    final totalStudentsLabel =
        totalStudents?.toString() ??
        (courseProvider.isLoadingEnrollmentCounts ? 'Loading…' : 'Unavailable');
    final publishedCount = courseProvider.publishedCount;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        if (width < 600) {
          return Column(
            children: [
              _buildStatCard(
                'Total Courses',
                '$totalCourses',
                Icons.menu_book_rounded,
                AppColors.primary,
                AppColors.primaryLight,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _buildStatCard(
                      'Active Students',
                      totalStudentsLabel,
                      Icons.people_outline_rounded,
                      AppColors.accent,
                      AppColors.accentLight,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildStatCard(
                      'Published',
                      '$publishedCount',
                      Icons.check_circle_outline_rounded,
                      AppColors.successText,
                      AppColors.successBg,
                    ),
                  ),
                ],
              ),
            ],
          );
        }

        return Row(
          children: [
            Expanded(
              child: _buildStatCard(
                'Total Courses',
                '$totalCourses',
                Icons.menu_book_rounded,
                AppColors.primary,
                AppColors.primaryLight,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: _buildStatCard(
                'Active Students',
                totalStudentsLabel,
                Icons.people_outline_rounded,
                AppColors.accent,
                AppColors.accentLight,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: _buildStatCard(
                'Published Status',
                '$publishedCount Active',
                Icons.check_circle_outline_rounded,
                AppColors.successText,
                AppColors.successBg,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildStatCard(
    String title,
    String value,
    IconData icon,
    Color color,
    Color bg,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Theme.of(context).dividerColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: AppTextStyles.caption.copyWith(
                    color: Theme.of(
                      context,
                    ).textTheme.bodyMedium?.color?.withValues(alpha: 0.7),
                    fontSize: 12,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: AppTextStyles.titleMedium.copyWith(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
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

  Widget _buildFilterToolbar(CourseProvider provider) {
    final categories = [
      'All Categories',
      'PG Entrance',
      'Government Jobs',
      'Teacher Eligibility',
      'Materia Medica',
      'Organon',
      'Pharmacy',
      'Clinical Practice',
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isDesktop = constraints.maxWidth >= 850;

        if (isDesktop) {
          return Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Theme.of(context).dividerColor),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                // Search Field
                Expanded(
                  child: TextField(
                    onChanged: (val) => provider.searchCourses(val),
                    decoration: InputDecoration(
                      hintText: 'Search courses...',
                      hintStyle: AppTextStyles.bodyMedium.copyWith(
                        color: Theme.of(
                          context,
                        ).textTheme.bodyMedium?.color?.withValues(alpha: 0.5),
                        fontSize: 13,
                      ),
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        color: Theme.of(
                          context,
                        ).textTheme.bodyMedium?.color?.withValues(alpha: 0.5),
                        size: 20,
                      ),
                      filled: true,
                      fillColor: Theme.of(context).scaffoldBackgroundColor,
                      contentPadding: const EdgeInsets.symmetric(
                        vertical: 10,
                        horizontal: 14,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(
                          color: Theme.of(context).dividerColor,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(
                          color: Theme.of(context).dividerColor,
                        ),
                      ),
                    ),
                  ),
                ),

                const SizedBox(width: 8),

                // View Toggle & Refresh Buttons
                IconButton(
                  onPressed: () => setState(() => _isGridView = !_isGridView),
                  icon: Icon(
                    _isGridView
                        ? Icons.view_list_rounded
                        : Icons.grid_view_rounded,
                    color: AppColors.primary,
                  ),
                  tooltip: _isGridView
                      ? 'Switch to Table View'
                      : 'Switch to Grid View',
                ),
                IconButton(
                  onPressed: () => provider.fetchCourses(forceRefresh: true),
                  icon: const Icon(
                    Icons.refresh_rounded,
                    color: AppColors.primary,
                  ),
                  tooltip: 'Refresh Courses List',
                ),
                const SizedBox(width: 8),

                // Single "+ Add Course" Button (Right-aligned on Desktop)
                ElevatedButton.icon(
                  onPressed: () => _openAddCourseDialog(context),
                  icon: const Icon(Icons.add_rounded, size: 20),
                  label: const Text(
                    'Add Course',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.textOnPrimary,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 14,
                    ),
                    elevation: 2,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        // Mobile / Compact Layout
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Theme.of(context).dividerColor),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                onChanged: (val) => provider.searchCourses(val),
                decoration: InputDecoration(
                  hintText: 'Search courses...',
                  hintStyle: AppTextStyles.bodyMedium.copyWith(
                    color: Theme.of(
                      context,
                    ).textTheme.bodyMedium?.color?.withValues(alpha: 0.5),
                    fontSize: 13,
                  ),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    color: Theme.of(
                      context,
                    ).textTheme.bodyMedium?.color?.withValues(alpha: 0.5),
                    size: 20,
                  ),
                  filled: true,
                  fillColor: Theme.of(context).scaffoldBackgroundColor,
                  contentPadding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 14,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                      color: Theme.of(context).dividerColor,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                      color: Theme.of(context).dividerColor,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: Theme.of(context).scaffoldBackgroundColor,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: Theme.of(context).dividerColor,
                        ),
                      ),
                      child: DropdownButton<String>(
                        isExpanded: true,
                        dropdownColor: Theme.of(context).cardColor,
                        value: categories.contains(provider.selectedCategory)
                            ? provider.selectedCategory
                            : 'All Categories',
                        underline: const SizedBox.shrink(),
                        icon: Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: Theme.of(
                            context,
                          ).textTheme.bodyMedium?.color?.withValues(alpha: 0.7),
                        ),
                        items: categories.map((cat) {
                          return DropdownMenuItem(
                            value: cat,
                            child: Text(
                              cat,
                              style: AppTextStyles.bodySmall.copyWith(
                                color: Theme.of(context).colorScheme.onSurface,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) provider.filterCategory(val);
                        },
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    onPressed: () => setState(() => _isGridView = !_isGridView),
                    icon: Icon(
                      _isGridView
                          ? Icons.view_list_rounded
                          : Icons.grid_view_rounded,
                      color: AppColors.primary,
                    ),
                    tooltip: _isGridView
                        ? 'Switch to Table View'
                        : 'Switch to Grid View',
                  ),
                  IconButton(
                    onPressed: () => provider.fetchCourses(),
                    icon: const Icon(
                      Icons.refresh_rounded,
                      color: AppColors.primary,
                    ),
                    tooltip: 'Refresh Courses',
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Mobile Action Row: Primary "+ Add Course"
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => _openAddCourseDialog(context),
                  icon: const Icon(Icons.add_rounded, size: 20),
                  label: const Text(
                    'Add Course',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.textOnPrimary,
                    minimumSize: const Size(0, 44),
                    tapTargetSize: MaterialTapTargetSize.padded,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    elevation: 2,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // Modern Responsive Course Card Grid View
  Widget _buildCourseGrid(BuildContext context, CourseProvider provider) {
    final courses = provider.courses;

    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth;
        int crossAxisCount = 3;
        if (width < 680) {
          crossAxisCount = 1; // Mobile
        } else if (width < 1200) {
          crossAxisCount = 2; // Tablet / Small Desktop
        } else {
          crossAxisCount = 3; // Large Desktop
        }

        const double spacing = 16.0;
        final double itemWidth = crossAxisCount == 1
            ? width
            : ((width - (crossAxisCount - 1) * spacing) / crossAxisCount)
                .floorToDouble();
        // Keep every card identical in height with a 4:3 image area
        // (height = itemWidth * 0.75) plus a fixed metadata/action footer.
        final double mainAxisExtent = (itemWidth * 0.75) + 188.0;

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 24),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: spacing,
            mainAxisSpacing: spacing,
            mainAxisExtent: mainAxisExtent,
          ),
          itemCount: courses.length,
          itemBuilder: (context, index) {
            return _buildCourseGridCard(context, courses[index]);
          },
        );
      },
    );
  }

  // Modern Course Card Component
  Widget _buildCourseGridCard(BuildContext context, CourseModel course) {
    final isPublished = course.status.toLowerCase() == 'published';
    final priceStr = course.price > 0
        ? '₹${course.price.toStringAsFixed(0)}'
        : 'Free';

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Banner Area
          Stack(
            children: [
              // Top Banner Area (adapts to uploaded image's natural aspect ratio)
              Builder(
                builder: (context) {
                  final String? rawBanner =
                      course.bannerUrl ??
                      course.thumbnail ??
                      course.courseBanner;
                  final bool hasBanner =
                      rawBanner != null && rawBanner.trim().isNotEmpty;
                  final String bannerImage = hasBanner
                      ? resolveUrl(rawBanner.trim())
                      : '';
                  final bool showBannerImage =
                      hasBanner && bannerImage.isNotEmpty;
                  final bool isDark =
                      Theme.of(context).brightness == Brightness.dark;

                  final Widget fallbackBanner = Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [AppColors.primary, AppColors.primaryDark],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: Center(
                      child: Icon(
                        Icons.workspace_premium_rounded,
                        size: 46,
                        color: AppColors.textOnPrimary.withValues(alpha: 0.85),
                      ),
                    ),
                  );

                  if (!showBannerImage) {
                    return AspectRatio(
                      aspectRatio: 4 / 3,
                      child: fallbackBanner,
                    );
                  }

                  return CourseAdaptiveBanner(
                    imageUrl: bannerImage,
                    fallback: fallbackBanner,
                    aspectRatio: 4 / 3,
                    backgroundGradient: LinearGradient(
                      colors: isDark
                          ? [
                              Colors.white.withValues(alpha: 0.06),
                              Colors.white.withValues(alpha: 0.03),
                            ]
                          : const [Color(0xFFF8FAFC), Color(0xFFF1F5F9)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    bottomBorderColor: Theme.of(context).dividerColor,
                    loadingIndicatorColor: AppColors.primary,
                  );
                },
              ),
              // Status Badge (Top Left) with 1-click toggle
              Positioned(
                top: 12,
                left: 12,
                child: Tooltip(
                  message: 'Click to toggle Publish / Draft status',
                  child: InkWell(
                    onTap: () async {
                      try {
                        final updated = await context
                            .read<CourseProvider>()
                            .toggleCourseStatus(course);
                        final isLive =
                            updated.status.toLowerCase() == 'published';
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                isLive
                                    ? 'Course "${course.title}" is now Published (visible on Student Portal)!'
                                    : 'Course "${course.title}" moved to Draft (hidden from students).',
                              ),
                              backgroundColor: isLive
                                  ? Colors.green.shade700
                                  : AppColors.primaryDark,
                              behavior: SnackBarBehavior.floating,
                              duration: const Duration(seconds: 2),
                            ),
                          );
                        }
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Failed to update status: $e'),
                              backgroundColor: Colors.redAccent,
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      }
                    },
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isPublished
                            ? AppColors.successBg
                            : AppColors.warningBg,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.1),
                            blurRadius: 4,
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: isPublished
                                  ? AppColors.success
                                  : AppColors.warning,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            course.status,
                            style: AppTextStyles.caption.copyWith(
                              color: isPublished
                                  ? AppColors.successText
                                  : AppColors.warningText,
                              fontWeight: FontWeight.w700,
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.sync_rounded,
                            size: 11,
                            color: isPublished
                                ? AppColors.successText
                                : AppColors.warningText,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              // Price Badge (Top Right)
              Positioned(
                top: 12,
                right: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.12),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Text(
                    priceStr,
                    style: AppTextStyles.titleSmall.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
            ],
          ),

          // Content Area
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                Text(
                  course.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.titleSmall.copyWith(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    height: 1.25,
                  ),
                ),
                if (course.instructor.trim().isNotEmpty &&
                    course.instructor.trim().toLowerCase() != 'unknown') ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        Icons.person_outline_rounded,
                        size: 14,
                        color: Theme.of(
                          context,
                        ).textTheme.bodyMedium?.color?.withValues(alpha: 0.7),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          course.instructor.trim(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.caption.copyWith(
                            color: Theme.of(context).textTheme.bodyMedium?.color
                                ?.withValues(alpha: 0.7),
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.warningBg,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.schedule_rounded,
                              size: 12,
                              color: AppColors.warningText,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                course.duration,
                                style: AppTextStyles.caption.copyWith(
                                  color: AppColors.warningText,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 11,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          onTap: () async {
                            final courseProvider = context
                                .read<CourseProvider>();
                            if (courseProvider.enrollmentCountError != null) {
                              await courseProvider.refreshEnrollmentCounts();
                              return;
                            }
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const StudentsScreen(),
                              ),
                            );
                            if (context.mounted) {
                              await courseProvider.refreshEnrollmentCounts();
                            }
                          },
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Icon(
                                Icons.people_outline_rounded,
                                size: 14,
                                color: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.color
                                    ?.withValues(alpha: 0.7),
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  _enrollmentCountLabel(
                                    context.watch<CourseProvider>(),
                                    course.id,
                                  ),
                                  style: AppTextStyles.caption.copyWith(
                                    color: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.color
                                        ?.withValues(alpha: 0.7),
                                    fontWeight: FontWeight.w600,
                                    fontSize: 11,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                const SizedBox(height: 8),
                Divider(height: 1, color: Theme.of(context).dividerColor),
                const SizedBox(height: 6),

                // Action Buttons Row (View, Edit, Duplicate, Delete)
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            _openViewCourseDialog(context, course.id, course),
                        icon: const Icon(Icons.visibility_rounded, size: 14),
                        label: const Text('View'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.accent,
                          side: BorderSide(
                            color: Theme.of(context).dividerColor,
                          ),
                          minimumSize: const Size(0, 44),
                          tapTargetSize: MaterialTapTargetSize.padded,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          textStyle: AppTextStyles.caption.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _openEditCourseDialog(context, course),
                        icon: const Icon(Icons.edit_rounded, size: 14),
                        label: const Text('Edit'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          side: const BorderSide(
                            color: AppColors.primaryBorder,
                          ),
                          minimumSize: const Size(0, 44),
                          tapTargetSize: MaterialTapTargetSize.padded,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          textStyle: AppTextStyles.caption.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            _openDuplicateCourseDialog(context, course),
                        icon: const Icon(Icons.copy_rounded, size: 14),
                        label: const Text('Duplicate'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.accent,
                          side: BorderSide(
                            color: Theme.of(context).dividerColor,
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          textStyle: AppTextStyles.caption.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      onPressed: () => _openDeleteCourseDialog(context, course),
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      color: AppColors.dangerText,
                      tooltip: 'Delete Course',
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.dangerBg,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        padding: const EdgeInsets.all(8),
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
    );
  }

  String _enrollmentCountLabel(CourseProvider provider, String courseId) {
    if (provider.isLoadingEnrollmentCounts) return 'Loading enrollments…';
    if (provider.enrollmentCountError != null) {
      return 'Enrollment count unavailable · tap to retry';
    }
    final count = provider.getKnownEnrollmentCount(courseId);
    return count == null
        ? 'Enrollment count unavailable'
        : '$count Students Enrolled';
  }

  Widget _buildCourseTable(
    BuildContext context,
    CourseProvider provider,
    bool isMobile,
  ) {
    final courses = provider.courses;

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: SingleChildScrollView(
          scrollDirection: Axis.vertical,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: isMobile
                    ? 800
                    : MediaQuery.of(context).size.width - 340,
              ),
              child: DataTable(
                headingRowColor: WidgetStateProperty.all(
                  Theme.of(context).scaffoldBackgroundColor,
                ),
                horizontalMargin: 20,
                columnSpacing: 24,
                dataRowMaxHeight: 72,
                columns: [
                  DataColumn(
                    label: Text(
                      'COURSE TITLE & ID',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        color: Theme.of(
                          context,
                        ).textTheme.bodyMedium?.color?.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                  DataColumn(
                    label: Text(
                      'INSTRUCTOR',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        color: Theme.of(
                          context,
                        ).textTheme.bodyMedium?.color?.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                  DataColumn(
                    label: Text(
                      'DURATION',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        color: Theme.of(
                          context,
                        ).textTheme.bodyMedium?.color?.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                  DataColumn(
                    label: Text(
                      'PRICE (₹)',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        color: Theme.of(
                          context,
                        ).textTheme.bodyMedium?.color?.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                  DataColumn(
                    label: Text(
                      'STATUS',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        color: Theme.of(
                          context,
                        ).textTheme.bodyMedium?.color?.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                  DataColumn(
                    label: Text(
                      'ACTIONS',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        color: Theme.of(
                          context,
                        ).textTheme.bodyMedium?.color?.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                ],
                rows: courses.map((course) {
                  final isPublished =
                      course.status.toLowerCase() == 'published';

                  return DataRow(
                    cells: [
                      // Course Title & ID
                      DataCell(
                        Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: AppColors.primaryLight.withValues(
                                  alpha:
                                      Theme.of(context).brightness ==
                                          Brightness.dark
                                      ? 0.2
                                      : 1.0,
                                ),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.workspace_premium_rounded,
                                color: AppColors.primary,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  course.title,
                                  style: AppTextStyles.titleSmall.copyWith(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurface,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  course.id.isNotEmpty
                                      ? course.id
                                      : 'ID: WCA-GEN',
                                  style: AppTextStyles.caption.copyWith(
                                    color: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.color
                                        ?.withValues(alpha: 0.7),
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      // Instructor
                      DataCell(
                        Text(
                          course.instructor,
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: Theme.of(context).colorScheme.onSurface,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),

                      // Duration
                      DataCell(
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.warningBg,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: AppColors.warning.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Text(
                            course.duration,
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.warningText,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),

                      // Price
                      DataCell(
                        Text(
                          course.price > 0 ? '₹${course.price.toStringAsFixed(0)}' : 'Free',
                          style: AppTextStyles.titleSmall.copyWith(
                            color: Theme.of(context).colorScheme.onSurface,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                      ),

                      // Status (Interactive 1-Click Toggle)
                      DataCell(
                        Tooltip(
                          message: 'Click to toggle Publish/Draft',
                          child: InkWell(
                            onTap: () async {
                              try {
                                final updated = await context
                                    .read<CourseProvider>()
                                    .toggleCourseStatus(course);
                                final isLive =
                                    updated.status.toLowerCase() == 'published';
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        isLive
                                            ? 'Course "${course.title}" is now Published (visible on Student Portal)!'
                                            : 'Course "${course.title}" moved to Draft (hidden from students).',
                                      ),
                                      backgroundColor: isLive
                                          ? Colors.green.shade700
                                          : AppColors.primaryDark,
                                      behavior: SnackBarBehavior.floating,
                                      duration: const Duration(seconds: 2),
                                    ),
                                  );
                                }
                              } catch (e) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Failed to update status: $e',
                                      ),
                                      backgroundColor: Colors.redAccent,
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                }
                              }
                            },
                            borderRadius: BorderRadius.circular(20),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: isPublished
                                    ? AppColors.successBg
                                    : AppColors.warningBg,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: isPublished
                                          ? AppColors.success
                                          : AppColors.warning,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    course.status,
                                    style: AppTextStyles.caption.copyWith(
                                      color: isPublished
                                          ? AppColors.successText
                                          : AppColors.warningText,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(
                                    Icons.sync_rounded,
                                    size: 11,
                                    color: isPublished
                                        ? AppColors.successText
                                        : AppColors.warningText,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),

                      // Action Buttons
                      DataCell(
                        Row(
                          children: [
                            IconButton(
                              icon: const Icon(
                                Icons.visibility_rounded,
                                color: AppColors.accent,
                                size: 20,
                              ),
                              tooltip: 'View Single Course Details',
                              onPressed: () => _openViewCourseDialog(
                                context,
                                course.id,
                                course,
                              ),
                            ),
                            const SizedBox(width: 4),
                            IconButton(
                              icon: const Icon(
                                Icons.copy_rounded,
                                color: AppColors.accent,
                                size: 20,
                              ),
                              tooltip: 'Duplicate Course',
                              onPressed: () =>
                                  _openDuplicateCourseDialog(context, course),
                            ),
                            const SizedBox(width: 4),
                            IconButton(
                              icon: const Icon(
                                Icons.edit_rounded,
                                color: AppColors.primary,
                                size: 20,
                              ),
                              tooltip: 'Edit Course Details',
                              onPressed: () =>
                                  _openEditCourseDialog(context, course),
                            ),
                            const SizedBox(width: 4),
                            IconButton(
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                color: AppColors.dangerText,
                                size: 20,
                              ),
                              tooltip: 'Delete Course',
                              onPressed: () =>
                                  _openDeleteCourseDialog(context, course),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(CourseProvider provider) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.school_outlined,
              size: 48,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'No courses found',
            style: AppTextStyles.headlineSmall.copyWith(
              color: Theme.of(context).colorScheme.onSurface,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(CourseProvider provider) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.red.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.cloud_off_rounded,
              size: 48,
              color: Color(0xFFDC2626),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Unable to Load Courses',
            style: AppTextStyles.headlineSmall.copyWith(
              color: theme.colorScheme.onSurface,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Text(
              provider.errorMessage ??
                  'An unexpected error occurred while loading courses.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isDark
                    ? const Color(0xFF94A3B8)
                    : const Color(0xFF64748B),
                fontSize: 14,
              ),
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: () => provider.fetchCourses(forceRefresh: true),
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Retry'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorBanner(CourseProvider provider) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(AppColors.cardRadius),
        border: Border.all(color: const Color(0xFFF87171)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.cloud_off_rounded,
            color: Color(0xFFDC2626),
            size: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              provider.errorMessage ??
                  'Course service is temporarily unavailable. Please retry.',
              style: const TextStyle(
                color: Color(0xFF991B1B),
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 12),
          TextButton.icon(
            onPressed: () => provider.fetchCourses(forceRefresh: true),
            icon: const Icon(
              Icons.refresh_rounded,
              size: 16,
              color: Color(0xFF991B1B),
            ),
            label: const Text(
              'Retry',
              style: TextStyle(
                color: Color(0xFF991B1B),
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              backgroundColor: Colors.white,
              side: const BorderSide(color: Color(0xFFFCA5A5)),
            ),
          ),
        ],
      ),
    );
  }

  void _openAddCourseDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => ChangeNotifierProvider.value(
        value: context.read<CourseProvider>(),
        child: const AddEditCourseDialog(),
      ),
    );
  }

  void _openEditCourseDialog(BuildContext context, CourseModel course) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => ChangeNotifierProvider.value(
        value: context.read<CourseProvider>(),
        child: AddEditCourseDialog(course: course),
      ),
    );
  }

  void _openDeleteCourseDialog(BuildContext context, CourseModel course) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => ChangeNotifierProvider.value(
        value: context.read<CourseProvider>(),
        child: DeleteCourseConfirmationDialog(course: course),
      ),
    );
  }

  Future<void> _openDuplicateCourseDialog(
    BuildContext context,
    CourseModel course,
  ) async {
    final newCourseId = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => DuplicateCourseDialog(course: course),
    );
    if (newCourseId == null || !mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Course duplicated as a draft.')));
    final provider = context.read<CourseProvider>();
    await provider.fetchCourses(forceRefresh: true);
    try {
      final duplicatedCourse = await provider.fetchCourseById(newCourseId);
      if (duplicatedCourse != null && mounted) {
        setState(() {
          _selectedCourse = duplicatedCourse;
          _currentViewIndex = 1;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
            'Course was duplicated, but could not open it: '
            '${e.toString().replaceFirst('Exception: ', '')}',
          ),
        ));
      }
    }
  }

  void _openViewCourseDialog(
    BuildContext context,
    String courseId, [
    CourseModel? initialCourse,
  ]) {
    if (initialCourse != null) {
      setState(() {
        _selectedCourse = initialCourse;
        _currentViewIndex = 1;
      });
      return;
    }
    final provider = context.read<CourseProvider>();
    provider.fetchCourseById(courseId).then((c) {
      if (c != null && mounted) {
        setState(() {
          _selectedCourse = c;
          _currentViewIndex = 1;
        });
      }
    });
  }
}
