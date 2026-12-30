import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:homeopathy/services/subscription_notification_service.dart';

class NotificationScreen extends StatefulWidget {
  final SubscriptionNotificationService? service;

  const NotificationScreen({super.key, this.service});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  late final SubscriptionNotificationService _service;

  bool _isLoading = true;
  bool _isActing = false;
  String? _errorMessage;

  String? _selectedBucket; // null = All
  String _selectedReadStatus = 'all'; // 'all' | 'unread' | 'read'

  List<AdminSubscriptionNotification> _items = [];
  List<ExpiredStudentSummary> _expiredStudents = [];
  int _unreadCount = 0;
  int _totalCount = 0;

  static const List<({String? bucket, String label})> _bucketFilters = [
    (bucket: null, label: 'All'),
    (bucket: '7_days_remaining', label: '7 Days Remaining'),
    (bucket: '3_days_remaining', label: '3 Days Remaining'),
    (bucket: '1_day_remaining', label: '1 Day Remaining'),
    (bucket: 'expired', label: 'Subscription Expired'),
  ];

  static const List<({String status, String label})> _readFilters = [
    (status: 'all', label: 'All Status'),
    (status: 'unread', label: 'Unread'),
    (status: 'read', label: 'Read'),
  ];

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? SubscriptionNotificationService();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final res = await _service.fetchNotifications(
        bucket: _selectedBucket,
        readStatus: _selectedReadStatus,
      );
      if (!mounted) return;
      setState(() {
        _items = res.items;
        _expiredStudents = res.expiredStudents;
        _unreadCount = res.unreadCount;
        _totalCount = res.totalCount;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _handleMarkRead(AdminSubscriptionNotification item) async {
    if (_isActing || item.isRead) return;
    setState(() => _isActing = true);
    try {
      await _service.markRead(item.id);
      await _loadNotifications();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _isActing = false);
    }
  }

  Future<void> _handleMarkAllRead() async {
    if (_isActing || _unreadCount == 0) return;
    setState(() => _isActing = true);
    try {
      await _service.markAllRead(bucket: _selectedBucket);
      await _loadNotifications();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _isActing = false);
    }
  }

  Future<void> _handleSendReminderForStudent({
    required String studentId,
    required String studentName,
    String? bucket,
    String? type,
  }) async {
    if (_isActing || studentId.isEmpty) return;
    setState(() => _isActing = true);
    try {
      await _service.sendReminder(
        studentId,
        bucket: bucket,
        type: type,
      );
      await _loadNotifications();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Reminder sent to $studentName.'),
            backgroundColor: const Color(0xFF10B981),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _isActing = false);
    }
  }

  Future<void> _handleSendReminder(AdminSubscriptionNotification item) =>
      _handleSendReminderForStudent(
        studentId: item.studentId,
        studentName: item.studentName,
        bucket: item.reminderBucket,
        type: item.type,
      );

  Future<void> _handleRenewForStudent({
    required String studentId,
    required String studentName,
    String initialPlan = 'Quarterly',
  }) async {
    if (_isActing || studentId.isEmpty) return;
    String selectedPlan = const ['Quarterly', 'Half Yearly', 'Yearly'].contains(initialPlan)
        ? initialPlan
        : 'Quarterly';

    final confirmedPlan = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Renew Subscription'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Student: $studentName'),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: selectedPlan,
                decoration: const InputDecoration(
                  labelText: 'Plan',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 'Quarterly', child: Text('Quarterly')),
                  DropdownMenuItem(value: 'Half Yearly', child: Text('Half Yearly')),
                  DropdownMenuItem(value: 'Yearly', child: Text('Yearly')),
                ],
                onChanged: (val) {
                  if (val != null) setDialogState(() => selectedPlan = val);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(selectedPlan),
              child: const Text('Renew'),
            ),
          ],
        ),
      ),
    );

    if (confirmedPlan == null || !mounted) return;
    setState(() => _isActing = true);
    try {
      await _service.renewSubscription(studentId, plan: confirmedPlan);
      await _loadNotifications();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Subscription renewed ($confirmedPlan) for $studentName.'),
            backgroundColor: const Color(0xFF10B981),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _isActing = false);
    }
  }

  Future<void> _handleRenewSubscription(AdminSubscriptionNotification item) =>
      _handleRenewForStudent(
        studentId: item.studentId,
        studentName: item.studentName,
        initialPlan: item.planName,
      );

  Color _badgeColor(String type) {
    switch (type) {
      case 'Subscription Expired':
        return const Color(0xFFDC2626);
      case '1 Day Remaining':
        return const Color(0xFFEA580C);
      case '3 Days Remaining':
        return const Color(0xFFD97706);
      case '7 Days Remaining':
      default:
        return const Color(0xFF2563EB);
    }
  }

  String _formatDate(DateTime? dt) {
    if (dt == null) return '';
    final local = dt.toLocal();
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    return '${local.year}-$m-$d';
  }

  String _formatDaysExpired(int? days) {
    if (days == null) return '';
    if (days == 0) return 'Expired today';
    if (days == 1) return 'Expired 1 day ago';
    return 'Expired $days days ago';
  }

  Widget _buildExpiredStudentsSection() {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: Color(0xFFDC2626), size: 18),
              const SizedBox(width: 8),
              Text(
                'Expired Students (${_expiredStudents.length})',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF991B1B),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ..._expiredStudents.map((st) {
            final studentLine = st.studentEmail.isNotEmpty
                ? '${st.studentName} (${st.studentEmail})'
                : st.studentName;
            final details = <String>[
              if (st.planName.isNotEmpty) 'Plan: ${st.planName}',
              if (st.courseName.isNotEmpty) 'Course: ${st.courseName}',
              if (st.daysExpired != null) _formatDaysExpired(st.daysExpired)
              else if (st.expiresAt != null) 'Expired: ${_formatDate(st.expiresAt)}',
            ];
            return Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFFEE2E2)),
              ),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        studentLine,
                        style: GoogleFonts.inter(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                      if (details.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          details.join('  •  '),
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: const Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      OutlinedButton.icon(
                        onPressed: (_isActing || st.studentId.isEmpty)
                            ? null
                            : () => _handleRenewForStudent(
                                  studentId: st.studentId,
                                  studentName: st.studentName,
                                  initialPlan: st.planName,
                                ),
                        icon: const Icon(Icons.autorenew_rounded, size: 15),
                        label: const Text('Subscription / Renew'),
                      ),
                      ElevatedButton.icon(
                        onPressed: (_isActing || st.studentId.isEmpty)
                            ? null
                            : () => _handleSendReminderForStudent(
                                  studentId: st.studentId,
                                  studentName: st.studentName,
                                  bucket: 'expired',
                                  type: 'Subscription Expired',
                                ),
                        icon: const Icon(Icons.send_rounded, size: 15),
                        label: const Text('Send Reminder'),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Row(
          children: [
            Text(
              'Subscription Notifications',
              style: GoogleFonts.inter(
                color: const Color(0xFF1E293B),
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: const Color(0xFFBFDBFE)),
              ),
              child: Text(
                'Unread ($_unreadCount)',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1D4ED8),
                ),
              ),
            ),
          ],
        ),
        backgroundColor: Colors.white,
        elevation: 1,
        iconTheme: const IconThemeData(color: Color(0xFF1E293B)),
        actions: [
          TextButton.icon(
            onPressed: (_isLoading || _isActing || _unreadCount == 0)
                ? null
                : _handleMarkAllRead,
            icon: const Icon(Icons.done_all_rounded, size: 18),
            label: const Text('Mark All Read'),
          ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: _isLoading ? null : _loadNotifications,
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _bucketFilters.map((f) {
                    final selected = _selectedBucket == f.bucket;
                    return ChoiceChip(
                      label: Text(f.label),
                      selected: selected,
                      onSelected: (_) {
                        setState(() => _selectedBucket = f.bucket);
                        _loadNotifications();
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Wrap(
                      spacing: 8,
                      children: _readFilters.map((rf) {
                        final selected = _selectedReadStatus == rf.status;
                        return FilterChip(
                          label: Text(rf.label),
                          selected: selected,
                          onSelected: (_) {
                            setState(() => _selectedReadStatus = rf.status);
                            _loadNotifications();
                          },
                        );
                      }).toList(),
                    ),
                    const Spacer(),
                    Text(
                      'Showing ${_items.length} of $_totalCount',
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        color: const Color(0xFF64748B),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _errorMessage != null
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _errorMessage!,
                              style: const TextStyle(color: Color(0xFFDC2626)),
                            ),
                            const SizedBox(height: 12),
                            ElevatedButton(
                              onPressed: _loadNotifications,
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      )
                    : (_items.isEmpty &&
                            !((_selectedBucket == null || _selectedBucket == 'expired') &&
                                _expiredStudents.isNotEmpty))
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.notifications_off_rounded,
                                  size: 56,
                                  color: Color(0xFFCBD5E1),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'No subscription expiry notifications',
                                  style: GoogleFonts.inter(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                          )
                        : ListView(
                            padding: const EdgeInsets.all(16),
                            children: [
                              if ((_selectedBucket == null ||
                                      _selectedBucket == 'expired') &&
                                  _expiredStudents.isNotEmpty)
                                _buildExpiredStudentsSection(),
                              ..._items.map((item) {
                              final color = _badgeColor(item.type);
                              final studentDisplay = item.studentEmail.isNotEmpty
                                  ? 'Student: ${item.studentName} (${item.studentEmail})'
                                  : 'Student: ${item.studentName}';

                              final metaParts = <String>[
                                if (item.courseName.isNotEmpty) 'Course: ${item.courseName}',
                                if (item.planName.isNotEmpty) 'Plan: ${item.planName}',
                                if (item.expiresAt != null) 'Expires: ${_formatDate(item.expiresAt)}',
                                if (item.daysExpired != null) _formatDaysExpired(item.daysExpired),
                              ];

                              return Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Card(
                                elevation: item.isRead ? 0.5 : 2,
                                color: item.isRead ? Colors.white : const Color(0xFFFDFEFF),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  side: BorderSide(
                                    color: item.isRead
                                        ? const Color(0xFFE2E8F0)
                                        : color.withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: color.withValues(alpha: 0.1),
                                              borderRadius: BorderRadius.circular(999),
                                            ),
                                            child: Text(
                                              item.type,
                                              style: GoogleFonts.inter(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                                color: color,
                                              ),
                                            ),
                                          ),
                                          if (!item.isRead) ...[
                                            const SizedBox(width: 8),
                                            Container(
                                              width: 8,
                                              height: 8,
                                              decoration: BoxDecoration(
                                                color: color,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                          ],
                                          const Spacer(),
                                          if (item.createdAt != null)
                                            Text(
                                              _formatDate(item.createdAt),
                                              style: GoogleFonts.inter(
                                                fontSize: 12,
                                                color: const Color(0xFF64748B),
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        studentDisplay,
                                        style: GoogleFonts.inter(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: const Color(0xFF0F172A),
                                        ),
                                      ),
                                      if (metaParts.isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          metaParts.join('  •  '),
                                          style: GoogleFonts.inter(
                                            fontSize: 12.5,
                                            color: const Color(0xFF475569),
                                          ),
                                        ),
                                      ],
                                      const SizedBox(height: 6),
                                      Text(
                                        item.message.isNotEmpty ? item.message : item.title,
                                        style: GoogleFonts.inter(
                                          fontSize: 13.5,
                                          color: const Color(0xFF334155),
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: [
                                          if (!item.isRead)
                                            OutlinedButton.icon(
                                              onPressed: _isActing
                                                  ? null
                                                  : () => _handleMarkRead(item),
                                              icon: const Icon(Icons.check_rounded, size: 16),
                                              label: const Text('Mark Read'),
                                            ),
                                          OutlinedButton.icon(
                                            onPressed: (_isActing || item.studentId.isEmpty)
                                                ? null
                                                : () => _handleRenewSubscription(item),
                                            icon: const Icon(Icons.autorenew_rounded, size: 16),
                                            label: const Text('Subscription / Renew'),
                                          ),
                                          ElevatedButton.icon(
                                            onPressed: (_isActing || item.studentId.isEmpty)
                                                ? null
                                                : () => _handleSendReminder(item),
                                            icon: const Icon(Icons.send_rounded, size: 16),
                                            label: const Text('Send Reminder'),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              );
                            }),
                            ],
                          ),
          ),
        ],
      ),
    );
  }
}
