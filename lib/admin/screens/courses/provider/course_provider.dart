import 'package:flutter/material.dart';
import '../../../../services/student_api_service.dart';
import '../../../service/course/course_api_service.dart';

class CourseProvider extends ChangeNotifier {
  final CourseApiService _apiService = CourseApiService();

  bool _isDisposed = false;

  List<CourseModel> _allCourses = [];
  List<CourseModel> _filteredCourses = [];
  
  CourseModel? _selectedCourse;
  bool _isLoading = false;
  bool _isCreating = false; 
  bool _isFetchingSingle = false;
  String? _errorMessage;

  // Filter and Search States
  String _searchQuery = '';
  String _selectedCategory = 'All Categories';

  @override
  void dispose() {
    _isDisposed = true;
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
  String? get errorMessage => _errorMessage;
  List<CourseModel> get courses => _filteredCourses;
  String get searchQuery => _searchQuery;
  String get selectedCategory => _selectedCategory;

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
  // Fetch all courses (GET)
  // ==========================================
  Future<void> fetchCourses({bool forceRefresh = false}) {
    if (_isDisposed) return Future.value();
    if (!forceRefresh && _allCourses.isNotEmpty) {
      return Future.value();
    }
    if (_inFlightFetchCourses != null) {
      return _inFlightFetchCourses!;
    }
    _inFlightFetchCourses = _fetchCoursesInternal(forceRefresh: forceRefresh).whenComplete(() {
      _inFlightFetchCourses = null;
    });
    return _inFlightFetchCourses!;
  }

  Future<void> _fetchCoursesInternal({bool forceRefresh = false}) async {
    _isLoading = true;
    _errorMessage = null;
    _safeNotifyListeners();

    try {
      final response = await _apiService.getCourses(forceRefresh: forceRefresh);
      if (_isDisposed) return;
      _allCourses = response;
      _applyFilters();
      _errorMessage = null;
    } catch (e) {
      if (_isDisposed) return;
      debugPrint('Error loading courses: $e');
      _errorMessage = e.toString();
    } finally {
      if (!_isDisposed) {
        _isLoading = false;
        _safeNotifyListeners();
      }
    }

    if (!_isDisposed) {
      // Sync student counts in background without blocking course UI
      _syncStudentCountsInBackground();
    }
  }

  Future<void> _syncStudentCountsInBackground() async {
    try {
      final res = await StudentApiService().fetchStudents(page: 1, limit: 100);
      if (_isDisposed) return;
      if (res.data.isNotEmpty) {
        final Map<String, int> counts = {};
        for (final s in res.data) {
          final courseName = s.course.trim().toLowerCase();
          final courseId = s.enrolledCourse.id.trim().toLowerCase();
          if (courseName.isNotEmpty) {
            counts[courseName] = (counts[courseName] ?? 0) + 1;
          }
          if (courseId.isNotEmpty) {
            counts[courseId] = (counts[courseId] ?? 0) + 1;
          }
        }

        if (_isDisposed) return;
        _allCourses = _allCourses.map((c) {
          final countByName = counts[c.title.trim().toLowerCase()] ?? 0;
          final countById = counts[c.id.trim().toLowerCase()] ?? 0;
          final realCount = countByName > countById ? countByName : countById;
          return c.copyWith(students: realCount > c.students ? realCount : c.students);
        }).toList();
        _applyFilters();
        _safeNotifyListeners();
      }
    } catch (e) {
      debugPrint('Note: Background student count sync: $e');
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

  // ==========================================
  // Toggle Publish / Draft Status
  // ==========================================
  Future<CourseModel> toggleCourseStatus(CourseModel course) async {
    final newStatus = (course.status.toLowerCase() == 'published') ? 'Draft' : 'Published';
    final updatedCourse = course.copyWith(status: newStatus);

    // Optimistic local update
    final index = _allCourses.indexWhere((c) => c.id == course.id);
    if (index != -1) {
      _allCourses[index] = updatedCourse;
      _applyFilters();
      _safeNotifyListeners();
    }

    try {
      final serverCourse = await _apiService.togglePublishStatus(course);
      if (_isDisposed) return serverCourse;
      if (index != -1) {
        _allCourses[index] = serverCourse;
        _applyFilters();
        _safeNotifyListeners();
      }
      return serverCourse;
    } catch (e) {
      if (_isDisposed) rethrow;
      // Revert on failure
      if (index != -1) {
        _allCourses[index] = course;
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
        _allCourses.removeWhere((c) => c.id == id);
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
    _applyFilters();
    _safeNotifyListeners();
  }

  void filterCategory(String category) {
    _selectedCategory = category;
    _applyFilters();
    _safeNotifyListeners();
  }

  void clearFilters() {
    _searchQuery = '';
    _selectedCategory = 'All Categories';
    _applyFilters();
    _safeNotifyListeners();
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