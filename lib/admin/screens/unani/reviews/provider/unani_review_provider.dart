import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:homeopathy/models/unani_review_model.dart';
import 'package:homeopathy/services/unani_review_service.dart';

class UnaniReviewProvider with ChangeNotifier {
  final UnaniReviewService _service;

  UnaniReviewProvider({UnaniReviewService? service})
      : _service = service ?? UnaniReviewService();

  List<UnaniReview> _reviews = [];
  bool _isLoading = false;
  bool _isSaving = false;
  bool _isDeleting = false;
  bool _isTogglingStatus = false;

  String _searchQuery = '';
  String _statusFilter = 'All';
  int _currentPage = 1;
  int _limit = 20;
  int _totalPages = 1;
  int _totalReviews = 0;
  int _activeCount = 0;
  int _inactiveCount = 0;

  String? _errorMessage;
  String? _successMessage;
  Timer? _debounceTimer;

  // Getters
  List<UnaniReview> get reviews => _reviews;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  bool get isDeleting => _isDeleting;
  bool get isTogglingStatus => _isTogglingStatus;

  String get searchQuery => _searchQuery;
  String get statusFilter => _statusFilter;
  int get currentPage => _currentPage;
  int get limit => _limit;
  int get totalPages => _totalPages;
  int get totalReviews => _totalReviews;
  int get activeCount => _activeCount;
  int get inactiveCount => _inactiveCount;

  String? get errorMessage => _errorMessage;
  String? get successMessage => _successMessage;

  void clearMessages() {
    _errorMessage = null;
    _successMessage = null;
    notifyListeners();
  }

  Future<void> fetchReviews() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final response = await _service.getReviews(
        page: _currentPage,
        limit: _limit,
        search: _searchQuery,
        status: _statusFilter,
      );

      _reviews = response.reviews;
      _totalReviews = response.total;
      _currentPage = response.page;
      _limit = response.limit;
      _totalPages = response.totalPages;
      _activeCount = response.activeCount;
      _inactiveCount = response.inactiveCount;
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
    }
  }

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    _currentPage = 1;

    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      fetchReviews();
    });
  }

  void setStatusFilter(String filter) {
    if (_statusFilter == filter) return;
    _statusFilter = filter;
    _currentPage = 1;
    fetchReviews();
  }

  void setPage(int page) {
    if (page < 1 || page > _totalPages || page == _currentPage) return;
    _currentPage = page;
    fetchReviews();
  }

  void setLimit(int newLimit) {
    if (newLimit == _limit) return;
    _limit = newLimit;
    _currentPage = 1;
    fetchReviews();
  }

  Future<bool> createReview(UnaniReview review) async {
    _isSaving = true;
    _errorMessage = null;
    _successMessage = null;
    notifyListeners();

    try {
      await _service.createReview(review);
      _isSaving = false;
      _successMessage = 'Review created successfully';
      notifyListeners();
      await fetchReviews();
      return true;
    } catch (e) {
      _isSaving = false;
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateReview(UnaniReview review) async {
    _isSaving = true;
    _errorMessage = null;
    _successMessage = null;
    notifyListeners();

    try {
      await _service.updateReview(review.id, review);
      _isSaving = false;
      _successMessage = 'Review updated successfully';
      notifyListeners();
      await fetchReviews();
      return true;
    } catch (e) {
      _isSaving = false;
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> toggleReviewStatus(String id, bool isActive) async {
    _isTogglingStatus = true;
    _errorMessage = null;
    _successMessage = null;
    notifyListeners();

    try {
      await _service.updateReviewStatus(id, isActive);
      // Update local state directly first for responsive UI
      final index = _reviews.indexWhere((r) => r.id == id);
      if (index != -1) {
        _reviews[index] = _reviews[index].copyWith(isActive: isActive);
        _activeCount = _reviews.where((r) => r.isActive).length;
        _inactiveCount = _reviews.where((r) => !r.isActive).length;
      }
      _isTogglingStatus = false;
      _successMessage = 'Status updated to ${isActive ? 'Active' : 'Inactive'}';
      notifyListeners();
      await fetchReviews();
      return true;
    } catch (e) {
      _isTogglingStatus = false;
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteReview(String id) async {
    _isDeleting = true;
    _errorMessage = null;
    _successMessage = null;
    notifyListeners();

    try {
      await _service.deleteReview(id);
      _isDeleting = false;
      _successMessage = 'Review deleted successfully';
      notifyListeners();
      await fetchReviews();
      return true;
    } catch (e) {
      _isDeleting = false;
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    super.dispose();
  }
}
