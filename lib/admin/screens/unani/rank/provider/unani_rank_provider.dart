import 'package:flutter/foundation.dart';
import '../models/unani_rank_holder_model.dart';
import '../services/unani_rank_service.dart';

class UnaniRankProvider extends ChangeNotifier {
  final UnaniRankService _service = UnaniRankService();

  List<UnaniRankHolderModel> _ranks = [];
  bool _isLoading = false;
  String? _errorMessage;

  int _currentPage = 1;
  int _limit = 50;
  int _totalPages = 1;
  int _totalCount = 0;
  int _activeCount = 0;
  int _inactiveCount = 0;

  String _searchQuery = '';
  String _statusFilter = 'All'; // 'All', 'Active', 'Inactive'

  // Getters
  List<UnaniRankHolderModel> get ranks => _ranks;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  int get currentPage => _currentPage;
  int get limit => _limit;
  int get totalPages => _totalPages;
  int get totalCount => _totalCount;
  int get activeCount => _activeCount;
  int get inactiveCount => _inactiveCount;

  String get searchQuery => _searchQuery;
  String get statusFilter => _statusFilter;

  /// Fetch rank holders from API
  Future<void> fetchRanks({bool showLoading = true}) async {
    if (showLoading) {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();
    }

    try {
      bool? activeParam;
      if (_statusFilter == 'Active') {
        activeParam = true;
      } else if (_statusFilter == 'Inactive') {
        activeParam = false;
      }

      final response = await _service.fetchRanks(
        page: _currentPage,
        limit: _limit,
        search: _searchQuery.trim().isNotEmpty ? _searchQuery.trim() : null,
        isActive: activeParam,
      );

      _ranks = response.ranks;
      _currentPage = response.page;
      _limit = response.limit;
      _totalPages = response.totalPages;

      // Update count statistics based on loaded API data
      _updateCounts(response);
      _errorMessage = null;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      debugPrint('[UnaniRankProvider] error: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void _updateCounts(UnaniRankFetchResponse response) {
    if (_statusFilter == 'All' && _searchQuery.isEmpty) {
      _totalCount = response.total;
      _activeCount = response.ranks.where((r) => r.isActive).length;
      _inactiveCount = response.ranks.where((r) => !r.isActive).length;
    } else {
      // Calculate from current ranks list if filtered
      _totalCount = response.total;
      if (_statusFilter == 'Active') {
        _activeCount = response.total;
      } else if (_statusFilter == 'Inactive') {
        _inactiveCount = response.total;
      } else {
        _activeCount = response.ranks.where((r) => r.isActive).length;
        _inactiveCount = response.ranks.where((r) => !r.isActive).length;
      }
    }
  }

  /// Change search query with debounce/trigger reload
  void setSearchQuery(String query) {
    if (_searchQuery != query) {
      _searchQuery = query;
      _currentPage = 1;
      fetchRanks();
    }
  }

  /// Change status filter ('All', 'Active', 'Inactive')
  void setStatusFilter(String filter) {
    if (_statusFilter != filter) {
      _statusFilter = filter;
      _currentPage = 1;
      fetchRanks();
    }
  }

  /// Navigate to a specific page
  void setPage(int page) {
    if (page >= 1 && page <= _totalPages && page != _currentPage) {
      _currentPage = page;
      fetchRanks();
    }
  }

  /// Create new rank holder
  Future<UnaniRankHolderModel> createRank(Map<String, dynamic> data) async {
    _isLoading = true;
    notifyListeners();
    try {
      final newRank = await _service.createRank(data);
      await fetchRanks(showLoading: false);
      return newRank;
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      rethrow;
    }
  }

  /// Update existing rank holder
  Future<UnaniRankHolderModel> updateRank(
    String id,
    Map<String, dynamic> data,
  ) async {
    _isLoading = true;
    notifyListeners();
    try {
      final updated = await _service.updateRank(id, data);
      await fetchRanks(showLoading: false);
      return updated;
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      rethrow;
    }
  }

  /// Quick update status (Active / Inactive toggle)
  Future<bool> updateStatus(String id, bool isActive) async {
    try {
      final success = await _service.updateRankStatus(id, isActive);
      if (success) {
        // Optimistically update local list or reload
        final index = _ranks.indexWhere((r) => r.id == id);
        if (index != -1) {
          _ranks[index] = _ranks[index].copyWith(isActive: isActive);
        }
        await fetchRanks(showLoading: false);
      }
      return success;
    } catch (e) {
      rethrow;
    }
  }

  /// Delete rank holder
  Future<bool> deleteRank(String id) async {
    try {
      final success = await _service.deleteRank(id);
      if (success) {
        _ranks.removeWhere((r) => r.id == id);
        await fetchRanks(showLoading: false);
      }
      return success;
    } catch (e) {
      rethrow;
    }
  }
}
