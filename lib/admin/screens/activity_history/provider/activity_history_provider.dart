import 'dart:async';
import 'package:flutter/material.dart';
import '../models/activity_log_model.dart';
import '../service/activity_history_service.dart';

class ActivityHistoryProvider extends ChangeNotifier {
  ActivityHistoryProvider({ActivityHistoryService? service})
    : _service = service ?? ActivityHistoryService();

  final ActivityHistoryService _service;

  HistoryTab _activeTab = HistoryTab.student;
  HistoryDatePreset _datePreset = HistoryDatePreset.allTime;
  DateTime? _customFrom;
  DateTime? _customTo;
  String _searchQuery = '';
  String _selectedType = 'all';
  String _sortOrder = 'newest';
  int _currentPage = 1;
  int _pageSize = 20;

  bool _isLoading = false;
  String? _errorMessage;
  List<ActivityLogModel> _items = [];
  ActivityHistoryPagination _pagination = const ActivityHistoryPagination();
  Timer? _searchDebounce;
  int _requestGeneration = 0;

  HistoryTab get activeTab => _activeTab;
  HistoryDatePreset get datePreset => _datePreset;
  DateTime? get customFrom => _customFrom;
  DateTime? get customTo => _customTo;
  String get searchQuery => _searchQuery;
  String get selectedType => _selectedType;
  String get sortOrder => _sortOrder;
  int get currentPage => _currentPage;
  int get pageSize => _pageSize;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<ActivityLogModel> get items => List.unmodifiable(_items);
  ActivityHistoryPagination get pagination => _pagination;

  List<HistoryTypeOption> get availableTypeOptions =>
      _activeTab == HistoryTab.student
      ? studentHistoryTypeOptions
      : adminHistoryTypeOptions;

  /// Computes UTC boundaries aligned to IST (UTC+05:30) day start/end.
  ({DateTime? from, DateTime? to}) resolveDateRange({DateTime? now}) {
    final currentUtc = (now ?? DateTime.now()).toUtc();
    const istOffset = Duration(hours: 5, minutes: 30);
    final nowIst = currentUtc.add(istOffset);
    final todayStartIst = DateTime.utc(nowIst.year, nowIst.month, nowIst.day);

    switch (_datePreset) {
      case HistoryDatePreset.allTime:
        return (from: null, to: null);
      case HistoryDatePreset.today:
        return (
          from: todayStartIst.subtract(istOffset),
          to: todayStartIst
              .add(
                const Duration(
                  hours: 23,
                  minutes: 59,
                  seconds: 59,
                  milliseconds: 999,
                ),
              )
              .subtract(istOffset),
        );
      case HistoryDatePreset.yesterday:
        final yStart = todayStartIst.subtract(const Duration(days: 1));
        return (
          from: yStart.subtract(istOffset),
          to: yStart
              .add(
                const Duration(
                  hours: 23,
                  minutes: 59,
                  seconds: 59,
                  milliseconds: 999,
                ),
              )
              .subtract(istOffset),
        );
      case HistoryDatePreset.last7Days:
        final weekStart = todayStartIst.subtract(const Duration(days: 6));
        return (
          from: weekStart.subtract(istOffset),
          to: todayStartIst
              .add(
                const Duration(
                  hours: 23,
                  minutes: 59,
                  seconds: 59,
                  milliseconds: 999,
                ),
              )
              .subtract(istOffset),
        );
      case HistoryDatePreset.custom:
        DateTime? fromUtc;
        DateTime? toUtc;
        if (_customFrom != null) {
          final startIst = DateTime.utc(
            _customFrom!.year,
            _customFrom!.month,
            _customFrom!.day,
          );
          fromUtc = startIst.subtract(istOffset);
        }
        if (_customTo != null) {
          final endIst = DateTime.utc(
            _customTo!.year,
            _customTo!.month,
            _customTo!.day,
            23,
            59,
            59,
            999,
          );
          toUtc = endIst.subtract(istOffset);
        }
        return (from: fromUtc, to: toUtc);
    }
  }

  Future<void> loadHistory() async {
    final requestId = ++_requestGeneration;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    final range = resolveDateRange();
    try {
      final result = await _service.fetchHistory(
        tab: _activeTab,
        from: range.from,
        to: range.to,
        search: _searchQuery,
        type: _selectedType,
        sort: _sortOrder,
        page: _currentPage,
        limit: _pageSize,
      );
      if (requestId != _requestGeneration) return;
      _items = result.items;
      _pagination = result.pagination;
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      if (requestId != _requestGeneration) return;
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> setTab(HistoryTab tab) async {
    if (_activeTab == tab) return;
    _activeTab = tab;
    _selectedType = 'all';
    _currentPage = 1;
    await loadHistory();
  }

  Future<void> setDatePreset(
    HistoryDatePreset preset, {
    DateTime? customFrom,
    DateTime? customTo,
  }) async {
    _datePreset = preset;
    if (preset == HistoryDatePreset.custom) {
      _customFrom = customFrom;
      _customTo = customTo;
    } else {
      _customFrom = null;
      _customTo = null;
    }
    _currentPage = 1;
    await loadHistory();
  }

  void setSearchQuery(String query, {bool immediate = false}) {
    _searchQuery = query;
    _currentPage = 1;
    _searchDebounce?.cancel();
    if (immediate) {
      loadHistory();
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      loadHistory();
    });
  }

  Future<void> setTypeFilter(String type) async {
    if (_selectedType == type) return;
    _selectedType = type;
    _currentPage = 1;
    await loadHistory();
  }

  Future<void> toggleSortOrder() async {
    _sortOrder = _sortOrder == 'newest' ? 'oldest' : 'newest';
    _currentPage = 1;
    await loadHistory();
  }

  Future<void> goToPage(int page) async {
    if (page < 1 || page > _pagination.totalPages || page == _currentPage) {
      return;
    }
    _currentPage = page;
    await loadHistory();
  }

  Future<void> setPageSize(int size) async {
    final safeSize = size.clamp(10, 100);
    if (_pageSize == safeSize) return;
    _pageSize = safeSize;
    _currentPage = 1;
    await loadHistory();
  }

  Future<void> clearFilters() async {
    _datePreset = HistoryDatePreset.allTime;
    _customFrom = null;
    _customTo = null;
    _searchQuery = '';
    _selectedType = 'all';
    _sortOrder = 'newest';
    _currentPage = 1;
    await loadHistory();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    super.dispose();
  }
}
