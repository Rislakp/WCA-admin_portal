import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:homeopathy/admin/providers/admin_notification_provider.dart';
import 'package:homeopathy/admin/screens/students/model/student_model.dart';
import 'package:homeopathy/admin/screens/students/provider/student_provider.dart';
import 'package:homeopathy/admin/screens/students/subscription/subscription_ui_models.dart';
import 'package:homeopathy/admin/screens/students/widgets/view_student_scores_dialog.dart';
import 'package:homeopathy/admin/theme/admin_colors.dart';
import 'package:homeopathy/models/admin_notification_model.dart';
import 'package:homeopathy/services/student_api_service.dart';
import 'package:homeopathy/services/subscription_notification_service.dart';
import 'package:provider/provider.dart';

class _LegacySubscriptionNotificationScreen extends StatefulWidget {
  final SubscriptionNotificationService? service;

  const _LegacySubscriptionNotificationScreen({this.service});

  @override
  State<_LegacySubscriptionNotificationScreen> createState() =>
      _LegacySubscriptionNotificationScreenState();
}

class _LegacySubscriptionNotificationScreenState
    extends State<_LegacySubscriptionNotificationScreen> {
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
      await _service.sendReminder(studentId, bucket: bucket, type: type);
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
    String selectedPlan =
        const ['Quarterly', 'Half Yearly', 'Yearly'].contains(initialPlan)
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
                  DropdownMenuItem(
                    value: 'Quarterly',
                    child: Text('Quarterly'),
                  ),
                  DropdownMenuItem(
                    value: 'Half Yearly',
                    child: Text('Half Yearly'),
                  ),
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
            content: Text(
              'Subscription renewed ($confirmedPlan) for $studentName.',
            ),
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
              const Icon(
                Icons.warning_amber_rounded,
                color: Color(0xFFDC2626),
                size: 18,
              ),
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
              if (st.daysExpired != null)
                _formatDaysExpired(st.daysExpired)
              else if (st.expiresAt != null)
                'Expired: ${_formatDate(st.expiresAt)}',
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
    final visibleItems = _items.where((item) {
      if (_selectedBucket != null &&
          _selectedBucket != 'all' &&
          item.reminderBucket != _selectedBucket) {
        return false;
      }
      if (_selectedReadStatus == 'unread' && item.isRead) return false;
      if (_selectedReadStatus == 'read' && !item.isRead) return false;
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Flexible(child: Text('Subscription Notifications')),
            const SizedBox(width: 8),
            Text('Unread ($_unreadCount)'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _isActing || _unreadCount == 0
                ? null
                : _handleMarkAllRead,
            child: const Text('Mark All Read'),
          ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: _isLoading ? null : _loadNotifications,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final filter in _bucketFilters)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(
                      label: Text(filter.label),
                      selected: _selectedBucket == filter.bucket,
                      onSelected: (_) {
                        setState(() => _selectedBucket = filter.bucket);
                        _loadNotifications();
                      },
                    ),
                  ),
              ],
            ),
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final filter in _readFilters)
                FilterChip(
                  label: Text(filter.label),
                  selected: _selectedReadStatus == filter.status,
                  onSelected: (_) {
                    setState(() => _selectedReadStatus = filter.status);
                    _loadNotifications();
                  },
                ),
            ],
          ),
          Text('Showing ${visibleItems.length} of $_totalCount'),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _errorMessage != null
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_errorMessage!),
                        TextButton(
                          onPressed: _loadNotifications,
                          child: const Text('Retry'),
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
                      for (final item in visibleItems)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item.type),
                                Text(
                                  item.studentEmail.isEmpty
                                      ? 'Student: ${item.studentName}'
                                      : 'Student: ${item.studentName} (${item.studentEmail})',
                                ),
                                if (item.courseName.isNotEmpty)
                                  Text('Course: ${item.courseName}'),
                                if (item.planName.isNotEmpty)
                                  Text('Plan: ${item.planName}'),
                                if (item.daysExpired != null)
                                  Text(_formatDaysExpired(item.daysExpired)),
                                Text(item.message),
                                Wrap(
                                  spacing: 8,
                                  children: [
                                    if (!item.isRead)
                                      TextButton(
                                        onPressed: _isActing
                                            ? null
                                            : () => _handleMarkRead(item),
                                        child: const Text('Mark Read'),
                                      ),
                                    TextButton(
                                      onPressed:
                                          _isActing || item.studentId.isEmpty
                                          ? null
                                          : () => _handleSendReminder(item),
                                      child: const Text('Send Reminder'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class NotificationScreen extends StatefulWidget {
  final SubscriptionNotificationService? service;
  final AdminNotificationProvider? provider;
  final StudentApiService? studentApiService;
  final Future<void> Function(
    BuildContext context,
    AdminNotification notification,
  )?
  onOpenStudentSubscription;

  const NotificationScreen({
    super.key,
    this.service,
    this.provider,
    this.studentApiService,
    this.onOpenStudentSubscription,
  });

  @override
  State<NotificationScreen> createState() => _AdminNotificationScreenState();
}

class _AdminNotificationScreenState extends State<NotificationScreen> {
  // Legacy UI-preview fallback filter state when rendered outside MultiProvider
  String _legacySelectedFilter = 'All';

  static const List<String> _legacyFilterOptions = [
    'All',
    'Unread',
    'Reminder',
    'Expired',
    'Renewed',
  ];

  static const List<String> _typeFilterOptions = [
    'All',
    ...AdminNotification.supportedTypes,
  ];

  static const List<String> _readFilterOptions = [
    'All Status',
    'Unread',
    'Read',
  ];

  AdminNotificationProvider? _resolveProvider(
    BuildContext context, {
    bool listen = true,
  }) {
    if (widget.provider != null) return widget.provider;
    try {
      return Provider.of<AdminNotificationProvider>(context, listen: listen);
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = _resolveProvider(context, listen: false);
      if (provider != null) {
        provider.loadNotifications(showLoading: !provider.hasLoaded);
      }
    });
  }

  void _showFeedbackSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.clearSnackBars();
    messenger?.showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? const Color(0xFFEF4444) : AppColors.primary,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _handleApiMarkAllRead(AdminNotificationProvider provider) async {
    try {
      final count = await provider.markAllAsRead();
      _showFeedbackSnackBar(
        count > 0
            ? 'Marked $count notification${count == 1 ? '' : 's'} as read.'
            : 'All notifications are marked as read.',
      );
    } catch (e) {
      _showFeedbackSnackBar(
        e.toString().replaceFirst(RegExp(r'^Exception:\s*'), ''),
        isError: true,
      );
    }
  }

  Future<void> _handleApiMarkRead(
    AdminNotificationProvider provider,
    AdminNotification item,
  ) async {
    try {
      await provider.markAsRead(item.id);
    } catch (e) {
      _showFeedbackSnackBar(
        e.toString().replaceFirst(RegExp(r'^Exception:\s*'), ''),
        isError: true,
      );
    }
  }

  Future<void> _handleApiSendCardReminder(
    AdminNotificationProvider provider,
    AdminNotification item,
  ) async {
    try {
      await provider.sendReminder(
        studentId: item.studentId,
        type: item.isExpired || item.isReminder ? item.type : null,
        sourceNotificationId: item.id,
      );
      _showFeedbackSnackBar('Reminder sent to ${item.studentName}.');
    } catch (e) {
      _showFeedbackSnackBar(
        e.toString().replaceFirst(RegExp(r'^Exception:\s*'), ''),
        isError: true,
      );
    }
  }

  Future<void> _openStudentSubscriptionModal(
    AdminNotificationProvider provider,
    AdminNotification item,
  ) async {
    if (widget.onOpenStudentSubscription != null) {
      await widget.onOpenStudentSubscription!(context, item);
      return;
    }

    final cleanId = item.studentId.trim();
    if (cleanId.isEmpty) return;

    final studentApi = widget.studentApiService ?? StudentApiService();
    StudentModel? student;
    try {
      student = await studentApi.getStudentById(cleanId);
    } catch (_) {
      student = null;
    }
    student ??= StudentModel(
      id: cleanId,
      studentId: cleanId,
      name: item.studentName,
      email: item.studentEmail,
      phone: '',
    );

    if (!mounted) return;
    StudentProvider? studentProvider;
    try {
      studentProvider = Provider.of<StudentProvider>(context, listen: false);
    } on ProviderNotFoundException {
      studentProvider = StudentProvider(
        apiService: studentApi,
        autoFetch: false,
      );
    }

    await ViewStudentScoresDialog.show(
      context,
      student,
      studentProvider: studentProvider,
    );
    if (mounted) {
      await provider.loadNotifications(showLoading: false);
    }
  }

  Future<void> _openApiManualReminderDialog(
    AdminNotificationProvider provider,
  ) async {
    final studentApi = widget.studentApiService ?? StudentApiService();
    List<StudentModel> loadedStudents = const [];
    try {
      final page = await studentApi.fetchStudents(limit: 50);
      loadedStudents = page.data;
    } catch (_) {
      loadedStudents = const [];
    }

    if (!mounted) return;

    // Seed dropdown candidates from notification student references if student list fails
    final Map<String, ({String id, String name})> studentCandidates = {};
    for (final s in loadedStudents) {
      if (s.id.trim().isNotEmpty) {
        studentCandidates[s.id.trim()] = (
          id: s.id.trim(),
          name: s.name.trim().isNotEmpty ? s.name.trim() : s.email,
        );
      }
    }
    for (final n in provider.notifications) {
      if (n.studentId.trim().isNotEmpty &&
          !studentCandidates.containsKey(n.studentId.trim())) {
        studentCandidates[n.studentId.trim()] = (
          id: n.studentId.trim(),
          name: n.studentName.trim().isNotEmpty
              ? n.studentName.trim()
              : 'Student',
        );
      }
    }
    for (final ex in provider.expiredStudents) {
      if (ex.studentId.trim().isNotEmpty &&
          !studentCandidates.containsKey(ex.studentId.trim())) {
        studentCandidates[ex.studentId.trim()] = (
          id: ex.studentId.trim(),
          name: ex.studentName.trim().isNotEmpty
              ? ex.studentName.trim()
              : 'Student',
        );
      }
    }

    final candidates = studentCandidates.values.toList();
    String? selectedStudentId = candidates.isNotEmpty
        ? candidates.first.id
        : null;
    final studentIdController = TextEditingController(
      text: selectedStudentId ?? '',
    );
    final messageController = TextEditingController(
      text:
          'Your WCA subscription is expiring soon. Please renew to retain uninterrupted course & mock test access.',
    );
    String selectedType = '3 Days Remaining';

    final sent = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 24,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          title: const Row(
            children: [
              Icon(
                Icons.notifications_active_outlined,
                color: AppColors.primary,
                size: 22,
              ),
              SizedBox(width: 10),
              Flexible(
                child: Text(
                  'Send Expiry Reminder',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (candidates.isNotEmpty) ...[
                    DropdownButtonFormField<String>(
                      initialValue: selectedStudentId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Select Student',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: candidates
                          .map(
                            (c) => DropdownMenuItem<String>(
                              value: c.id,
                              child: Text(
                                '${c.name} (${c.id})',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) {
                          setDialogState(() {
                            selectedStudentId = v;
                            studentIdController.text = v;
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                  ] else ...[
                    TextField(
                      controller: studentIdController,
                      decoration: const InputDecoration(
                        labelText: 'Student ID',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  DropdownButtonFormField<String>(
                    initialValue: selectedType,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Reminder Type',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: '7 Days Remaining',
                        child: Text('7 Days Remaining'),
                      ),
                      DropdownMenuItem(
                        value: '3 Days Remaining',
                        child: Text('3 Days Remaining'),
                      ),
                      DropdownMenuItem(
                        value: '1 Day Remaining',
                        child: Text('1 Day Remaining'),
                      ),
                      DropdownMenuItem(
                        value: 'Subscription Expired',
                        child: Text('Subscription Expired'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setDialogState(() => selectedType = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: messageController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Reminder Message',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              style: TextButton.styleFrom(
                minimumSize: const Size(64, 44),
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
              child: const Text('Cancel'),
            ),
            ElevatedButton.icon(
              onPressed: () {
                if (studentIdController.text.trim().isEmpty) return;
                Navigator.of(ctx).pop(true);
              },
              icon: const Icon(Icons.send_rounded, size: 16),
              label: const Text('Send Reminder'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                minimumSize: const Size(64, 44),
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
            ),
          ],
        ),
      ),
    );

    final targetId = studentIdController.text.trim();
    final msg = messageController.text.trim();
    studentIdController.dispose();
    messageController.dispose();

    if (sent == true && targetId.isNotEmpty && mounted) {
      try {
        await provider.sendReminder(
          studentId: targetId,
          type: selectedType,
          message: msg.isEmpty ? null : msg,
        );
        _showFeedbackSnackBar('Reminder ($selectedType) sent.');
      } catch (e) {
        _showFeedbackSnackBar(
          e.toString().replaceFirst(RegExp(r'^Exception:\s*'), ''),
          isError: true,
        );
      }
    }
  }

  // Legacy UI-preview actions (only used when provider is not in widget tree)
  void _handleLegacySendReminder(SubscriptionNotificationItem item) {
    SubscriptionUiStore.instance.sendReminderForNotification(item.id);
    _showFeedbackSnackBar(
      'Expiry reminder queued for ${item.studentName} (UI Preview).',
    );
  }

  Future<void> _openLegacySendManualReminderDialog() async {
    final nameController = TextEditingController(text: 'Rahul P');
    final messageController = TextEditingController(
      text:
          'Your WCA subscription is expiring soon. Please renew to retain uninterrupted course & mock test access.',
    );
    String selectedWindow = '3 Days Remaining';

    final sent = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 24,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          title: const Row(
            children: [
              Icon(
                Icons.notifications_active_outlined,
                color: AppColors.primary,
                size: 22,
              ),
              SizedBox(width: 10),
              Flexible(
                child: Text(
                  'Send Expiry Reminder',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: 'Student Name',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: selectedWindow,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Reminder Schedule',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: '7 Days Remaining',
                        child: Text('7 Days Remaining'),
                      ),
                      DropdownMenuItem(
                        value: '3 Days Remaining',
                        child: Text('3 Days Remaining'),
                      ),
                      DropdownMenuItem(
                        value: '1 Day Remaining',
                        child: Text('1 Day Remaining'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setDialogState(() => selectedWindow = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: messageController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Reminder Message',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              style: TextButton.styleFrom(
                minimumSize: const Size(64, 44),
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
              child: const Text('Cancel'),
            ),
            ElevatedButton.icon(
              onPressed: () => Navigator.of(ctx).pop(true),
              icon: const Icon(Icons.send_rounded, size: 16),
              label: const Text('Send Reminder'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                minimumSize: const Size(64, 44),
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
            ),
          ],
        ),
      ),
    );

    if (sent == true && mounted) {
      final days = int.tryParse(selectedWindow.split(' ').first);
      SubscriptionUiStore.instance.addCustomReminderNotification(
        studentName: nameController.text.trim().isEmpty
            ? 'Student'
            : nameController.text.trim(),
        message: messageController.text.trim(),
        daysRemaining: days,
      );
      _showFeedbackSnackBar(
        'Reminder ($selectedWindow) sent to ${nameController.text.trim()} (UI Preview).',
      );
    }
    nameController.dispose();
    messageController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.service != null) {
      return _LegacySubscriptionNotificationScreen(service: widget.service);
    }

    final width = MediaQuery.of(context).size.width;
    final isMobile = width < 700;
    final apiProvider = _resolveProvider(context, listen: true);

    if (apiProvider == null) {
      return _buildLegacyScreen(isMobile);
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        toolbarHeight: isMobile ? 64 : kToolbarHeight,
        title: Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Subscription Notifications',
              style: GoogleFonts.inter(
                color: const Color(0xFF1E293B),
                fontWeight: FontWeight.bold,
                fontSize: isMobile ? 15.5 : 18,
              ),
            ),
            Container(
              key: const ValueKey('notif_header_unread_pill'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: AppColors.primaryBorder.withValues(alpha: 0.7),
                ),
              ),
              child: Text(
                'Unread (${apiProvider.unreadCount})',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: Colors.white,
        elevation: 1,
        iconTheme: const IconThemeData(color: Color(0xFF1E293B)),
        actions: isMobile
            ? null
            : [
                IconButton(
                  onPressed: apiProvider.isLoading
                      ? null
                      : () => apiProvider.loadNotifications(showLoading: true),
                  tooltip: 'Refresh Notifications',
                  icon: const Icon(Icons.refresh_rounded, size: 20),
                ),
                TextButton.icon(
                  onPressed:
                      (apiProvider.unreadCount == 0 || apiProvider.isMutating)
                      ? null
                      : () => _handleApiMarkAllRead(apiProvider),
                  icon: const Icon(Icons.done_all_rounded, size: 18),
                  label: const Text('Mark All Read'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    minimumSize: const Size(44, 44),
                    tapTargetSize: MaterialTapTargetSize.padded,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: ElevatedButton.icon(
                    onPressed: apiProvider.isMutating
                        ? null
                        : () => _openApiManualReminderDialog(apiProvider),
                    icon: const Icon(Icons.send_rounded, size: 16),
                    label: const Text('Send Reminder'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      minimumSize: const Size(44, 44),
                      tapTargetSize: MaterialTapTargetSize.padded,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
              ],
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1040),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isMobile)
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                  color: Colors.white,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      IconButton(
                        onPressed: apiProvider.isLoading
                            ? null
                            : () => apiProvider.loadNotifications(
                                showLoading: true,
                              ),
                        tooltip: 'Refresh Notifications',
                        icon: const Icon(Icons.refresh_rounded, size: 20),
                      ),
                      TextButton.icon(
                        onPressed:
                            (apiProvider.unreadCount == 0 ||
                                apiProvider.isMutating)
                            ? null
                            : () => _handleApiMarkAllRead(apiProvider),
                        icon: const Icon(Icons.done_all_rounded, size: 18),
                        label: const Text('Mark All Read'),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          minimumSize: const Size(44, 44),
                          tapTargetSize: MaterialTapTargetSize.padded,
                        ),
                      ),
                      ElevatedButton.icon(
                        onPressed: apiProvider.isMutating
                            ? null
                            : () => _openApiManualReminderDialog(apiProvider),
                        icon: const Icon(Icons.send_rounded, size: 16),
                        label: const Text('Send Reminder'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          minimumSize: const Size(44, 44),
                          tapTargetSize: MaterialTapTargetSize.padded,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

              // Read & Type Filter Strip
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: isMobile ? 16 : 24,
                  vertical: 14,
                ),
                color: Colors.white,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _readFilterOptions.map((option) {
                            final selected =
                                apiProvider.selectedReadFilter == option;
                            return ChoiceChip(
                              materialTapTargetSize:
                                  MaterialTapTargetSize.padded,
                              label: Text(
                                option,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                  color: selected
                                      ? Colors.white
                                      : const Color(0xFF4B5563),
                                ),
                              ),
                              selected: selected,
                              selectedColor: AppColors.primary,
                              backgroundColor: const Color(0xFFF3F4F6),
                              onSelected: apiProvider.isLoading
                                  ? null
                                  : (_) => apiProvider.setReadFilter(option),
                            );
                          }).toList(),
                        ),
                        Text(
                          '${apiProvider.totalCount} notification${apiProvider.totalCount == 1 ? '' : 's'}',
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF6B7280),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: _typeFilterOptions.map((typeOption) {
                          final selected =
                              apiProvider.selectedType == typeOption;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              materialTapTargetSize:
                                  MaterialTapTargetSize.padded,
                              label: Text(
                                typeOption,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12.5,
                                  color: selected
                                      ? Colors.white
                                      : const Color(0xFF4B5563),
                                ),
                              ),
                              selected: selected,
                              selectedColor: AppColors.primaryDark,
                              backgroundColor: const Color(0xFFF8FAFC),
                              side: BorderSide(
                                color: selected
                                    ? AppColors.primaryDark
                                    : const Color(0xFFE2E8F0),
                              ),
                              onSelected: apiProvider.isLoading
                                  ? null
                                  : (_) =>
                                        apiProvider.setTypeFilter(typeOption),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: Color(0xFFE5E7EB)),

              if (apiProvider.errorMessage != null &&
                  (apiProvider.notifications.isNotEmpty ||
                      (apiProvider.shouldShowExpiredRoster &&
                          apiProvider.expiredStudents.isNotEmpty)))
                Container(
                  margin: EdgeInsets.fromLTRB(
                    isMobile ? 14 : 24,
                    12,
                    isMobile ? 14 : 24,
                    0,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFECACA)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        color: Color(0xFFDC2626),
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          apiProvider.errorMessage!,
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF991B1B),
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () =>
                            apiProvider.loadNotifications(showLoading: true),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),

              // Body
              Expanded(child: _buildApiBody(apiProvider, isMobile)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildApiBody(AdminNotificationProvider provider, bool isMobile) {
    final bool hasVisibleRoster =
        provider.shouldShowExpiredRoster && provider.expiredStudents.isNotEmpty;

    if (provider.isLoading &&
        provider.notifications.isEmpty &&
        !hasVisibleRoster) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }

    if (provider.errorMessage != null &&
        provider.notifications.isEmpty &&
        !hasVisibleRoster) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 440),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFFECACA)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  size: 48,
                  color: Color(0xFFEF4444),
                ),
                const SizedBox(height: 12),
                Text(
                  'Failed to load notifications',
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  provider.errorMessage!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () =>
                      provider.loadNotifications(showLoading: true),
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Retry'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(120, 44),
                    tapTargetSize: MaterialTapTargetSize.padded,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final items = provider.notifications;
    final roster = provider.shouldShowExpiredRoster
        ? provider.expiredStudents
        : const <ExpiredStudentItem>[];

    if (items.isEmpty && roster.isEmpty) {
      final hasFilters =
          provider.selectedType != 'All' ||
          provider.selectedReadFilter != 'All Status';
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.notifications_off_rounded,
                size: 56,
                color: Color(0xFFCBD5E1),
              ),
              const SizedBox(height: 14),
              Text(
                hasFilters
                    ? 'No notifications match the selected filters'
                    : 'No subscription expiry notifications yet',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF64748B),
                ),
              ),
              if (hasFilters) ...[
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () => provider.loadNotifications(
                    type: 'All',
                    readFilter: 'All Status',
                    showLoading: true,
                  ),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(120, 44),
                    tapTargetSize: MaterialTapTargetSize.padded,
                  ),
                  child: const Text('Reset Filters'),
                ),
              ],
              if (provider.totalPages > 1) ...[
                const SizedBox(height: 12),
                _buildApiPaginationControls(provider),
              ],
            ],
          ),
        ),
      );
    }

    final List<Widget> listChildren = [];
    if (roster.isNotEmpty) {
      listChildren.add(_buildExpiredRosterSection(provider, roster, isMobile));
      if (items.isNotEmpty) {
        listChildren.add(const SizedBox(height: 16));
      }
    }
    for (int i = 0; i < items.length; i++) {
      if (i > 0) listChildren.add(const SizedBox(height: 12));
      listChildren.add(_buildApiNotificationCard(provider, items[i]));
    }
    if (provider.totalPages > 1) {
      listChildren
        ..add(const SizedBox(height: 16))
        ..add(_buildApiPaginationControls(provider));
    }
    if (items.isEmpty && roster.isNotEmpty) {
      listChildren.add(const SizedBox(height: 14));
      listChildren.add(
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE5E7EB)),
          ),
          child: const Text(
            'No notification rows match the current read/bucket filter.',
            style: TextStyle(fontSize: 13.5, color: Color(0xFF64748B)),
          ),
        ),
      );
    }

    return ListView(
      padding: EdgeInsets.all(isMobile ? 14 : 24),
      children: listChildren,
    );
  }

  Widget _buildApiPaginationControls(AdminNotificationProvider provider) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        OutlinedButton(
          key: const ValueKey('notification_page_previous'),
          onPressed: provider.page > 1 && !provider.isLoading
              ? () => provider.setPage(provider.page - 1)
              : null,
          child: const Text('Previous'),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text('Page ${provider.page} of ${provider.totalPages}'),
        ),
        OutlinedButton(
          key: const ValueKey('notification_page_next'),
          onPressed:
              provider.page < provider.totalPages && !provider.isLoading
                  ? () => provider.setPage(provider.page + 1)
                  : null,
          child: const Text('Next'),
        ),
      ],
    );
  }

  Widget _buildExpiredRosterSection(
    AdminNotificationProvider provider,
    List<ExpiredStudentItem> roster,
    bool isMobile,
  ) {
    final int displayCount = provider.expiredCount > 0
        ? provider.expiredCount
        : roster.length;
    return Container(
      key: const ValueKey('expired_students_roster_section'),
      padding: EdgeInsets.all(isMobile ? 14 : 16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8F8),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.warning_amber_rounded,
                    color: Color(0xFFDC2626),
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Expired Students ($displayCount)',
                    style: GoogleFonts.inter(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF991B1B),
                    ),
                  ),
                ],
              ),
              const Text(
                'Direct subscription & reminder actions',
                style: TextStyle(
                  fontSize: 12,
                  color: Color(0xFF7F1D1D),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (int i = 0; i < roster.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            _buildExpiredRosterCard(provider, roster[i]),
          ],
        ],
      ),
    );
  }

  Widget _buildExpiredRosterCard(
    AdminNotificationProvider provider,
    ExpiredStudentItem student,
  ) {
    final bool reminderSent =
        student.reminderSent ||
        provider.isReminderSentForStudent(student.studentId);
    final syntheticNotif = AdminNotification(
      id: 'roster_${student.studentId}',
      type: 'Subscription Expired',
      reminderBucket: 'expired',
      studentId: student.studentId,
      studentName: student.studentName,
      studentEmail: student.studentEmail,
      courseName: student.courseName,
      planName: student.planName,
      expiresAt: student.expiresAt,
      expiredAt: student.expiredAt,
      daysExpired: student.daysExpired,
      subscriptionId: student.subscriptionId,
      title: 'Subscription Expired',
      message: student.expiredAgoLabel,
    );

    return Container(
      key: ValueKey('expired_roster_row_${student.studentId}'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFFEE2E2)),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 10,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 220, maxWidth: 520),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  student.studentEmail.isNotEmpty
                      ? 'Student: ${student.studentName} (${student.studentEmail})'
                      : 'Student: ${student.studentName}',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (student.planName.isNotEmpty)
                      _buildMetaChip('Plan: ${student.planName}'),
                    if (student.courseName.isNotEmpty)
                      _buildMetaChip('Course: ${student.courseName}'),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        student.expiredAgoLabel,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFB91C1C),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              OutlinedButton.icon(
                onPressed: () =>
                    _openStudentSubscriptionModal(provider, syntheticNotif),
                icon: const Icon(Icons.manage_accounts_outlined, size: 15),
                label: const Text(
                  'Subscription / Renew',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF334155),
                  minimumSize: const Size(44, 44),
                  tapTargetSize: MaterialTapTargetSize.padded,
                  side: const BorderSide(color: Color(0xFFCBD5E1)),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: (reminderSent || provider.isMutating)
                    ? null
                    : () =>
                          _handleApiSendCardReminder(provider, syntheticNotif),
                icon: Icon(
                  reminderSent ? Icons.check_rounded : Icons.send_outlined,
                  size: 15,
                ),
                label: Text(
                  reminderSent ? 'Reminder Sent' : 'Send Reminder',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  minimumSize: const Size(44, 44),
                  tapTargetSize: MaterialTapTargetSize.padded,
                  side: BorderSide(
                    color: reminderSent
                        ? const Color(0xFFD1D5DB)
                        : AppColors.primaryBorder,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetaChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: Color(0xFF334155),
        ),
      ),
    );
  }

  Widget _buildApiNotificationCard(
    AdminNotificationProvider provider,
    AdminNotification item,
  ) {
    final bool isExpired = item.isExpired;
    final bool isUrgentOneDay = item.type == '1 Day Remaining';
    final bool reminderSent = provider.isReminderSentFor(item.id);
    final String? expiredAgoText = item.expiredAgoLabel;

    final Color iconColor = isExpired
        ? const Color(0xFFEF4444)
        : (isUrgentOneDay ? AppColors.primary : const Color(0xFFF97316));
    final Color iconBg = isExpired
        ? const Color(0xFFFEF2F2)
        : (isUrgentOneDay ? AppColors.primaryLight : const Color(0xFFFFF7ED));
    final IconData iconData = isExpired
        ? Icons.event_busy_rounded
        : Icons.notification_important_outlined;

    return Container(
      key: ValueKey('notif_card_${item.id}'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: item.isRead ? Colors.white : const Color(0xFFFFFBF7),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: item.isRead
              ? const Color(0xFFE5E7EB)
              : AppColors.primaryBorder.withValues(alpha: 0.75),
          width: item.isRead ? 1 : 1.3,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(iconData, color: iconColor, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      item.title,
                      style: GoogleFonts.inter(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF111827),
                      ),
                    ),
                    _buildApiTypeBadge(item.type),
                    WcaStatusBadge(
                      label: item.isRead ? 'Read' : 'Unread',
                      variant: item.isRead
                          ? WcaBadgeVariant.noSubscription
                          : WcaBadgeVariant.pendingApproval,
                      compact: true,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  item.studentEmail.isNotEmpty
                      ? 'Student: ${item.studentName} (${item.studentEmail})'
                      : 'Student: ${item.studentName}',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
                if (item.planName.isNotEmpty ||
                    item.courseName.isNotEmpty ||
                    expiredAgoText != null) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (item.planName.isNotEmpty)
                        _buildMetaChip('Plan: ${item.planName}'),
                      if (item.courseName.isNotEmpty)
                        _buildMetaChip('Course: ${item.courseName}'),
                      if (expiredAgoText != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            expiredAgoText,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFB91C1C),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 4),
                Text(
                  item.message,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: Color(0xFF4B5563),
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.calendar_today_outlined,
                          size: 13.5,
                          color: Color(0xFF6B7280),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          SubscriptionDateHelper.formatShort(item.displayDate),
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Color(0xFF6B7280),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (!item.isRead)
                          TextButton(
                            onPressed: provider.isMutating
                                ? null
                                : () => _handleApiMarkRead(provider, item),
                            style: TextButton.styleFrom(
                              minimumSize: const Size(44, 44),
                              tapTargetSize: MaterialTapTargetSize.padded,
                            ),
                            child: const Text(
                              'Mark Read',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        if (item.studentId.isNotEmpty)
                          OutlinedButton.icon(
                            onPressed: () =>
                                _openStudentSubscriptionModal(provider, item),
                            icon: const Icon(
                              Icons.manage_accounts_outlined,
                              size: 15,
                            ),
                            label: const Text(
                              'Subscription / Renew',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF334155),
                              minimumSize: const Size(44, 44),
                              tapTargetSize: MaterialTapTargetSize.padded,
                              side: const BorderSide(color: Color(0xFFCBD5E1)),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                        if (item.canSendReminder)
                          OutlinedButton.icon(
                            onPressed: (reminderSent || provider.isMutating)
                                ? null
                                : () => _handleApiSendCardReminder(
                                    provider,
                                    item,
                                  ),
                            icon: Icon(
                              reminderSent
                                  ? Icons.check_rounded
                                  : Icons.send_outlined,
                              size: 15,
                            ),
                            label: Text(
                              reminderSent ? 'Reminder Sent' : 'Send Reminder',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.primary,
                              minimumSize: const Size(44, 44),
                              tapTargetSize: MaterialTapTargetSize.padded,
                              side: BorderSide(
                                color: reminderSent
                                    ? const Color(0xFFD1D5DB)
                                    : AppColors.primaryBorder,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildApiTypeBadge(String type) {
    if (type == 'Subscription Expired') {
      return WcaStatusBadge(
        label: type,
        variant: WcaBadgeVariant.expired,
        compact: true,
      );
    }
    return WcaStatusBadge(
      label: type.isEmpty ? 'Reminder' : type,
      variant: WcaBadgeVariant.expiringSoon,
      compact: true,
    );
  }

  // Fallback legacy builder (preserves standalone widget tests without provider)
  Widget _buildLegacyScreen(bool isMobile) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('Subscription Notifications'),
        actions: [
          TextButton.icon(
            onPressed: SubscriptionUiStore.instance.markAllNotificationsRead,
            icon: const Icon(Icons.done_all_rounded, size: 18),
            label: const Text('Mark All Read'),
          ),
          IconButton(
            tooltip: 'Send Reminder',
            onPressed: _openLegacySendManualReminderDialog,
            icon: const Icon(Icons.send_rounded),
          ),
        ],
      ),
      body: AnimatedBuilder(
        animation: SubscriptionUiStore.instance,
        builder: (context, _) {
          final store = SubscriptionUiStore.instance;
          final filtered = store.notifications.where((item) {
            if (_legacySelectedFilter == 'All') return true;
            if (_legacySelectedFilter == 'Unread') return !item.isRead;
            return item.type.toLowerCase() ==
                _legacySelectedFilter.toLowerCase();
          }).toList();

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _legacyFilterOptions.map((option) {
                    return ChoiceChip(
                      label: Text(
                        option == 'Unread'
                            ? 'Unread (${store.unreadNotificationCount})'
                            : option,
                      ),
                      selected: _legacySelectedFilter == option,
                      onSelected: (_) =>
                          setState(() => _legacySelectedFilter = option),
                    );
                  }).toList(),
                ),
              ),
              Expanded(
                child: filtered.isEmpty
                    ? const Center(child: Text('No notifications'))
                    : ListView.separated(
                        padding: EdgeInsets.all(isMobile ? 14 : 24),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) =>
                            _buildLegacyNotificationCard(filtered[index]),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildLegacyNotificationCard(SubscriptionNotificationItem item) {
    final bool isReminder = item.type == 'Reminder';
    final bool isExpired = item.type == 'Expired';

    final Color iconColor = isExpired
        ? const Color(0xFFEF4444)
        : (isReminder ? const Color(0xFFF97316) : const Color(0xFF10B981));
    final Color iconBg = isExpired
        ? const Color(0xFFFEF2F2)
        : (isReminder ? const Color(0xFFFFF7ED) : const Color(0xFFE6FDF4));
    final IconData iconData = isExpired
        ? Icons.event_busy_rounded
        : (isReminder
              ? Icons.notification_important_outlined
              : Icons.check_circle_outline_rounded);

    return Container(
      key: ValueKey('notif_card_${item.id}'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: item.isRead ? Colors.white : const Color(0xFFFFFBF7),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: item.isRead
              ? const Color(0xFFE5E7EB)
              : AppColors.primaryBorder.withValues(alpha: 0.75),
          width: item.isRead ? 1 : 1.3,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(iconData, color: iconColor, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      item.title,
                      style: GoogleFonts.inter(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF111827),
                      ),
                    ),
                    _buildLegacyTypeBadge(item.type),
                    WcaStatusBadge(
                      label: item.isRead ? 'Read' : 'Unread',
                      variant: item.isRead
                          ? WcaBadgeVariant.noSubscription
                          : WcaBadgeVariant.pendingApproval,
                      compact: true,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Student: ${item.studentName}',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  item.message,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: Color(0xFF4B5563),
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.calendar_today_outlined,
                          size: 13.5,
                          color: Color(0xFF6B7280),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          SubscriptionDateHelper.formatShort(item.date),
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Color(0xFF6B7280),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        TextButton(
                          onPressed: () => SubscriptionUiStore.instance
                              .toggleNotificationRead(item.id),
                          style: TextButton.styleFrom(
                            minimumSize: const Size(44, 44),
                            tapTargetSize: MaterialTapTargetSize.padded,
                          ),
                          child: Text(
                            item.isRead ? 'Mark Unread' : 'Mark Read',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (isReminder || isExpired)
                          OutlinedButton.icon(
                            onPressed: item.reminderSent
                                ? null
                                : () => _handleLegacySendReminder(item),
                            icon: Icon(
                              item.reminderSent
                                  ? Icons.check_rounded
                                  : Icons.send_outlined,
                              size: 15,
                            ),
                            label: Text(
                              item.reminderSent
                                  ? 'Reminder Sent'
                                  : 'Send Reminder',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.primary,
                              minimumSize: const Size(44, 44),
                              tapTargetSize: MaterialTapTargetSize.padded,
                              side: BorderSide(
                                color: item.reminderSent
                                    ? const Color(0xFFD1D5DB)
                                    : AppColors.primaryBorder,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLegacyTypeBadge(String type) {
    if (type == 'Expired') {
      return const WcaStatusBadge(
        label: 'Expired',
        variant: WcaBadgeVariant.expired,
        compact: true,
      );
    }
    if (type == 'Renewed') {
      return const WcaStatusBadge(
        label: 'Renewed',
        variant: WcaBadgeVariant.active,
        compact: true,
      );
    }
    return const WcaStatusBadge(
      label: 'Reminder',
      variant: WcaBadgeVariant.expiringSoon,
      compact: true,
    );
  }
}
