import 'dart:async';

import 'package:flutter/material.dart';
import 'package:homeopathy/models/batch_clone_models.dart';
import '../../../service/course/course_api_service.dart';

class CourseProvider extends ChangeNotifier {
  final CourseApiService _apiService;

  CourseProvider({CourseApiService? apiService})
    : _apiService = apiService ?? CourseApiService();

  bool _isDisposed = false;
  Timer? _searchDebounce;

  List<CourseModel> _allCourses = [];
  List<CourseModel> _filteredCourses = [];
  final Map<String, int> _enrollmentCounts = {};
  bool _isLoadingEnrollmentCounts = false;
  String? _enrollmentCountError;

  CourseModel? _selectedCourse;
  bool _isLoading = false;
  bool _isCreating = false;
  bool _isFetchingSingle = false;
  String? _errorMessage;

  // Pagination States
  int _currentPage = 1;
  int _pageSize = 20;
  bool _showAll = false;
  int _totalCourses = 0;
  int _totalPages = 1;
  int? _publishedCount;

  // Filter and Search States
  String _searchQuery = '';
  String _selectedCategory = 'All Categories';

  @override
  void dispose() {
    _isDisposed = true;
    _searchDebounce?.cancel();
    super.dispose();
  }

  void _safeNotifyListeners() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  // Getters
  bool get isLoading => _isLoading;
  bool get isCreating => _isCreating;
  bool get isFetchingSingle => _isFetchingSingle;
  CourseModel? get selectedCourse => _selectedCourse;
  CourseApiService get apiService => _apiService;
  String? get errorMessage => _errorMessage;
  List<CourseModel> get courses => _filteredCourses;
  List<CourseModel> get allCourses => _allCourses;
  String get searchQuery => _searchQuery;
  String get selectedCategory => _selectedCategory;
  int get currentPage => _currentPage;
  int get pageSize => _pageSize;
  bool get showAll => _showAll;
  int get totalCourses => _totalCourses;
  int get totalPages => _totalPages;
  bool get hasPreviousPage => !_showAll && _currentPage > 1;
  bool get hasNextPage => !_showAll && _currentPage < _totalPages;
  int get publishedCount =>
      _publishedCount ??
      _allCourses.where((c) => c.status.toLowerCase() == 'published').length;

  int getEnrollmentCount(String courseId) => _enrollmentCounts[courseId] ?? 0;
  int? getKnownEnrollmentCount(String courseId) => _enrollmentCounts[courseId];
  bool get isLoadingEnrollmentCounts => _isLoadingEnrollmentCounts;
  String? get enrollmentCountError => _enrollmentCountError;

  // ==========================================
  // Fetch single course by ID (GET /api/courses/:id)
  // ==========================================
  Future<CourseModel?> fetchCourseById(String id) async {
    _isFetchingSingle = true;
    _errorMessage = null;
    _safeNotifyListeners();

    try {
      final course = await _apiService.getCourseById(id);
      if (_isDisposed) return null;
      _selectedCourse = course;
      return course;
    } catch (e) {
      if (_isDisposed) return null;
      debugPrint('Error fetching single course: $e');
      _errorMessage = e.toString();
      rethrow;
    } finally {
      if (!_isDisposed) {
        _isFetchingSingle = false;
        _safeNotifyListeners();
      }
    }
  }

  Future<void>? _inFlightFetchCourses;

  // ==========================================
  // Fetch courses (GET, paginated or all)
  // ==========================================
  Future<void> fetchCourses({
    bool forceRefresh = false,
    int? page,
    int? limit,
    bool? showAll,
  }) {
    if (_isDisposed) return Future.value();
    final hasExplicitParams = page != null || limit != null || showAll != null;
    if (page != null) _currentPage = page < 1 ? 1 : page;
    if (limit != null) _pageSize = limit < 1 ? 20 : limit;
    if (showAll != null) _showAll = showAll;

    if (!forceRefresh && !hasExplicitParams && _allCourses.isNotEmpty) {
      return Future.value();
    }
    if (_inFlightFetchCourses != null && !hasExplicitParams && !forceRefresh) {
      return _inFlightFetchCourses!;
    }
    _inFlightFetchCourses = _fetchCoursesInternal().whenComplete(() {
      _inFlightFetchCourses = null;
    });
    return _inFlightFetchCourses!;
  }

  Future<void> _fetchCoursesInternal() async {
    _isLoading = true;
    _errorMessage = null;
    _safeNotifyListeners();

    try {
      final countsFuture = refreshEnrollmentCounts();
      final result = await _apiService.getCoursesPaginated(
        page: _currentPage,
        limit: _pageSize,
        search: _searchQuery,
        category: _selectedCategory == 'All Categories'
            ? null
            : _selectedCategory,
        all: _showAll,
      );
      if (_isDisposed) return;
      _allCourses = result.courses;
      _totalCourses = result.pagination.total;
      _totalPages = result.pagination.totalPages;
      _currentPage = result.pagination.page;
      _publishedCount = result.publishedCount;
      _applyFilters();
      _errorMessage = null;
      await countsFuture;
    } catch (e) {
      if (_isDisposed) return;
      debugPrint('Error loading courses: $e');
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
    } finally {
      if (!_isDisposed) {
        _isLoading = false;
        _safeNotifyListeners();
      }
    }

    // Courses render immediately with their enrolled student counts.
  }

  Future<void> setPage(int page) {
    final target = page.clamp(1, _totalPages > 0 ? _totalPages : 1);
    if (target == _currentPage && !_showAll && _allCourses.isNotEmpty) {
      return Future.value();
    }
    return fetchCourses(forceRefresh: true, page: target, showAll: false);
  }

  Future<void> nextPage() {
    if (!hasNextPage) return Future.value();
    return setPage(_currentPage + 1);
  }

  Future<void> previousPage() {
    if (!hasPreviousPage) return Future.value();
    return setPage(_currentPage - 1);
  }

  Future<void> setPageSize(int size) {
    return fetchCourses(
      forceRefresh: true,
      page: 1,
      limit: size,
      showAll: false,
    );
  }

  Future<void> setShowAll(bool value) {
    return fetchCourses(forceRefresh: true, page: 1, showAll: value);
  }

  Future<void> refreshEnrollmentCounts() async {
    if (_isDisposed) return;
    _isLoadingEnrollmentCounts = true;
    _enrollmentCountError = null;
    _enrollmentCounts.clear();
    _safeNotifyListeners();
    try {
      final counts = await _apiService.getCourseEnrollmentCounts();
      if (_isDisposed) return;
      for (final count in counts) {
        if (count.courseId.trim().isNotEmpty) {
          _enrollmentCounts[count.courseId] = count.enrolledStudentCount;
        }
      }
    } catch (error) {
      if (_isDisposed) return;
      _enrollmentCountError = error.toString().replaceAll('Exception: ', '');
      _enrollmentCounts.clear();
    } finally {
      if (!_isDisposed) {
        _isLoadingEnrollmentCounts = false;
        _safeNotifyListeners();
      }
    }
  }

  Future<void> loadCourses() => fetchCourses();

  // CRUD Operations
  Future<void> addCourse(CourseModel course) async {
    _isCreating = true;
    _isLoading = true;
    _safeNotifyListeners();

    try {
      final response = await _apiService.createCourse(
        course: course,
        courseTitle: course.title,
        instructor: course.instructor,
        category: course.category,
        price: course.price,
        duration: course.duration,
        status: course.status,
        description: course.description,
        courseBanner: course.courseBanner,
      );
      if (_isDisposed) return;
      _allCourses.insert(0, response);
      _totalCourses = _totalCourses + 1;
      if (response.status.toLowerCase() == 'published' &&
          _publishedCount != null) {
        _publishedCount = _publishedCount! + 1;
      }
      _applyFilters();
    } catch (e) {
      if (_isDisposed) return;
      debugPrint('Error adding course: $e');
      rethrow;
    } finally {
      if (!_isDisposed) {
        _isCreating = false;
        _isLoading = false;
        _safeNotifyListeners();
      }
    }
  }

  Future<void> updateCourse(CourseModel course) async {
    _isLoading = true;
    _safeNotifyListeners();

    try {
      final response = await _apiService.updateCourse(
        course: course,
        id: course.id,
        courseTitle: course.title,
        instructor: course.instructor,
        category: course.category,
        price: course.price,
        duration: course.duration,
        status: course.status,
        description: course.description,
        courseBanner: course.courseBanner,
      );
      if (_isDisposed) return;
      final index = _allCourses.indexWhere((c) => c.id == course.id);
      if (index != -1) {
        _allCourses[index] = response;
        _applyFilters();
      }
    } catch (e) {
      if (_isDisposed) return;
      debugPrint('Error updating course: $e');
      rethrow;
    } finally {
      if (!_isDisposed) {
        _isLoading = false;
        _safeNotifyListeners();
      }
    }
  }

  Future<ModuleAccessUpdateResponse> updateModuleAccess({
    required String courseId,
    required String moduleId,
    required String accessState,
    DateTime? unlockAt,
  }) {
    return _apiService.updateModuleAccess(
      courseId: courseId,
      moduleId: moduleId,
      accessState: accessState,
      unlockAt: unlockAt,
    );
  }

  Future<LessonAccessUpdateResponse> updateLessonAccess({
    required String courseId,
    required String moduleId,
    required String lessonId,
    required String accessState,
    DateTime? unlockAt,
  }) {
    return _apiService.updateLessonAccess(
      courseId: courseId,
      moduleId: moduleId,
      lessonId: lessonId,
      accessState: accessState,
      unlockAt: unlockAt,
    );
  }

  // ==========================================
  // Toggle Publish / Draft Status
  // ==========================================
  Future<CourseModel> toggleCourseStatus(
    CourseModel course, {
    bool? publish,
  }) async {
    final bool targetPublish =
        publish ?? (course.status.toLowerCase() != 'published');
    final newStatus = targetPublish ? 'Published' : 'Draft';
    final updatedCourse = course.copyWith(status: newStatus);

    // Optimistic local update
    final index = _allCourses.indexWhere((c) => c.id == course.id);
    if (index != -1) {
      _allCourses[index] = updatedCourse;
      if (_selectedCourse?.id == course.id) {
        _selectedCourse = updatedCourse;
      }
      _applyFilters();
      _safeNotifyListeners();
    }

    try {
      final serverCourse = publish == null
          ? await _apiService.togglePublishStatus(course)
          : await _apiService.setPublishStatus(
              course,
              publish: targetPublish,
            );
      if (_isDisposed) return serverCourse;
      if (index != -1) {
        _allCourses[index] = serverCourse;
      }
      if (_selectedCourse?.id == course.id) {
        _selectedCourse = serverCourse;
      }
      final wasPublished = course.status.toLowerCase() == 'published';
      final isNowPublished = serverCourse.status.toLowerCase() == 'published';
      if (_publishedCount != null && wasPublished != isNowPublished) {
        _publishedCount = isNowPublished
            ? _publishedCount! + 1
            : (_publishedCount! > 0 ? _publishedCount! - 1 : 0);
      }
      _applyFilters();
      _safeNotifyListeners();
      return serverCourse;
    } catch (e) {
      if (_isDisposed) rethrow;
      // Revert on failure
      if (index != -1) {
        _allCourses[index] = course;
        if (_selectedCourse?.id == course.id) {
          _selectedCourse = course;
        }
        _applyFilters();
        _safeNotifyListeners();
      }
      debugPrint('Error toggling course status: $e');
      rethrow;
    }
  }

  Future<void> deleteCourse(String id) async {
    _isLoading = true;
    _safeNotifyListeners();

    try {
      final success = await _apiService.deleteCourse(id);
      if (_isDisposed) return;
      if (success) {
        final removed = _allCourses.where((c) => c.id == id).toList();
        _allCourses.removeWhere((c) => c.id == id);
        if (_totalCourses > 0) {
          _totalCourses = _totalCourses - 1;
        }
        if (_publishedCount != null &&
            removed.any((c) => c.status.toLowerCase() == 'published') &&
            _publishedCount! > 0) {
          _publishedCount = _publishedCount! - 1;
        }
        _applyFilters();
      }
    } catch (e) {
      if (_isDisposed) return;
      debugPrint('Error deleting course: $e');
      rethrow;
    } finally {
      if (!_isDisposed) {
        _isLoading = false;
        _safeNotifyListeners();
      }
    }
  }

  // ==========================================
  // Search & Filtering Logic
  // ==========================================
  void searchCourses(String query) {
    _searchQuery = query;
    _currentPage = 1;
    _applyFilters();
    _safeNotifyListeners();

    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (!_isDisposed) {
        fetchCourses(forceRefresh: true, page: 1);
      }
    });
  }

  void filterCategory(String category) {
    _selectedCategory = category;
    _currentPage = 1;
    _applyFilters();
    _safeNotifyListeners();
    fetchCourses(forceRefresh: true, page: 1);
  }

  void clearFilters() {
    _searchDebounce?.cancel();
    _searchQuery = '';
    _selectedCategory = 'All Categories';
    _currentPage = 1;
    _applyFilters();
    _safeNotifyListeners();
    fetchCourses(forceRefresh: true, page: 1);
  }

  void _applyFilters() {
    List<CourseModel> result = List.from(_allCourses);

    if (_searchQuery.trim().isNotEmpty) {
      final q = _searchQuery.toLowerCase().trim();
      result = result.where((c) {
        return c.title.toLowerCase().contains(q) ||
            c.instructor.toLowerCase().contains(q) ||
            c.category.toLowerCase().contains(q);
      }).toList();
    }

    if (_selectedCategory != 'All Categories') {
      result = result.where((c) => c.category == _selectedCategory).toList();
    }

    _filteredCourses = result;
  }
}
