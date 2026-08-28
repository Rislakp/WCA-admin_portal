import 'package:flutter/foundation.dart';
import '../model/faculty_model.dart';
import '../../../../services/faculty_api_service.dart';

class FacultyProvider with ChangeNotifier {
  final FacultyApiService _apiService = FacultyApiService();

  List<FacultyModel> _facultyList = [];
  List<FacultyModel> _allFacultyList = [];

  bool _isLoading = false;
  String? _errorMessage;

  String _selectedDepartment = 'All Departments';
  String _selectedStatus = 'All Status';
  String _searchQuery = '';

  FacultyProvider() {
    fetchFaculty();
  }

  List<FacultyModel> get facultyList => _facultyList;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String get selectedDepartment => _selectedDepartment;
  String get selectedStatus => _selectedStatus;
  String get searchQuery => _searchQuery;

  /// Fetches faculty list with optional API or seed data fallback.
  Future<void> fetchFaculty({bool showLoading = true}) async {
    if (showLoading) {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();
    }

    try {
      final deptParam = _selectedDepartment == 'All Departments' ? null : _selectedDepartment;
      final statusParam = _selectedStatus == 'All Status' ? null : _selectedStatus;
      final searchParam = _searchQuery.trim().isEmpty ? null : _searchQuery.trim();

      final result = await _apiService.fetchFaculty(
        page: 1,
        limit: 50,
        search: searchParam,
        department: deptParam,
        status: statusParam,
      );

      _allFacultyList = result;
      _applyLocalFilters();
      _errorMessage = null;
    } catch (e) {
      debugPrint('Error fetching faculty: $e');
      _errorMessage = e.toString().replaceAll('Exception: ', '');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void _applyLocalFilters() {
    _facultyList = _allFacultyList.where((f) {
      final matchesSearch = _searchQuery.trim().isEmpty ||
          f.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          f.email.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          f.department.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          f.role.toLowerCase().contains(_searchQuery.toLowerCase());

      final matchesDept = _selectedDepartment == 'All Departments' ||
          f.department.toLowerCase() == _selectedDepartment.toLowerCase();

      final matchesStatus = _selectedStatus == 'All Status' ||
          f.status.toLowerCase() == _selectedStatus.toLowerCase();

      return matchesSearch && matchesDept && matchesStatus;
    }).toList();
  }

  void filterDepartment(String department) {
    _selectedDepartment = department;
    _applyLocalFilters();
    notifyListeners();
  }

  void filterStatus(String status) {
    _selectedStatus = status;
    _applyLocalFilters();
    notifyListeners();
  }

  void searchFaculty(String query) {
    _searchQuery = query;
    _applyLocalFilters();
    notifyListeners();
  }

  void resetFilters() {
    _selectedDepartment = 'All Departments';
    _selectedStatus = 'All Status';
    _searchQuery = '';
    _applyLocalFilters();
    notifyListeners();
  }

  Future<void> addFaculty(FacultyModel newFaculty) async {
    _allFacultyList.insert(0, newFaculty);
    _applyLocalFilters();
    notifyListeners();
    try {
      await _apiService.addFaculty(newFaculty);
    } catch (e) {
      debugPrint('Error adding faculty via API: $e');
    }
  }

  Future<void> editFaculty(FacultyModel updatedFaculty) async {
    final index = _allFacultyList.indexWhere((f) => f.id == updatedFaculty.id);
    if (index != -1) {
      _allFacultyList[index] = updatedFaculty;
      _applyLocalFilters();
      notifyListeners();
    }
    try {
      await _apiService.updateFaculty(updatedFaculty);
    } catch (e) {
      debugPrint('Error updating faculty via API: $e');
    }
  }

  Future<bool> deleteFaculty(String id) async {
    _allFacultyList.removeWhere((f) => f.id == id);
    _applyLocalFilters();
    notifyListeners();
    try {
      return await _apiService.deleteFaculty(id);
    } catch (e) {
      debugPrint('Error deleting faculty via API: $e');
      return false;
    }
  }
}
