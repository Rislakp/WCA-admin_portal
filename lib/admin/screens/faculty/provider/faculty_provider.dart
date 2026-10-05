import 'dart:async';
import 'package:flutter/foundation.dart';
import '../model/faculty_model.dart';
import '../utils/faculty_trace.dart';
import '../../../../services/faculty_api_service.dart';

class FacultyProvider with ChangeNotifier {
  FacultyProvider({FacultyApiService? apiService, bool fetchOnCreate = true})
    : _apiService = apiService ?? FacultyApiService() {
    if (fetchOnCreate) fetchFaculty();
  }

  final FacultyApiService _apiService;

  List<FacultyModel> _facultyList = [];
  List<FacultyModel> _allFacultyList = [];

  bool _isLoading = false;
  String? _errorMessage;

  // Pagination State
  int _currentPage = 1;
  int _pageSize = 20;
  int _totalFaculty = 0;
  int _totalPages = 1;

  String _selectedDepartment = 'All Departments';
  String _selectedStatus = 'All Status';
  String _searchQuery = '';
  Timer? _debounceTimer;

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _debounceTimer?.cancel();
    super.dispose();
  }

  @override
  void notifyListeners() {
    if (!_disposed) {
      super.notifyListeners();
    }
  }

  List<FacultyModel> get facultyList => _facultyList;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  int get currentPage => _currentPage;
  int get pageSize => _pageSize;
  int get totalFaculty => _totalFaculty;
  int get totalPages => _totalPages;
  String get selectedDepartment => _selectedDepartment;
  String get selectedStatus => _selectedStatus;
  String get searchQuery => _searchQuery;

  Future<void>? _inFlightFetch;

  /// Fetches faculty list with server-side pagination support and in-flight deduplication.
  Future<void> fetchFaculty({
    bool showLoading = true,
    int? page,
    bool force = false,
  }) {
    if (_disposed) return Future.value();
    // Cache guard: skip fetch if data already loaded and nothing changed.
    // Bypassed when force=true (triggered by search/filter changes).
    if (!force &&
        _allFacultyList.isNotEmpty &&
        page == null &&
        _inFlightFetch == null) {
      return Future.value();
    }
    // Deduplication: only join the in-flight future when NOT forced.
    // A forced fetch (search/filter change) must NOT reuse an old in-flight
    // request that was built with different search parameters.
    if (!force && _inFlightFetch != null) {
      debugPrint(
        '[FacultyProvider] Deduplicating in-flight fetchFaculty request',
      );
      return _inFlightFetch!;
    }
    // If there is an old in-flight fetch when we force a new one, we let it
    // complete in the background; _searchRequestId guarantees its result will
    // be treated as stale and discarded.
    late final Future<void> trackedFetch;
    trackedFetch =
        _fetchFacultyInternal(
          showLoading: showLoading,
          page: page,
          force: force,
        ).whenComplete(() {
          if (identical(_inFlightFetch, trackedFetch)) _inFlightFetch = null;
        });
    _inFlightFetch = trackedFetch;
    return trackedFetch;
  }

  int _searchRequestId = 0;

  Future<void> _fetchFacultyInternal({
    bool showLoading = true,
    int? page,
    bool force = false,
  }) async {
    final int currentRequestId = ++_searchRequestId;
    if (page != null) _currentPage = page;

    if (showLoading) {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();
    }

    try {
      final deptParam = _selectedDepartment == 'All Departments'
          ? null
          : _selectedDepartment;
      final statusParam = _selectedStatus == 'All Status'
          ? null
          : _selectedStatus;
      final searchParam = _searchQuery.trim().isEmpty
          ? null
          : _searchQuery.trim();

      final res = await _apiService.fetchFaculty(
        page: _currentPage,
        limit: _pageSize,
        search: searchParam,
        department: deptParam,
        status: statusParam,
        forceRefresh: force,
      );

      if (_disposed || currentRequestId != _searchRequestId) {
        return;
      }

      _allFacultyList = res.data;
      for (final member in _allFacultyList.where(
        (member) =>
            member.id == '6ab235367673467c98bb3829' ||
            member.id == '6ab0e514c4462b7d9aa36fbf',
      )) {
        traceFacultyObject('[FACULTY TRACE 001] PROVIDER STORED', member);
      }
      _currentPage = res.pagination.page;
      _pageSize = res.pagination.limit;
      _totalFaculty = res.pagination.total;
      _totalPages = res.pagination.totalPages > 0
          ? res.pagination.totalPages
          : 1;

      _applyLocalFilters();
      _errorMessage = null;
    } catch (e) {
      if (_disposed || currentRequestId != _searchRequestId) return;
      debugPrint('Error fetching faculty: $e');
      _errorMessage = e.toString().replaceAll('Exception: ', '');
    } finally {
      if (!_disposed && currentRequestId == _searchRequestId) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  void setPage(int page) {
    if (page < 1 || page > _totalPages) return;
    fetchFaculty(showLoading: true, page: page);
  }

  void setPageSize(int size) {
    if (_pageSize == size) return;
    _pageSize = size;
    _currentPage = 1;
    fetchFaculty(showLoading: true, force: true);
  }

  void _applyLocalFilters() {
    _facultyList = _allFacultyList.where((f) {
      final matchesSearch =
          _searchQuery.trim().isEmpty ||
          f.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          f.email.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          f.department.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          f.role.toLowerCase().contains(_searchQuery.toLowerCase());

      final matchesDept =
          _selectedDepartment == 'All Departments' ||
          f.department.toLowerCase() == _selectedDepartment.toLowerCase();

      final matchesStatus =
          _selectedStatus == 'All Status' ||
          f.status.toLowerCase() == _selectedStatus.toLowerCase();

      return matchesSearch && matchesDept && matchesStatus;
    }).toList();
  }

  void filterDepartment(String department) {
    _selectedDepartment = department;
    _currentPage = 1;
    // force:true bypasses the cache guard so filter changes always trigger
    // a fresh API request even when _allFacultyList is already populated.
    fetchFaculty(showLoading: true, force: true);
  }

  void filterStatus(String status) {
    _selectedStatus = status;
    _currentPage = 1;
    fetchFaculty(showLoading: true, force: true);
  }

  void searchFaculty(String query) {
    _searchQuery = query;
    _currentPage = 1;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 400), () {
      // force:true bypasses the cache guard so a changed search query always
      // triggers a fresh API request even when _allFacultyList is populated.
      fetchFaculty(showLoading: true, force: true);
    });
  }

  void resetFilters() {
    _selectedDepartment = 'All Departments';
    _selectedStatus = 'All Status';
    _searchQuery = '';
    _currentPage = 1;
    fetchFaculty(showLoading: true, force: true);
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
      await fetchFaculty(showLoading: false, force: true);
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
      await fetchFaculty(showLoading: false, force: true);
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
