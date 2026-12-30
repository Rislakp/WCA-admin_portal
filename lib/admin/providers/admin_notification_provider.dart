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
  int _expiredCount = 0;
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
  int get expiredCount => _expiredCount;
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
    if (type != null) _selectedType = type;
    if (readFilter != null) {
      _selectedReadFilter = _normalizeReadFilter(readFilter);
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
      final res = await _service.fetchNotifications(
        type: typeParam,
        isRead: isReadParam,
        includeExpiredRoster: shouldShowExpiredRoster,
        limit: 50,
      );
      _notifications = res.notifications;
      _totalCount = res.totalCount;
      _unreadCount = res.unreadCount;
      _expiredStudents = res.expiredStudents;
      _expiredCount = res.expiredCount;
      _hasLoaded = true;
      _errorMessage = null;
    } catch (e) {
      _errorMessage =
          e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '').trim();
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
