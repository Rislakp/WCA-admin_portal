import 'package:flutter/foundation.dart';
import 'package:homeopathy/models/admin_notification_model.dart';
import 'package:homeopathy/services/admin_notification_service.dart';

/// State provider for the Admin Subscription Notifications screen & header bell badge,
/// backed by `/api/admin/notifications` and `/api/admin/subscriptions/:studentId/send-reminder`.
class AdminNotificationProvider extends ChangeNotifier {
  AdminNotificationProvider({AdminNotificationService? service})
    : _service = service ?? AdminNotificationService();

  final AdminNotificationService _service;

  List<AdminNotification> _notifications = const [];
  List<ExpiredStudentItem> _expiredStudents = const [];
  int _totalCount = 0;
  int _unreadCount = 0;
  int _globalUnreadCount = 0;
  int _expiredCount = 0;
  int _page = 1;
  final int _pageSize = 50;
  bool _isLoading = false;
  bool _isMutating = false;
  bool _hasLoaded = false;
  String? _errorMessage;
  String _selectedType = 'All';
  String _selectedReadFilter = 'All Status'; // All Status | Unread | Read
  final Set<String> _remindedNotificationIds = {};
  final Set<String> _remindedStudentIds = {};
  Future<void>? _inFlightLoad;

  List<AdminNotification> get notifications =>
      List.unmodifiable(_notifications);
  List<ExpiredStudentItem> get expiredStudents =>
      List.unmodifiable(_expiredStudents);
  int get totalCount => _totalCount;
  int get unreadCount => _unreadCount;
  int get globalUnreadCount => _globalUnreadCount;
  int get expiredCount => _expiredCount;
  int get page => _page;
  int get pageSize => _pageSize;
  int get totalPages =>
      _totalCount == 0 ? 1 : (_totalCount + _pageSize - 1) ~/ _pageSize;
  bool get isLoading => _isLoading;
  bool get isMutating => _isMutating;
  bool get hasLoaded => _hasLoaded;
  String? get errorMessage => _errorMessage;
  String get selectedType => _selectedType;
  String get selectedReadFilter => _selectedReadFilter;

  bool isReminderSentFor(String notificationId) =>
      _remindedNotificationIds.contains(notificationId);

  bool isReminderSentForStudent(String studentId) =>
      _remindedStudentIds.contains(studentId);

  bool get shouldShowExpiredRoster =>
      _selectedType == 'All' || _selectedType == 'Subscription Expired';

  Future<void> ensureLoaded() async {
    if (_hasLoaded || _isLoading) return;
    await loadNotifications();
  }

  String _normalizeReadFilter(String raw) {
    final norm = raw.trim().toLowerCase();
    if (norm == 'unread') return 'Unread';
    if (norm == 'read') return 'Read';
    return 'All Status';
  }

  Future<void> loadNotifications({
    String? type,
    String? readFilter,
    bool showLoading = true,
  }) async {
    if (type != null && type != _selectedType) {
      _selectedType = type;
      _page = 1;
    }
    if (readFilter != null) {
      final normalized = _normalizeReadFilter(readFilter);
      if (normalized != _selectedReadFilter) {
        _selectedReadFilter = normalized;
        _page = 1;
      }
    }

    if (_inFlightLoad != null && showLoading) {
      return _inFlightLoad!;
    }

    final future = _performLoad(showLoading: showLoading);
    _inFlightLoad = future;
    try {
      await future;
    } finally {
      if (identical(_inFlightLoad, future)) {
        _inFlightLoad = null;
      }
    }
  }

  Future<void> _performLoad({required bool showLoading}) async {
    if (showLoading) {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();
    }

    final bool? isReadParam = switch (_selectedReadFilter) {
      'Unread' => false,
      'Read' => true,
      _ => null,
    };
    final String? typeParam = _selectedType == 'All' ? null : _selectedType;

    try {
      final isFiltered = typeParam != null || isReadParam != null;
      final requests = await Future.wait([
        _service.fetchNotifications(
          type: typeParam,
          isRead: isReadParam,
          includeExpiredRoster: shouldShowExpiredRoster,
          page: _page,
          limit: _pageSize,
        ),
        if (isFiltered) _service.fetchNotifications(limit: 1, page: 1),
      ]);
      final res = requests.first;
      final globalCounts = isFiltered ? requests.last : res;
      _notifications = res.notifications;
      _totalCount = res.totalCount;
      _unreadCount = res.unreadCount;
      _globalUnreadCount = globalCounts.unreadCount;
      _expiredStudents = res.expiredStudents;
      _expiredCount = res.expiredCount;
      for (final item in res.notifications) {
        if (item.reminderSent) {
          _remindedNotificationIds.add(item.id);
          if (item.studentId.isNotEmpty) {
            _remindedStudentIds.add(item.studentId);
          }
        }
      }
      for (final student in res.expiredStudents) {
        if (student.reminderSent && student.studentId.isNotEmpty) {
          _remindedStudentIds.add(student.studentId);
        }
      }
      _hasLoaded = true;
      _errorMessage = null;
    } catch (e) {
      _errorMessage = e
          .toString()
          .replaceFirst(RegExp(r'^Exception:\s*'), '')
          .trim();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> setTypeFilter(String type) async {
    if (_selectedType == type && _hasLoaded) return;
    await loadNotifications(type: type, showLoading: true);
  }

  Future<void> setReadFilter(String readFilter) async {
    final normalized = _normalizeReadFilter(readFilter);
    if (_selectedReadFilter == normalized && _hasLoaded) return;
    await loadNotifications(readFilter: normalized, showLoading: true);
  }

  Future<void> setPage(int page) async {
    if (page < 1 || page > totalPages || page == _page) return;
    _page = page;
    await loadNotifications(showLoading: true);
  }

  Future<void> markAsRead(String notificationId) async {
    final cleanId = notificationId.trim();
    if (cleanId.isEmpty) return;

    _isMutating = true;
    notifyListeners();
    try {
      await _service.markNotificationRead(cleanId);
      await _performLoad(showLoading: false);
      _errorMessage = null;
    } finally {
      _isMutating = false;
      notifyListeners();
    }
  }

  Future<int> markAllAsRead() async {
    _isMutating = true;
    notifyListeners();
    try {
      final modified = await _service.markAllNotificationsRead();
      await _performLoad(showLoading: false);
      _errorMessage = null;
      return modified;
    } finally {
      _isMutating = false;
      notifyListeners();
    }
  }

  Future<AdminNotification?> sendReminder({
    required String studentId,
    String? type,
    String? message,
    String? sourceNotificationId,
  }) async {
    _isMutating = true;
    notifyListeners();
    try {
      final created = await _service.sendReminder(
        studentId: studentId,
        type: type,
        message: message,
      );
      if (created != null) {
        if (created.id.isNotEmpty) {
          _remindedNotificationIds.add(created.id);
        }
        if (created.studentId.isNotEmpty) {
          _remindedStudentIds.add(created.studentId);
        }
      }
      if (sourceNotificationId != null && sourceNotificationId.isNotEmpty) {
        _remindedNotificationIds.add(sourceNotificationId);
      }
      if (studentId.trim().isNotEmpty) {
        _remindedStudentIds.add(studentId.trim());
      }
      await _performLoad(showLoading: false);
      return created;
    } finally {
      _isMutating = false;
      notifyListeners();
    }
  }
}
