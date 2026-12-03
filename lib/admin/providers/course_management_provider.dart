import 'package:flutter/material.dart';
import 'package:homeopathy/admin/models/course_management_model.dart';
import 'package:homeopathy/admin/screens/activity_history/models/activity_log_model.dart';
import 'package:homeopathy/admin/screens/activity_history/service/activity_history_service.dart';
import 'package:homeopathy/admin/service/course/course_api_service.dart';
import 'package:homeopathy/models/course_enrollment_count.dart';

class CourseManagementNotifier extends ChangeNotifier {
  String searchQuery = '';
  String selectedCategory = 'All Categories';
  String selectedInstructor = 'All Instructors';
  String selectedStatus = 'All Status';
  String selectedLanguage = 'All Languages';
  String selectedSort = 'Newest';

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  @override
  void notifyListeners() {
    if (!_disposed) {
      super.notifyListeners();
    }
  }

  final List<String> categories = [
    'All Categories',
    'Materia Medica',
    'Organon',
    'Pharmacy',
    'Clinical',
    'Anatomy',
  ];

  final List<String> instructors = [
    'All Instructors',
    'Dr. Renu Sharma',
    'Dr. Arjun',
    'Dr. Meera',
    'Dr. Ahmed',
  ];

  final List<String> statuses = ['All Status', 'Published', 'Draft'];
  final List<String> languages = [
    'All Languages',
    'English',
    'Hindi',
    'Bilingual',
  ];
  final List<String> sortOptions = [
    'Newest',
    'Popularity',
    'Rating',
    'Price: Low to High',
  ];

  List<CourseItem> _courses = [];
  final Map<String, int> _enrollmentCounts = {};

  final List<ActivityLog> activities = const [];

  int getEnrollmentCount(String courseId) => _enrollmentCounts[courseId] ?? 0;

  List<CourseItem> get filteredCourses {
    return _courses.where((c) {
      final matchSearch =
          searchQuery.isEmpty ||
          c.name.toLowerCase().contains(searchQuery.toLowerCase()) ||
          c.instructor.toLowerCase().contains(searchQuery.toLowerCase());
      final matchCat =
          selectedCategory == 'All Categories' ||
          c.category == selectedCategory;
      final matchInst =
          selectedInstructor == 'All Instructors' ||
          c.instructor == selectedInstructor;
      final matchStatus =
          selectedStatus == 'All Status' || c.status == selectedStatus;
      final matchLang =
          selectedLanguage == 'All Languages' || c.language == selectedLanguage;

      return matchSearch && matchCat && matchInst && matchStatus && matchLang;
    }).toList();
  }

  void setSearch(String val) {
    searchQuery = val;
    notifyListeners();
  }

  void setCategory(String val) {
    selectedCategory = val;
    notifyListeners();
  }

  void setInstructor(String val) {
    selectedInstructor = val;
    notifyListeners();
  }

  void setStatus(String val) {
    selectedStatus = val;
    notifyListeners();
  }

  void setLanguage(String val) {
    selectedLanguage = val;
    notifyListeners();
  }

  void setSort(String val) {
    selectedSort = val;
    notifyListeners();
  }

  void addCourse(CourseItem item) {
    _courses.insert(0, item);
    notifyListeners();
  }

  void deleteCourse(String id) {
    _courses.removeWhere((c) => c.id == id);
    if (selectedCourseData?.id == id) {
      selectedCourseData = null;
    }
    notifyListeners();
  }

  CourseDetailModel? selectedCourseData;
  List<VersionHistoryItem> versionHistory = [];
  String? versionHistoryErrorMessage;
  bool isLoading = false;
  String? errorMessage;

  Future<void> fetchCourses() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      final apiService = CourseApiService();
      final results = await Future.wait([
        apiService.getCourses(),
        apiService.getCourseEnrollmentCounts(),
      ]);
      final apiCourses = results[0] as List<CourseModel>;
      final enrollmentCounts = results[1] as List<CourseEnrollmentCount>;

      // Build enrollment counts map
      _enrollmentCounts.clear();
      for (final count in enrollmentCounts) {
        _enrollmentCounts[count.courseId] = count.enrolledStudentCount;
      }

      _courses = apiCourses
          .map(
            (c) => CourseItem(
              id: c.id,
              name: c.title,
              category: c.category,
              instructor: c.instructor,
              duration: c.duration,
              price: '₹${c.price.toStringAsFixed(0)}',
              students: _enrollmentCounts[c.id] ?? 0,
              rating: 4.8,
              status: c.status,
              thumbnailIcon: Icons.menu_book_rounded,
              thumbnailBgColor: const Color(0xFF16A34A),
            ),
          )
          .toList();
      errorMessage = null;
    } catch (e) {
      debugPrint('Error fetching courses in provider: $e');
      errorMessage = e.toString().replaceFirst('Exception: ', '');
      _courses = [];
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> fetchCourseDetails(String courseId) async {
    isLoading = true;
    versionHistory = [];
    versionHistoryErrorMessage = null;
    notifyListeners();

    try {
      final apiModules = await CourseApiService().getModules(courseId);
      final List<ModuleDetailModel> modules = [];

      for (final m in apiModules) {
        final modId = m.id;
        final title = m.title.isNotEmpty ? m.title : 'Untitled Module';
        List<dynamic> rawLessons = m.lessons;
        try {
          final liveLessons = await CourseApiService().getLessons(
            courseId: courseId,
            moduleId: modId,
          );
          if (liveLessons.isNotEmpty) {
            rawLessons = liveLessons;
          }
        } catch (_) {}

        final List<LessonDetailModel> lessons = [];
        for (var l in rawLessons) {
          if (l is Map<String, dynamic>) {
            final id = (l['_id'] ?? l['id'] ?? '').toString();
            final lTitle = (l['lessonTitle'] ?? l['title'] ?? 'Untitled Lesson')
                .toString();
            final rawType = (l['lessonType'] ?? l['type'] ?? 'Recorded Video')
                .toString();
            final duration = (l['durationOrPages'] ?? l['duration'] ?? '')
                .toString();
            final status = (l['status'] ?? 'Published').toString();
            final isLocked = l['isLocked'] == true;

            LessonType type = LessonType.video;
            if (rawType.toLowerCase().contains('live')) {
              type = LessonType.live;
            } else if (rawType.toLowerCase().contains('pdf') ||
                rawType.toLowerCase().contains('file') ||
                rawType.toLowerCase().contains('doc')) {
              type = LessonType.file;
            }

            lessons.add(
              LessonDetailModel(
                id: id,
                title: lTitle,
                subtitle: duration.isNotEmpty
                    ? '$rawType • $duration'
                    : rawType,
                type: type,
                status: status,
                isLocked: isLocked,
              ),
            );
          }
        }

        modules.add(
          ModuleDetailModel(id: modId, title: title, lessons: lessons),
        );
      }

      CourseItem? existingItem;
      try {
        existingItem = _courses.firstWhere((c) => c.id == courseId);
      } catch (_) {}

      selectedCourseData = CourseDetailModel(
        id: courseId,
        title: existingItem?.name ?? 'Course Details',
        description: 'Course content and curriculum modules.',
        instructor: existingItem?.instructor ?? 'Instructor',
        duration: existingItem?.duration ?? '~10 Months',
        students: existingItem?.students ?? 0,
        price: existingItem?.price ?? 'Free',
        status: existingItem?.status ?? 'Published',
        isBestseller: false,
        modules: modules,
      );

      versionHistory = await _fetchCourseAuditHistory(
        courseId: courseId,
        courseTitle: selectedCourseData?.title ?? '',
      );
    } catch (e) {
      debugPrint('Error fetching details: $e');
      selectedCourseData = CourseDetailModel(
        id: courseId,
        title: 'Course Details',
        description: '',
        instructor: '',
        duration: '',
        students: 0,
        price: '',
        status: 'Published',
        isBestseller: false,
        modules: [],
      );
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  void updateCourseStatus(String courseId, String status) {
    final index = _courses.indexWhere((c) => c.id == courseId);
    if (index != -1) {
      final old = _courses[index];
      _courses[index] = CourseItem(
        id: old.id,
        name: old.name,
        category: old.category,
        instructor: old.instructor,
        duration: old.duration,
        price: old.price,
        students: old.students,
        rating: old.rating,
        status: status,
        language: old.language,
        thumbnailIcon: old.thumbnailIcon,
        thumbnailBgColor: old.thumbnailBgColor,
      );
    }
    if (selectedCourseData != null && selectedCourseData!.id == courseId) {
      selectedCourseData = CourseDetailModel(
        id: selectedCourseData!.id,
        title: selectedCourseData!.title,
        description: selectedCourseData!.description,
        instructor: selectedCourseData!.instructor,
        duration: selectedCourseData!.duration,
        students: selectedCourseData!.students,
        price: selectedCourseData!.price,
        status: status,
        isBestseller: selectedCourseData!.isBestseller,
        modules: selectedCourseData!.modules,
      );
    }
    notifyListeners();
  }

  Future<List<VersionHistoryItem>> _fetchCourseAuditHistory({
    required String courseId,
    required String courseTitle,
  }) async {
    try {
      final query = courseTitle.trim().isNotEmpty
          ? courseTitle.trim()
          : courseId.trim();
      final service = ActivityHistoryService();
      final items = <ActivityLogModel>[];
      var pageNumber = 1;
      var totalPages = 1;
      do {
        final page = await service.fetchHistory(
          tab: HistoryTab.admin,
          type: 'course',
          search: query,
          page: pageNumber,
          limit: 100,
        );
        items.addAll(page.items);
        totalPages = page.pagination.totalPages;
        if (pageNumber < totalPages && page.items.isEmpty) {
          throw StateError(
            'The course audit API reported another page but returned no records.',
          );
        }
        pageNumber++;
      } while (pageNumber <= totalPages);

      final targetId = courseId.trim().toLowerCase();
      final targetTitle = courseTitle.trim().toLowerCase();
      final filtered = items.where((entry) {
        final metaId = (entry.metadata['courseId'] ?? '')
            .toString()
            .trim()
            .toLowerCase();
        final metaName =
            (entry.metadata['courseName'] ??
                    entry.metadata['courseTitle'] ??
                    '')
                .toString()
                .trim()
                .toLowerCase();
        if (targetId.isNotEmpty && metaId == targetId) return true;
        if (targetTitle.isNotEmpty && metaName == targetTitle) return true;
        return false;
      }).toList();

      versionHistoryErrorMessage = null;
      return filtered.map((entry) {
        final ts = !entry.hasTimestamp
            ? ''
            : (entry.formattedDateIST.trim().isNotEmpty
                  ? entry.formattedDateIST.trim()
                  : entry.formattedISTDateTime);
        return VersionHistoryItem(
          id: entry.id,
          action: entry.description.trim().isNotEmpty
              ? entry.description.trim()
              : entry.title,
          author: entry.hasActorName ? entry.actorName.trim() : '',
          timestamp: ts,
        );
      }).toList();
    } catch (e) {
      debugPrint('Could not load course audit history: $e');
      versionHistoryErrorMessage = e.toString().replaceFirst('Exception: ', '');
      return const [];
    }
  }

  void addLesson(String moduleId, LessonDetailModel lesson) {
    if (selectedCourseData == null) return;
    final updatedModules = selectedCourseData!.modules.map((m) {
      if (m.id == moduleId) {
        return ModuleDetailModel(
          id: m.id,
          title: m.title,
          lessons: List<LessonDetailModel>.from(m.lessons)..add(lesson),
        );
      }
      return m;
    }).toList();
    selectedCourseData = CourseDetailModel(
      id: selectedCourseData!.id,
      title: selectedCourseData!.title,
      description: selectedCourseData!.description,
      instructor: selectedCourseData!.instructor,
      duration: selectedCourseData!.duration,
      students: selectedCourseData!.students,
      price: selectedCourseData!.price,
      status: selectedCourseData!.status,
      isBestseller: selectedCourseData!.isBestseller,
      modules: updatedModules,
    );
    notifyListeners();
  }

  void deleteLesson(String moduleId, String lessonId) {
    if (selectedCourseData == null) return;
    final targetModuleId = moduleId.trim();
    final targetLessonId = lessonId.trim();

    final updatedModules = selectedCourseData!.modules.map((m) {
      final normModuleId = m.id.trim();
      if (normModuleId == targetModuleId ||
          normModuleId.isEmpty ||
          targetModuleId.isEmpty) {
        return ModuleDetailModel(
          id: m.id,
          title: m.title,
          lessons: List<LessonDetailModel>.from(m.lessons)
            ..removeWhere(
              (l) =>
                  l.id.trim() == targetLessonId ||
                  l.id.trim().contains(targetLessonId) ||
                  targetLessonId.contains(l.id.trim()),
            ),
        );
      }
      return m;
    }).toList();
    selectedCourseData = CourseDetailModel(
      id: selectedCourseData!.id,
      title: selectedCourseData!.title,
      description: selectedCourseData!.description,
      instructor: selectedCourseData!.instructor,
      duration: selectedCourseData!.duration,
      students: selectedCourseData!.students,
      price: selectedCourseData!.price,
      status: selectedCourseData!.status,
      isBestseller: selectedCourseData!.isBestseller,
      modules: updatedModules,
    );
    notifyListeners();
  }

  Future<void> updateCourse(CourseItem course) async {
    final index = _courses.indexWhere((c) => c.id == course.id);
    if (index != -1) {
      _courses[index] = course;
      notifyListeners();
    }
  }

  void toggleLock(String moduleId, String id) {}
}
