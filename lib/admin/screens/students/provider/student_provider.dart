import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:universal_html/html.dart' as html;
import '../../../../core/theme/app_colors.dart';
import '../../../../services/student_api_service.dart';
import '../../../../services/course_api_service.dart';
import '../../../../models/course_model.dart';
import '../model/student_model.dart';
import '../subscription/subscription_ui_models.dart';

class StudentProvider extends ChangeNotifier {
  final StudentApiService _apiService;
  final CourseApiService _courseApiService;
  List<CourseModel> _courseOptions = [];
  bool _isLoadingCourseOptions = false;
  String? _courseOptionsError;
  Future<void>? _inFlightCourseOptions;

  List<StudentModel> _students = [];
  List<StudentModel> _allFetchedStudents = [];
  String _allFetchedQueryKey = '';
  bool _hasLoadedFromApi = false;
  bool _isLoading = false;
  bool _isExporting = false;
  String? _errorMessage;

  // Pagination State
  int _currentPage = 1;
  int _pageSize = 20;
  int _totalStudents = 0;
  int _totalPages = 1;

  // Filter criteria
  String _searchQuery = '';
  String _selectedCourse = 'All Courses';
  String _selectedStatus = 'All Status';
  String _selectedApprovalStatus = 'All Status';
  String _selectedSubscriptionStatus = 'All Status';
  String _selectedSubscriptionPlan = 'All Plans';
  bool _showSampleSubscriptionData = false;

  Timer? _debounceTimer;

  final Set<String> _approvingStudentIds = {};
  final Set<String> _deletingStudentIds = {};

  // Getters
  List<StudentModel> get students => _students;
  bool get isLoading => _isLoading;
  bool get isExporting => _isExporting;
  String? get errorMessage => _errorMessage;
  // Pagination getters
  int get currentPage => _currentPage;
  int get pageSize => _pageSize;
  int get totalStudents => _totalStudents;
  int get totalPages => _totalPages;
  String get searchQuery => _searchQuery;
  String get selectedCourse => _selectedCourse;
  String get selectedStatus => _selectedStatus;
  String get selectedApprovalStatus => _selectedApprovalStatus;
  String get selectedSubscriptionStatus => _selectedSubscriptionStatus;
  String get selectedSubscriptionPlan => _selectedSubscriptionPlan;
  bool get showSampleSubscriptionData => _showSampleSubscriptionData;

  bool get _excludesPendingFromStudents => !_showSampleSubscriptionData;

  bool _isPendingApprovalStudent(StudentModel student) {
    final approval =
        SubscriptionUiStore.studentApprovalStatus(student).trim().toLowerCase();
    if (approval == 'pending') return true;
    if (!student.isApproved &&
        student.accountStatus.trim().toLowerCase() == 'pending') {
      return true;
    }
    return false;
  }

  bool get _hasClientOnlyFilters =>
      _excludesPendingFromStudents ||
      _selectedApprovalStatus != 'All Status' ||
      (_selectedSubscriptionStatus != 'All Status' &&
          _selectedSubscriptionStatus != 'All Subscription Status') ||
      _selectedSubscriptionPlan != 'All Plans';

  bool get _usesClientPagination =>
      _showSampleSubscriptionData || _hasClientOnlyFilters || !_hasLoadedFromApi;

  int get effectiveTotalStudents => _usesClientPagination
      ? _computeFilteredStudents().length
      : _totalStudents;

  int get effectiveTotalPages {
    if (!_usesClientPagination) return _totalPages;
    final total = effectiveTotalStudents;
    if (total == 0) return 1;
    return (total / _pageSize).ceil();
  }

  int get effectiveCurrentPage {
    final maxPages = effectiveTotalPages;
    if (_currentPage < 1) return 1;
    if (_currentPage > maxPages) return maxPages;
    return _currentPage;
  }

  String get _currentServerQueryKey =>
      '${_searchQuery.trim().toLowerCase()}|${_selectedCourse.trim().toLowerCase()}';

  bool _matchesCourseFilter(StudentModel student, String selectedCourse) {
    final cleanSelected = selectedCourse.trim();
    if (cleanSelected.isEmpty ||
        cleanSelected == 'All Courses' ||
        cleanSelected == 'All') {
      return true;
    }
    final selectedLower = cleanSelected.toLowerCase();
    final resolvedTitle = courseNameForId(cleanSelected)?.trim().toLowerCase();

    bool tokenMatches(String? raw) {
      if (raw == null) return false;
      final trimmed = raw.trim();
      if (trimmed.isEmpty) return false;
      final parts = trimmed.contains(',')
          ? trimmed.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty)
          : [trimmed];
      for (final part in parts) {
        final lower = part.toLowerCase();
        if (lower == selectedLower) return true;
        if (resolvedTitle != null &&
            resolvedTitle.isNotEmpty &&
            lower == resolvedTitle) {
          return true;
        }
      }
      return false;
    }

    for (final ec in student.enrolledCourses) {
      if (tokenMatches(ec.id) || tokenMatches(ec.title)) return true;
    }
    if (tokenMatches(student.enrolledCourse.id) ||
        tokenMatches(student.enrolledCourse.title)) {
      return true;
    }
    for (final cid in student.courseIds) {
      if (tokenMatches(cid)) return true;
    }
    if (tokenMatches(student.course)) return true;

    return false;
  }

  List<StudentModel> _computeFilteredStudents() {
    final List<StudentModel> source;
    final bool alreadyServerFiltered;
    if (_showSampleSubscriptionData) {
      source = SubscriptionUiStore.sampleStudents;
      alreadyServerFiltered = false;
    } else if (_hasLoadedFromApi) {
      source = _hasClientOnlyFilters &&
              _allFetchedQueryKey == _currentServerQueryKey &&
              _allFetchedStudents.isNotEmpty
          ? _allFetchedStudents
          : _students;
      alreadyServerFiltered = true;
    } else {
      source = _students;
      alreadyServerFiltered = false;
    }

    final store = SubscriptionUiStore.instance;
    final query = _searchQuery.trim().toLowerCase();
    final selectedPlanFilter = _selectedSubscriptionPlan == 'All Plans'
        ? null
        : SubscriptionPlanSpec.normalizePlanForFilter(_selectedSubscriptionPlan)
              .toLowerCase();
    final bool hasSubStatusFilter =
        _selectedSubscriptionStatus != 'All Status' &&
        _selectedSubscriptionStatus != 'All Subscription Status';

    return source.where((student) {
      if (_excludesPendingFromStudents && _isPendingApprovalStudent(student)) {
        return false;
      }

      if (!alreadyServerFiltered && query.isNotEmpty) {
        final matchesQuery =
            student.name.toLowerCase().contains(query) ||
            student.email.toLowerCase().contains(query) ||
            student.phone.toLowerCase().contains(query) ||
            displayCoursesFor(student, emptyValue: '').toLowerCase().contains(query);
        if (!matchesQuery) return false;
      }

      if (_selectedCourse != 'All Courses') {
        final bool canCheckCourseLocally =
            !alreadyServerFiltered ||
            courseNameForId(_selectedCourse) != null ||
            _selectedCourse == 'All Courses';
        if (canCheckCourseLocally &&
            !_matchesCourseFilter(student, _selectedCourse)) {
          return false;
        }
      }

      if (_selectedApprovalStatus != 'All Status') {
        final approval = SubscriptionUiStore.studentApprovalStatus(student);
        if (approval.toLowerCase() !=
            _selectedApprovalStatus.trim().toLowerCase()) {
          return false;
        }
      }

      if (hasSubStatusFilter || selectedPlanFilter != null) {
        final uiSub = store.resolveForStudent(student);

        if (hasSubStatusFilter) {
          if (uiSub.subscriptionStatus.trim().toLowerCase() !=
              _selectedSubscriptionStatus.trim().toLowerCase()) {
            return false;
          }
        }

        if (selectedPlanFilter != null) {
          final studentPlanNorm =
              SubscriptionPlanSpec.normalizePlanForFilter(uiSub.plan)
                  .toLowerCase();
          if (studentPlanNorm != selectedPlanFilter) {
            return false;
          }
        }
      }

      return true;
    }).toList();
  }

  /// Returns students matching all active search, course, approval,
  /// subscription status, and subscription plan filters for the current page.
  /// Leaves [_students] untouched for backend pagination, export, and existing tests.
  List<StudentModel> get filteredDisplayStudents {
    if (_hasLoadedFromApi &&
        !_showSampleSubscriptionData &&
        !_hasClientOnlyFilters) {
      // Server already filtered & paginated by search + course.
      return _students;
    }

    final filtered = _computeFilteredStudents();
    if (filtered.isEmpty) return const [];
    final page = effectiveCurrentPage;
    final startIndex = (page - 1) * _pageSize;
    if (startIndex >= filtered.length) return const [];
    final endIndex = (startIndex + _pageSize).clamp(0, filtered.length);
    return filtered.sublist(startIndex, endIndex);
  }
  List<CourseModel> get courseOptions => List.unmodifiable(_courseOptions);
  bool get isLoadingCourseOptions => _isLoadingCourseOptions;
  String? get courseOptionsError => _courseOptionsError;

  /// Checks whether a specific student is currently undergoing approval API request.
  bool isStudentApproving(String id) => _approvingStudentIds.contains(id);

  /// Checks whether a specific student is currently undergoing deletion API request.
  bool isStudentDeleting(String id) => _deletingStudentIds.contains(id);

  bool _disposed = false;
  int _searchRequestId = 0;
  Future<void>? _inFlightFetch;

  @override
  void notifyListeners() {
    if (!_disposed) {
      super.notifyListeners();
    }
  }

  StudentProvider({
    StudentApiService? apiService,
    CourseApiService? courseApiService,
    bool autoFetch = true,
  }) : _apiService = apiService ?? StudentApiService(),
       _courseApiService = courseApiService ?? CourseApiService() {
    if (autoFetch) {
      fetchStudents();
    }
  }

  Future<void> loadCourseOptions({bool forceRefresh = false}) {
    if (!forceRefresh && _courseOptions.isNotEmpty) return Future.value();
    if (_inFlightCourseOptions != null) return _inFlightCourseOptions!;
    _inFlightCourseOptions = _loadCourseOptionsInternal().whenComplete(() {
      _inFlightCourseOptions = null;
    });
    return _inFlightCourseOptions!;
  }

  Future<void> _loadCourseOptionsInternal() async {
    _isLoadingCourseOptions = true;
    _courseOptionsError = null;
    notifyListeners();
    try {
      _courseOptions = await _courseApiService.getCourses();
    } catch (error) {
      _courseOptionsError = error.toString().replaceAll('Exception: ', '');
    } finally {
      if (!_disposed) {
        _isLoadingCourseOptions = false;
        notifyListeners();
      }
    }
  }

  String? courseNameForId(String id) {
    final normalizedId = id.trim().toLowerCase();
    if (normalizedId.isEmpty) return null;
    for (final course in _courseOptions) {
      if (course.id.trim().toLowerCase() == normalizedId ||
          course.title.trim().toLowerCase() == normalizedId) {
        return course.title.trim().isEmpty ? null : course.title.trim();
      }
    }
    return null;
  }

  String displayCoursesFor(StudentModel student, {String emptyValue = '—'}) {
    final names = <String>[];
    final seen = <String>{};

    void addName(String? raw) {
      if (raw == null) return;
      final cleaned = raw.trim();
      if (cleaned.isEmpty ||
          cleaned == '—' ||
          cleaned.toLowerCase() == 'null' ||
          cleaned.toLowerCase() == 'none') {
        return;
      }
      if (cleaned.contains(',')) {
        for (final part in cleaned.split(',')) {
          addName(part);
        }
        return;
      }
      if (seen.add(cleaned.toLowerCase())) {
        names.add(cleaned);
      }
    }

    // 1. Enrolled course objects from student model
    for (final ec in student.enrolledCourses) {
      final title = ec.title.trim();
      if (title.isNotEmpty) {
        addName(title);
      } else if (ec.id.trim().isNotEmpty) {
        final resolved = courseNameForId(ec.id.trim());
        if (resolved != null) {
          addName(resolved);
        } else if (!RegExp(r'^[0-9a-fA-F]{24}$').hasMatch(ec.id.trim())) {
          addName(ec.id.trim());
        }
      }
    }

    // 2. Course IDs resolution: resolve against known course options, or if names is empty, use readable ID
    for (final courseId in student.courseIds) {
      final cleanedId = courseId.trim();
      if (cleanedId.isEmpty) continue;
      final courseName = courseNameForId(cleanedId);
      if (courseName != null) {
        addName(courseName);
      } else if (names.isEmpty && !RegExp(r'^[0-9a-fA-F]{24}$').hasMatch(cleanedId)) {
        addName(cleanedId);
      }
    }

    // 3. Single enrolledCourse if specified (only if names is empty)
    if (names.isEmpty && student.enrolledCourse.title.trim().isNotEmpty) {
      final title = student.enrolledCourse.title.trim();
      if (title.contains(',')) {
        for (final part in title.split(',')) {
          final trimmed = part.trim();
          final resolved = courseNameForId(trimmed);
          addName(resolved ?? trimmed);
        }
      } else {
        final resolved = courseNameForId(title);
        addName(resolved ?? title);
      }
    }

    // 4. Fallback legacy course field (only if names is empty)
    if (names.isEmpty) {
      final legacyCourse = student.course.trim();
      if (legacyCourse.isNotEmpty &&
          legacyCourse.toLowerCase() != 'general course') {
        if (legacyCourse.contains(',')) {
          for (final part in legacyCourse.split(',')) {
            final trimmed = part.trim();
            final resolved = courseNameForId(trimmed);
            addName(resolved ?? trimmed);
          }
        } else {
          final resolvedLegacyName = courseNameForId(legacyCourse);
          if (resolvedLegacyName != null) {
            addName(resolvedLegacyName);
          } else if (!RegExp(r'^[0-9a-fA-F]{24}$').hasMatch(legacyCourse)) {
            addName(legacyCourse);
          }
        }
      }
    }

    if (names.isNotEmpty) return names.join(', ');
    return emptyValue;
  }

  @override
  void dispose() {
    _disposed = true;
    _debounceTimer?.cancel();
    super.dispose();
  }

  /// Fetches students from backend using current filter parameters with in-flight deduplication.
  Future<void> fetchStudents({
    bool showLoading = true,
    int? page,
    bool force = false,
  }) {
    if (_disposed) return Future.value();
    // Cache guard: skip fetch if data already loaded and nothing changed.
    // Bypassed when force=true (triggered by search/filter changes).
    if (!force &&
        _students.isNotEmpty &&
        page == null &&
        _inFlightFetch == null) {
      return Future.value();
    }
    // Deduplication: only join the in-flight future when NOT forced.
    // A forced fetch (search/filter change) must NOT reuse an old in-flight
    // request that was built with different search parameters.
    if (!force && _inFlightFetch != null) {
      debugPrint(
        '[StudentProvider] Deduplicating in-flight fetchStudents request',
      );
      return _inFlightFetch!;
    }
    // If there is an old in-flight fetch when we force a new one, we let it
    // complete in the background; _searchRequestId guarantees its result will
    // be treated as stale and discarded.
    _inFlightFetch =
        _fetchStudentsInternal(
          showLoading: showLoading,
          page: page,
          force: force,
        ).whenComplete(() {
          _inFlightFetch = null;
        });
    return _inFlightFetch!;
  }

  Future<void> _fetchStudentsInternal({
    bool showLoading = true,
    int? page,
    bool force = false,
  }) async {
    if (page != null) _currentPage = page;
    final int currentReqId = ++_searchRequestId;

    if (showLoading) {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();
    }

    try {
      final courseParam = _selectedCourse == 'All Courses'
          ? null
          : _selectedCourse;
      final searchParam = _searchQuery.trim().isEmpty
          ? null
          : _searchQuery.trim();
      final queryKey = _currentServerQueryKey;

      // IMPORTANT: Never send Student Approval Status ('Approved'/'Pending'/'Rejected')
      // as backend `status` query param because backend `Student.status` uses
      // ['Pending', 'Active', 'Inactive', 'Trial', 'Expired'] while approval is
      // tracked on `accountStatus`/`isApproved`.
      if (_hasClientOnlyFilters) {
        final firstPageRes = await _apiService.fetchStudents(
          page: 1,
          limit: 100,
          search: searchParam,
          course: courseParam,
          courseId: courseParam,
          forceRefresh: force,
        );

        if (_disposed || currentReqId != _searchRequestId) return;

        final collected = <StudentModel>[...firstPageRes.data];
        final totalPagesToFetch = firstPageRes.pagination.totalPages.clamp(1, 25);
        for (var nextPage = 2; nextPage <= totalPagesToFetch; nextPage++) {
          final pageRes = await _apiService.fetchStudents(
            page: nextPage,
            limit: 100,
            search: searchParam,
            course: courseParam,
            courseId: courseParam,
            forceRefresh: force,
          );
          if (_disposed || currentReqId != _searchRequestId) return;
          collected.addAll(pageRes.data);
        }

        _allFetchedStudents = collected;
        _allFetchedQueryKey = queryKey;
        _students = collected;
        _totalStudents = firstPageRes.pagination.total;
        _totalPages = firstPageRes.pagination.totalPages > 0
            ? firstPageRes.pagination.totalPages
            : 1;
        _hasLoadedFromApi = true;
        _errorMessage = null;
      } else {
        final res = await _apiService.fetchStudents(
          page: _currentPage,
          limit: _pageSize,
          search: searchParam,
          course: courseParam,
          courseId: courseParam,
          forceRefresh: force,
        );

        if (_disposed || currentReqId != _searchRequestId) {
          return; // Stale search response ignored
        }

        _students = res.data;
        _currentPage = res.pagination.page;
        _pageSize = res.pagination.limit;
        _totalStudents = res.pagination.total;
        _totalPages = res.pagination.totalPages > 0
            ? res.pagination.totalPages
            : 1;
        _hasLoadedFromApi = true;
        if (res.pagination.total <= res.data.length) {
          _allFetchedStudents = res.data;
          _allFetchedQueryKey = queryKey;
        }
        _errorMessage = null;
      }
    } catch (e) {
      if (_disposed || currentReqId != _searchRequestId) return;
      debugPrint('Error fetching students: $e');
      _errorMessage = e.toString().replaceAll('Exception: ', '');
    } finally {
      if (!_disposed && currentReqId == _searchRequestId) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  /// Go to a specific page
  void setPage(int page) {
    final maxPages = effectiveTotalPages;
    if (page < 1 || page > maxPages) return;
    if (_usesClientPagination) {
      _currentPage = page;
      notifyListeners();
      return;
    }
    fetchStudents(showLoading: true, page: page);
  }

  /// Change page size / limit
  void setPageSize(int size) {
    if (_pageSize == size) return;
    _pageSize = size;
    _currentPage = 1;
    if (_usesClientPagination) {
      notifyListeners();
      return;
    }
    fetchStudents(showLoading: true, force: true);
  }

  /// Registers a new student via the backend API
  Future<StudentModel> registerStudentViaApi({
    required String name,
    required String email,
    required String password,
    String? phoneNumber,
    String? contactNumber,
    String? collegeName,
    String? qualification,
    String? courseId,
    String? course,
    String? subscription,
    String? status,
    String? dateOfBirth,
    List<String>? courseIds,
    DateTime? subscriptionStartDate,
    DateTime? subscriptionExpiresAt,
  }) async {
    try {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();

      // Calls admin create endpoint (POST /api/admin/students)
      final newStudent = await _apiService.createStudent(
        name: name,
        email: email,
        password: password,
        phoneNumber: phoneNumber ?? contactNumber,
        contactNumber: contactNumber ?? phoneNumber,
        collegeName: collegeName,
        qualification: qualification,
        courseId: courseId,
        course: course,
        subscription: subscription,
        status: status,
        dateOfBirth: dateOfBirth,
        courseIds: courseIds,
        subscriptionStartDate: subscriptionStartDate,
        subscriptionExpiresAt: subscriptionExpiresAt,
      );

      // Refresh the student list so the new record immediately shows up in the admin table
      await fetchStudents(showLoading: false, force: true);
      return newStudent;
    } catch (e) {
      debugPrint('Error registering student: $e');
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Persists an admin-initiated subscription renewal via
  /// `POST /api/students/:studentId/subscription/renew` and refreshes the list.
  Future<Map<String, dynamic>?> renewStudentSubscriptionViaApi({
    required String studentId,
    required String plan,
    required String paymentStatus,
    required String paymentMethod,
    required String transactionRef,
    required DateTime renewalDate,
    DateTime? expiryDate,
  }) async {
    final res = await _apiService.renewStudentSubscription(
      studentId: studentId,
      plan: plan,
      paymentStatus: paymentStatus,
      paymentMethod: paymentMethod,
      transactionRef: transactionRef,
      renewalDate: renewalDate,
      expiryDate: expiryDate,
    );
    await fetchStudents(showLoading: false, force: true);
    return res;
  }

  /// Refreshes the students list.
  Future<void> refresh() => fetchStudents(showLoading: true, force: true);

  /// Search students with debounce — resets to page 1 on new query.
  void searchStudents(String query) {
    _searchQuery = query;
    _currentPage = 1;
    _allFetchedStudents = [];
    _allFetchedQueryKey = '';
    _debounceTimer?.cancel();
    if (_showSampleSubscriptionData || !_hasLoadedFromApi) {
      notifyListeners();
      return;
    }
    _debounceTimer = Timer(const Duration(milliseconds: 400), () {
      // force:true bypasses the cache guard so a changed search query always
      // triggers a fresh API request even when _students is already populated.
      fetchStudents(showLoading: true, force: true);
    });
  }

  void _onClientFilterChanged() {
    _currentPage = 1;
    if (_showSampleSubscriptionData || !_hasLoadedFromApi) {
      notifyListeners();
      return;
    }
    if (_hasClientOnlyFilters) {
      if (_allFetchedQueryKey == _currentServerQueryKey &&
          _allFetchedStudents.isNotEmpty) {
        notifyListeners();
        return;
      }
      fetchStudents(showLoading: true, force: true);
      return;
    }
    fetchStudents(showLoading: true, force: true);
  }

  /// Filter students by course ID or title.
  void filterCourse(String course) {
    _selectedCourse = course;
    _currentPage = 1;
    _allFetchedStudents = [];
    _allFetchedQueryKey = '';
    if (_showSampleSubscriptionData || !_hasLoadedFromApi) {
      notifyListeners();
      if (_showSampleSubscriptionData) return;
    }
    fetchStudents(showLoading: true, force: true);
  }

  /// Filter students by Student Approval Status (All Status / Pending / Approved / Rejected).
  void filterStatus(String status) {
    _selectedStatus = status;
    _selectedApprovalStatus = status;
    _onClientFilterChanged();
  }

  /// Filter students by Subscription Status (All Status / Active / Expiring Soon / Expired / No Subscription).
  void filterSubscriptionStatus(String status) {
    _selectedSubscriptionStatus = status;
    _onClientFilterChanged();
  }

  /// Filter students by Subscription Plan (All Plans / Quarterly / Half Yearly / Yearly / No Plan).
  void filterSubscriptionPlan(String plan) {
    _selectedSubscriptionPlan = plan;
    _onClientFilterChanged();
  }

  /// Toggles offline/demo sample subscription records in the UI without touching APIs.
  void setSampleSubscriptionPreview(bool enabled) {
    _showSampleSubscriptionData = enabled;
    _currentPage = 1;
    notifyListeners();
  }

  /// Reset all filters to default and refetch.
  void resetFilters() {
    _searchQuery = '';
    _selectedCourse = 'All Courses';
    _selectedStatus = 'All Status';
    _selectedApprovalStatus = 'All Status';
    _selectedSubscriptionStatus = 'All Status';
    _selectedSubscriptionPlan = 'All Plans';
    _currentPage = 1;
    _allFetchedStudents = [];
    _allFetchedQueryKey = '';
    if (_showSampleSubscriptionData || !_hasLoadedFromApi) {
      notifyListeners();
      return;
    }
    fetchStudents(showLoading: true, force: true);
  }

  /// Add student locally or after creation.
  void addStudent(StudentModel student) {
    _students.insert(0, student);
    notifyListeners();
  }

  /// Fetches single student details (including attended exams and stats) from backend.
  Future<StudentModel?> getStudentDetails(String studentId) async {
    try {
      return await _apiService.getStudentById(studentId);
    } catch (e) {
      debugPrint('Error getting student details: $e');
      return null;
    }
  }

  /// Edit student locally and persist via API.
  Future<void> editStudent(StudentModel updatedStudent) async {
    final index = _students.indexWhere((s) => s.id == updatedStudent.id);
    if (index != -1) {
      _students[index] = updatedStudent;
      notifyListeners();
    }
    try {
      final savedStudent = await _apiService.updateStudent(updatedStudent);
      _allFetchedQueryKey = '';
      final savedIndex = _students.indexWhere((s) => s.id == updatedStudent.id);
      if (savedIndex != -1) _students[savedIndex] = savedStudent;
      await fetchStudents(showLoading: false, force: true);
    } catch (e) {
      debugPrint('Error updating student: $e');
      await fetchStudents(showLoading: false, force: true);
      rethrow;
    }
  }

  /// Approves a student account via backend API and updates state instantly.
  Future<void> approveStudent(StudentModel student) async {
    final studentId = student.id;
    if (studentId.isEmpty) return;

    _approvingStudentIds.add(studentId);
    notifyListeners();

    try {
      final updatedStudent = await _apiService.approveStudent(studentId);
      _allFetchedQueryKey = '';

      final index = _students.indexWhere((s) => s.id == studentId);
      if (index != -1) {
        _students[index] = _students[index].copyWith(
          isApproved: true,
          accountStatus: 'Approved',
          status: 'Approved',
          name: updatedStudent.name.isNotEmpty
              ? updatedStudent.name
              : _students[index].name,
          email: updatedStudent.email.isNotEmpty
              ? updatedStudent.email
              : _students[index].email,
        );
      }
      await fetchStudents(showLoading: false, force: true);
    } catch (e) {
      debugPrint('Error approving student $studentId: $e');
      rethrow;
    } finally {
      _approvingStudentIds.remove(studentId);
      notifyListeners();
    }
  }

  /// Rejects a student account via backend API (PUT /api/admin/students/:id/reject)
  /// and updates list view & state instantly.
  Future<void> rejectStudent(StudentModel student, {String? reason}) async {
    final studentId = student.id;
    if (studentId.isEmpty) return;

    _approvingStudentIds.add(studentId);
    notifyListeners();

    try {
      final updatedStudent = await _apiService.rejectStudent(
        studentId,
        reason: reason,
      );
      _allFetchedQueryKey = '';

      final index = _students.indexWhere((s) => s.id == studentId);
      if (index != -1) {
        _students[index] = _students[index].copyWith(
          isApproved: false,
          accountStatus: 'Rejected',
          status: 'Inactive',
          name: updatedStudent.name.isNotEmpty
              ? updatedStudent.name
              : _students[index].name,
          email: updatedStudent.email.isNotEmpty
              ? updatedStudent.email
              : _students[index].email,
        );
      }
      await fetchStudents(showLoading: false, force: true);
    } catch (e) {
      debugPrint('Error rejecting student $studentId: $e');
      rethrow;
    } finally {
      _approvingStudentIds.remove(studentId);
      notifyListeners();
    }
  }

  /// Permanently delete student via API and refresh the list upon success.
  Future<bool> deleteStudent(String id) async {
    final cleanId = id.trim();
    if (cleanId.isEmpty) return false;

    // Prevent double-delete / duplicate in-flight requests
    if (_deletingStudentIds.contains(cleanId)) {
      debugPrint('[StudentProvider] Delete already in progress for $cleanId');
      return false;
    }

    _deletingStudentIds.add(cleanId);
    debugPrint('DELETE START: $cleanId');
    notifyListeners();

    try {
      _isLoading = true;
      _errorMessage = null;

      final bool success = await _apiService.deleteStudent(cleanId);
      if (success) {
        debugPrint('DELETE SUCCESS: $cleanId');

        // Immediately mutate provider state to remove the student from local list
        _students.removeWhere((s) => s.id == cleanId);
        _allFetchedStudents.removeWhere((s) => s.id == cleanId);
        _allFetchedQueryKey = '';
        if (_totalStudents > 0) {
          _totalStudents--;
        }

        // Adjust pagination page if needed
        final effectiveTotal = _totalStudents;
        final newTotalPages = effectiveTotal > 0
            ? (effectiveTotal / _pageSize).ceil()
            : 1;
        _totalPages = newTotalPages;

        int targetPage = _currentPage;
        if (targetPage > newTotalPages) {
          targetPage = newTotalPages;
        }
        if (_students.isEmpty && targetPage > 1) {
          targetPage = targetPage - 1;
        }
        _currentPage = targetPage;
        notifyListeners();

        // Refresh student list from server exactly once with force: true
        debugPrint('STUDENT LIST REFRESH START');
        await fetchStudents(showLoading: false, page: targetPage, force: true);
        debugPrint('STUDENT LIST UPDATED: ${_students.length}');
      }
      return success;
    } catch (e) {
      debugPrint('Error deleting student via API: $e');
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      rethrow;
    } finally {
      _deletingStudentIds.remove(cleanId);
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Handles exporting student records: calls backend endpoint /api/admin/students/export,
  /// parses full export dataset, generates a clean CSV, and downloads directly to the device.
  Future<void> exportStudentsData(BuildContext context) async {
    if (_isExporting) return;
    _isExporting = true;
    notifyListeners();

    try {
      // 0. Ensure course options are loaded so IDs can be resolved to course names
      await loadCourseOptions();

      // 1. Fetch CSV bytes directly from the documented backend export endpoint:
      //    GET /api/admin/students/export?format=csv
      List<int> bytes = [];
      try {
        bytes = await _apiService.exportStudentsCsv(
          search: _searchQuery,
          course: _selectedCourse != 'All Courses' ? _selectedCourse : null,
          courseId: _selectedCourse != 'All Courses' ? _selectedCourse : null,
          status: _selectedStatus != 'All Status' ? _selectedStatus : null,
        );
      } catch (apiErr) {
        debugPrint('[StudentProvider] exportStudentsCsv notice: $apiErr');
      }

      // 2. Fall back to local CSV generation if backend returned empty or failed
      if (bytes.isEmpty) {
        final exportedStudents = await _apiService.fetchExportStudents(
          search: _searchQuery,
          course: _selectedCourse,
          status: _selectedStatus,
        );
        final listToExport = exportedStudents.isNotEmpty
            ? exportedStudents
            : _students;
        final csvContent = generateCsvContent(listToExport);
        bytes = utf8.encode(csvContent);
      }

      final now = DateTime.now();
      final dateStr =
          "${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}";
      final fileName = "students_export_$dateStr.csv";

      // Download file to user's device via universal_html
      final blob = html.Blob([bytes], 'text/csv;charset=utf-8');
      final url = html.Url.createObjectUrlFromBlob(blob);
      html.AnchorElement(href: url)
        ..setAttribute('download', fileName)
        ..click();
      html.Url.revokeObjectUrl(url);

      if (context.mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(
                  Icons.file_download_done_rounded,
                  color: Colors.white,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Student list exported successfully ($fileName)!',
                    style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            backgroundColor: AppColors.primary, // Maroon theme (#5F0515)
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      debugPrint('Export error: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to export students: ${e.toString()}'),
            backgroundColor: const Color(0xFFEF4444),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      _isExporting = false;
      notifyListeners();
    }
  }

  String generateCsvContent(List<StudentModel> list) {
    final buffer = StringBuffer();
    buffer.writeln(
      'ID,Full Name,Email,Phone,Course,Subscription Plan,Status,Joined Date',
    );

    for (final student in list) {
      final id = _escapeCsv(student.id);
      final name = _escapeCsv(student.name);
      final email = _escapeCsv(student.email);
      final phone = _escapeCsv(student.phone);
      final course = _escapeCsv(displayCoursesFor(student, emptyValue: 'None'));
      final sub = _escapeCsv(student.subscription);
      final status = _escapeCsv(student.status);
      final joined = _escapeCsv(
        student.joinedDate.toIso8601String().split('T').first,
      );

      buffer.writeln('$id,$name,$email,$phone,$course,$sub,$status,$joined');
    }

    return buffer.toString();
  }

  String _escapeCsv(String field) {
    if (field.contains(',') || field.contains('"') || field.contains('\n')) {
      final escaped = field.replaceAll('"', '""');
      return '"$escaped"';
    }
    return field;
  }
}
