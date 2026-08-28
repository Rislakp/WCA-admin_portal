import 'package:flutter/material.dart';
import 'package:homeopathy/core/theme/app_colors.dart';
import 'package:homeopathy/core/theme/app_text_styles.dart';
import 'package:homeopathy/models/course_model.dart';
import 'package:homeopathy/widgets/view_course_dialog.dart';
import 'package:provider/provider.dart';
import 'provider/course_provider.dart';
import 'widgets/add_edit_course_dialog.dart';
import 'widgets/delete_course_dialog.dart';

class AdminCourseManagementScreen extends StatefulWidget {
  const AdminCourseManagementScreen({super.key});

  @override
  State<AdminCourseManagementScreen> createState() =>
      _AdminCourseManagementScreenState();
}

class _AdminCourseManagementScreenState
    extends State<AdminCourseManagementScreen> {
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

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(isMobile ? 16.0 : 28.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header Row (+ Add Course Action Button)
              _buildHeader(context, isMobile),

              const SizedBox(height: 20),

              // KPI Stats Cards
              _buildStatsRow(provider.courses, isMobile),

              const SizedBox(height: 20),

              // Search & Filter Toolbar
              _buildFilterToolbar(provider, isMobile),

              const SizedBox(height: 20),

              // Main Course Table / List View
              Expanded(
                child: provider.isLoading && provider.courses.isEmpty
                    ? const Center(
                        child: CircularProgressIndicator(
                          color: AppColors.primary,
                        ),
                      )
                    : provider.courses.isEmpty
                        ? _buildEmptyState(provider)
                        : _buildCourseTable(context, provider, isMobile),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, bool isMobile) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Course Management',
              style: AppTextStyles.headlineMedium.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w800,
                fontSize: isMobile ? 20 : 24,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'View, create, update, and manage academy course offerings',
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textMuted,
                fontSize: 13,
              ),
            ),
          ],
        ),

        // "+ Add Course" Button
        ElevatedButton.icon(
          onPressed: () => _openAddCourseDialog(context),
          icon: const Icon(Icons.add_rounded, size: 20),
          label: Text(
            isMobile ? 'Add' : 'Add Course',
            style: AppTextStyles.button.copyWith(
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: AppColors.textOnPrimary,
            padding: EdgeInsets.symmetric(
              horizontal: isMobile ? 14 : 20,
              vertical: 14,
            ),
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatsRow(List<CourseModel> courses, bool isMobile) {
    final totalCourses = courses.length;
    final totalStudents =
        courses.fold<int>(0, (sum, item) => sum + item.students);
    final publishedCount =
        courses.where((c) => c.status.toLowerCase() == 'published').length;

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
        const SizedBox(width: 16),
        Expanded(
          child: _buildStatCard(
            'Active Students',
            '$totalStudents',
            Icons.people_outline_rounded,
            AppColors.accent,
            AppColors.accentLight,
          ),
        ),
        if (!isMobile) ...[
          const SizedBox(width: 16),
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
      ],
    );
  }

  Widget _buildStatCard(
      String title, String value, IconData icon, Color color, Color bg) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
        boxShadow: AppColors.softShadow,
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
              children: [
                Text(
                  title,
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.textMuted,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: AppTextStyles.titleMedium.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterToolbar(CourseProvider provider, bool isMobile) {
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

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
        boxShadow: AppColors.softShadow,
      ),
      child: Row(
        children: [
          // Search Field
          Expanded(
            child: TextField(
              onChanged: (val) => provider.searchCourses(val),
              decoration: InputDecoration(
                hintText: 'Search by title, instructor, duration, or ID...',
                hintStyle: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.textMuted,
                  fontSize: 13,
                ),
                prefixIcon:
                    const Icon(Icons.search_rounded, color: AppColors.textMuted),
                filled: true,
                fillColor: AppColors.scaffoldBg,
                contentPadding: const EdgeInsets.symmetric(
                    vertical: 10, horizontal: 14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
              ),
            ),
          ),

          if (!isMobile) ...[
            const SizedBox(width: 14),
            // Category Filter Dropdown
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: AppColors.scaffoldBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.border),
              ),
              child: DropdownButton<String>(
                value: categories.contains(provider.selectedCategory)
                    ? provider.selectedCategory
                    : 'All Categories',
                underline: const SizedBox.shrink(),
                icon: const Icon(Icons.keyboard_arrow_down_rounded,
                    color: AppColors.textMuted),
                items: categories.map((cat) {
                  return DropdownMenuItem(
                    value: cat,
                    child: Text(
                      cat,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textPrimary,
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
          ],

          const SizedBox(width: 10),
          // Refresh Button
          IconButton(
            onPressed: () => provider.fetchCourses(),
            icon: const Icon(Icons.refresh_rounded, color: AppColors.primary),
            tooltip: 'Refresh Courses List',
          ),
        ],
      ),
    );
  }

  Widget _buildCourseTable(
      BuildContext context, CourseProvider provider, bool isMobile) {
    final courses = provider.courses;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: AppColors.softShadow,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: SingleChildScrollView(
          scrollDirection: Axis.vertical,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: isMobile ? 800 : MediaQuery.of(context).size.width - 340,
              ),
              child: DataTable(
                headingRowColor:
                    WidgetStateProperty.all(AppColors.scaffoldBg),
                horizontalMargin: 20,
                columnSpacing: 24,
                dataRowMaxHeight: 72,
                columns: const [
                  DataColumn(
                    label: Text(
                      'COURSE TITLE & ID',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                  DataColumn(
                    label: Text(
                      'INSTRUCTOR',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                  DataColumn(
                    label: Text(
                      'DURATION',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                  DataColumn(
                    label: Text(
                      'PRICE (₹)',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                  DataColumn(
                    label: Text(
                      'CATEGORY',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                  DataColumn(
                    label: Text(
                      'STATUS',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                  DataColumn(
                    label: Text(
                      'ACTIONS',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        color: AppColors.textMuted,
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
                                color: AppColors.primaryLight,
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
                                    color: AppColors.textPrimary,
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
                                    color: AppColors.textMuted,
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
                            color: AppColors.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),

                      // Duration
                      DataCell(
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.warningBg,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                                color: AppColors.warning
                                    .withValues(alpha: 0.3)),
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
                          '₹${course.price.toStringAsFixed(0)}',
                          style: AppTextStyles.titleSmall.copyWith(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                      ),

                      // Category
                      DataCell(
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.scaffoldBg,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Text(
                            course.category,
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),

                      // Status
                      DataCell(
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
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
                            ],
                          ),
                        ),
                      ),

                      // Action Buttons (Eye View, Pencil Edit & Trash Delete)
                      DataCell(
                        Row(
                          children: [
                            // View Single Course Action (Calls GET /api/courses/:id)
                            IconButton(
                              icon: const Icon(
                                Icons.visibility_rounded,
                                color: AppColors.accent,
                                size: 20,
                              ),
                              tooltip: 'View Single Course Details',
                              onPressed: () =>
                                  _openViewCourseDialog(context, course.id, course),
                            ),
                            const SizedBox(width: 4),

                            // View/Edit Pencil Action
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

                            // Delete Trash Action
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
      padding: const EdgeInsets.all(40),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.menu_book_rounded,
            size: 56,
            color: AppColors.textMuted,
          ),
          const SizedBox(height: 16),
          Text(
            'No courses available',
            style: AppTextStyles.headlineSmall.copyWith(
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Click "+ Add Course" to create your first academy course offering.',
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: () => _openAddCourseDialog(context),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Add New Course'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.textOnPrimary,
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

  /// Opens dialog displaying single course fetched via GET /api/courses/:id
  void _openViewCourseDialog(BuildContext context, String courseId, [CourseModel? initialCourse]) {
    final provider = context.read<CourseProvider>();
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return FutureBuilder<CourseModel?>(
          future: provider.fetchCourseById(courseId),
          initialData: initialCourse,
          builder: (ctx, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting && snapshot.data == null) {
              return Dialog(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: const Padding(
                  padding: EdgeInsets.all(32.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(color: AppColors.primary),
                      SizedBox(height: 16),
                      Text('Fetching course details from API...'),
                    ],
                  ),
                ),
              );
            }

            if (snapshot.hasError && snapshot.data == null) {
              return AlertDialog(
                title: const Text('Error Loading Course'),
                content: Text('Failed to fetch course: ${snapshot.error}'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text('Close'),
                  ),
                ],
              );
            }

            final courseData = snapshot.data ?? initialCourse;
            if (courseData == null) {
              return AlertDialog(
                title: const Text('Course Not Found'),
                content: Text('No course details found for ID "$courseId".'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text('Close'),
                  ),
                ],
              );
            }

            return ViewCourseDialog(course: courseData);
          },
        );
      },
    );
  }
}
