import 'package:flutter/material.dart';
import '../admin/service/course/course_api_service.dart';

class CourseProvider extends ChangeNotifier {
  final CourseApiService _apiService = CourseApiService();

  List<CourseModel> _allCourses = [];
  List<CourseModel> _filteredCourses = [];
  CourseModel? _selectedCourse;
  bool _isLoading = false;
  bool _isFetchingSingle = false;

  // Filter States
  String _searchQuery = '';
  String _selectedCategory = 'All Categories';

  // Getters
  bool get isLoading => _isLoading;
  bool get isFetchingSingle => _isFetchingSingle;
  CourseModel? get selectedCourse => _selectedCourse;
  List<CourseModel> get courses => _filteredCourses;
  String get searchQuery => _searchQuery;
  String get selectedCategory => _selectedCategory;

  // Fetch single course by ID
  Future<CourseModel?> fetchCourseById(String id) async {
    _isFetchingSingle = true;
    notifyListeners();

    try {
      final course = await _apiService.getCourseById(id);
      _selectedCourse = course;
      return course;
    } catch (e) {
      debugPrint('Error fetching course by ID: $e');
      rethrow;
    } finally {
      _isFetchingSingle = false;
      notifyListeners();
    }
  }

  // Load courses via API
  Future<void> loadCourses() async {
    _isLoading = true;
    notifyListeners();

    try {
      _allCourses = await _apiService.getCourses();
    } catch (e) {
      debugPrint('Error loading courses from API: $e');
    } finally {
      _isLoading = false;
      _applyFilters();
      notifyListeners();
    }
  }

  // CRUD Operations
  Future<void> addCourse(CourseModel course) async {
    _isLoading = true;
    notifyListeners();
    try {
      final created = await _apiService.createCourse(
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
      _allCourses.insert(0, created);
    } catch (e) {
      debugPrint('Error adding course: $e');
    } finally {
      _isLoading = false;
      _applyFilters();
      notifyListeners();
    }
  }

  Future<CourseModel> updateCourse(CourseModel course) async {
    _isLoading = true;
    notifyListeners();
    try {
      final updated = await _apiService.updateCourse(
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
      final index = _allCourses.indexWhere(
        (c) => c.id == course.id || (course.courseId.isNotEmpty && c.courseId == course.courseId),
      );
      if (index != -1) {
        _allCourses[index] = updated;
      }
      return updated;
    } catch (e) {
      debugPrint('Error updating course: $e');
      rethrow;
    } finally {
      _isLoading = false;
      _applyFilters();
      notifyListeners();
    }
  }

  Future<CourseModel> toggleCourseStatus(CourseModel course) async {
    _isLoading = true;
    notifyListeners();
    try {
      final updated = await _apiService.togglePublishStatus(course);
      final index = _allCourses.indexWhere(
        (c) => c.id == course.id || (course.courseId.isNotEmpty && c.courseId == course.courseId),
      );
      if (index != -1) {
        _allCourses[index] = updated;
      }
      return updated;
    } catch (e) {
      debugPrint('Error toggling course status in provider: $e');
      rethrow;
    } finally {
      _isLoading = false;
      _applyFilters();
      notifyListeners();
    }
  }

  Future<void> deleteCourse(String id) async {
    _isLoading = true;
    notifyListeners();
    try {
      final success = await _apiService.deleteCourse(id);
      if (success) {
        _allCourses.removeWhere((c) => c.id == id);
      }
    } catch (e) {
      debugPrint('Error deleting course: $e');
    } finally {
      _isLoading = false;
      _applyFilters();
      notifyListeners();
    }
  }

  // Search
  void searchCourses(String query) {
    _searchQuery = query;
    _applyFilters();
    notifyListeners();
  }

  // Category Filtering
  void filterCategory(String category) {
    _selectedCategory = category;
    _applyFilters();
    notifyListeners();
  }

  // Reset Filters
  void clearFilters() {
    _searchQuery = '';
    _selectedCategory = 'All Categories';
    _applyFilters();
    notifyListeners();
  }

  // Helper filter executor
  void _applyFilters() {
    List<CourseModel> result = List.from(_allCourses);

    // Search by title, instructor, or category
    if (_searchQuery.trim().isNotEmpty) {
      final q = _searchQuery.toLowerCase().trim();
      result = result.where((c) {
        return c.title.toLowerCase().contains(q) ||
            c.instructor.toLowerCase().contains(q) ||
            c.category.toLowerCase().contains(q);
      }).toList();
    }

    // Filter by Category Dropdown
    if (_selectedCategory != 'All Categories') {
      result = result.where((c) => c.category == _selectedCategory).toList();
    }

    _filteredCourses = result;
  }
}
