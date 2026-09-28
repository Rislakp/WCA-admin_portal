import 'package:flutter/material.dart';
import '../../../../services/student_api_service.dart';
import '../../../service/course/course_api_service.dart';

class CourseProvider extends ChangeNotifier {
  final CourseApiService _apiService = CourseApiService();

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
    notifyListeners();

    try {
      final course = await _apiService.getCourseById(id);
      _selectedCourse = course;
      return course;
    } catch (e) {
      debugPrint('Error fetching single course: $e');
      _errorMessage = e.toString();
      rethrow;
    } finally {
      _isFetchingSingle = false;
      notifyListeners();
    }
  }

  // ==========================================
  // Fetch all courses (GET)
  // ==========================================
  Future<void> fetchCourses() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final response = await _apiService.getCourses();
      _allCourses = response;
      _applyFilters();
      _errorMessage = null;
    } catch (e) {
      debugPrint('Error loading courses: $e');
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }

    // Sync student counts in background without blocking course UI
    _syncStudentCountsInBackground();
  }

  Future<void> _syncStudentCountsInBackground() async {
    try {
      final res = await StudentApiService().fetchStudents(page: 1, limit: 100);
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

        _allCourses = _allCourses.map((c) {
          final countByName = counts[c.title.trim().toLowerCase()] ?? 0;
          final countById = counts[c.id.trim().toLowerCase()] ?? 0;
          final realCount = countByName > countById ? countByName : countById;
          return c.copyWith(students: realCount > c.students ? realCount : c.students);
        }).toList();
        _applyFilters();
        notifyListeners();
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
    notifyListeners();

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
      _allCourses.insert(0, response);
      _applyFilters();
    } catch (e) {
      debugPrint('Error adding course: $e');
      rethrow;
    } finally {
      _isCreating = false;
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> updateCourse(CourseModel course) async {
    _isLoading = true;
    notifyListeners();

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
      final index = _allCourses.indexWhere((c) => c.id == course.id);
      if (index != -1) {
        _allCourses[index] = response;
        _applyFilters();
      }
    } catch (e) {
      debugPrint('Error updating course: $e');
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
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
      notifyListeners();
    }

    try {
      final serverCourse = await _apiService.togglePublishStatus(course);
      if (index != -1) {
        _allCourses[index] = serverCourse;
        _applyFilters();
        notifyListeners();
      }
      return serverCourse;
    } catch (e) {
      // Revert on failure
      if (index != -1) {
        _allCourses[index] = course;
        _applyFilters();
        notifyListeners();
      }
      debugPrint('Error toggling course status: $e');
      rethrow;
    }
  }

  Future<void> deleteCourse(String id) async {
    _isLoading = true;
    notifyListeners();

    try {
      final success = await _apiService.deleteCourse(id);
      if (success) {
        _allCourses.removeWhere((c) => c.id == id);
        _applyFilters();
      }
    } catch (e) {
      debugPrint('Error deleting course: $e');
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // ==========================================
  // Search & Filtering Logic
  // ==========================================
  void searchCourses(String query) {
    _searchQuery = query;
    _applyFilters();
    notifyListeners();
  }

  void filterCategory(String category) {
    _selectedCategory = category;
    _applyFilters();
    notifyListeners();
  }

  void clearFilters() {
    _searchQuery = '';
    _selectedCategory = 'All Categories';
    _applyFilters();
    notifyListeners();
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