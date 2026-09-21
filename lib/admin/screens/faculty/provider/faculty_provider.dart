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

  Future<FacultyModel> createFaculty({
    required String fullName,
    required String email,
    required String phoneNumber,
    required String department,
    required String role,
    required String status,
    required String qualification,
    String? profileImage,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final created = await _apiService.createFaculty(
        fullName: fullName,
        email: email,
        phoneNumber: phoneNumber,
        department: department,
        role: role,
        status: status,
        qualification: qualification,
        profileImage: profileImage,
      );
      // Insert the newly created faculty and then refresh the full list to get complete data (including image URL)
      _allFacultyList.insert(0, created);
      // Refresh from server to obtain any additional fields like image URL
      await fetchFaculty(showLoading: false);
      _applyLocalFilters();
      return created;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> addFaculty(FacultyModel newFaculty) async {
    await createFaculty(
      fullName: newFaculty.name,
      email: newFaculty.email,
      phoneNumber: newFaculty.phone,
      department: newFaculty.department,
      role: newFaculty.role,
      status: newFaculty.status,
      qualification: newFaculty.qualification ?? '',
      profileImage: newFaculty.profileImage,
    );
  }

  Future<FacultyModel> updateFaculty({
    required String id,
    required String fullName,
    required String email,
    required String phoneNumber,
    required String department,
    required String role,
    required String status,
    required String qualification,
    String? profileImage,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final updated = await _apiService.updateFacultyById(
        id: id,
        fullName: fullName,
        email: email,
        phoneNumber: phoneNumber,
        department: department,
        role: role,
        status: status,
        qualification: qualification,
        profileImage: profileImage,
      );
      final index = _allFacultyList.indexWhere((f) => f.id == id);
      if (index != -1) {
        _allFacultyList[index] = updated;
      }
      // Refresh from server to ensure profileImage URL is up‑to‑date
      await fetchFaculty(showLoading: false);
      _applyLocalFilters();
      return updated;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> editFaculty(FacultyModel updatedFaculty) async {
    await updateFaculty(
      id: updatedFaculty.id,
      fullName: updatedFaculty.name,
      email: updatedFaculty.email,
      phoneNumber: updatedFaculty.phone,
      department: updatedFaculty.department,
      role: updatedFaculty.role,
      status: updatedFaculty.status,
      qualification: updatedFaculty.qualification ?? '',
      profileImage: updatedFaculty.profileImage,
    );
  }

  Future<bool> deleteFaculty(String id) async {
    try {
      final success = await _apiService.deleteFaculty(id);
      if (success) {
        _allFacultyList.removeWhere((f) => f.id == id);
        _applyLocalFilters();
        notifyListeners();
      }
      return success;
    } catch (e) {
      debugPrint('Error deleting faculty via API: $e');
      rethrow;
    }
  }
}
