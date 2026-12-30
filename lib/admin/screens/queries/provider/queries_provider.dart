import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:homeopathy/admin/screens/queries/model/pending_query_models.dart';
import 'package:homeopathy/admin/screens/students/model/student_model.dart';
import 'package:homeopathy/services/student_api_service.dart';

/// State provider for the Admin Portal "Queries" (Pending Student Queries)
/// screen backed by `GET /api/admin/queries/students`,
/// `PUT /api/admin/students/:id`, and `PATCH /api/admin/students/:id/approve`.
class QueriesProvider extends ChangeNotifier {
  QueriesProvider({
    StudentApiService? apiService,
    this.searchDebounceDuration = const Duration(milliseconds: 350),
  }) : _apiService = apiService ?? StudentApiService();

  final StudentApiService _apiService;
  final Duration searchDebounceDuration;

  List<PendingQueryStudentItem> _items = const [];
  int _pendingCount = 0;
  int _filteredTotal = 0;
  int _page = 1;
  int _limit = 20;
  int _totalPages = 1;
  String _searchQuery = '';
  bool _isLoading = false;
  bool _isSubmitting = false;
  bool _hasLoaded = false;
  String? _errorMessage;
  bool _isUnauthorized = false;
  bool _isForbidden = false;
  bool _disposed = false;
  int _requestEpoch = 0;
  Timer? _searchDebounce;

  List<PendingQueryStudentItem> get items => List.unmodifiable(_items);
  int get pendingCount => _pendingCount;
  int get filteredTotal => _filteredTotal;
  int get page => _page;
  int get limit => _limit;
  int get totalPages => _totalPages;
  String get searchQuery => _searchQuery;
  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  bool get hasLoaded => _hasLoaded;
  String? get errorMessage => _errorMessage;
  bool get isUnauthorized => _isUnauthorized;
  bool get isForbidden => _isForbidden;
  StudentApiService get apiService => _apiService;

  @override
  void notifyListeners() {
    if (!_disposed) {
      super.notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _searchDebounce?.cancel();
    super.dispose();
  }

  Future<void> loadQueries({
    int? page,
    int? limit,
    String? search,
    bool showLoading = true,
  }) async {
    if (_disposed) return;

    final int targetPage = (page ?? _page).clamp(1, 999999);
    final int targetLimit = (limit ?? _limit).clamp(1, 500);
    final String targetSearch = search ?? _searchQuery;
    final int epoch = ++_requestEpoch;

    _page = targetPage;
    _limit = targetLimit;
    _searchQuery = targetSearch;

    if (showLoading) {
      _isLoading = true;
      _errorMessage = null;
      _isUnauthorized = false;
      _isForbidden = false;
      notifyListeners();
    }

    try {
      final res = await _apiService.fetchPendingQueryStudents(
        search: targetSearch,
        page: targetPage,
        limit: targetLimit,
      );
      if (_disposed || epoch != _requestEpoch) return;

      _items = res.items;
      _pendingCount = res.pendingCount;
      _filteredTotal = res.filteredTotal;
      _page = res.page;
      _limit = res.limit;
      _totalPages = res.totalPages;
      _hasLoaded = true;
      _errorMessage = null;
      _isUnauthorized = false;
      _isForbidden = false;
    } on UnauthorizedException catch (e) {
      if (_disposed || epoch != _requestEpoch) return;
      _isUnauthorized = true;
      _isForbidden = false;
      _errorMessage = e.message;
    } on ForbiddenException catch (e) {
      if (_disposed || epoch != _requestEpoch) return;
      _isForbidden = true;
      _isUnauthorized = false;
      _errorMessage = e.message;
    } catch (e) {
      if (_disposed || epoch != _requestEpoch) return;
      _isUnauthorized = false;
      _isForbidden = false;
      _errorMessage =
          e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '').trim();
    } finally {
      if (!_disposed && epoch == _requestEpoch) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  /// Debounces search input, resets `page = 1`, and re-queries the backend.
  void onSearchChanged(String query) {
    _searchQuery = query;
    _page = 1;
    _searchDebounce?.cancel();
    _searchDebounce = Timer(searchDebounceDuration, () {
      loadQueries(page: 1, search: query, showLoading: true);
    });
  }

  /// Clears search immediately and reloads `page = 1` without a search filter.
  Future<void> clearSearch() async {
    _searchDebounce?.cancel();
    _searchQuery = '';
    await loadQueries(page: 1, search: '', showLoading: true);
  }

  /// Reloads the active page and search query.
  Future<void> refresh() =>
      loadQueries(page: _page, limit: _limit, search: _searchQuery);

  /// Loads a specific page while preserving active search & limit.
  Future<void> goToPage(int targetPage) {
    final safePage = targetPage.clamp(1, _totalPages);
    return loadQueries(page: safePage, limit: _limit, search: _searchQuery);
  }

  /// Updates rows per page, resets to `page = 1`, and reloads.
  Future<void> setLimit(int newLimit) {
    return loadQueries(page: 1, limit: newLimit, search: _searchQuery);
  }

  /// Hydrates an item with full student details (if available) before
  /// opening the existing Edit modal. Falls back cleanly to summary item data.
  Future<StudentModel> hydrateStudentForEdit(PendingQueryStudentItem item) async {
    final base = item.toStudentModel();
    if (item.dateOfBirth != null &&
        item.dateOfBirth!.isNotEmpty &&
        item.qualification != null &&
        item.qualification!.isNotEmpty) {
      return base;
    }
    try {
      final detailed = await _apiService.getStudentById(item.id);
      if (detailed == null) return base;
      return base.copyWith(
        dateOfBirth: (detailed.dateOfBirth != null &&
                detailed.dateOfBirth!.trim().isNotEmpty)
            ? detailed.dateOfBirth
            : base.dateOfBirth,
        qualification: (detailed.qualification != null &&
                detailed.qualification!.trim().isNotEmpty)
            ? detailed.qualification
            : base.qualification,
        collegeName: (detailed.collegeName != null &&
                detailed.collegeName!.trim().isNotEmpty)
            ? detailed.collegeName
            : base.collegeName,
        courseIds: detailed.courseIds.isNotEmpty
            ? detailed.courseIds
            : base.courseIds,
        enrolledCourses: detailed.enrolledCourses.isNotEmpty
            ? detailed.enrolledCourses
            : base.enrolledCourses,
        subscriptionDetails:
            detailed.subscriptionDetails.type.isNotEmpty &&
                    detailed.subscriptionDetails.type.toLowerCase() != 'none'
                ? detailed.subscriptionDetails
                : base.subscriptionDetails,
        batchTag: (detailed.batchTag != null &&
                detailed.batchTag!.trim().isNotEmpty)
            ? detailed.batchTag
            : base.batchTag,
      );
    } on UnauthorizedException {
      rethrow;
    } on ForbiddenException {
      rethrow;
    } catch (_) {
      return base;
    }
  }

  /// Persists edits made in `AddEditStudentDialog`, calls
  /// `PATCH /api/admin/students/:id/approve` when approved, and refreshes
  /// the paginated Queries list & `pendingCount`.
  Future<void> saveEditedStudent({
    required PendingQueryStudentItem original,
    required StudentModel updated,
  }) async {
    _isSubmitting = true;
    notifyListeners();
    try {
      final String approvalCandidate =
          (updated.explicitStatus != null &&
                  updated.explicitStatus!.trim().isNotEmpty)
              ? updated.explicitStatus!.trim()
              : (updated.accountStatus.trim().isNotEmpty
                    ? updated.accountStatus.trim()
                    : updated.status.trim());
      final normApproval = approvalCandidate.toLowerCase();
      final bool isNowApproved =
          normApproval == 'approved' ||
          normApproval == 'active' ||
          updated.isApproved;

      final studentToPersist = isNowApproved
          ? updated.copyWith(isApproved: true, accountStatus: 'Approved')
          : updated;

      await _apiService.updateStudent(studentToPersist);

      if (isNowApproved) {
        await _apiService.approveStudent(
          updated.id,
          accountStatus: 'Approved',
        );
      }

      await _refreshAfterMutation();
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  /// Direct approval helper targeting `PATCH /api/admin/students/:id/approve`
  /// and refreshing the Queries list + counts.
  Future<void> approveQueryStudent(
    PendingQueryStudentItem item, {
    String accountStatus = 'Approved',
  }) async {
    _isSubmitting = true;
    notifyListeners();
    try {
      await _apiService.approveStudent(
        item.id,
        accountStatus: accountStatus,
      );
      await _refreshAfterMutation();
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  Future<void> _refreshAfterMutation() async {
    await loadQueries(
      page: _page,
      limit: _limit,
      search: _searchQuery,
      showLoading: false,
    );
    if (_items.isEmpty && _page > 1 && _filteredTotal > 0) {
      await loadQueries(
        page: _page - 1,
        limit: _limit,
        search: _searchQuery,
        showLoading: false,
      );
    }
  }
}
